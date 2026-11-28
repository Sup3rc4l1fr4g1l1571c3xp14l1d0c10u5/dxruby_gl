#include <glad/gl.h>
#include <GLFW/glfw3.h>
#include "window.h"
#include "renderer.h"
#include "input.h"
#include "texture.h"

#include <stb_image.h>
#include <stb_image_write.h>
#include <nfd.h>

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <set>
#include <tuple>

namespace dxruby {

// ---------------------------------------------------------------------------
// GLFW callback helpers (forward to Window singleton)
// ---------------------------------------------------------------------------

static void GLFWKeyCallback(GLFWwindow* /*window*/, int key, int /*scancode*/, int action, int /*mods*/) {
    Input::Instance().GLFWKeyCallback(key, action);
}

static void GLFWMouseButtonCallback(GLFWwindow* /*window*/, int button, int action, int /*mods*/) {
    Input::Instance().GLFWMouseButtonCallback(button, action);
}

static void GLFWCursorPosCallback(GLFWwindow* /*window*/, double xpos, double ypos) {
    Input::Instance().GLFWCursorPosCallback(static_cast<int>(xpos), static_cast<int>(ypos));
}

static void GLFWScrollCallback(GLFWwindow* /*window*/, double /*xoffset*/, double yoffset) {
    Input::Instance().GLFWScrollCallback(static_cast<int>(yoffset));
}

static void GLFWWindowCloseCallback(GLFWwindow* window) {
    Window::Instance().Close();
}

static void GLFWWindowFocusCallback(GLFWwindow* /*window*/, int focused) {
    Window::Instance().SetActive(focused != 0);
}

// ---------------------------------------------------------------------------
// WindowInfo
// ---------------------------------------------------------------------------

WindowInfo::WindowInfo()
    : x(0), y(0)
    , width(640), height(480)
    , windowed(true)
    , created(false)
    , scale(1.0f)
    , enablemouse(true)
    , mousewheelpos(0)
    , fps(60)
    , fpscheck(0)
    , frameskip(false)
    , active(true)
    , requestclose(false)
    , render_target(nullptr) {
}

// ---------------------------------------------------------------------------
// Window singleton
// ---------------------------------------------------------------------------

// Intentionally leaked (never destroyed), like AudioEngine::Instance(). A
// function-local static would run ~Window -> Shutdown at exit / DLL unload:
// glfwDestroyWindow + glfwTerminate from a static destructor deadlock or
// crash there (Windows: under the loader lock, other threads already gone).
// Teardown is explicit only (dxruby_window_shutdown from the Ruby exit
// hooks); a window that is still alive at exit is reclaimed by the OS.
Window& Window::Instance() {
    static Window* instance = new Window();
    return *instance;
}

Window::Window()
    : glfw_window_(nullptr)
    , frame_start_time_(0)
    , one_second_count_(0)
    , old_time_(0)
    , one_frame_count_(0)
    , start_time_(0)
    , caption_("DXRubyGL Application")
    , skip_(0)
    , sync_(1) {
}

Window::~Window() {
    Shutdown();
}

// ---------------------------------------------------------------------------
// Init / Shutdown
// ---------------------------------------------------------------------------

bool Window::Init() {
    if (!glfwInit()) {
        fprintf(stderr, "DXRuby: Failed to initialize GLFW\n");
        return false;
    }
    return true;
}

void Window::Shutdown() {
    // Exit-time teardown only. Loop exit / Close() merely hides the window
    // (DXRuby parity: consecutive Window.loop calls reuse one window).
    if (!glfw_window_ && !info_.render_target) {
        return;
    }

    // Release GL resources while the context is still current, so that
    // a future Create() after re-init starts from a clean state.
    if (glfw_window_) {
        glfwMakeContextCurrent(glfw_window_);
    }
    if (info_.render_target) {
        info_.render_target->Dispose();
        delete info_.render_target;
        info_.render_target = nullptr;
    }
    // Glyph textures belong to this context; a later re-created window
    // must not see their ids.
    GlyphCache_Clear(glfw_window_ != nullptr);
    Renderer::Instance().Shutdown();

    if (glfw_window_) {
        glfwDestroyWindow(glfw_window_);
        glfw_window_ = nullptr;
    }

    glfwTerminate();
    info_.created = false;
    info_.requestclose = false;
}

// ---------------------------------------------------------------------------
// Create
// ---------------------------------------------------------------------------

bool Window::Create(int width, int height, bool windowed) {
    if (info_.created) {
        return true;
    }

    // Reshow path: window was hidden by Close() (or a previous loop exited
    // via break). Reuse the same window/context (DXRuby parity: no teardown
    // between consecutive Window.loop calls).
    if (glfw_window_) {
        info_.windowed = windowed;
        if (width != info_.width || height != info_.height) {
            Resize(width, height);
        }
        if (!info_.windowed) {
            ApplyFullscreen();
        }
        glfwShowWindow(glfw_window_);
        glfwFocusWindow(glfw_window_);
        info_.created = true;
        info_.requestclose = false;
        if (info_.x != 0 || info_.y != 0) {
            int cx, cy;
            WholeToContent(info_.x, info_.y, cx, cy);
            glfwSetWindowPos(glfw_window_, cx, cy);
        }
        ResetFrameTiming();
        return true;
    }

    // GLFW window hints for OpenGL 3.3 Core Profile
    glfwWindowHint(GLFW_CONTEXT_VERSION_MAJOR, 3);
    glfwWindowHint(GLFW_CONTEXT_VERSION_MINOR, 3);
    glfwWindowHint(GLFW_OPENGL_PROFILE, GLFW_OPENGL_CORE_PROFILE);
#ifdef __APPLE__
    glfwWindowHint(GLFW_OPENGL_FORWARD_COMPAT, GLFW_TRUE);
#endif
    glfwWindowHint(GLFW_RESIZABLE, GLFW_FALSE);
    // DXRuby parity: a normal overlapped window with a title bar
    // (WS_CAPTION equivalent). Set explicitly - GLFW hints are sticky
    // process-wide, so never rely on the default here.
    glfwWindowHint(GLFW_DECORATED, GLFW_TRUE);

    // Apply scale to actual window size (DXRuby: actual = width*scale)
    int act_w = (int)(width * info_.scale);
    int act_h = (int)(height * info_.scale);
    if (act_w < 1) act_w = width;
    if (act_h < 1) act_h = height;

    // Create window
    glfw_window_ = glfwCreateWindow(act_w, act_h, caption_.c_str(), nullptr, nullptr);
    if (!glfw_window_) {
        fprintf(stderr, "DXRuby: Failed to create GLFW window\n");
        glfwTerminate();
        return false;
    }

    // Make OpenGL context current
    glfwMakeContextCurrent(glfw_window_);

    // Initialize glad
    int glad_version = gladLoadGL(glfwGetProcAddress);
    if (!glad_version) {
        fprintf(stderr, "DXRuby: Failed to initialize OpenGL context (gladLoadGL failed)\n");
        glfwDestroyWindow(glfw_window_);
        glfw_window_ = nullptr;
        glfwTerminate();
        return false;
    }

    printf("DXRuby: OpenGL %d.%d loaded\n", GLAD_VERSION_MAJOR(glad_version), GLAD_VERSION_MINOR(glad_version));

    // Set up input callbacks
    glfwSetKeyCallback(glfw_window_, GLFWKeyCallback);
    glfwSetMouseButtonCallback(glfw_window_, GLFWMouseButtonCallback);
    glfwSetCursorPosCallback(glfw_window_, GLFWCursorPosCallback);
    glfwSetScrollCallback(glfw_window_, GLFWScrollCallback);
    glfwSetWindowCloseCallback(glfw_window_, GLFWWindowCloseCallback);
    glfwSetWindowFocusCallback(glfw_window_, GLFWWindowFocusCallback);

    // Initialize Input system
    Input::Instance().Init();

    // Create default RenderTarget (640x480)
    info_.render_target = new RenderTarget();
    if (!info_.render_target->Create(width, height)) {
        fprintf(stderr, "DXRuby: Failed to create default render target\n");
        delete info_.render_target;
        info_.render_target = nullptr;
        glfwDestroyWindow(glfw_window_);
        glfw_window_ = nullptr;
        glfwTerminate();
        return false;
    }

    // Initialize the Renderer singleton
    if (!Renderer::Instance().Init()) {
        fprintf(stderr, "DXRuby: Failed to initialize Renderer\n");
        info_.render_target->Dispose();
        delete info_.render_target;
        info_.render_target = nullptr;
        glfwDestroyWindow(glfw_window_);
        glfw_window_ = nullptr;
        glfwTerminate();
        return false;
    }

    // Store window info
    info_.width = width;
    info_.height = height;
    info_.windowed = windowed;
    info_.created = true;
    info_.requestclose = false;

    // Apply pending window position (already whole-window coordinates;
    // convert to the content-area coordinates glfwSetWindowPos expects).
    if (info_.x != 0 || info_.y != 0) {
        int cx, cy;
        WholeToContent(info_.x, info_.y, cx, cy);
        glfwSetWindowPos(glfw_window_, cx, cy);
    }

    // Initialize FPS timing
    ResetFrameTiming();

    // Enable vsync by default
    glfwSwapInterval(1);

    // Bring window to foreground (ensures it appears on top of console windows)
    glfwFocusWindow(glfw_window_);

    return true;
}

// ---------------------------------------------------------------------------
// Close
// ---------------------------------------------------------------------------

void Window::Close() {
    // DXRuby parity: hide the window immediately, keep the context alive.
    // A later Create()/loop reshows the same window (no teardown).
    if (!info_.created) {
        return;
    }
    if (glfw_window_) {
        int cx, cy;
        glfwGetWindowPos(glfw_window_, &cx, &cy);
        ContentToWhole(cx, cy, info_.x, info_.y);
        glfwHideWindow(glfw_window_);
    }
    info_.created = false;
}

void Window::ResetFrameTiming() {
    int64_t freq = glfwGetTimerFrequency();
    one_frame_count_ = info_.fps > 0 ? freq / info_.fps : 0;
    frame_start_time_ = glfwGetTimerValue();
    one_second_count_ = frame_start_time_ + freq;
    old_time_ = frame_start_time_;
    start_time_ = frame_start_time_;
    skip_ = 0;
    sync_ = 1;
}

void Window::ApplyFullscreen() {
    if (!glfw_window_) return;
    GLFWmonitor* monitor = glfwGetPrimaryMonitor();
    const GLFWvidmode* mode = monitor ? glfwGetVideoMode(monitor) : nullptr;
    if (mode) {
        int cx, cy;
        glfwGetWindowPos(glfw_window_, &cx, &cy);
        ContentToWhole(cx, cy, info_.x, info_.y);
        glfwSetWindowMonitor(glfw_window_, monitor, 0, 0, mode->width, mode->height, mode->refreshRate);
    }
}

// ---------------------------------------------------------------------------
// Window-frame (decoration) conversion
// ---------------------------------------------------------------------------

void Window::GetFrameOffset(int& left, int& top) const {
    left = 0;
    top = 0;
    if (glfw_window_) {
        int right = 0, bottom = 0;
        glfwGetWindowFrameSize(glfw_window_, &left, &top, &right, &bottom);
    }
}

void Window::WholeToContent(int wx, int wy, int& cx, int& cy) const {
    int left, top;
    GetFrameOffset(left, top);
    cx = wx + left;
    cy = wy + top;
}

void Window::ContentToWhole(int cx, int cy, int& wx, int& wy) const {
    int left, top;
    GetFrameOffset(left, top);
    wx = cx - left;
    wy = cy - top;
}

// ---------------------------------------------------------------------------
// LoopTick
// ---------------------------------------------------------------------------

bool Window::IsCloseRequested() const {
    return info_.requestclose;
}

void Window::ClearCloseRequest() {
    info_.requestclose = false;
    if (glfw_window_) {
        glfwSetWindowShouldClose(glfw_window_, GLFW_FALSE);
    }
}

bool Window::PollInputUpdate() {
    if (!glfw_window_ || !info_.created) return false;
    glfwPollEvents();
    if (glfwWindowShouldClose(glfw_window_)) {
        info_.requestclose = true;
        glfwSetWindowShouldClose(glfw_window_, GLFW_FALSE);
    }
    Input::Instance().Update();
    if (info_.requestclose) {
        info_.requestclose = false;
        return true;
    }
    return false;
}

bool Window::LoopTick() {
    if (!glfw_window_ || !info_.created) {
        return false;
    }

    // Process GLFW events
    glfwPollEvents();

    // Record X-button close as requestclose flag (Ruby loop decides).
    // Clear GLFW flag so the window is not destroyed automatically.
    if (glfwWindowShouldClose(glfw_window_)) {
        info_.requestclose = true;
        glfwSetWindowShouldClose(glfw_window_, GLFW_FALSE);
    }

    // Update input state
    Input::Instance().Update();

    // Sync frame rate
    SyncFPS();

    return true;
}

// ---------------------------------------------------------------------------
// Update (render and swap)
// ---------------------------------------------------------------------------

void Window::Update() {
    if (!glfw_window_ || !info_.render_target) {
        return;
    }

    RenderTarget* rt = info_.render_target;
    float scale = info_.scale;
    if (scale == 1.0f) {
        // Fast path: render the default render target's picture list directly to the screen (FBO 0).
        // High-DPI (Retina): glViewport needs physical pixels from
        // glfwGetFramebufferSize, while drawing coords stay logical.
        // Queried every frame (no resize callback) so display moves are handled.
        int fbw = 0, fbh = 0;
        glfwGetFramebufferSize(glfw_window_, &fbw, &fbh);
        if (fbw <= 0 || fbh <= 0) {
            rt->Render(0);
        } else {
            rt->RenderScreen(0, fbw, fbh);
        }
    } else {
        // Scaled path (DXRuby Window.scale parity):
        // 1. Render logical scene (width x height) into the RT texture.
        rt->Render(rt->fbo);
        // 2. Blit the texture fullscreen scaled to the actual framebuffer.
        int fbw = 0, fbh = 0;
        glfwGetFramebufferSize(glfw_window_, &fbw, &fbh);
        if (fbw <= 0) fbw = (int)(rt->width * scale);
        if (fbh <= 0) fbh = (int)(rt->height * scale);
        Renderer& renderer = Renderer::Instance();
        renderer.BeginRenderTarget(0, fbw, fbh);
        renderer.Clear(rt->bgcolor.a, rt->bgcolor.r, rt->bgcolor.g, rt->bgcolor.b);
        // Respect the destination RT's filters (DXRuby TEXF_POINT == nearest).
        if (rt->texture && rt->texture->gl_id != 0) {
            Texture::ApplyFilter(rt->texture->gl_id, rt->minfilter, rt->magfilter);
            // FBO texture is Y-up; flip V to match screen Y-down.
            renderer.DrawTexturedQuad(rt->texture->gl_id,
                0.0f, 0.0f, (float)fbw, (float)fbh,
                0.0f, 1.0f, 1.0f, 0.0f,
                255, 0, 0xFFFFFFFF);
        }
        renderer.EndRenderTarget();
    }

    // Swap buffers
    glfwSwapBuffers(glfw_window_);

    // Clear the picture list for next frame
    info_.render_target->ClearPictures();
    info_.render_target->clearflag = 1;
}

// ---------------------------------------------------------------------------
// SyncFPS - Frame rate control similar to DXRuby
// ---------------------------------------------------------------------------

void Window::SyncFPS() {
    int64_t current_time = glfwGetTimerValue();
    int64_t freq = glfwGetTimerFrequency();

    // fps==0 (nil): no wait, max speed
    if (info_.fps <= 0) {
        frame_start_time_ = current_time;
        if (current_time >= one_second_count_) {
            info_.fpscheck = 0;
            one_second_count_ = current_time + freq;
        }
        info_.fpscheck++;
        old_time_ = current_time;
        return;
    }

    // Calculate one frame duration
    one_frame_count_ = freq / info_.fps;

    if (sync_) {
        // Synchronous mode: wait until the next frame time
        int64_t next_frame_time = frame_start_time_ + one_frame_count_;

        if (info_.frameskip) {
            // Frame skipping: if we're behind, skip frames to catch up
            while (current_time > next_frame_time + one_frame_count_) {
                next_frame_time += one_frame_count_;
                skip_++;
            }
        }

        // Busy-wait until next frame time for precision
        while (current_time < next_frame_time) {
            current_time = glfwGetTimerValue();
        }

        frame_start_time_ = next_frame_time;
    } else {
        // Asynchronous mode: no waiting, just record timing
        frame_start_time_ = current_time;
    }

    // FPS counter: count frames per second
    if (current_time >= one_second_count_) {
        info_.fpscheck = 0;
        one_second_count_ = current_time + freq;
    }
    info_.fpscheck++;

    old_time_ = current_time;
}

// ---------------------------------------------------------------------------
// Properties
// ---------------------------------------------------------------------------

int Window::GetX() const {
    if (glfw_window_) {
        int cx, cy;
        glfwGetWindowPos(glfw_window_, &cx, &cy);
        int wx, wy;
        ContentToWhole(cx, cy, wx, wy);
        return wx;
    }
    return info_.x;
}

int Window::GetY() const {
    if (glfw_window_) {
        int cx, cy;
        glfwGetWindowPos(glfw_window_, &cx, &cy);
        int wx, wy;
        ContentToWhole(cx, cy, wx, wy);
        return wy;
    }
    return info_.y;
}

void Window::SetX(int x) {
    info_.x = x;
    if (glfw_window_) {
        int cx, cy;
        glfwGetWindowPos(glfw_window_, &cx, &cy);
        int left, top;
        GetFrameOffset(left, top);
        glfwSetWindowPos(glfw_window_, x + left, cy);
    }
}

void Window::SetY(int y) {
    info_.y = y;
    if (glfw_window_) {
        int cx, cy;
        glfwGetWindowPos(glfw_window_, &cx, &cy);
        int left, top;
        GetFrameOffset(left, top);
        glfwSetWindowPos(glfw_window_, cx, y + top);
    }
}

int Window::GetWidth() const {
    return info_.width;
}

int Window::GetHeight() const {
    return info_.height;
}

int Window::GetFPS() const {
    return info_.fps;
}

int Window::GetRealFPS() const {
    return info_.fpscheck;
}

void Window::SetFPS(int fps) {
    if (fps < 0) fps = 0;
    if (fps == 0) {
        // nil/0 = no wait (max speed). Keep 0 internally.
        info_.fps = 0;
        return;
    }
    info_.fps = fps;
    one_frame_count_ = glfwGetTimerFrequency() / fps;
}

bool Window::GetFrameskip() const {
    return info_.frameskip;
}

void Window::SetFrameskip(bool skip) {
    info_.frameskip = skip;
}

std::string Window::GetCaption() const {
    return caption_;
}

void Window::SetCaption(const char* title) {
    if (title) caption_ = title;
    if (glfw_window_) {
        glfwSetWindowTitle(glfw_window_, caption_.c_str());
    }
}

float Window::GetScale() const {
    return info_.scale;
}

void Window::SetScale(float scale) {
    if (scale <= 0) return;
    info_.scale = scale;
    if (glfw_window_ && info_.windowed) {
        int aw = (int)(info_.width * scale);
        int ah = (int)(info_.height * scale);
        glfwSetWindowSize(glfw_window_, aw, ah);
    }
}

void Window::Resize(int width, int height) {
    if (width < 0) width = 0;
    if (height < 0) height = 0;
    info_.width = width;
    info_.height = height;
    if (glfw_window_) {
        int aw = (int)(width * info_.scale);
        int ah = (int)(height * info_.scale);
        glfwSetWindowSize(glfw_window_, aw, ah);
        // Also resize the default render target to match the new window size
        if (info_.render_target) {
            info_.render_target->Resize(width, height);
        }
    }
}

void Window::SetWindowed(bool windowed) {
    if (info_.windowed == windowed) return;
    info_.windowed = windowed;
    if (!glfw_window_) return;

    if (windowed) {
        // Switch to windowed mode (glfwSetWindowMonitor takes client-area
        // coordinates; convert from whole-window coordinates).
        int aw = (int)(info_.width * info_.scale);
        int ah = (int)(info_.height * info_.scale);
        int cx, cy;
        WholeToContent(info_.x, info_.y, cx, cy);
        glfwSetWindowMonitor(glfw_window_, nullptr, cx, cy, aw, ah, 0);
        // Decorations are back now - re-assert the whole-window position
        // exactly (frame size may differ from before fullscreen).
        WholeToContent(info_.x, info_.y, cx, cy);
        glfwSetWindowPos(glfw_window_, cx, cy);
    } else {
        // Switch to fullscreen
        ApplyFullscreen();
    }
}

bool Window::IsWindowed() const {
    return info_.windowed;
}

bool Window::IsFullscreen() const {
    return !info_.windowed;
}

bool Window::IsActive() const {
    return info_.active;
}

bool Window::IsCreated() const {
    return info_.created;
}

bool Window::IsClosed() const {
    return !info_.created;
}

int Window::GetMinFilter() const {
    if (info_.render_target) return info_.render_target->minfilter;
    return 1;
}

void Window::SetMinFilter(int filter) {
    if (info_.render_target) info_.render_target->minfilter = filter;
}

int Window::GetMagFilter() const {
    if (info_.render_target) return info_.render_target->magfilter;
    return 1;
}

void Window::SetMagFilter(int filter) {
    if (info_.render_target) info_.render_target->magfilter = filter;
}

int Window::GetOx() const {
    if (info_.render_target) return info_.render_target->ox;
    return 0;
}

void Window::SetOx(int ox) {
    if (info_.render_target) info_.render_target->ox = ox;
}

int Window::GetOy() const {
    if (info_.render_target) return info_.render_target->oy;
    return 0;
}

void Window::SetOy(int oy) {
    if (info_.render_target) info_.render_target->oy = oy;
}

double Window::GetRunningTime() const {
    if (!info_.created) return 0.0;
    int64_t now = glfwGetTimerValue();
    int64_t freq = glfwGetTimerFrequency();
    if (freq == 0) return 0.0;
    return (double)(now - start_time_) * 1000.0 / (double)freq;
}

void Window::LoadIcon(const char* path) {
    if (!glfw_window_ || !path) return;
    int w, h, comp;
    unsigned char* pixels = stbi_load(path, &w, &h, &comp, 4);
    if (!pixels) return;
    GLFWimage img;
    img.width = w;
    img.height = h;
    img.pixels = pixels;
    glfwSetWindowIcon(glfw_window_, 1, &img);
    stbi_image_free(pixels);
}

std::vector<std::vector<int>> Window::GetScreenModes() const {
    std::vector<std::vector<int>> modes;
    // No monitor (display asleep, locked session, headless, GLFW not
    // initialized): glfwGetVideoModes dereferences a NULL monitor.
    GLFWmonitor* monitor = glfwGetPrimaryMonitor();
    if (!monitor) return modes;
    int count = 0;
    const GLFWvidmode* list = glfwGetVideoModes(monitor, &count);
    if (!list) return modes;
    std::set<std::tuple<int,int,int>> seen;
    for (int i = 0; i < count; i++) {
        auto key = std::make_tuple(list[i].width, list[i].height, list[i].refreshRate);
        if (seen.insert(key).second) {
            modes.push_back({list[i].width, list[i].height, list[i].refreshRate});
        }
    }
    return modes;
}

std::vector<int> Window::GetCurrentMode() const {
    // No monitor: glfwGetVideoMode dereferences a NULL monitor (see above).
    GLFWmonitor* monitor = glfwGetPrimaryMonitor();
    const GLFWvidmode* m = monitor ? glfwGetVideoMode(monitor) : nullptr;
    if (!m) return {info_.width, info_.height, 60};
    return {m->width, m->height, m->refreshRate};
}

// ---------------------------------------------------------------------------
// Background color
// ---------------------------------------------------------------------------

void Window::SetBgColor(uint8_t r, uint8_t g, uint8_t b) {
    if (info_.render_target) {
        info_.render_target->bgcolor = Color(255, r, g, b);
    }
}

void Window::SetBgColor(uint8_t a, uint8_t r, uint8_t g, uint8_t b) {
    if (info_.render_target) {
        info_.render_target->bgcolor = Color(a, r, g, b);
    }
}

Color Window::GetBgColor() const {
    if (info_.render_target) {
        return info_.render_target->bgcolor;
    }
    return Color();
}

// Window-surface draws go straight from the FFI layer (dxruby_gl.cpp) to
// the default RenderTarget. Only draws with Window-specific logic
// stay here.

void Window::DrawRenderTarget(int x, int y, RenderTarget* rt, float z) {
    if (!rt || rt->disposed || !rt->texture || rt->texture->gl_id == 0) return;

    // DXRuby互換: Window.draw(rt) 呼び出し時にRTが未レンダリングの場合は自動レンダリングする
    if (!rt->picture_list.empty()) {
        rt->Render(rt->fbo);
        rt->ClearPictures();
        rt->clearflag = 1;
    }

    if (info_.render_target) {
        info_.render_target->DrawTexture(x, y, rt->texture, rt->width, rt->height, z);
    } else {
        float w = (float)rt->width;
        float h = (float)rt->height;
        Renderer::Instance().DrawTexturedQuad(rt->texture->gl_id,
            (float)x, (float)y, w, h,
            0.0f, 1.0f, 1.0f, 0.0f, 255, 0, 0xFFFFFFFF);
    }
}

void Window::Screenshot(const char* filename) {
    ScreenshotEx(filename, 1);
}

bool Window::ScreenshotEx(const char* filename, int format) {
    if (!glfw_window_ || !filename) return false;

    int w = info_.width;
    int h = info_.height;
    // Use actual framebuffer size (scale applied)
    int fbw = w, fbh = h;
    glfwGetFramebufferSize(glfw_window_, &fbw, &fbh);
    if (fbw <= 0 || fbh <= 0) { fbw = w; fbh = h; }

    // Ensure pending pictures are rendered before capture
    if (info_.render_target && !info_.render_target->picture_list.empty()) {
        info_.render_target->RenderScreen(0, fbw, fbh);
        info_.render_target->ClearPictures();
        info_.render_target->clearflag = 0;
        glfwSwapBuffers(glfw_window_);
        // Re-queue? No: capture the just-presented frame next tick is complex.
        // Fall back to reading current back buffer below.
    }

    std::vector<unsigned char> pixels((size_t)fbw * fbh * 4);
    glReadPixels(0, 0, fbw, fbh, GL_RGBA, GL_UNSIGNED_BYTE, pixels.data());

    // Flip vertically (OpenGL reads bottom-to-top) + RGBA->RGB for jpg/bmp
    std::vector<unsigned char> flipped((size_t)fbw * fbh * 4);
    for (int y = 0; y < fbh; y++) {
        memcpy(flipped.data() + (size_t)y * fbw * 4,
               pixels.data() + (size_t)(fbh - 1 - y) * fbw * 4, (size_t)fbw * 4);
    }

    int ok = 0;
    if (format == 0) {
        // JPG: convert to RGB
        std::vector<unsigned char> rgb((size_t)fbw * fbh * 3);
        for (int i = 0; i < fbw * fbh; i++) {
            rgb[i * 3 + 0] = flipped[i * 4 + 0];
            rgb[i * 3 + 1] = flipped[i * 4 + 1];
            rgb[i * 3 + 2] = flipped[i * 4 + 2];
        }
        ok = stbi_write_jpg(filename, fbw, fbh, 3, rgb.data(), 90);
    } else if (format == 2) {
        ok = stbi_write_bmp(filename, fbw, fbh, 4, flipped.data());
    } else {
        // PNG default (also DDS fallback)
        ok = stbi_write_png(filename, fbw, fbh, 4, flipped.data(), fbw * 4);
    }
    return ok != 0;
}

// ---------------------------------------------------------------------------
// Dialogs via nativefiledialog-extended (U8 API, cross-platform)
// filter_spec: NFD spec string "jpg,png;jpg,png" style groups separated by ';'
//   Each group: "ext1,ext2". We create one filter item per group.
// ---------------------------------------------------------------------------

static std::string NfdFilterToSpec(const char* filter_spec) {
    return filter_spec ? std::string(filter_spec) : std::string();
}

bool Window::OpenFilename(const char* filter_spec, const char* title, std::string& out) {
    (void)title;
    NFD_Init();
    nfdu8char_t* path = nullptr;
    std::string spec = NfdFilterToSpec(filter_spec);
    nfdu8filteritem_t item = { "File", spec.empty() ? nullptr : spec.c_str() };
    const nfdu8filteritem_t* list = spec.empty() ? nullptr : &item;
    nfdfiltersize_t count = spec.empty() ? 0 : 1;
    nfdresult_t r = NFD_OpenDialogU8(&path, list, count, nullptr);
    bool ok = false;
    if (r == NFD_OKAY && path) {
        out = path;
        NFD_FreePathU8(path);
        ok = true;
    }
    NFD_Quit();
    return ok;
}

bool Window::SaveFilename(const char* filter_spec, const char* title, std::string& out) {
    (void)title;
    NFD_Init();
    nfdu8char_t* path = nullptr;
    std::string spec = NfdFilterToSpec(filter_spec);
    nfdu8filteritem_t item = { "File", spec.empty() ? nullptr : spec.c_str() };
    const nfdu8filteritem_t* list = spec.empty() ? nullptr : &item;
    nfdfiltersize_t count = spec.empty() ? 0 : 1;
    nfdresult_t r = NFD_SaveDialogU8(&path, list, count, nullptr, nullptr);
    bool ok = false;
    if (r == NFD_OKAY && path) {
        out = path;
        NFD_FreePathU8(path);
        ok = true;
    }
    NFD_Quit();
    return ok;
}

bool Window::PickFolder(const char* title, const char* default_dir, std::string& out) {
    (void)title;
    NFD_Init();
    nfdu8char_t* path = nullptr;
    nfdresult_t r = NFD_PickFolderU8(&path, default_dir);
    bool ok = false;
    if (r == NFD_OKAY && path) {
        out = path;
        NFD_FreePathU8(path);
        ok = true;
    }
    NFD_Quit();
    return ok;
}

} // namespace dxruby
