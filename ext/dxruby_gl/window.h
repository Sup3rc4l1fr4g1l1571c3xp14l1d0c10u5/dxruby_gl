#ifndef DXRUBY_GL_WINDOW_H_
#define DXRUBY_GL_WINDOW_H_

#include "common.h"
#include "render_target.h"

struct GLFWwindow;
struct Image;

namespace dxruby {

class Font;

// Window singleton state
struct WindowInfo {
    int x, y;
    int width, height;
    bool windowed;
    bool created;
    float scale;
    bool enablemouse;
    int mousewheelpos;
    int fps;
    int fpscheck;
    bool frameskip;
    bool active;
    bool requestclose;

    RenderTarget* render_target;

    WindowInfo();
};

// Window management class
class Window {
public:
    static Window& Instance();

    bool Init();
    void Shutdown();
    bool Create(int width = 640, int height = 480, bool windowed = true);
    void Close();
    bool LoopTick();  // Returns false when window destroyed
    bool IsCloseRequested() const;
    void ClearCloseRequest();
    bool PollInputUpdate();  // Manual loop: poll events + Input::Update, true if close requested (cleared)

    // Properties
    int GetX() const;
    int GetY() const;
    void SetX(int x);
    void SetY(int y);
    int GetWidth() const;
    int GetHeight() const;
    int GetFPS() const;
    int GetRealFPS() const;
    void SetFPS(int fps);
    bool GetFrameskip() const;
    void SetFrameskip(bool skip);
    std::string GetCaption() const;
    void SetCaption(const char* title);
    float GetScale() const;
    void SetScale(float scale);
    void Resize(int width, int height);
    void SetWindowed(bool windowed);
    bool IsWindowed() const;
    bool IsFullscreen() const;
    bool IsActive() const;
    bool IsCreated() const;
    bool IsClosed() const;
    int GetMinFilter() const;
    void SetMinFilter(int filter);
    int GetMagFilter() const;
    void SetMagFilter(int filter);
    int GetOx() const;
    void SetOx(int ox);
    int GetOy() const;
    void SetOy(int oy);
    double GetRunningTime() const;  // ms since creation
    void LoadIcon(const char* path);
    // Screenshot with format (0=JPG, 1=PNG, 2=BMP, 3=DDS->PNG fallback)
    bool ScreenshotEx(const char* filename, int format);
    // Dialogs (return true + out path, or false on cancel/error)
    bool OpenFilename(const char* filter_spec, const char* title, std::string& out);
    bool SaveFilename(const char* filter_spec, const char* title, std::string& out);
    bool PickFolder(const char* title, const char* default_dir, std::string& out);
    // Screen modes
    std::vector<std::vector<int>> GetScreenModes() const;
    std::vector<int> GetCurrentMode() const;

    // Rendering
    void Update();
    RenderTarget* GetRenderTarget() { return info_.render_target; }

    // NOTE: Window does not duplicate the Draw* suite: window-
    // surface draws go straight from the FFI layer (dxruby_gl.cpp) to the
    // default RenderTarget. Only draws with Window-specific logic stay here.
    void DrawRenderTarget(int x, int y, RenderTarget* rt, float z = 0.0f);

    // Screenshot
    void Screenshot(const char* filename);

    // Background color
    void SetBgColor(uint8_t r, uint8_t g, uint8_t b);
    void SetBgColor(uint8_t a, uint8_t r, uint8_t g, uint8_t b);
    Color GetBgColor() const;

    GLFWwindow* GetGLFWWindow() const { return glfw_window_; }

private:
    Window();
    ~Window();
    Window(const Window&) = delete;
    Window& operator=(const Window&) = delete;

    void SyncFPS();
    void ResetFrameTiming();
    void ApplyFullscreen();
    // Window-frame (decoration) offsets: library coordinates are the
    // top-left of the whole window including the title bar, while
    // glfwSet/GetWindowPos use the content-area top-left. Convert with
    // glfwGetWindowFrameSize (0,0 when unavailable, e.g. fullscreen).
    void GetFrameOffset(int& left, int& top) const;
    void WholeToContent(int wx, int wy, int& cx, int& cy) const;
    void ContentToWhole(int cx, int cy, int& wx, int& wy) const;

    WindowInfo info_;
    GLFWwindow* glfw_window_;
    int64_t frame_start_time_;
    int64_t one_second_count_;
    int64_t old_time_;
    int64_t one_frame_count_;
    int64_t start_time_;
    std::string caption_;
    int skip_;
    int sync_;

public:
    void SetActive(bool active) { info_.active = active; }
};

} // namespace dxruby

#endif // DXRUBY_GL_WINDOW_H_
