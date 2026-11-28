#--
# dxruby_gl.rb - Ruby FFI binding for DXRuby-GL
# API-compatible replacement for DXRuby using GLFW/OpenGL/miniaudio
#++

require 'ffi'

require_relative 'dxruby_gl/constants'
require_relative 'dxruby_gl/color'
require_relative 'dxruby_gl/string_encoding'
require_relative 'dxruby_gl/blend'
require_relative 'dxruby_gl/native_lifetime'
require_relative 'dxruby_gl/window'
require_relative 'dxruby_gl/input'
require_relative 'dxruby_gl/matrix'
require_relative 'dxruby_gl/vector'
require_relative 'dxruby_gl/sound'
require_relative 'dxruby_gl/sound_effect'
require_relative 'dxruby_gl/font'
require_relative 'dxruby_gl/image'
require_relative 'dxruby_gl/shader'
require_relative 'dxruby_gl/render_target'
require_relative 'dxruby_gl/sprite'

module DXRubyGL
  extend FFI::Library

  # Load the native library.
  # File name per platform (CMake output): .dll on Windows, .so on Linux,
  # .dylib on macOS. Candidate locations (in order): alongside this file
  # (gem layout), the ext build output directory (repository layout), and
  # the installed gem's extension dir (RubyGems CmakeBuilder layout,
  # i.e. `gem install` with `extensions` in the gemspec).
  require 'rbconfig'
  _lib_filename = case RbConfig::CONFIG['host_os']
                  when /darwin/ then 'dxruby_gl.dylib'
                  when /linux/ then 'dxruby_gl.so'
                  else 'dxruby_gl.dll'
                  end
  _lib_candidates = [
    File.join(File.dirname(__FILE__), _lib_filename),
    File.expand_path("../../ext/dxruby_gl/#{_lib_filename}", __FILE__),
  ]
  begin
    _gem_spec = Gem.loaded_specs['dxruby_gl'] if defined?(Gem)
    _lib_candidates << File.join(_gem_spec.extension_dir, _lib_filename) if _gem_spec
  rescue
    # Gem API unavailable - ignore the extension_dir candidate.
  end
  _lib_path = _lib_candidates.find { |p| File.exist?(p) } || _lib_candidates.first
  ffi_lib _lib_path

  # ==========================================================================
  # Window
  # ==========================================================================

  attach_function :window_init, :dxruby_window_init, [], :int
  attach_function :window_create, :dxruby_window_create, [:int, :int, :int], :int
  attach_function :window_close, :dxruby_window_close, [], :void
  attach_function :window_shutdown, :dxruby_window_shutdown, [], :void
  attach_function :window_loop_tick, :dxruby_window_loop_tick, [], :int
  attach_function :window_update, :dxruby_window_update, [], :void
  attach_function :window_get_x, :dxruby_window_get_x, [], :int
  attach_function :window_set_x, :dxruby_window_set_x, [:int], :void
  attach_function :window_get_y, :dxruby_window_get_y, [], :int
  attach_function :window_set_y, :dxruby_window_set_y, [:int], :void
  attach_function :window_get_width, :dxruby_window_get_width, [], :int
  attach_function :window_get_height, :dxruby_window_get_height, [], :int
  attach_function :window_get_fps, :dxruby_window_get_fps, [], :int
  attach_function :window_get_real_fps, :dxruby_window_get_real_fps, [], :int
  attach_function :window_set_fps, :dxruby_window_set_fps, [:int], :void
  attach_function :window_get_frameskip, :dxruby_window_get_frameskip, [], :int
  attach_function :window_set_frameskip, :dxruby_window_set_frameskip, [:int], :void
  attach_function :window_get_caption, :dxruby_window_get_caption, [:pointer, :int], :int
  attach_function :window_set_caption, :dxruby_window_set_caption, [:string], :void
  attach_function :window_get_scale, :dxruby_window_get_scale, [], :float
  attach_function :window_set_scale, :dxruby_window_set_scale, [:float], :void
  attach_function :window_set_bgcolor, :dxruby_window_set_bgcolor, [:uchar, :uchar, :uchar], :void
  attach_function :window_set_bgcolor_argb, :dxruby_window_set_bgcolor_argb, [:uint], :void
  attach_function :window_get_bgcolor, :dxruby_window_get_bgcolor, [], :uint
  attach_function :window_resize, :dxruby_window_resize, [:int, :int], :void
  attach_function :window_set_windowed, :dxruby_window_set_windowed, [:int], :void
  attach_function :window_is_windowed, :dxruby_window_is_windowed, [], :int
  attach_function :window_is_fullscreen, :dxruby_window_is_fullscreen, [], :int
  attach_function :window_is_active, :dxruby_window_is_active, [], :int
  attach_function :window_is_created, :dxruby_window_is_created, [], :int
  attach_function :window_is_closed, :dxruby_window_is_closed, [], :int
  attach_function :window_is_close_requested, :dxruby_window_is_close_requested, [], :int
  attach_function :window_clear_close_request, :dxruby_window_clear_close_request, [], :void
  attach_function :window_get_min_filter, :dxruby_window_get_min_filter, [], :int
  attach_function :window_set_min_filter, :dxruby_window_set_min_filter, [:int], :void
  attach_function :window_get_mag_filter, :dxruby_window_get_mag_filter, [], :int
  attach_function :window_set_mag_filter, :dxruby_window_set_mag_filter, [:int], :void
  attach_function :window_get_ox, :dxruby_window_get_ox, [], :int
  attach_function :window_set_ox, :dxruby_window_set_ox, [:int], :void
  attach_function :window_get_oy, :dxruby_window_get_oy, [], :int
  attach_function :window_set_oy, :dxruby_window_set_oy, [:int], :void
  attach_function :window_running_time, :dxruby_window_running_time, [], :double
  attach_function :window_load_icon, :dxruby_window_load_icon, [:string], :void
  attach_function :window_screenshot, :dxruby_window_screenshot, [:string], :void
  attach_function :window_screenshot_ex, :dxruby_window_screenshot_ex, [:string, :int], :int
  attach_function :window_open_filename, :dxruby_window_open_filename, [:string, :string, :pointer, :int], :int
  attach_function :window_save_filename, :dxruby_window_save_filename, [:string, :string, :pointer, :int], :int
  attach_function :window_folder_dialog, :dxruby_window_folder_dialog, [:string, :string, :pointer, :int], :int
  attach_function :window_get_screen_modes, :dxruby_window_get_screen_modes, [:pointer, :int], :int
  attach_function :window_get_current_mode, :dxruby_window_get_current_mode, [:pointer, :pointer, :pointer], :void

  # ==========================================================================
  # Draw primitives
  # ==========================================================================

  attach_function :draw_line, :dxruby_draw_line, [:int, :int, :int, :int, :uint, :float], :void
  attach_function :draw_box, :dxruby_draw_box, [:int, :int, :int, :int, :uint, :float], :void
  attach_function :draw_box_fill, :dxruby_draw_box_fill, [:int, :int, :int, :int, :uint, :float], :void
  attach_function :draw_circle, :dxruby_draw_circle, [:int, :int, :int, :uint, :float], :void
  attach_function :draw_circle_fill, :dxruby_draw_circle_fill, [:int, :int, :int, :uint, :float], :void
  attach_function :draw_image, :dxruby_draw_image, [:int, :int, :pointer, :float], :void
  attach_function :draw_rendertarget_image, :dxruby_draw_rendertarget_image, [:int, :int, :pointer, :float], :void
  attach_function :draw_image_alpha, :dxruby_draw_image_alpha, [:int, :int, :pointer, :int, :float], :void
  attach_function :draw_image_add, :dxruby_draw_image_add, [:int, :int, :pointer, :float], :void
  attach_function :draw_image_sub, :dxruby_draw_image_sub, [:int, :int, :pointer, :float], :void
  attach_function :draw_pixel, :dxruby_draw_pixel, [:int, :int, :uint, :float], :void
  attach_function :draw_image_scale, :dxruby_draw_image_scale, [:int, :int, :pointer, :float, :float, :float], :void
  attach_function :draw_image_scale_c, :dxruby_draw_image_scale_c, [:int, :int, :pointer, :float, :float, :float, :float, :float], :void
  attach_function :draw_image_rot, :dxruby_draw_image_rot, [:int, :int, :pointer, :float, :float], :void
  attach_function :draw_image_rot_c, :dxruby_draw_image_rot_c, [:int, :int, :pointer, :float, :float, :float, :float], :void
  attach_function :draw_image_ex, :dxruby_draw_image_ex,
    [:int, :int, :pointer, :float, :float, :float, :float, :float, :int, :int, :float], :void
  attach_function :draw_image_ex_c, :dxruby_draw_image_ex_c,
    [:int, :int, :pointer, :float, :float, :float, :float, :float, :int, :int, :uint, :float], :void

  # ==========================================================================
  # Image
  # ==========================================================================

  attach_function :image_create, :dxruby_image_create, [:int, :int], :pointer
  attach_function :image_load, :dxruby_image_load, [:string], :pointer
  attach_function :image_save, :dxruby_image_save, [:pointer, :string, :int], :int
  attach_function :image_dispose, :dxruby_image_dispose, [:pointer], :void
  attach_function :image_is_disposed, :dxruby_image_is_disposed, [:pointer], :int
  attach_function :image_get_width, :dxruby_image_get_width, [:pointer], :int
  attach_function :image_get_height, :dxruby_image_get_height, [:pointer], :int

  # Image pixel access
  attach_function :image_get_pixel, :dxruby_image_get_pixel, [:pointer, :int, :int], :uint
  attach_function :image_set_pixel, :dxruby_image_set_pixel, [:pointer, :int, :int, :uint], :void
  attach_function :image_fill, :dxruby_image_fill, [:pointer, :uint], :void
  attach_function :image_clear, :dxruby_image_clear, [:pointer], :void

  # Image drawing (CPU-side)
  attach_function :image_draw_line, :dxruby_image_draw_line, [:pointer, :int, :int, :int, :int, :uint], :void
  attach_function :image_draw_box, :dxruby_image_draw_box, [:pointer, :int, :int, :int, :int, :uint], :void
  attach_function :image_draw_box_fill, :dxruby_image_draw_box_fill, [:pointer, :int, :int, :int, :int, :uint], :void
  attach_function :image_draw_circle, :dxruby_image_draw_circle, [:pointer, :int, :int, :int, :uint], :void
  attach_function :image_draw_circle_fill, :dxruby_image_draw_circle_fill, [:pointer, :int, :int, :int, :uint], :void
  attach_function :image_draw_triangle, :dxruby_image_draw_triangle, [:pointer, :int, :int, :int, :int, :int, :int, :uint], :void
  attach_function :image_draw_triangle_fill, :dxruby_image_draw_triangle_fill, [:pointer, :int, :int, :int, :int, :int, :int, :uint], :void

  # Image slice
  attach_function :image_slice, :dxruby_image_slice, [:pointer, :int, :int, :int, :int], :pointer
  attach_function :image_slice_shared, :dxruby_image_slice_shared, [:pointer, :int, :int, :int, :int], :pointer
  attach_function :image_dup, :dxruby_image_dup, [:pointer], :pointer
  attach_function :image_create_from_array, :dxruby_image_create_from_array, [:int, :int, :pointer], :pointer
  attach_function :image_load_from_memory, :dxruby_image_load_from_memory, [:pointer, :int], :pointer
  attach_function :image_flush, :dxruby_image_flush, [:pointer, :uint], :pointer
  attach_function :image_flush_ex, :dxruby_image_flush_ex, [:pointer, :uint, :int], :pointer
  attach_function :image_set_color_key, :dxruby_image_set_color_key, [:pointer, :uint], :void
  attach_function :image_change_hls, :dxruby_image_change_hls, [:pointer, :int, :int, :int], :pointer

  # Image draw image (blit)
  attach_function :image_draw_image, :dxruby_image_draw_image, [:pointer, :int, :int, :pointer], :void
  attach_function :image_copy_rect, :dxruby_image_copy_rect, [:pointer, :int, :int, :pointer, :int, :int, :int, :int], :void
  attach_function :image_draw_image_rect, :dxruby_image_draw_image_rect, [:pointer, :int, :int, :pointer, :int, :int, :int, :int], :void

  # Perlin noise
  attach_function :image_perlin_noise, :dxruby_image_perlin_noise, [:double, :double, :double, :int, :int, :int], :double
  attach_function :image_octave_perlin_noise, :dxruby_image_octave_perlin_noise, [:double, :double, :double, :int, :double, :int, :int, :int], :double
  attach_function :image_custom_perlin_noise, :dxruby_image_custom_perlin_noise, [:double, :double, :double, :pointer, :int, :int, :int, :int], :double
  attach_function :image_perlin_seed, :dxruby_image_perlin_seed, [:int], :void

  # Image draw font
  attach_function :image_draw_font, :dxruby_image_draw_font, [:pointer, :int, :int, :pointer, :string, :uint], :void

  # ==========================================================================
  # Input - Keyboard
  # ==========================================================================

  attach_function :key_down, :dxruby_key_down, [:int], :int
  attach_function :key_up, :dxruby_key_up, [:int], :int
  attach_function :key_press, :dxruby_key_press, [:int], :int
  attach_function :key_press_raw, :dxruby_key_press_raw, [:int], :int
  attach_function :key_push, :dxruby_key_push, [:int], :int
  attach_function :key_release_raw, :dxruby_key_release, [:int], :int
  attach_function :key_count, :dxruby_key_count, [:int], :int
  attach_function :set_key_wait, :dxruby_set_key_wait, [:int, :int], :void
  attach_function :set_key_interval, :dxruby_set_key_interval, [:int, :int], :void
  attach_function :set_repeat_all, :dxruby_set_repeat, [:int, :int], :void
  attach_function :set_key_repeat_raw, :dxruby_set_key_repeat, [:int, :int, :int], :void
  attach_function :set_pad_repeat_raw, :dxruby_set_pad_repeat, [:int, :int, :int, :int], :void
  attach_function :set_config_raw, :dxruby_set_config, [:int, :int, :int], :void
  attach_function :input_update, :dxruby_input_update, [], :int

  # ==========================================================================
  # Input - Mouse
  # ==========================================================================

  attach_function :mouse_down, :dxruby_mouse_down, [:int], :int
  attach_function :mouse_up, :dxruby_mouse_up, [:int], :int
  attach_function :mouse_press, :dxruby_mouse_press, [:int], :int
  attach_function :mouse_pos_x, :dxruby_mouse_pos_x, [], :int
  attach_function :mouse_pos_y, :dxruby_mouse_pos_y, [], :int
  attach_function :mouse_wheel_pos, :dxruby_mouse_wheel_pos, [], :int
  attach_function :mouse_set_wheel_pos, :dxruby_mouse_set_wheel_pos, [:int], :void
  attach_function :mouse_set_enable, :dxruby_mouse_set_enable, [:int], :void
  attach_function :mouse_get_enable, :dxruby_mouse_get_enable, [], :int
  attach_function :mouse_set_pos, :dxruby_mouse_set_pos, [:int, :int], :void
  attach_function :input_set_cursor, :dxruby_input_set_cursor, [:int], :void

  # ==========================================================================
  # Input - Pad
  # ==========================================================================

  attach_function :pad_down, :dxruby_pad_down, [:int, :int], :int
  attach_function :pad_up, :dxruby_pad_up, [:int, :int], :int
  attach_function :pad_press, :dxruby_pad_press, [:int, :int], :int
  attach_function :pad_press_raw, :dxruby_pad_press_raw, [:int, :int], :int
  attach_function :pad_push, :dxruby_pad_push, [:int, :int], :int
  attach_function :pad_release_raw, :dxruby_pad_release, [:int, :int], :int
  attach_function :pad_count, :dxruby_pad_count, [:int, :int], :int
  attach_function :pad_axis_x, :dxruby_pad_axis_x, [:int], :int
  attach_function :pad_axis_y, :dxruby_pad_axis_y, [:int], :int
  attach_function :pad_axis_x_float, :dxruby_pad_axis_x_float, [:int], :float
  attach_function :pad_axis_y_float, :dxruby_pad_axis_y_float, [:int], :float
  attach_function :pad_axis_rx_float, :dxruby_pad_axis_rx_float, [:int], :float
  attach_function :pad_axis_ry_float, :dxruby_pad_axis_ry_float, [:int], :float
  attach_function :pad_get_count, :dxruby_pad_get_count, [], :int
  attach_function :input_x, :dxruby_input_x, [:int], :int
  attach_function :input_y, :dxruby_input_y, [:int], :int
  attach_function :pad_get_axis, :dxruby_pad_get_axis, [:int, :pointer], :void
  attach_function :pad_get_pov, :dxruby_pad_get_pov, [:int], :int
  attach_function :pad_lx_raw, :dxruby_pad_lx, [:int], :int
  attach_function :pad_ly_raw, :dxruby_pad_ly, [:int], :int
  attach_function :pad_rx_raw, :dxruby_pad_rx, [:int], :int
  attach_function :pad_ry_raw, :dxruby_pad_ry, [:int], :int
  attach_function :pad_pov_x_raw, :dxruby_pad_pov_x, [:int], :int
  attach_function :pad_pov_y_raw, :dxruby_pad_pov_y, [:int], :int

  # ==========================================================================
  # Sound
  # ==========================================================================

  attach_function :_audio_init_native, :dxruby_audio_init, [], :int
  attach_function :audio_shutdown, :dxruby_audio_shutdown, [], :void

  # Initialize audio. A successful init arms a one-shot at_exit hook that
  # shuts audio down while the audio thread is still alive. The hook is
  # armed at init time (not at require time) because at_exit handlers run
  # in reverse order: the require-time handler below runs before handlers
  # registered earlier (e.g. minitest/autorun, which runs the tests at
  # exit), so audio initialized after it would otherwise reach process
  # teardown still running (Windows: hang or crash at exit). Re-armed
  # after it fires, so a later re-init is covered too.
  @audio_exit_hook_armed = false

  def self.audio_init # :nodoc:
    result = _audio_init_native
    if result != 0 && !@audio_exit_hook_armed
      @audio_exit_hook_armed = true
      at_exit do
        @audio_exit_hook_armed = false
        begin
          DXRubyGL.audio_shutdown
        rescue StandardError
        end
      end
    end
    result
  end
  attach_function :sound_new, :dxruby_sound_new, [], :pointer
  attach_function :sound_load, :dxruby_sound_load, [:pointer, :string], :int
  attach_function :sound_load_memory, :dxruby_sound_load_memory, [:pointer, :pointer, :int, :int], :int
  attach_function :sound_dispose, :dxruby_sound_dispose, [:pointer], :void
  attach_function :sound_is_disposed, :dxruby_sound_is_disposed, [:pointer], :int
  attach_function :sound_play, :dxruby_sound_play, [:pointer], :void
  attach_function :sound_stop, :dxruby_sound_stop, [:pointer], :void
  attach_function :sound_set_volume, :dxruby_sound_set_volume, [:pointer, :int, :int], :void
  attach_function :sound_get_volume, :dxruby_sound_get_volume, [:pointer], :int
  attach_function :sound_is_playing, :dxruby_sound_is_playing, [:pointer], :int
  attach_function :sound_set_pan, :dxruby_sound_set_pan, [:pointer, :int], :void
  attach_function :sound_get_pan, :dxruby_sound_get_pan, [:pointer], :int
  attach_function :sound_set_frequency, :dxruby_sound_set_frequency, [:pointer, :int], :void
  attach_function :sound_get_frequency, :dxruby_sound_get_frequency, [:pointer], :int
  attach_function :sound_get_start, :dxruby_sound_get_start, [:pointer], :int
  attach_function :sound_set_start, :dxruby_sound_set_start, [:pointer, :int], :void
  attach_function :sound_get_loop_start, :dxruby_sound_get_loop_start, [:pointer], :int
  attach_function :sound_set_loop_start, :dxruby_sound_set_loop_start, [:pointer, :int], :void
  attach_function :sound_get_loop_end, :dxruby_sound_get_loop_end, [:pointer], :int
  attach_function :sound_set_loop_end, :dxruby_sound_set_loop_end, [:pointer, :int], :void
  attach_function :sound_get_loop_count, :dxruby_sound_get_loop_count, [:pointer], :int
  attach_function :sound_set_loop_count, :dxruby_sound_set_loop_count, [:pointer, :int], :void
  attach_function :sound_set_soundfont, :dxruby_sound_set_soundfont, [:string], :int
  attach_function :soundeffect_new, :dxruby_soundeffect_new, [], :pointer
  attach_function :soundeffect_load, :dxruby_soundeffect_load, [:pointer, :string], :int
  attach_function :soundeffect_generate, :dxruby_soundeffect_generate,
    [:pointer, :int, :int, :int, :pointer, :int], :int
  attach_function :soundeffect_mix, :dxruby_soundeffect_mix,
    [:pointer, :int, :int, :pointer, :int], :int
  attach_function :soundeffect_save, :dxruby_soundeffect_save, [:pointer, :string], :int
  attach_function :soundeffect_get_sample_count, :dxruby_soundeffect_get_sample_count, [:pointer], :int
  attach_function :soundeffect_get_samples, :dxruby_soundeffect_get_samples, [:pointer, :pointer, :int], :int
  attach_function :soundeffect_dispose, :dxruby_soundeffect_dispose, [:pointer], :void
  attach_function :soundeffect_is_disposed, :dxruby_soundeffect_is_disposed, [:pointer], :int
  attach_function :soundeffect_play, :dxruby_soundeffect_play, [:pointer, :int], :void
  attach_function :soundeffect_stop, :dxruby_soundeffect_stop, [:pointer], :void
  attach_function :soundeffect_set_volume, :dxruby_soundeffect_set_volume, [:pointer, :float], :void
  attach_function :soundeffect_is_playing, :dxruby_soundeffect_is_playing, [:pointer], :int
  attach_function :soundeffect_get_volume, :dxruby_soundeffect_get_volume, [:pointer], :float
  attach_function :soundeffect_set_pan, :dxruby_soundeffect_set_pan, [:pointer, :float], :void
  attach_function :soundeffect_get_pan, :dxruby_soundeffect_get_pan, [:pointer], :float
  attach_function :soundeffect_set_frequency, :dxruby_soundeffect_set_frequency, [:pointer, :float], :void
  attach_function :soundeffect_get_frequency, :dxruby_soundeffect_get_frequency, [:pointer], :float

  # ==========================================================================
  # Font
  # ==========================================================================

  attach_function :font_new, :dxruby_font_new, [], :pointer
  attach_function :font_load, :dxruby_font_load, [:pointer, :string, :int, :int, :int], :int
  attach_function :font_load_ex, :dxruby_font_load_ex, [:pointer, :string, :int, :int, :int, :int], :int
  attach_function :font_install, :dxruby_font_install, [:string], :int
  attach_function :font_dispose, :dxruby_font_dispose, [:pointer], :void
  attach_function :font_is_disposed, :dxruby_font_is_disposed, [:pointer], :int
  attach_function :font_get_width, :dxruby_font_get_width, [:pointer, :string], :int
  attach_function :font_get_width_utf8, :dxruby_font_get_width_utf8, [:pointer, :string], :int
  attach_function :font_get_size, :dxruby_font_get_size, [:pointer], :int
  attach_function :font_get_italic, :dxruby_font_get_italic, [:pointer], :int
  attach_function :font_get_weight, :dxruby_font_get_weight, [:pointer], :int
  attach_function :font_get_auto_fitting, :dxruby_font_get_auto_fitting, [:pointer], :int
  attach_function :font_get_fontname, :dxruby_font_get_fontname, [:pointer, :pointer, :int], :int
  attach_function :font_get_name, :dxruby_font_get_name, [:pointer, :pointer, :int], :int
  attach_function :font_get_info, :dxruby_font_get_info, [:pointer, :string, :pointer], :int

  # ==========================================================================
  # Draw Font
  # ==========================================================================

  attach_function :draw_font, :dxruby_draw_font, [:int, :int, :pointer, :string, :uint, :float], :void
  attach_function :draw_font_ex, :dxruby_draw_font_ex,
    [:int, :int, :pointer, :string, :uint, :int, :uint, :int, :int, :int, :uint, :float], :void
  attach_function :draw_tile, :dxruby_draw_tile,
    [:int, :int, :int, :int, :int, :int, :pointer, :int, :pointer, :int, :int, :float], :void
  attach_function :draw_morph, :dxruby_draw_morph,
    [:float, :float, :float, :float, :float, :float, :float, :float, :pointer, :int, :int, :int, :int, :float], :void

  # ==========================================================================
  # RenderTarget
  # ==========================================================================

  attach_function :rendertarget_new, :dxruby_rendertarget_new, [:int, :int], :pointer
  attach_function :rendertarget_dispose, :dxruby_rendertarget_dispose, [:pointer], :void
  attach_function :rendertarget_draw_pixel, :dxruby_rendertarget_draw_pixel, [:pointer, :int, :int, :uint, :float], :void
  attach_function :rendertarget_draw_line, :dxruby_rendertarget_draw_line, [:pointer, :int, :int, :int, :int, :uint, :float], :void
  attach_function :rendertarget_draw_box, :dxruby_rendertarget_draw_box, [:pointer, :int, :int, :int, :int, :uint, :float], :void
  attach_function :rendertarget_draw_box_fill, :dxruby_rendertarget_draw_box_fill, [:pointer, :int, :int, :int, :int, :uint, :float], :void
  attach_function :rendertarget_draw_circle, :dxruby_rendertarget_draw_circle, [:pointer, :int, :int, :int, :uint, :float], :void
  attach_function :rendertarget_draw_circle_fill, :dxruby_rendertarget_draw_circle_fill, [:pointer, :int, :int, :int, :uint, :float], :void
  attach_function :rendertarget_draw_image, :dxruby_rendertarget_draw_image, [:pointer, :int, :int, :pointer, :float], :void
  attach_function :rendertarget_draw_image_alpha, :dxruby_rendertarget_draw_image_alpha, [:pointer, :int, :int, :pointer, :int, :float], :void
  attach_function :rendertarget_draw_image_add, :dxruby_rendertarget_draw_image_add, [:pointer, :int, :int, :pointer, :float], :void
  attach_function :rendertarget_draw_image_sub, :dxruby_rendertarget_draw_image_sub, [:pointer, :int, :int, :pointer, :float], :void
  attach_function :rendertarget_draw_image_scale, :dxruby_rendertarget_draw_image_scale, [:pointer, :int, :int, :pointer, :float, :float, :float], :void
  attach_function :rendertarget_draw_image_scale_c, :dxruby_rendertarget_draw_image_scale_c, [:pointer, :int, :int, :pointer, :float, :float, :float, :float, :float], :void
  attach_function :rendertarget_draw_image_rot, :dxruby_rendertarget_draw_image_rot, [:pointer, :int, :int, :pointer, :float, :float], :void
  attach_function :rendertarget_draw_image_rot_c, :dxruby_rendertarget_draw_image_rot_c, [:pointer, :int, :int, :pointer, :float, :float, :float, :float], :void
  attach_function :rendertarget_draw_image_ex, :dxruby_rendertarget_draw_image_ex,
    [:pointer, :int, :int, :pointer, :float, :float, :float, :float, :float, :int, :int, :float], :void
  attach_function :rendertarget_draw_image_ex_c, :dxruby_rendertarget_draw_image_ex_c,
    [:pointer, :int, :int, :pointer, :float, :float, :float, :float, :float, :int, :int, :uint, :float], :void
  attach_function :rendertarget_draw_font, :dxruby_rendertarget_draw_font, [:pointer, :int, :int, :pointer, :string, :uint, :float], :void
  attach_function :rendertarget_draw_font_ex, :dxruby_rendertarget_draw_font_ex,
    [:pointer, :int, :int, :pointer, :string, :uint, :int, :uint, :int, :int, :int, :uint, :float], :void
  attach_function :rendertarget_draw_tile, :dxruby_rendertarget_draw_tile,
    [:pointer, :int, :int, :int, :int, :int, :int, :pointer, :int, :pointer, :int, :int, :float], :void
  attach_function :rendertarget_draw_morph, :dxruby_rendertarget_draw_morph,
    [:pointer, :float, :float, :float, :float, :float, :float, :float, :float, :pointer, :int, :int, :int, :int, :float], :void
  attach_function :rendertarget_get_width, :dxruby_rendertarget_get_width, [:pointer], :int
  attach_function :rendertarget_get_height, :dxruby_rendertarget_get_height, [:pointer], :int
  attach_function :rendertarget_is_disposed, :dxruby_rendertarget_is_disposed, [:pointer], :int
  attach_function :rendertarget_clear, :dxruby_rendertarget_clear, [:pointer], :void
  attach_function :rendertarget_resize, :dxruby_rendertarget_resize, [:pointer, :int, :int], :void
  attach_function :rendertarget_set_bgcolor, :dxruby_rendertarget_set_bgcolor, [:pointer, :uint], :void
  attach_function :rendertarget_get_bgcolor, :dxruby_rendertarget_get_bgcolor, [:pointer], :uint
  attach_function :rendertarget_get_min_filter, :dxruby_rendertarget_get_min_filter, [:pointer], :int
  attach_function :rendertarget_set_min_filter, :dxruby_rendertarget_set_min_filter, [:pointer, :int], :void
  attach_function :rendertarget_get_mag_filter, :dxruby_rendertarget_get_mag_filter, [:pointer], :int
  attach_function :rendertarget_set_mag_filter, :dxruby_rendertarget_set_mag_filter, [:pointer, :int], :void
  attach_function :rendertarget_get_ox, :dxruby_rendertarget_get_ox, [:pointer], :int
  attach_function :rendertarget_set_ox, :dxruby_rendertarget_set_ox, [:pointer, :int], :void
  attach_function :rendertarget_get_oy, :dxruby_rendertarget_get_oy, [:pointer], :int
  attach_function :rendertarget_set_oy, :dxruby_rendertarget_set_oy, [:pointer, :int], :void
  attach_function :rendertarget_decide, :dxruby_rendertarget_decide, [:pointer], :void
  attach_function :rendertarget_discard, :dxruby_rendertarget_discard, [:pointer], :void
  attach_function :rendertarget_draw_rendertarget, :dxruby_rendertarget_draw_rendertarget, [:pointer, :int, :int, :pointer, :float], :void
  attach_function :rendertarget_draw_rendertarget_ex, :dxruby_rendertarget_draw_rendertarget_ex,
    [:pointer, :int, :int, :pointer, :float, :float, :float, :float, :float, :int, :int, :uint, :float], :void
  attach_function :rendertarget_draw_morph_rt, :dxruby_rendertarget_draw_morph_rt,
    [:pointer, :float, :float, :float, :float, :float, :float, :float, :float, :pointer, :int, :int, :int, :int, :float], :void
  attach_function :window_draw_rendertarget, :dxruby_window_draw_rendertarget, [:pointer, :int, :int, :float], :void
  # Native lifetime (GC release; see dxruby_gl/native_lifetime.rb)
  attach_function :image_free, :dxruby_image_free, [:pointer], :void
  attach_function :rendertarget_free, :dxruby_rendertarget_free, [:pointer], :void
  attach_function :font_free, :dxruby_font_free, [:pointer], :void
  attach_function :sprite_free, :dxruby_sprite_free, [:pointer], :void
  attach_function :shader_core_free, :dxruby_shader_core_free, [:pointer], :void
  attach_function :rendertarget_pending_count, :dxruby_rendertarget_pending_count, [:pointer], :int
  attach_function :window_pending_count, :dxruby_window_pending_count, [], :int
  attach_function :debug_live_count, :dxruby_debug_live_count, [:int], :int
  attach_function :debug_glyph_cache_size, :dxruby_debug_glyph_cache_size, [], :int

  attach_function :window_draw_rendertarget_ex, :dxruby_window_draw_rendertarget_ex,
    [:int, :int, :pointer, :float, :float, :float, :float, :float, :int, :int, :uint, :float], :void
  attach_function :window_draw_morph_rt, :dxruby_window_draw_morph_rt,
    [:float, :float, :float, :float, :float, :float, :float, :float, :pointer, :int, :int, :int, :int, :float], :void
  attach_function :rendertarget_to_image, :dxruby_rendertarget_to_image, [:pointer], :pointer
  attach_function :rendertarget_update, :dxruby_rendertarget_update, [:pointer], :void

  # ==========================================================================
  # Shader (GLSL user programs for draw_shader)
  # ==========================================================================

  attach_function :shader_core_create, :dxruby_shader_core_create,
    [:string, :pointer, :pointer, :int, :pointer, :int], :pointer
  attach_function :shader_core_set_sampler, :dxruby_shader_core_set_sampler,
    [:pointer, :int, :int, :int], :void
  attach_function :shader_core_dispose, :dxruby_shader_core_dispose, [:pointer], :void
  attach_function :shader_core_is_disposed, :dxruby_shader_core_is_disposed, [:pointer], :int
  attach_function :shader_set_int, :dxruby_shader_set_int, [:pointer, :string, :pointer, :int], :int
  attach_function :shader_set_float, :dxruby_shader_set_float, [:pointer, :string, :pointer, :int], :int
  attach_function :shader_set_matrix, :dxruby_shader_set_matrix, [:pointer, :string, :pointer], :int
  attach_function :shader_set_vector, :dxruby_shader_set_vector, [:pointer, :string, :pointer], :int
  attach_function :shader_set_texture_image, :dxruby_shader_set_texture_image, [:pointer, :string, :pointer], :int
  attach_function :shader_set_texture_rt, :dxruby_shader_set_texture_rt, [:pointer, :string, :pointer], :int
  attach_function :window_draw_shader_image, :dxruby_window_draw_shader_image,
    [:int, :int, :pointer, :pointer, :float], :void
  attach_function :window_draw_shader_rt, :dxruby_window_draw_shader_rt,
    [:int, :int, :pointer, :pointer, :float], :void
  attach_function :rendertarget_draw_shader_image, :dxruby_rendertarget_draw_shader_image,
    [:pointer, :int, :int, :pointer, :pointer, :float], :void
  attach_function :rendertarget_draw_shader_rt, :dxruby_rendertarget_draw_shader_rt,
    [:pointer, :int, :int, :pointer, :pointer, :float], :void
  attach_function :window_draw_shader_ex_image, :dxruby_window_draw_shader_ex_image,
    [:int, :int, :pointer, :pointer, :float, :float, :float, :float, :float,
     :int, :int, :uint, :float], :void
  attach_function :window_draw_shader_ex_rt, :dxruby_window_draw_shader_ex_rt,
    [:int, :int, :pointer, :pointer, :float, :float, :float, :float, :float,
     :int, :int, :uint, :float], :void
  attach_function :rendertarget_draw_shader_ex_image, :dxruby_rendertarget_draw_shader_ex_image,
    [:pointer, :int, :int, :pointer, :pointer, :float, :float, :float, :float, :float,
     :int, :int, :uint, :float], :void
  attach_function :rendertarget_draw_shader_ex_rt, :dxruby_rendertarget_draw_shader_ex_rt,
    [:pointer, :int, :int, :pointer, :pointer, :float, :float, :float, :float, :float,
     :int, :int, :uint, :float], :void

  # ==========================================================================
  # Sprite
  # ==========================================================================

  attach_function :sprite_new, :dxruby_sprite_new, [], :pointer
  attach_function :sprite_dispose, :dxruby_sprite_dispose, [:pointer], :void
  attach_function :sprite_set_x, :dxruby_sprite_set_x, [:pointer, :float], :void
  attach_function :sprite_get_x, :dxruby_sprite_get_x, [:pointer], :float
  attach_function :sprite_set_y, :dxruby_sprite_set_y, [:pointer, :float], :void
  attach_function :sprite_get_y, :dxruby_sprite_get_y, [:pointer], :float
  attach_function :sprite_set_z, :dxruby_sprite_set_z, [:pointer, :float], :void
  attach_function :sprite_get_z, :dxruby_sprite_get_z, [:pointer], :float
  attach_function :sprite_set_image, :dxruby_sprite_set_image, [:pointer, :pointer], :void
  attach_function :sprite_set_image_rt, :dxruby_sprite_set_image_rt, [:pointer, :pointer], :void
  attach_function :sprite_get_image, :dxruby_sprite_get_image, [:pointer], :pointer
  attach_function :sprite_set_angle, :dxruby_sprite_set_angle, [:pointer, :float], :void
  attach_function :sprite_get_angle, :dxruby_sprite_get_angle, [:pointer], :float
  attach_function :sprite_set_scale_x, :dxruby_sprite_set_scale_x, [:pointer, :float], :void
  attach_function :sprite_get_scale_x, :dxruby_sprite_get_scale_x, [:pointer], :float
  attach_function :sprite_set_scale_y, :dxruby_sprite_set_scale_y, [:pointer, :float], :void
  attach_function :sprite_get_scale_y, :dxruby_sprite_get_scale_y, [:pointer], :float
  attach_function :sprite_set_center_x, :dxruby_sprite_set_center_x, [:pointer, :float], :void
  attach_function :sprite_get_center_x, :dxruby_sprite_get_center_x, [:pointer], :float
  attach_function :sprite_set_center_y, :dxruby_sprite_set_center_y, [:pointer, :float], :void
  attach_function :sprite_get_center_y, :dxruby_sprite_get_center_y, [:pointer], :float
  attach_function :sprite_set_alpha, :dxruby_sprite_set_alpha, [:pointer, :int], :void
  attach_function :sprite_get_alpha, :dxruby_sprite_get_alpha, [:pointer], :int
  attach_function :sprite_set_blend, :dxruby_sprite_set_blend, [:pointer, :int], :void
  attach_function :sprite_get_blend, :dxruby_sprite_get_blend, [:pointer], :int
  attach_function :sprite_set_visible, :dxruby_sprite_set_visible, [:pointer, :int], :void
  attach_function :sprite_get_visible, :dxruby_sprite_get_visible, [:pointer], :int
  attach_function :sprite_set_target, :dxruby_sprite_set_target, [:pointer, :pointer], :void
  attach_function :sprite_get_target, :dxruby_sprite_get_target, [:pointer], :pointer
  attach_function :sprite_draw, :dxruby_sprite_draw, [:pointer], :void
  attach_function :sprite_vanish, :dxruby_sprite_vanish, [:pointer], :void
  attach_function :sprite_vanished, :dxruby_sprite_vanished, [:pointer], :int
  attach_function :sprite_set_collision_enable, :dxruby_sprite_set_collision_enable, [:pointer, :int], :void
  attach_function :sprite_get_collision_enable, :dxruby_sprite_get_collision_enable, [:pointer], :int
  attach_function :sprite_set_collision_sync, :dxruby_sprite_set_collision_sync, [:pointer, :int], :void
  attach_function :sprite_get_collision_sync, :dxruby_sprite_get_collision_sync, [:pointer], :int
  attach_function :sprite_set_offset_sync, :dxruby_sprite_set_offset_sync, [:pointer, :int], :void
  attach_function :sprite_get_offset_sync, :dxruby_sprite_get_offset_sync, [:pointer], :int
  # Batch sync all sprite properties in one call (performance optimization)
  attach_function :sprite_sync_all, :dxruby_sprite_sync_all,
    [:pointer,           # sprite
     :float, :float, :float,   # x, y, z
     :pointer, :pointer,  # image, image_rt (RenderTarget source)
     :float, :float, :float, :float, :float,  # angle, sx, sy, cx, cy
     :int, :int, :int,   # alpha, blend, visible
     :pointer,           # target
     :int, :int, :int],  # collision_enable, collision_sync, offset_sync
    :void
  attach_function :sprite_set_collision_point, :dxruby_sprite_set_collision_point, [:pointer, :float, :float], :void
  attach_function :sprite_set_collision_circle, :dxruby_sprite_set_collision_circle, [:pointer, :float, :float, :float], :void
  attach_function :sprite_set_collision_rect, :dxruby_sprite_set_collision_rect, [:pointer, :float, :float, :float, :float], :void
  attach_function :sprite_set_collision_triangle, :dxruby_sprite_set_collision_triangle, [:pointer, :float, :float, :float, :float, :float, :float], :void
  attach_function :sprite_set_collision_default, :dxruby_sprite_set_collision_default, [:pointer], :void
  attach_function :sprite_clear_collision, :dxruby_sprite_clear_collision, [:pointer], :void
  attach_function :sprite_set_collision_shapes, :dxruby_sprite_set_collision_shapes, [:pointer, :pointer, :pointer, :int], :int
  attach_function :sprite_collide, :dxruby_sprite_collide, [:pointer, :pointer], :int

  # NOTE: constants (K_*, M_*, P_*, IDC_*, WAVE_*, BLEND_*, FORMAT_*, C_*, TEXF_*) live in dxruby_gl/constants.rb
end

# =============================================================================
# DXRuby-compatible Ruby classes
# =============================================================================

# DXRuby 互換 API の名前空間です。
#
# オリジナルの DXRuby（Windows / DirectX 専用）と同じ API を、GLFW + OpenGL 3.3 +
# miniaudio で実装しています。
#
# == 読み込み方
#
#   require 'dxruby'      # Window, Image, K_ESCAPE などをトップレベルに定義する（DXRuby 互換）
#   require 'dxruby_gl'   # DXRuby::Window, DXRuby::K_ESCAPE のように DXRuby の下だけに定義する
#
# <tt>require 'dxruby_gl'</tt> の場合は <tt>include DXRuby</tt> でも同じ名前が使えます。
#
# == 最小の例
#
#   require 'dxruby'
#
#   image = Image.new(32, 32, C_WHITE)
#   x = 0
#   Window.loop do
#     break if Input.key_push?(K_ESCAPE)
#     x += Input.x
#     Window.draw(x, 100, image)
#   end
#
# == クラスとモジュール
#
# Window :: ウィンドウ、メインループ、画面への描画、ダイアログ
# Input :: キーボード・マウス・ゲームパッドの入力
# Image :: 画像（読み込み、ピクセル操作、図形・文字の描き込み）
# Sprite :: 位置・画像・衝突判定を持つスプライト
# RenderTarget :: 描画先にできるオフスクリーン画面
# Font :: 文字描画用のフォント
# Sound, SoundEffect :: 音声ファイル・MIDI の再生、波形を合成する効果音
# Shader, Shader::Core :: GLSL フラグメントシェーダによる描画
# Matrix, Vector :: 行列・ベクトル演算
#
# キーコード（<tt>K_*</tt>）や色（<tt>C_*</tt>）などの定数は DXRubyGL に一覧があります。
# DXRuby の下とトップレベル（<tt>require 'dxruby'</tt> の場合）の両方から同じ名前で
# 参照できます。
#
# == 共通の決まり
#
# 色::
#   <tt>[R, G, B]</tt> または <tt>[A, R, G, B]</tt> の配列（各 0〜255）。
#   <tt>C_RED</tt> などの色定数も同じ形の配列です。
# 描画の順序::
#   描画メソッドはその場では描かず予約だけを行い、フレームの終わりに
#   z の小さい順にまとめて描きます（同じ z は呼び出した順）。
# 文字列::
#   内部では UTF-8 として扱います。Shift_JIS など他のエンコーディングの
#   文字列・パスは自動的に変換します。
# 破棄::
#   +dispose+ したオブジェクトへの操作は DXRubyError になります
#   （<tt>disposed?</tt> などの問い合わせを除く）。Image, RenderTarget, Font, Sprite,
#   Shader::Core は参照がなくなれば自動的に解放されるので、+dispose+ は任意です。
#   Sound, SoundEffect は自動では解放されません。
# スレッド::
#   OpenGL を使う操作（描画、Image.new など）は、ウィンドウを作った
#   スレッドからだけ呼び出せます。
#
# オリジナルとの違いは {doc/limitation.md}[rdoc-ref:doc/limitation.md] にまとめています。
module DXRuby

  # このライブラリが送出する例外です。
  # 読み込みの失敗、不正な引数の値、破棄済みオブジェクトへの操作、
  # ウィンドウを生成できない環境などで送出します。
  # 引数の型が違う場合は TypeError を送出します。
  class DXRubyError < RuntimeError; end unless const_defined?(:DXRubyError)

  # Delegate constants from DXRubyGL (K_*, P_*, WAVE_*)
  DXRubyGL.constants.each do |c|
    const_set(c, DXRubyGL.const_get(c)) unless const_defined?(c)
  end

  # NOTE: _color_to_uint lives in dxruby_gl/color.rb

  # NOTE: Window lives in dxruby_gl/window.rb

  # NOTE: Input lives in dxruby_gl/input.rb

  # NOTE: Image lives in dxruby_gl/image.rb

  # NOTE: Sound lives in dxruby_gl/sound.rb

  # NOTE: SoundEffect lives in dxruby_gl/sound_effect.rb

  # NOTE: Font lives in dxruby_gl/font.rb

  # NOTE: Shader lives in dxruby_gl/shader.rb

  # NOTE: RenderTarget lives in dxruby_gl/render_target.rb

  # NOTE: Sprite lives in dxruby_gl/sprite.rb

  # NOTE: Matrix/Vector live in dxruby_gl/matrix.rb and dxruby_gl/vector.rb

  # Ensure GLFW window is destroyed before DLL unloading
  # to prevent deadlock in glfwDestroyWindow during static destructor.
  # Audio must be shut down first: exiting with the miniaudio engine
  # still running hangs process teardown.
  at_exit do
    begin
      DXRubyGL.audio_shutdown
    rescue
    end
    begin
      DXRubyGL.window_shutdown
    rescue
    end
  end
end
