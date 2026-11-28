#--
# native_lifetime.rb - GC release of native objects (DXRuby parity: objects
# that become unreachable are freed, explicit dispose stays optional).
#
# Two cooperating mechanisms:
#
# 1. Deferred release (track / release_pending)
#    A finalizer only enqueues [free_fn, address]; the native *_free call
#    runs later on the main thread at a frame boundary (Window.loop) or at
#    the next _ensure_initialized. Finalizers may run on any thread and at
#    exit, where a GL/audio context may be absent, so they never call native
#    code themselves. After shutdown! nothing is freed any more (the OS
#    reclaims memory at exit; deleting GL objects without a context crashes).
#
# 2. Keep-alive for queued pictures (retain / release_queued_refs)
#    Draw calls are deferred: the native picture queue of a draw target
#    (Window or RenderTarget) holds raw pointers to source objects (Image,
#    RenderTarget, Font, Shader::Core, tile buffers) until it is rendered.
#    Like DXRuby's RenderTarget mark function, the target keeps Ruby
#    references to those sources until its native queue is empty, so the GC
#    cannot collect a source that is still referenced natively.
#
# Copies (dup/clone): CRuby copies finalizers to the copy. NativeLifetime
# provides initialize_copy that drops the copied finalizer and keeps the
# original alive (the copy shares the native pointer), so a pointer is
# never freed twice or while a copy still uses it.
#++

module DXRuby
  module NativeLifetime # :nodoc: all
    # dxruby::LiveKind (ext/dxruby_gl/common.h), for DXRubyGL.debug_live_count
    LIVE_KINDS = {
      image: 0, render_target: 1, font: 2, sprite: 3, shader_core: 4,
    }.freeze

    @queue = Thread::Queue.new
    @enabled = true
    @holders = ObjectSpace::WeakMap.new

    class << self
      # Register obj (whose @ptr owns a native object) for GC release via
      # DXRubyGL.<free_fn>. Returns obj.
      def track(obj, free_fn)
        ptr = obj.instance_variable_get(:@ptr)
        return obj if ptr.nil? || ptr.null?
        old = obj.instance_variable_get(:@_native_cell)
        return obj if old && old[0] == ptr.address # already tracked
        ObjectSpace.undefine_finalizer(obj)
        cell = [ptr.address]
        obj.instance_variable_set(:@_native_cell, cell)
        ObjectSpace.define_finalizer(obj, _finalizer(free_fn, cell, @queue))
        obj
      end

      # The native object was already deleted by other means (Sprite#dispose):
      # make the pending finalizer a no-op.
      def forget(obj)
        cell = obj.instance_variable_get(:@_native_cell)
        cell[0] = nil if cell
        nil
      end

      # Built outside track so the proc does not capture obj (a finalizer
      # referencing its object would keep it alive forever).
      def _finalizer(free_fn, cell, queue) # :nodoc:
        proc do
          addr = cell[0]
          cell[0] = nil
          queue << [free_fn, addr] if addr
        end
      end
      private :_finalizer

      # Free every native object whose Ruby owner was collected.
      # Main thread only. Returns the number of objects freed.
      def release_pending
        return 0 unless @enabled
        freed = 0
        until @queue.empty?
          begin
            free_fn, addr = @queue.pop(true)
          rescue ThreadError
            break
          end
          DXRubyGL.public_send(free_fn, FFI::Pointer.new(addr))
          freed += 1
        end
        freed
      end

      # Native objects of kind currently alive (diagnostics/tests).
      def live_count(kind)
        DXRubyGL.debug_live_count(LIVE_KINDS.fetch(kind))
      end

      def pending_count
        @queue.size
      end

      def enabled?
        @enabled
      end

      # Process exit: free what is pending while the contexts still exist,
      # then stop freeing (later finalizers become no-ops in effect).
      def shutdown!
        release_pending
        @enabled = false
        @queue.clear
        nil
      end

      # Keep objs reachable until holder's native picture queue is empty.
      # holder: DXRuby::Window (module) or a DXRuby::RenderTarget.
      def retain(holder, *objs)
        refs = holder.instance_variable_get(:@_queued_refs)
        unless refs
          refs = {}.compare_by_identity
          holder.instance_variable_set(:@_queued_refs, refs)
          @holders[holder] = true
        end
        objs.each { |o| refs[o] = true unless o.nil? }
        nil
      end

      # Drop keep-alive references of holders whose queue has been rendered.
      # The holder registry is weak (a dropped RenderTarget is collected with
      # its references) and is rebuilt here so it works without
      # WeakMap#delete (Ruby < 3.3).
      def release_queued_refs
        survivors = ObjectSpace::WeakMap.new
        @holders.each_key do |holder|
          refs = holder.instance_variable_get(:@_queued_refs)
          next if refs.nil?
          if _queue_drained?(holder)
            holder.instance_variable_set(:@_queued_refs, nil)
          else
            survivors[holder] = true
          end
        end
        @holders = survivors
        nil
      end

      def _queue_drained?(holder) # :nodoc:
        if holder.equal?(DXRuby::Window)
          DXRubyGL.window_pending_count == 0
        elsif holder.disposed?
          true
        else
          DXRubyGL.rendertarget_pending_count(holder.ptr) == 0
        end
      end
      private :_queue_drained?

      # Frame boundary hook (Window.loop, after window_update).
      def end_frame
        release_queued_refs
        release_pending
      end

      # Objects a shader draw references natively (core + texture params).
      def shader_refs(shader)
        [shader, shader.core, *shader._texture_values]
      end
    end

    # Mixin for tracked classes without real copy semantics: the copy
    # shares the native pointer, so it must not own a finalizer and must
    # keep the original (the owner) alive.
    module SharedCopy # :nodoc: all
      def initialize_copy(other)
        super
        ObjectSpace.undefine_finalizer(self)
        @_native_owner = other
      end
    end
  end
end
