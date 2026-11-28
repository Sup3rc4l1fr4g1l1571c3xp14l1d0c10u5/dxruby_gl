// dxruby_gl.cpp - FFI Export Layer
// C-exported functions for Ruby FFI binding
// All functions use C linkage and the DXRUBY_EXPORT macro

#include "common.h"
#include "window.h"
#include "render_target.h"
#include "renderer.h"
#include "texture.h"
#include "image.h"
#include "input.h"
#include "sound.h"
#include "font.h"
#include "picture.h"
#include "sprite.h"
#include "shader.h"

extern "C" {

// ============================================================================
// Window
// ============================================================================

DXRUBY_EXPORT int dxruby_window_init() {
    return dxruby::Window::Instance().Init() ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_window_create(int width, int height, int windowed) {
    return dxruby::Window::Instance().Create(width, height, windowed != 0) ? 1 : 0;
}

DXRUBY_EXPORT void dxruby_window_close() {
    dxruby::Window::Instance().Close();
}

DXRUBY_EXPORT void dxruby_window_shutdown() {
    dxruby::Window::Instance().Shutdown();
}

DXRUBY_EXPORT int dxruby_window_loop_tick() {
    return dxruby::Window::Instance().LoopTick() ? 1 : 0;
}

DXRUBY_EXPORT void dxruby_window_update() {
    dxruby::Window::Instance().Update();
}

DXRUBY_EXPORT int dxruby_window_get_width() {
    return dxruby::Window::Instance().GetWidth();
}

DXRUBY_EXPORT int dxruby_window_get_height() {
    return dxruby::Window::Instance().GetHeight();
}

DXRUBY_EXPORT int dxruby_window_get_fps() {
    return dxruby::Window::Instance().GetFPS();
}

DXRUBY_EXPORT void dxruby_window_set_fps(int fps) {
    dxruby::Window::Instance().SetFPS(fps);
}

DXRUBY_EXPORT void dxruby_window_set_caption(const char* title) {
    dxruby::Window::Instance().SetCaption(title);
}

DXRUBY_EXPORT void dxruby_window_set_bgcolor(uint8_t r, uint8_t g, uint8_t b) {
    dxruby::Window::Instance().SetBgColor(r, g, b);
}

DXRUBY_EXPORT void dxruby_window_resize(int width, int height) {
    dxruby::Window::Instance().Resize(width, height);
}

DXRUBY_EXPORT void dxruby_window_set_windowed(int windowed) {
    dxruby::Window::Instance().SetWindowed(windowed != 0);
}

DXRUBY_EXPORT int dxruby_window_is_active() {
    return dxruby::Window::Instance().IsActive() ? 1 : 0;
}

DXRUBY_EXPORT void dxruby_window_screenshot(const char* filename) {
    dxruby::Window::Instance().Screenshot(filename);
}

DXRUBY_EXPORT int dxruby_window_screenshot_ex(const char* filename, int format) {
    return dxruby::Window::Instance().ScreenshotEx(filename, format) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_window_get_x() {
    return dxruby::Window::Instance().GetX();
}

DXRUBY_EXPORT void dxruby_window_set_x(int x) {
    dxruby::Window::Instance().SetX(x);
}

DXRUBY_EXPORT int dxruby_window_get_y() {
    return dxruby::Window::Instance().GetY();
}

DXRUBY_EXPORT void dxruby_window_set_y(int y) {
    dxruby::Window::Instance().SetY(y);
}

DXRUBY_EXPORT int dxruby_window_get_caption(char* buf, int bufsize) {
    std::string s = dxruby::Window::Instance().GetCaption();
    if (!buf || bufsize <= 0) return (int)s.size();
    int n = (int)s.size();
    if (n >= bufsize) n = bufsize - 1;
    memcpy(buf, s.c_str(), n);
    buf[n] = '\0';
    return n;
}

DXRUBY_EXPORT float dxruby_window_get_scale() {
    return dxruby::Window::Instance().GetScale();
}

DXRUBY_EXPORT void dxruby_window_set_scale(float scale) {
    dxruby::Window::Instance().SetScale(scale);
}

DXRUBY_EXPORT int dxruby_window_is_windowed() {
    return dxruby::Window::Instance().IsWindowed() ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_window_is_fullscreen() {
    return dxruby::Window::Instance().IsFullscreen() ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_window_is_created() {
    return dxruby::Window::Instance().IsCreated() ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_window_is_closed() {
    return dxruby::Window::Instance().IsClosed() ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_window_is_close_requested() {
    return dxruby::Window::Instance().IsCloseRequested() ? 1 : 0;
}

DXRUBY_EXPORT void dxruby_window_clear_close_request() {
    dxruby::Window::Instance().ClearCloseRequest();
}

DXRUBY_EXPORT int dxruby_window_get_real_fps() {
    return dxruby::Window::Instance().GetRealFPS();
}

DXRUBY_EXPORT int dxruby_window_get_frameskip() {
    return dxruby::Window::Instance().GetFrameskip() ? 1 : 0;
}

DXRUBY_EXPORT void dxruby_window_set_frameskip(int skip) {
    dxruby::Window::Instance().SetFrameskip(skip != 0);
}

DXRUBY_EXPORT uint32_t dxruby_window_get_bgcolor() {
    return dxruby::Window::Instance().GetBgColor().ToUint32();
}

DXRUBY_EXPORT void dxruby_window_set_bgcolor_argb(uint32_t color) {
    dxruby::Color c = dxruby::Color::FromUint32(color);
    dxruby::Window::Instance().SetBgColor(c.a, c.r, c.g, c.b);
}

DXRUBY_EXPORT int dxruby_window_get_min_filter() {
    return dxruby::Window::Instance().GetMinFilter();
}

DXRUBY_EXPORT void dxruby_window_set_min_filter(int f) {
    dxruby::Window::Instance().SetMinFilter(f);
}

DXRUBY_EXPORT int dxruby_window_get_mag_filter() {
    return dxruby::Window::Instance().GetMagFilter();
}

DXRUBY_EXPORT void dxruby_window_set_mag_filter(int f) {
    dxruby::Window::Instance().SetMagFilter(f);
}

DXRUBY_EXPORT int dxruby_window_get_ox() {
    return dxruby::Window::Instance().GetOx();
}

DXRUBY_EXPORT void dxruby_window_set_ox(int ox) {
    dxruby::Window::Instance().SetOx(ox);
}

DXRUBY_EXPORT int dxruby_window_get_oy() {
    return dxruby::Window::Instance().GetOy();
}

DXRUBY_EXPORT void dxruby_window_set_oy(int oy) {
    dxruby::Window::Instance().SetOy(oy);
}

DXRUBY_EXPORT double dxruby_window_running_time() {
    return dxruby::Window::Instance().GetRunningTime();
}

DXRUBY_EXPORT void dxruby_window_load_icon(const char* path) {
    dxruby::Window::Instance().LoadIcon(path);
}

// Dialogs: return 1 + path in buf on OK, 0 on cancel/error
DXRUBY_EXPORT int dxruby_window_open_filename(const char* filter_spec, const char* title,
                                              char* out_buf, int out_size) {
    std::string out;
    const char* fs = (filter_spec && filter_spec[0]) ? filter_spec : nullptr;
    if (!dxruby::Window::Instance().OpenFilename(fs, title, out)) return 0;
    if (!out_buf || out_size <= 0) return 0;
    int n = (int)out.size();
    if (n >= out_size) n = out_size - 1;
    memcpy(out_buf, out.c_str(), n);
    out_buf[n] = '\0';
    return 1;
}

DXRUBY_EXPORT int dxruby_window_save_filename(const char* filter_spec, const char* title,
                                              char* out_buf, int out_size) {
    std::string out;
    const char* fs = (filter_spec && filter_spec[0]) ? filter_spec : nullptr;
    if (!dxruby::Window::Instance().SaveFilename(fs, title, out)) return 0;
    if (!out_buf || out_size <= 0) return 0;
    int n = (int)out.size();
    if (n >= out_size) n = out_size - 1;
    memcpy(out_buf, out.c_str(), n);
    out_buf[n] = '\0';
    return 1;
}

DXRUBY_EXPORT int dxruby_window_folder_dialog(const char* title, const char* default_dir,
                                              char* out_buf, int out_size) {
    std::string out;
    if (!dxruby::Window::Instance().PickFolder(title, default_dir, out)) return 0;
    if (!out_buf || out_size <= 0) return 0;
    int n = (int)out.size();
    if (n >= out_size) n = out_size - 1;
    memcpy(out_buf, out.c_str(), n);
    out_buf[n] = '\0';
    return 1;
}

// Screen modes: fill buf with ints [w,h,rate,...], return mode count
DXRUBY_EXPORT int dxruby_window_get_screen_modes(int* buf, int max_modes) {
    auto modes = dxruby::Window::Instance().GetScreenModes();
    int n = (int)modes.size();
    if (buf && max_modes > 0) {
        int m = n < max_modes ? n : max_modes;
        for (int i = 0; i < m; i++) {
            buf[i * 3 + 0] = modes[i][0];
            buf[i * 3 + 1] = modes[i][1];
            buf[i * 3 + 2] = modes[i][2];
        }
    }
    return n;
}

DXRUBY_EXPORT void dxruby_window_get_current_mode(int* w, int* h, int* rate) {
    auto m = dxruby::Window::Instance().GetCurrentMode();
    if (w) *w = m[0];
    if (h) *h = m[1];
    if (rate) *rate = m[2];
}

DXRUBY_EXPORT void dxruby_draw_pixel(int x, int y, uint32_t color, float z) {
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawPixel(x, y, color, z);
}

// ============================================================================
// Draw primitives (direct to the default RenderTarget; null-safe no-op)
// ============================================================================

DXRUBY_EXPORT void dxruby_draw_line(int x1, int y1, int x2, int y2, uint32_t color, float z) {
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawLine(x1, y1, x2, y2, color, z);
}

DXRUBY_EXPORT void dxruby_draw_box(int x1, int y1, int x2, int y2, uint32_t color, float z) {
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawBox(x1, y1, x2, y2, color, z);
}

DXRUBY_EXPORT void dxruby_draw_box_fill(int x1, int y1, int x2, int y2, uint32_t color, float z) {
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawBoxFill(x1, y1, x2, y2, color, z);
}

DXRUBY_EXPORT void dxruby_draw_circle(int cx, int cy, int r, uint32_t color, float z) {
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawCircle(cx, cy, r, color, z);
}

DXRUBY_EXPORT void dxruby_draw_circle_fill(int cx, int cy, int r, uint32_t color, float z) {
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawCircleFill(cx, cy, r, color, z);
}

DXRUBY_EXPORT void dxruby_draw_image(int x, int y, dxruby::Image* image, float z) {
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawImage(x, y, image, z);
}

DXRUBY_EXPORT void dxruby_draw_rendertarget_image(int x, int y, dxruby::RenderTarget* rt, float z) {
    dxruby::Window::Instance().DrawRenderTarget(x, y, rt, z);
}

DXRUBY_EXPORT void dxruby_draw_image_alpha(int x, int y, dxruby::Image* image, int alpha, float z) {
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawImageAlpha(x, y, image, alpha, z);
}

DXRUBY_EXPORT void dxruby_draw_image_add(int x, int y, dxruby::Image* image, float z) {
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawImageAdd(x, y, image, z);
}

DXRUBY_EXPORT void dxruby_draw_image_sub(int x, int y, dxruby::Image* image, float z) {
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawImageSub(x, y, image, z);
}

DXRUBY_EXPORT void dxruby_draw_image_scale(int x, int y, dxruby::Image* image, float sx, float sy, float z) {
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawImageScale(x, y, image, sx, sy, -1, -1, z);
}

DXRUBY_EXPORT void dxruby_draw_image_scale_c(int x, int y, dxruby::Image* image,
                                             float sx, float sy, float cx, float cy, float z) {
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawImageScale(x, y, image, sx, sy, cx, cy, z);
}

DXRUBY_EXPORT void dxruby_draw_image_rot(int x, int y, dxruby::Image* image, float angle, float z) {
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawImageRot(x, y, image, angle, -1, -1, z);
}

DXRUBY_EXPORT void dxruby_draw_image_rot_c(int x, int y, dxruby::Image* image,
                                           float angle, float cx, float cy, float z) {
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawImageRot(x, y, image, angle, cx, cy, z);
}

DXRUBY_EXPORT void dxruby_draw_image_ex(int x, int y, dxruby::Image* image,
                                         float angle, float sx, float sy,
                                         float cx, float cy, int alpha, int blend, float z) {
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawImageEx(x, y, image, angle, sx, sy, cx, cy, alpha, blend, z);
}

DXRUBY_EXPORT void dxruby_draw_image_ex_c(int x, int y, dxruby::Image* image,
                                          float angle, float sx, float sy,
                                          float cx, float cy, int alpha, int blend,
                                          uint32_t color, float z) {
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawImageEx(x, y, image, angle, sx, sy, cx, cy, alpha, blend, z, color);
}

DXRUBY_EXPORT void dxruby_draw_font(int x, int y, dxruby::Font* font, const char* text, uint32_t color, float z) {
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawFont(x, y, font, text, color, z);
}

DXRUBY_EXPORT void dxruby_draw_font_ex(int x, int y, dxruby::Font* font, const char* text,
    uint32_t color, int edge_width, uint32_t edge_color,
    int shadow_flag, int shadow_x, int shadow_y, uint32_t shadow_color, float z) {
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawFontEx(x, y, font, text, color,
            edge_width, edge_color, shadow_flag, shadow_x, shadow_y, shadow_color, z);
}

DXRUBY_EXPORT void dxruby_draw_tile(int base_x, int base_y, int sizex, int sizey,
    int startx, int starty,
    dxruby::Image** mapdata, int mapdata_count,
    int* map, int map_w, int map_h, float z) {
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawTile(base_x, base_y, sizex, sizey,
            startx, starty, mapdata, mapdata_count, map, map_w, map_h, z);
}

DXRUBY_EXPORT void dxruby_draw_morph(float x1, float y1, float x2, float y2,
    float x3, float y3, float x4, float y4,
    dxruby::Image* image, int dividex, int dividey,
    int alpha, int blend, float z) {
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawMorph(x1, y1, x2, y2, x3, y3, x4, y4,
            image, dividex, dividey, alpha, blend, z);
}

// ============================================================================
// Image
// ============================================================================

DXRUBY_EXPORT dxruby::Image* dxruby_image_create(int width, int height) {
    return dxruby::Image_Create(width, height);
}

DXRUBY_EXPORT dxruby::Image* dxruby_image_load(const char* filename) {
    return dxruby::Image_LoadFromFile(filename);
}

DXRUBY_EXPORT int dxruby_image_save(dxruby::Image* image, const char* filename, int format) {
    return dxruby::Image_SaveToFile(image, filename, (dxruby::ImageFormat)format) ? 1 : 0;
}

DXRUBY_EXPORT void dxruby_image_dispose(dxruby::Image* image) {
    if (image) image->Dispose();
}

DXRUBY_EXPORT int dxruby_image_is_disposed(dxruby::Image* image) {
    return (image && image->IsDisposed()) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_image_get_width(dxruby::Image* image) {
    return image ? image->width : 0;
}

DXRUBY_EXPORT int dxruby_image_get_height(dxruby::Image* image) {
    return image ? image->height : 0;
}

// Image pixel access
DXRUBY_EXPORT uint32_t dxruby_image_get_pixel(dxruby::Image* image, int x, int y) {
    return dxruby::Image_GetPixel(image, x, y);
}

DXRUBY_EXPORT void dxruby_image_set_pixel(dxruby::Image* image, int x, int y, uint32_t color) {
    dxruby::Image_SetPixel(image, x, y, color);
}

DXRUBY_EXPORT void dxruby_image_fill(dxruby::Image* image, uint32_t color) {
    dxruby::Image_Fill(image, color);
}

DXRUBY_EXPORT void dxruby_image_clear(dxruby::Image* image) {
    dxruby::Image_Clear(image);
}

// Image drawing (CPU-side)
DXRUBY_EXPORT void dxruby_image_draw_line(dxruby::Image* image, int x1, int y1, int x2, int y2, uint32_t color) {
    dxruby::Image_DrawLine(image, x1, y1, x2, y2, color);
}

DXRUBY_EXPORT void dxruby_image_draw_box(dxruby::Image* image, int x1, int y1, int x2, int y2, uint32_t color) {
    dxruby::Image_DrawBox(image, x1, y1, x2, y2, color);
}

DXRUBY_EXPORT void dxruby_image_draw_box_fill(dxruby::Image* image, int x1, int y1, int x2, int y2, uint32_t color) {
    dxruby::Image_DrawBoxFill(image, x1, y1, x2, y2, color);
}

DXRUBY_EXPORT void dxruby_image_draw_circle(dxruby::Image* image, int cx, int cy, int r, uint32_t color) {
    dxruby::Image_DrawCircle(image, cx, cy, r, color);
}

DXRUBY_EXPORT void dxruby_image_draw_circle_fill(dxruby::Image* image, int cx, int cy, int r, uint32_t color) {
    dxruby::Image_DrawCircleFill(image, cx, cy, r, color);
}

DXRUBY_EXPORT void dxruby_image_draw_triangle(dxruby::Image* image,
    int x1, int y1, int x2, int y2, int x3, int y3, uint32_t color) {
    dxruby::Image_DrawTriangle(image, x1, y1, x2, y2, x3, y3, color);
}

DXRUBY_EXPORT void dxruby_image_draw_triangle_fill(dxruby::Image* image,
    int x1, int y1, int x2, int y2, int x3, int y3, uint32_t color) {
    dxruby::Image_DrawTriangleFill(image, x1, y1, x2, y2, x3, y3, color);
}

// Image slice
DXRUBY_EXPORT dxruby::Image* dxruby_image_slice(dxruby::Image* image, int x, int y, int width, int height) {
    return dxruby::Image_Slice(image, x, y, width, height);
}

DXRUBY_EXPORT dxruby::Image* dxruby_image_slice_shared(dxruby::Image* image, int x, int y, int width, int height) {
    return dxruby::Image_SliceShared(image, x, y, width, height);
}

DXRUBY_EXPORT dxruby::Image* dxruby_image_dup(dxruby::Image* image) {
    return dxruby::Image_Dup(image);
}

DXRUBY_EXPORT dxruby::Image* dxruby_image_create_from_array(int width, int height, uint32_t* colors) {
    return dxruby::Image_CreateFromArray(width, height, colors);
}

DXRUBY_EXPORT dxruby::Image* dxruby_image_load_from_memory(const uint8_t* data, int len) {
    if (!data || len <= 0) return nullptr;
    return dxruby::Image_LoadFromMemory(data, (size_t)len);
}

// Image flush - DXRuby compatible (non-transparent pixels replaced)
DXRUBY_EXPORT dxruby::Image* dxruby_image_flush(dxruby::Image* image, uint32_t color) {
    if (!image) return nullptr;
    // Legacy FFI entry: treat as ARGB (4-element). New code should use flush_ex.
    return dxruby::Image_Flush(image, color, true);
}

DXRUBY_EXPORT dxruby::Image* dxruby_image_flush_ex(dxruby::Image* image, uint32_t color, int is_argb) {
    if (!image) return nullptr;
    return dxruby::Image_Flush(image, color, is_argb != 0);
}

DXRUBY_EXPORT void dxruby_image_set_color_key(dxruby::Image* image, uint32_t color) {
    dxruby::Image_SetColorKey(image, color);
}

DXRUBY_EXPORT dxruby::Image* dxruby_image_change_hls(dxruby::Image* image, int h, int l, int s) {
    return dxruby::Image_ChangeHLS(image, h, l, s);
}

// Image draw image (blit)
DXRUBY_EXPORT void dxruby_image_draw_image(dxruby::Image* dst, int dx, int dy, dxruby::Image* src) {
    dxruby::Image_DrawImage(dst, dx, dy, src);
}

DXRUBY_EXPORT void dxruby_image_copy_rect(dxruby::Image* dst, int dx, int dy, dxruby::Image* src,
                                          int sx, int sy, int w, int h) {
    dxruby::Image_CopyRect(dst, dx, dy, src, sx, sy, w, h);
}

DXRUBY_EXPORT void dxruby_image_draw_image_rect(dxruby::Image* dst, int dx, int dy, dxruby::Image* src,
                                                int sx, int sy, int w, int h) {
    dxruby::Image_DrawImageRect(dst, dx, dy, src, sx, sy, w, h);
}

// Perlin noise
DXRUBY_EXPORT double dxruby_image_perlin_noise(double x, double y, double z,
                                               int rx, int ry, int rz) {
    return dxruby::Image_PerlinNoise(x, y, z, rx, ry, rz);
}

DXRUBY_EXPORT double dxruby_image_octave_perlin_noise(double x, double y, double z,
                                                      int octave, double persistence,
                                                      int rx, int ry, int rz) {
    return dxruby::Image_OctavePerlinNoise(x, y, z, octave, persistence, rx, ry, rz);
}

DXRUBY_EXPORT double dxruby_image_custom_perlin_noise(double x, double y, double z,
                                                      double* freq_amp, int count,
                                                      int rx, int ry, int rz) {
    return dxruby::Image_CustomPerlinNoise(x, y, z, freq_amp, count, rx, ry, rz);
}

DXRUBY_EXPORT void dxruby_image_perlin_seed(int seed) {
    dxruby::Image_PerlinSeed(seed);
}

// Image draw font
DXRUBY_EXPORT void dxruby_image_draw_font(dxruby::Image* image, int x, int y,
                                            dxruby::Font* font, const char* text, uint32_t color) {
    dxruby::Image_DrawFont(image, x, y, font, text, color);
}

// ============================================================================
// Input - Keyboard
// ============================================================================

DXRUBY_EXPORT int dxruby_key_down(int key) {
    return dxruby::Input::Instance().KeyDown(key) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_key_up(int key) {
    return dxruby::Input::Instance().KeyUp(key) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_key_press(int key) {
    return dxruby::Input::Instance().KeyPress(key) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_key_press_raw(int key) {
    return dxruby::Input::Instance().KeyPressRaw(key) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_key_push(int key) {
    return dxruby::Input::Instance().KeyPush(key) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_key_release(int key) {
    return dxruby::Input::Instance().KeyRelease(key) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_key_count(int key) {
    return dxruby::Input::Instance().KeyCount(key);
}

DXRUBY_EXPORT void dxruby_set_key_wait(int key, int wait) {
    dxruby::Input::Instance().SetKeyWait(key, wait);
}

DXRUBY_EXPORT void dxruby_set_key_interval(int key, int interval) {
    dxruby::Input::Instance().SetKeyInterval(key, interval);
}

DXRUBY_EXPORT void dxruby_set_repeat(int wait, int interval) {
    dxruby::Input::Instance().SetRepeatAll(wait, interval);
}

DXRUBY_EXPORT void dxruby_set_key_repeat(int key, int wait, int interval) {
    dxruby::Input::Instance().SetKeyRepeat(key, wait, interval);
}

DXRUBY_EXPORT void dxruby_set_pad_repeat(int button, int wait, int interval, int pad) {
    dxruby::Input::Instance().SetPadRepeat(pad, button, wait, interval);
}

DXRUBY_EXPORT void dxruby_set_config(int button, int key, int pad) {
    dxruby::Input::Instance().SetConfig(pad, button, key);
}

DXRUBY_EXPORT int dxruby_input_update() {
    // Manual-loop update: poll events, update input, report close request once.
    return dxruby::Window::Instance().PollInputUpdate() ? 1 : 0;
}

// ============================================================================
// Input - Mouse
// ============================================================================

DXRUBY_EXPORT int dxruby_mouse_down(int button) {
    return dxruby::Input::Instance().MouseDown(button) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_mouse_up(int button) {
    return dxruby::Input::Instance().MouseUp(button) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_mouse_press(int button) {
    return dxruby::Input::Instance().MousePress(button) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_mouse_pos_x() {
    return dxruby::Input::Instance().MousePosX();
}

DXRUBY_EXPORT int dxruby_mouse_pos_y() {
    return dxruby::Input::Instance().MousePosY();
}

DXRUBY_EXPORT int dxruby_mouse_wheel_pos() {
    return dxruby::Input::Instance().MouseWheelPos();
}

DXRUBY_EXPORT void dxruby_mouse_set_wheel_pos(int pos) {
    dxruby::Input::Instance().SetWheelPos(pos);
}

DXRUBY_EXPORT void dxruby_mouse_set_enable(int val) {
    dxruby::Input::Instance().SetMouseEnabled(val != 0);
}

DXRUBY_EXPORT int dxruby_mouse_get_enable() {
    return dxruby::Input::Instance().GetMouseEnabled() ? 1 : 0;
}

DXRUBY_EXPORT void dxruby_mouse_set_pos(int x, int y) {
    dxruby::Input::Instance().SetMousePos(x, y);
}

DXRUBY_EXPORT void dxruby_input_set_cursor(int cursor_type) {
    dxruby::Input::Instance().SetCursor(cursor_type);
}

// ============================================================================
// Input - Pad
// ============================================================================

DXRUBY_EXPORT int dxruby_pad_down(int pad, int button) {
    return dxruby::Input::Instance().PadDown(pad, button) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_pad_up(int pad, int button) {
    return dxruby::Input::Instance().PadUp(pad, button) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_pad_press(int pad, int button) {
    return dxruby::Input::Instance().PadPress(pad, button) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_pad_press_raw(int pad, int button) {
    return dxruby::Input::Instance().PadPressRaw(pad, button) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_pad_push(int pad, int button) {
    return dxruby::Input::Instance().PadPush(pad, button) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_pad_release(int pad, int button) {
    return dxruby::Input::Instance().PadRelease(pad, button) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_pad_count(int pad, int button) {
    return dxruby::Input::Instance().PadCount(pad, button);
}

// Legacy compat: int*1000 and raw float accessors
DXRUBY_EXPORT int dxruby_pad_axis_x(int pad) {
    return static_cast<int>(dxruby::Input::Instance().GetPadRaw(pad, 0) * 1000.0f);
}

DXRUBY_EXPORT int dxruby_pad_axis_y(int pad) {
    return static_cast<int>(dxruby::Input::Instance().GetPadRaw(pad, 1) * 1000.0f);
}

DXRUBY_EXPORT float dxruby_pad_axis_x_float(int pad) {
    return dxruby::Input::Instance().GetPadRaw(pad, 0);
}

DXRUBY_EXPORT float dxruby_pad_axis_y_float(int pad) {
    return dxruby::Input::Instance().GetPadRaw(pad, 1);
}

DXRUBY_EXPORT float dxruby_pad_axis_rx_float(int pad) {
    return dxruby::Input::Instance().GetPadRaw(pad, 2);
}

DXRUBY_EXPORT float dxruby_pad_axis_ry_float(int pad) {
    return dxruby::Input::Instance().GetPadRaw(pad, 3);
}

DXRUBY_EXPORT int dxruby_input_x(int pad) {
    return dxruby::Input::Instance().GetInputX(pad);
}

DXRUBY_EXPORT int dxruby_input_y(int pad) {
    return dxruby::Input::Instance().GetInputY(pad);
}

DXRUBY_EXPORT int dxruby_pad_get_count() {
    return dxruby::Input::Instance().GetPadCount();
}

DXRUBY_EXPORT void dxruby_pad_get_axis(int pad, float* out6) {
    if (!out6) return;
    float v[6];
    dxruby::Input::Instance().GetPadAxis(pad, v);
    for (int i = 0; i < 6; i++) out6[i] = v[i];
}

DXRUBY_EXPORT int dxruby_pad_get_pov(int pad) {
    return dxruby::Input::Instance().GetPadPov(pad);
}

DXRUBY_EXPORT int dxruby_pad_lx(int pad) {
    return dxruby::Input::Instance().GetPadLX(pad);
}

DXRUBY_EXPORT int dxruby_pad_ly(int pad) {
    return dxruby::Input::Instance().GetPadLY(pad);
}

DXRUBY_EXPORT int dxruby_pad_rx(int pad) {
    return dxruby::Input::Instance().GetPadRX(pad);
}

DXRUBY_EXPORT int dxruby_pad_ry(int pad) {
    return dxruby::Input::Instance().GetPadRY(pad);
}

DXRUBY_EXPORT int dxruby_pad_pov_x(int pad) {
    return dxruby::Input::Instance().GetPadDX(pad);
}

DXRUBY_EXPORT int dxruby_pad_pov_y(int pad) {
    return dxruby::Input::Instance().GetPadDY(pad);
}

// ============================================================================
// Sound
// ============================================================================

DXRUBY_EXPORT int dxruby_audio_init() {
    return dxruby::AudioEngine::Instance().Init() ? 1 : 0;
}

DXRUBY_EXPORT void dxruby_audio_shutdown() {
    dxruby::AudioEngine::Instance().Shutdown();
}

DXRUBY_EXPORT dxruby::Sound* dxruby_sound_new() {
    return new dxruby::Sound();
}

DXRUBY_EXPORT int dxruby_sound_load(dxruby::Sound* sound, const char* filename) {
    return sound->Load(filename) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_sound_load_memory(dxruby::Sound* sound, const void* data, int len, int type) {
    if (!sound || !data || len <= 0) return 0;
    return sound->LoadMemory(data, (size_t)len, type) ? 1 : 0;
}

DXRUBY_EXPORT void dxruby_sound_dispose(dxruby::Sound* sound) {
    if (sound) sound->Dispose();
}

DXRUBY_EXPORT int dxruby_sound_is_disposed(dxruby::Sound* sound) {
    return (!sound || sound->IsDisposed()) ? 1 : 0;
}

DXRUBY_EXPORT void dxruby_sound_play(dxruby::Sound* sound) {
    if (sound) sound->Play();
}

DXRUBY_EXPORT void dxruby_sound_stop(dxruby::Sound* sound) {
    if (sound) sound->Stop();
}

DXRUBY_EXPORT void dxruby_sound_set_volume(dxruby::Sound* sound, int volume, int time_ms) {
    if (sound) sound->SetVolume(volume, time_ms);
}

DXRUBY_EXPORT int dxruby_sound_get_volume(dxruby::Sound* sound) {
    return sound ? sound->GetVolume() : 0;
}

DXRUBY_EXPORT int dxruby_sound_is_playing(dxruby::Sound* sound) {
    return sound ? (sound->IsPlaying() ? 1 : 0) : 0;
}

DXRUBY_EXPORT void dxruby_sound_set_pan(dxruby::Sound* sound, int pan) {
    if (sound) sound->SetPan(pan);
}

DXRUBY_EXPORT int dxruby_sound_get_pan(dxruby::Sound* sound) {
    return sound ? sound->GetPan() : 0;
}

DXRUBY_EXPORT void dxruby_sound_set_frequency(dxruby::Sound* sound, int freq) {
    if (sound) sound->SetFrequency(freq);
}

DXRUBY_EXPORT int dxruby_sound_get_frequency(dxruby::Sound* sound) {
    return sound ? sound->GetFrequency() : 0;
}

DXRUBY_EXPORT void dxruby_sound_set_loop_count(dxruby::Sound* sound, int count) {
    if (sound) sound->SetLoopCount(count);
}

DXRUBY_EXPORT int dxruby_sound_get_loop_count(dxruby::Sound* sound) {
    return sound ? sound->GetLoopCount() : 0;
}

DXRUBY_EXPORT int dxruby_sound_get_start(dxruby::Sound* sound) {
    return sound ? sound->GetStart() : 0;
}

DXRUBY_EXPORT void dxruby_sound_set_start(dxruby::Sound* sound, int start) {
    if (sound) sound->SetStart(start);
}

DXRUBY_EXPORT int dxruby_sound_get_loop_start(dxruby::Sound* sound) {
    return sound ? sound->GetLoopStart() : 0;
}

DXRUBY_EXPORT void dxruby_sound_set_loop_start(dxruby::Sound* sound, int start) {
    if (sound) sound->SetLoopStart(start);
}

DXRUBY_EXPORT int dxruby_sound_get_loop_end(dxruby::Sound* sound) {
    return sound ? sound->GetLoopEnd() : 0;
}

DXRUBY_EXPORT void dxruby_sound_set_loop_end(dxruby::Sound* sound, int end) {
    if (sound) sound->SetLoopEnd(end);
}

DXRUBY_EXPORT int dxruby_sound_set_soundfont(const char* path) {
    return dxruby::Sound::SetSoundFontPath(path) ? 1 : 0;
}

DXRUBY_EXPORT dxruby::SoundEffect* dxruby_soundeffect_new() {
    return new dxruby::SoundEffect();
}

DXRUBY_EXPORT int dxruby_soundeffect_load(dxruby::SoundEffect* sfx, const char* filename) {
    return sfx->Load(filename) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_soundeffect_generate(dxruby::SoundEffect* sfx, int time_ms, int wave_type,
                                             int resolution, const double* steps, int nsteps) {
    if (!sfx) return 0;
    return sfx->Generate(time_ms, wave_type, resolution, steps, nsteps) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_soundeffect_mix(dxruby::SoundEffect* sfx, int wave_type,
                                        int resolution, const double* steps, int nsteps) {
    if (!sfx) return 0;
    return sfx->Mix(wave_type, resolution, steps, nsteps) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_soundeffect_save(dxruby::SoundEffect* sfx, const char* filename) {
    if (!sfx) return 0;
    return sfx->Save(filename) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_soundeffect_get_sample_count(dxruby::SoundEffect* sfx) {
    return sfx ? sfx->GetSampleCount() : 0;
}

DXRUBY_EXPORT int dxruby_soundeffect_get_samples(dxruby::SoundEffect* sfx, double* out, int max_count) {
    if (!sfx) return 0;
    return sfx->GetSamples(out, max_count);
}

DXRUBY_EXPORT void dxruby_soundeffect_dispose(dxruby::SoundEffect* sfx) {
    if (sfx) sfx->Dispose();
}

DXRUBY_EXPORT int dxruby_soundeffect_is_disposed(dxruby::SoundEffect* sfx) {
    return (!sfx || sfx->IsDisposed()) ? 1 : 0;
}

DXRUBY_EXPORT void dxruby_soundeffect_play(dxruby::SoundEffect* sfx, int loop) {
    if (sfx) sfx->Play(loop != 0);
}

DXRUBY_EXPORT void dxruby_soundeffect_stop(dxruby::SoundEffect* sfx) {
    if (sfx) sfx->Stop();
}

DXRUBY_EXPORT void dxruby_soundeffect_set_volume(dxruby::SoundEffect* sfx, float volume) {
    if (sfx) sfx->SetVolume(volume);
}

DXRUBY_EXPORT int dxruby_soundeffect_is_playing(dxruby::SoundEffect* sfx) {
    return sfx ? (sfx->IsPlaying() ? 1 : 0) : 0;
}

DXRUBY_EXPORT float dxruby_soundeffect_get_volume(dxruby::SoundEffect* sfx) {
    return sfx ? sfx->GetVolume() : 0.0f;
}

DXRUBY_EXPORT void dxruby_soundeffect_set_pan(dxruby::SoundEffect* sfx, float pan) {
    if (sfx) sfx->SetPan(pan);
}

DXRUBY_EXPORT float dxruby_soundeffect_get_pan(dxruby::SoundEffect* sfx) {
    return sfx ? sfx->GetPan() : 0.0f;
}

DXRUBY_EXPORT void dxruby_soundeffect_set_frequency(dxruby::SoundEffect* sfx, float freq) {
    if (sfx) sfx->SetFrequency(freq);
}

DXRUBY_EXPORT float dxruby_soundeffect_get_frequency(dxruby::SoundEffect* sfx) {
    return sfx ? sfx->GetFrequency() : 0.0f;
}

// ============================================================================
// Font
// ============================================================================

DXRUBY_EXPORT dxruby::Font* dxruby_font_new() {
    return new dxruby::Font();
}

DXRUBY_EXPORT int dxruby_font_load(dxruby::Font* font, const char* fontname, int size, int italic, int weight) {
    if (!font) return 0;
    // Returns 0 (failed), 1 (loaded), or 2 (unknown family fell back to default).
    return font->Load(fontname, size, italic != 0, weight, false);
}

DXRUBY_EXPORT int dxruby_font_load_ex(dxruby::Font* font, const char* fontname, int size, int italic, int weight, int auto_fitting) {
    if (!font) return 0;
    // Returns 0 (failed), 1 (loaded), or 2 (unknown family fell back to default).
    return font->Load(fontname ? fontname : "", size, italic != 0, weight, auto_fitting != 0);
}

DXRUBY_EXPORT int dxruby_font_install(const char* path) {
    return dxruby::Font::InstallFont(path ? path : "") ? 1 : 0;
}

DXRUBY_EXPORT void dxruby_font_dispose(dxruby::Font* font) {
    if (font) font->Dispose();
}

DXRUBY_EXPORT int dxruby_font_is_disposed(dxruby::Font* font) {
    return (!font || font->IsDisposed()) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_font_get_width(dxruby::Font* font, const char* text) {
    return font ? font->GetWidth(text) : 0;
}

DXRUBY_EXPORT int dxruby_font_get_width_utf8(dxruby::Font* font, const char* text) {
    return font ? font->GetWidthUTF8(text) : 0;
}

DXRUBY_EXPORT int dxruby_font_get_size(dxruby::Font* font) {
    return font ? font->GetSize() : 0;
}

DXRUBY_EXPORT int dxruby_font_get_italic(dxruby::Font* font) {
    return (font && font->GetItalic()) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_font_get_weight(dxruby::Font* font) {
    return font ? font->GetWeight() : 0;
}

DXRUBY_EXPORT int dxruby_font_get_auto_fitting(dxruby::Font* font) {
    return (font && font->GetAutoFitting()) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_font_get_fontname(dxruby::Font* font, char* buf, int bufsize) {
    if (!font || !buf || bufsize <= 0) return 0;
    const char* s = font->GetFontName();
    if (!s) { buf[0] = '\0'; return 0; }
    int n = (int)strlen(s);
    int c = n < bufsize - 1 ? n : bufsize - 1;
    memcpy(buf, s, c);
    buf[c] = '\0';
    return n;
}

DXRUBY_EXPORT int dxruby_font_get_name(dxruby::Font* font, char* buf, int bufsize) {
    if (!font || !buf || bufsize <= 0) return 0;
    const char* s = font->GetActualName();
    if (!s) { buf[0] = '\0'; return 0; }
    int n = (int)strlen(s);
    int c = n < bufsize - 1 ? n : bufsize - 1;
    memcpy(buf, s, c);
    buf[c] = '\0';
    return n;
}

DXRUBY_EXPORT int dxruby_font_get_info(dxruby::Font* font, const char* text, int* out_vals) {
    if (!font || !text || !out_vals) return 0;
    int vals[7] = {0,0,0,0,0,0,0};
    if (!font->GetInfoForFirstChar(text, vals)) return 0;
    for (int i = 0; i < 7; i++) out_vals[i] = vals[i];
    return 1;
}

// ============================================================================
// RenderTarget
// ============================================================================

DXRUBY_EXPORT dxruby::RenderTarget* dxruby_rendertarget_new(int width, int height) {
    dxruby::RenderTarget* rt = new dxruby::RenderTarget();
    rt->Create(width, height);
    return rt;
}

DXRUBY_EXPORT void dxruby_rendertarget_dispose(dxruby::RenderTarget* rt) {
    if (rt) rt->Dispose();
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_pixel(dxruby::RenderTarget* rt,
    int x, int y, uint32_t color, float z) {
    if (rt) rt->DrawPixel(x, y, color, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_line(dxruby::RenderTarget* rt,
    int x1, int y1, int x2, int y2, uint32_t color, float z) {
    if (rt) rt->DrawLine(x1, y1, x2, y2, color, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_box_fill(dxruby::RenderTarget* rt,
    int x1, int y1, int x2, int y2, uint32_t color, float z) {
    if (rt) rt->DrawBoxFill(x1, y1, x2, y2, color, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_circle(dxruby::RenderTarget* rt,
    int cx, int cy, int r, uint32_t color, float z) {
    if (rt) rt->DrawCircle(cx, cy, r, color, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_circle_fill(dxruby::RenderTarget* rt,
    int cx, int cy, int r, uint32_t color, float z) {
    if (rt) rt->DrawCircleFill(cx, cy, r, color, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_image(dxruby::RenderTarget* rt,
    int x, int y, dxruby::Image* image, float z) {
    if (rt) rt->DrawImage(x, y, image, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_font(dxruby::RenderTarget* rt,
    int x, int y, dxruby::Font* font, const char* text, uint32_t color, float z) {
    if (rt) rt->DrawFont(x, y, font, text, color, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_font_ex(dxruby::RenderTarget* rt,
    int x, int y, dxruby::Font* font, const char* text,
    uint32_t color, int edge_width, uint32_t edge_color,
    int shadow_flag, int shadow_x, int shadow_y, uint32_t shadow_color, float z) {
    if (rt) rt->DrawFontEx(x, y, font, text, color,
        edge_width, edge_color, shadow_flag, shadow_x, shadow_y, shadow_color, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_tile(dxruby::RenderTarget* rt,
    int base_x, int base_y, int sizex, int sizey,
    int startx, int starty,
    dxruby::Image** mapdata, int mapdata_count,
    int* map, int map_w, int map_h, float z) {
    if (rt) rt->DrawTile(base_x, base_y, sizex, sizey,
        startx, starty, mapdata, mapdata_count, map, map_w, map_h, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_morph(dxruby::RenderTarget* rt,
    float x1, float y1, float x2, float y2,
    float x3, float y3, float x4, float y4,
    dxruby::Image* image, int dividex, int dividey,
    int alpha, int blend, float z) {
    if (rt) rt->DrawMorph(x1, y1, x2, y2, x3, y3, x4, y4,
        image, dividex, dividey, alpha, blend, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_box(dxruby::RenderTarget* rt,
    int x1, int y1, int x2, int y2, uint32_t color, float z) {
    if (rt) rt->DrawBox(x1, y1, x2, y2, color, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_image_alpha(dxruby::RenderTarget* rt,
    int x, int y, dxruby::Image* image, int alpha, float z) {
    if (rt) rt->DrawImageAlpha(x, y, image, alpha, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_image_add(dxruby::RenderTarget* rt,
    int x, int y, dxruby::Image* image, float z) {
    if (rt) rt->DrawImageAdd(x, y, image, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_image_sub(dxruby::RenderTarget* rt,
    int x, int y, dxruby::Image* image, float z) {
    if (rt) rt->DrawImageSub(x, y, image, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_image_scale(dxruby::RenderTarget* rt,
    int x, int y, dxruby::Image* image, float sx, float sy, float z) {
    if (rt) rt->DrawImageScale(x, y, image, sx, sy, -1, -1, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_image_scale_c(dxruby::RenderTarget* rt,
    int x, int y, dxruby::Image* image, float sx, float sy, float cx, float cy, float z) {
    if (rt) rt->DrawImageScale(x, y, image, sx, sy, cx, cy, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_image_rot(dxruby::RenderTarget* rt,
    int x, int y, dxruby::Image* image, float angle, float z) {
    if (rt) rt->DrawImageRot(x, y, image, angle, -1, -1, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_image_rot_c(dxruby::RenderTarget* rt,
    int x, int y, dxruby::Image* image, float angle, float cx, float cy, float z) {
    if (rt) rt->DrawImageRot(x, y, image, angle, cx, cy, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_image_ex(dxruby::RenderTarget* rt,
    int x, int y, dxruby::Image* image,
    float angle, float sx, float sy,
    float cx, float cy, int alpha, int blend, float z) {
    if (rt) rt->DrawImageEx(x, y, image, angle, sx, sy, cx, cy, alpha, blend, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_image_ex_c(dxruby::RenderTarget* rt,
    int x, int y, dxruby::Image* image,
    float angle, float sx, float sy,
    float cx, float cy, int alpha, int blend, uint32_t color, float z) {
    if (rt) rt->DrawImageEx(x, y, image, angle, sx, sy, cx, cy, alpha, blend, z, color);
}

DXRUBY_EXPORT int dxruby_rendertarget_get_width(dxruby::RenderTarget* rt) {
    return rt ? rt->width : 0;
}

DXRUBY_EXPORT int dxruby_rendertarget_get_height(dxruby::RenderTarget* rt) {
    return rt ? rt->height : 0;
}

DXRUBY_EXPORT int dxruby_rendertarget_is_disposed(dxruby::RenderTarget* rt) {
    return (rt && rt->IsDisposed()) ? 1 : 0;
}

DXRUBY_EXPORT void dxruby_rendertarget_clear(dxruby::RenderTarget* rt) {
    if (rt) rt->Clear();
}

DXRUBY_EXPORT void dxruby_rendertarget_resize(dxruby::RenderTarget* rt, int w, int h) {
    if (rt) rt->Resize(w, h);
}

DXRUBY_EXPORT void dxruby_rendertarget_set_bgcolor(dxruby::RenderTarget* rt, uint32_t color) {
    if (!rt) return;
    uint8_t a, r, g, b;
    dxruby::DecomposeARGB(color, a, r, g, b);
    rt->SetBgColor(a, r, g, b);
}

DXRUBY_EXPORT uint32_t dxruby_rendertarget_get_bgcolor(dxruby::RenderTarget* rt) {
    if (!rt) return 0;
    auto& c = rt->bgcolor;
    return dxruby::ComposeARGB(c.a, c.r, c.g, c.b);
}

// Draw a RenderTarget onto the screen (Window's default render target)
DXRUBY_EXPORT void dxruby_window_draw_rendertarget(dxruby::RenderTarget* rt,
    int x, int y, float z) {
    if (!rt || rt->IsDisposed()) return;
    // Only re-render the RT's picture list to its FBO if there are pending pictures
    if (!rt->picture_list.empty()) {
        rt->Render(rt->fbo);
        rt->ClearPictures();
    }
    // Draw the RT's texture onto the window's default render target
    dxruby::Window::Instance().GetRenderTarget()->DrawTexture(x, y,
        rt->texture, rt->width, rt->height, z);
}

// ============================================================================
// Native lifetime (GC release). Called by the Ruby side only from the main
// thread at a frame boundary, after every picture that could reference the
// object has been rendered or discarded (see lib/dxruby_gl/native_lifetime.rb).
// Destructors run Dispose() when still alive, so a disposed object is fine.
// ============================================================================

DXRUBY_EXPORT void dxruby_image_free(dxruby::Image* image) { delete image; }
DXRUBY_EXPORT void dxruby_rendertarget_free(dxruby::RenderTarget* rt) { delete rt; }
DXRUBY_EXPORT void dxruby_font_free(dxruby::Font* font) { delete font; }
DXRUBY_EXPORT void dxruby_sprite_free(dxruby::Sprite* sprite) { delete sprite; }
DXRUBY_EXPORT void dxruby_shader_core_free(dxruby::ShaderCore* core) { delete core; }

// Number of queued (not yet rendered) pictures; 0 means nothing in the
// queue can still reference a source object.
DXRUBY_EXPORT int dxruby_rendertarget_pending_count(dxruby::RenderTarget* rt) {
    return rt ? (int)rt->picture_list.size() : 0;
}

DXRUBY_EXPORT int dxruby_window_pending_count() {
    dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget();
    return rt ? (int)rt->picture_list.size() : 0;
}

// Live native object count per kind (dxruby::LiveKind), for diagnostics/tests.
DXRUBY_EXPORT int dxruby_debug_live_count(int kind) {
    if (kind < 0 || kind >= dxruby::kLiveKindCount) return -1;
    return dxruby::g_live_counts[kind];
}

// Number of cached glyph textures (diagnostics/tests).
DXRUBY_EXPORT int dxruby_debug_glyph_cache_size() {
    return dxruby::GlyphCache_Size();
}

// Window.draw_ex with a RenderTarget source (screen counterpart of
// dxruby_rendertarget_draw_rendertarget_ex). The Image-only
// dxruby_draw_image_ex_c must never receive a RenderTarget*.
DXRUBY_EXPORT void dxruby_window_draw_rendertarget_ex(int x, int y, dxruby::RenderTarget* src,
    float angle, float sx, float sy, float cx, float cy,
    int alpha, int blend, uint32_t color, float z) {
    if (!src) return;
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawRenderTargetEx(x, y, src, angle, sx, sy, cx, cy, alpha, blend, z, color);
}

// Window.draw_morph with a RenderTarget source (screen counterpart of
// dxruby_rendertarget_draw_morph_rt).
DXRUBY_EXPORT void dxruby_window_draw_morph_rt(
    float x1, float y1, float x2, float y2,
    float x3, float y3, float x4, float y4,
    dxruby::RenderTarget* src, int dividex, int dividey,
    int alpha, int blend, float z) {
    if (!src) return;
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawMorphTexture(x1, y1, x2, y2, x3, y3, x4, y4,
            src, dividex, dividey, alpha, blend, z);
}

// RenderTarget to Image conversion
DXRUBY_EXPORT dxruby::Image* dxruby_rendertarget_to_image(dxruby::RenderTarget* rt) {
    if (!rt) return nullptr;
    return rt->ToImage();
}

DXRUBY_EXPORT void dxruby_rendertarget_update(dxruby::RenderTarget* rt) {
    if (!rt) return;
    rt->Render(rt->fbo);
    rt->ClearPictures();
    rt->clearflag = 1;
}

DXRUBY_EXPORT int dxruby_rendertarget_get_min_filter(dxruby::RenderTarget* rt) {
    return rt ? rt->GetMinFilter() : 2;
}

DXRUBY_EXPORT void dxruby_rendertarget_set_min_filter(dxruby::RenderTarget* rt, int f) {
    if (rt) rt->SetMinFilter(f);
}

DXRUBY_EXPORT int dxruby_rendertarget_get_mag_filter(dxruby::RenderTarget* rt) {
    return rt ? rt->GetMagFilter() : 2;
}

DXRUBY_EXPORT void dxruby_rendertarget_set_mag_filter(dxruby::RenderTarget* rt, int f) {
    if (rt) rt->SetMagFilter(f);
}

DXRUBY_EXPORT int dxruby_rendertarget_get_ox(dxruby::RenderTarget* rt) {
    return rt ? rt->GetOx() : 0;
}

DXRUBY_EXPORT void dxruby_rendertarget_set_ox(dxruby::RenderTarget* rt, int v) {
    if (rt) rt->SetOx(v);
}

DXRUBY_EXPORT int dxruby_rendertarget_get_oy(dxruby::RenderTarget* rt) {
    return rt ? rt->GetOy() : 0;
}

DXRUBY_EXPORT void dxruby_rendertarget_set_oy(dxruby::RenderTarget* rt, int v) {
    if (rt) rt->SetOy(v);
}

DXRUBY_EXPORT void dxruby_rendertarget_decide(dxruby::RenderTarget* rt) {
    if (rt) rt->Decide();
}

DXRUBY_EXPORT void dxruby_rendertarget_discard(dxruby::RenderTarget* rt) {
    if (rt) rt->Discard();
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_rendertarget(dxruby::RenderTarget* dst,
    int x, int y, dxruby::RenderTarget* src, float z) {
    if (dst) dst->DrawRenderTarget(x, y, src, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_morph_rt(dxruby::RenderTarget* dst,
    float x1, float y1, float x2, float y2,
    float x3, float y3, float x4, float y4,
    dxruby::RenderTarget* src, int dividex, int dividey,
    int alpha, int blend, float z) {
    if (dst) dst->DrawMorphTexture(x1, y1, x2, y2, x3, y3, x4, y4,
        src, dividex, dividey, alpha, blend, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_rendertarget_ex(dxruby::RenderTarget* dst,
    int x, int y, dxruby::RenderTarget* src,
    float angle, float sx, float sy, float cx, float cy,
    int alpha, int blend, uint32_t color, float z) {
    if (dst) dst->DrawRenderTargetEx(x, y, src, angle, sx, sy, cx, cy, alpha, blend, z, color);
}

// ============================================================================
// Sprite
// ============================================================================

DXRUBY_EXPORT dxruby::Sprite* dxruby_sprite_new() {
    return new dxruby::Sprite();
}

DXRUBY_EXPORT void dxruby_sprite_dispose(dxruby::Sprite* sprite) {
    if (sprite) delete sprite;
}

DXRUBY_EXPORT void dxruby_sprite_set_x(dxruby::Sprite* sprite, float val) {
    if (sprite) sprite->x = val;
}

DXRUBY_EXPORT float dxruby_sprite_get_x(dxruby::Sprite* sprite) {
    return sprite ? sprite->x : 0.0f;
}

DXRUBY_EXPORT void dxruby_sprite_set_y(dxruby::Sprite* sprite, float val) {
    if (sprite) sprite->y = val;
}

DXRUBY_EXPORT float dxruby_sprite_get_y(dxruby::Sprite* sprite) {
    return sprite ? sprite->y : 0.0f;
}

DXRUBY_EXPORT void dxruby_sprite_set_z(dxruby::Sprite* sprite, float val) {
    if (sprite) sprite->z = val;
}

DXRUBY_EXPORT float dxruby_sprite_get_z(dxruby::Sprite* sprite) {
    return sprite ? sprite->z : 0.0f;
}

DXRUBY_EXPORT void dxruby_sprite_set_image(dxruby::Sprite* sprite, dxruby::Image* image) {
    if (!sprite) return;
    sprite->image = image;
    sprite->image_rt = nullptr;
}

DXRUBY_EXPORT void dxruby_sprite_set_image_rt(dxruby::Sprite* sprite, dxruby::RenderTarget* rt) {
    if (!sprite) return;
    sprite->image_rt = rt;
    sprite->image = nullptr;
}

DXRUBY_EXPORT dxruby::Image* dxruby_sprite_get_image(dxruby::Sprite* sprite) {
    return sprite ? sprite->image : nullptr;
}

DXRUBY_EXPORT void dxruby_sprite_set_angle(dxruby::Sprite* sprite, float val) {
    if (sprite) sprite->angle = val;
}

DXRUBY_EXPORT float dxruby_sprite_get_angle(dxruby::Sprite* sprite) {
    return sprite ? sprite->angle : 0.0f;
}

DXRUBY_EXPORT void dxruby_sprite_set_scale_x(dxruby::Sprite* sprite, float val) {
    if (sprite) sprite->scale_x = val;
}

DXRUBY_EXPORT float dxruby_sprite_get_scale_x(dxruby::Sprite* sprite) {
    return sprite ? sprite->scale_x : 1.0f;
}

DXRUBY_EXPORT void dxruby_sprite_set_scale_y(dxruby::Sprite* sprite, float val) {
    if (sprite) sprite->scale_y = val;
}

DXRUBY_EXPORT float dxruby_sprite_get_scale_y(dxruby::Sprite* sprite) {
    return sprite ? sprite->scale_y : 1.0f;
}

DXRUBY_EXPORT void dxruby_sprite_set_center_x(dxruby::Sprite* sprite, float val) {
    if (sprite) sprite->center_x = val;
}

DXRUBY_EXPORT float dxruby_sprite_get_center_x(dxruby::Sprite* sprite) {
    return sprite ? sprite->center_x : -1.0f;
}

DXRUBY_EXPORT void dxruby_sprite_set_center_y(dxruby::Sprite* sprite, float val) {
    if (sprite) sprite->center_y = val;
}

DXRUBY_EXPORT float dxruby_sprite_get_center_y(dxruby::Sprite* sprite) {
    return sprite ? sprite->center_y : -1.0f;
}

DXRUBY_EXPORT void dxruby_sprite_set_alpha(dxruby::Sprite* sprite, int val) {
    if (sprite) sprite->alpha = val;
}

DXRUBY_EXPORT int dxruby_sprite_get_alpha(dxruby::Sprite* sprite) {
    return sprite ? sprite->alpha : 255;
}

DXRUBY_EXPORT void dxruby_sprite_set_blend(dxruby::Sprite* sprite, int val) {
    if (sprite) sprite->blend = val;
}

DXRUBY_EXPORT int dxruby_sprite_get_blend(dxruby::Sprite* sprite) {
    return sprite ? sprite->blend : 0;
}

DXRUBY_EXPORT void dxruby_sprite_set_visible(dxruby::Sprite* sprite, int val) {
    if (sprite) sprite->visible = (val != 0);
}

DXRUBY_EXPORT int dxruby_sprite_get_visible(dxruby::Sprite* sprite) {
    return (sprite && sprite->visible) ? 1 : 0;
}

DXRUBY_EXPORT void dxruby_sprite_set_target(dxruby::Sprite* sprite, dxruby::RenderTarget* rt) {
    if (sprite) sprite->target = rt;
}

DXRUBY_EXPORT dxruby::RenderTarget* dxruby_sprite_get_target(dxruby::Sprite* sprite) {
    return sprite ? sprite->target : nullptr;
}

DXRUBY_EXPORT void dxruby_sprite_draw(dxruby::Sprite* sprite) {
    if (sprite) sprite->Draw();
}

DXRUBY_EXPORT void dxruby_sprite_vanish(dxruby::Sprite* sprite) {
    if (sprite) sprite->Vanish();
}

DXRUBY_EXPORT int dxruby_sprite_vanished(dxruby::Sprite* sprite) {
    return (sprite && sprite->IsVanished()) ? 1 : 0;
}

// Collision setters
DXRUBY_EXPORT void dxruby_sprite_set_collision_enable(dxruby::Sprite* sprite, int val) {
    if (sprite) sprite->collision_enable = (val != 0);
}

DXRUBY_EXPORT int dxruby_sprite_get_collision_enable(dxruby::Sprite* sprite) {
    return (sprite && sprite->collision_enable) ? 1 : 0;
}

DXRUBY_EXPORT void dxruby_sprite_set_collision_sync(dxruby::Sprite* sprite, int val) {
    if (sprite) sprite->collision_sync = (val != 0);
}

DXRUBY_EXPORT int dxruby_sprite_get_collision_sync(dxruby::Sprite* sprite) {
    return (sprite && sprite->collision_sync) ? 1 : 0;
}

DXRUBY_EXPORT void dxruby_sprite_set_offset_sync(dxruby::Sprite* sprite, int val) {
    if (sprite) sprite->offset_sync = (val != 0);
}

DXRUBY_EXPORT int dxruby_sprite_get_offset_sync(dxruby::Sprite* sprite) {
    return (sprite && sprite->offset_sync) ? 1 : 0;
}

// Batch sync all sprite properties in one call (performance optimization)
DXRUBY_EXPORT void dxruby_sprite_sync_all(
    dxruby::Sprite* sprite,
    float x, float y, float z,
    dxruby::Image* image,
    dxruby::RenderTarget* image_rt,
    float angle, float sx, float sy, float cx, float cy,
    int alpha, int blend, int visible,
    dxruby::RenderTarget* target,
    int collision_enable, int collision_sync, int offset_sync)
{
    if (!sprite) return;
    sprite->x = x;
    sprite->y = y;
    sprite->z = z;
    if (image_rt) {
        sprite->image_rt = image_rt;
        sprite->image = nullptr;
    } else {
        sprite->image = image;
        sprite->image_rt = nullptr;
    }
    sprite->angle = angle;
    sprite->scale_x = sx;
    sprite->scale_y = sy;
    sprite->center_x = cx;
    sprite->center_y = cy;
    sprite->alpha = alpha;
    sprite->blend = blend;
    sprite->visible = (visible != 0);
    sprite->target = target;
    sprite->collision_enable = (collision_enable != 0);
    sprite->collision_sync   = (collision_sync != 0);
    sprite->offset_sync      = (offset_sync != 0);
}

DXRUBY_EXPORT void dxruby_sprite_set_collision_point(dxruby::Sprite* sprite, float px, float py) {
    if (sprite) sprite->SetCollisionPoint(px, py);
}

DXRUBY_EXPORT void dxruby_sprite_set_collision_circle(dxruby::Sprite* sprite, float cx, float cy, float r) {
    if (sprite) sprite->SetCollisionCircle(cx, cy, r);
}

DXRUBY_EXPORT void dxruby_sprite_set_collision_rect(dxruby::Sprite* sprite, float x1, float y1, float x2, float y2) {
    if (sprite) sprite->SetCollisionRect(x1, y1, x2, y2);
}

DXRUBY_EXPORT void dxruby_sprite_set_collision_triangle(dxruby::Sprite* sprite,
    float x1, float y1, float x2, float y2, float x3, float y3) {
    if (sprite) sprite->SetCollisionTriangle(x1, y1, x2, y2, x3, y3);
}

DXRUBY_EXPORT void dxruby_sprite_set_collision_default(dxruby::Sprite* sprite) {
    if (sprite) sprite->SetCollisionDefault();
}

DXRUBY_EXPORT void dxruby_sprite_clear_collision(dxruby::Sprite* sprite) {
    if (sprite) sprite->ClearCollision();
}

// Multi-shape collision (counts[i] floats per shape, data concatenated).
// Returns 1 on success, 0 on an invalid shape count (shapes unchanged).
DXRUBY_EXPORT int dxruby_sprite_set_collision_shapes(dxruby::Sprite* sprite,
    const int* counts, const float* data, int n) {
    if (!sprite) return 0;
    return sprite->SetCollisionShapes(counts, data, n) ? 1 : 0;
}

// Collision detection
DXRUBY_EXPORT int dxruby_sprite_collide(dxruby::Sprite* a, dxruby::Sprite* b) {
    if (a && b) return a->Collide(b) ? 1 : 0;
    return 0;
}

// ============================================================================
// Shader (GLSL user programs for draw_shader)
// ============================================================================

DXRUBY_EXPORT dxruby::ShaderCore* dxruby_shader_core_create(
    const char* src, const char** names, const int* types, int nparams,
    char* logbuf, int logsize) {
    if (!src || !src[0]) {
        if (logbuf && logsize > 0) {
            const char* msg = "empty shader source";
            int n = (int)strlen(msg);
            if (n >= logsize) n = logsize - 1;
            memcpy(logbuf, msg, n);
            logbuf[n] = '\0';
        }
        return nullptr;
    }
    dxruby::ShaderCore* core = new dxruby::ShaderCore();
    // Validate + copy declarations first (so Ruby order is preserved).
    if (nparams > dxruby::SHADER_MAX_PARAMS) {
        if (logbuf && logsize > 0) {
            snprintf(logbuf, logsize, "too many params (%d, max %d)", nparams, dxruby::SHADER_MAX_PARAMS);
        }
        delete core;
        return nullptr;
    }
    for (int i = 0; i < nparams; i++) {
        const char* nm = (names && names[i]) ? names[i] : "";
        if (!nm[0] || strlen(nm) >= (size_t)dxruby::SHADER_MAX_NAME) {
            if (logbuf && logsize > 0) snprintf(logbuf, logsize, "invalid param name at index %d", i);
            delete core;
            return nullptr;
        }
        int t = (types) ? types[i] : -1;
        if (t < 0 || t > 2) {
            if (logbuf && logsize > 0) snprintf(logbuf, logsize, "invalid param type for '%s'", nm);
            delete core;
            return nullptr;
        }
        // Duplicate check
        for (int j = 0; j < i; j++) {
            if (strcmp(core->decls[j].name, nm) == 0) {
                if (logbuf && logsize > 0) snprintf(logbuf, logsize, "duplicate param name '%s'", nm);
                delete core;
                return nullptr;
            }
        }
        strncpy(core->decls[i].name, nm, dxruby::SHADER_MAX_NAME - 1);
        core->decls[i].name[dxruby::SHADER_MAX_NAME - 1] = '\0';
        core->decls[i].type = t;
    }
    core->nparams = nparams;

    std::string log;
    if (!core->Compile(src, log)) {
        if (logbuf && logsize > 0) {
            int n = (int)log.size();
            if (n >= logsize) n = logsize - 1;
            memcpy(logbuf, log.c_str(), n);
            logbuf[n] = '\0';
        }
        delete core;
        return nullptr;
    }
    return core;
}

DXRUBY_EXPORT void dxruby_shader_core_set_sampler(dxruby::ShaderCore* core, int wrap_s, int wrap_t, int filter) {
    if (!core) return;
    if (wrap_s >= 0 && wrap_s <= 2) core->wrap_s = wrap_s;
    if (wrap_t >= 0 && wrap_t <= 2) core->wrap_t = wrap_t;
    if (filter >= 0 && filter <= 1) core->filter = filter;
}

DXRUBY_EXPORT void dxruby_shader_core_dispose(dxruby::ShaderCore* core) {
    if (core) core->Dispose();
}

DXRUBY_EXPORT int dxruby_shader_core_is_disposed(dxruby::ShaderCore* core) {
    return (!core || core->IsDisposed()) ? 1 : 0;
}

DXRUBY_EXPORT int dxruby_shader_set_int(dxruby::ShaderCore* core, const char* name, const int* vals, int count) {
    if (!core || core->IsDisposed() || !name || !vals || count <= 0) return 0;
    int idx = core->FindParam(name);
    if (idx < 0 || core->decls[idx].type != dxruby::SHADER_PARAM_INT) return 0;
    if (count > dxruby::SHADER_MAX_ARR) return 0;
    core->states[idx].kind = dxruby::SHADER_VAL_INTS;
    core->states[idx].icount = count;
    memcpy(core->states[idx].ivalues, vals, sizeof(int) * count);
    return 1;
}

DXRUBY_EXPORT int dxruby_shader_set_float(dxruby::ShaderCore* core, const char* name, const float* vals, int count) {
    if (!core || core->IsDisposed() || !name || !vals || count <= 0) return 0;
    int idx = core->FindParam(name);
    if (idx < 0 || core->decls[idx].type != dxruby::SHADER_PARAM_FLOAT) return 0;
    if (count > dxruby::SHADER_MAX_ARR) return 0;
    core->states[idx].kind = dxruby::SHADER_VAL_FLOATS;
    core->states[idx].fcount = count;
    memcpy(core->states[idx].fvalues, vals, sizeof(float) * count);
    return 1;
}

DXRUBY_EXPORT int dxruby_shader_set_matrix(dxruby::ShaderCore* core, const char* name, const float* vals16) {
    if (!core || core->IsDisposed() || !name || !vals16) return 0;
    int idx = core->FindParam(name);
    if (idx < 0 || core->decls[idx].type != dxruby::SHADER_PARAM_FLOAT) return 0;
    core->states[idx].kind = dxruby::SHADER_VAL_MATRIX;
    memcpy(core->states[idx].mat, vals16, sizeof(float) * 16);
    return 1;
}

DXRUBY_EXPORT int dxruby_shader_set_vector(dxruby::ShaderCore* core, const char* name, const float* vals4) {
    if (!core || core->IsDisposed() || !name || !vals4) return 0;
    int idx = core->FindParam(name);
    if (idx < 0 || core->decls[idx].type != dxruby::SHADER_PARAM_FLOAT) return 0;
    core->states[idx].kind = dxruby::SHADER_VAL_VECTOR;
    memcpy(core->states[idx].vec, vals4, sizeof(float) * 4);
    return 1;
}

DXRUBY_EXPORT int dxruby_shader_set_texture_image(dxruby::ShaderCore* core, const char* name, dxruby::Image* image) {
    if (!core || core->IsDisposed() || !name) return 0;
    int idx = core->FindParam(name);
    if (idx < 0 || core->decls[idx].type != dxruby::SHADER_PARAM_TEXTURE) return 0;
    if (!image || image->IsDisposed()) return 0;
    core->states[idx].kind = dxruby::SHADER_VAL_TEXTURE;
    core->states[idx].tex = image;
    core->states[idx].tex_is_rt = 0;
    return 1;
}

DXRUBY_EXPORT int dxruby_shader_set_texture_rt(dxruby::ShaderCore* core, const char* name, dxruby::RenderTarget* rt) {
    if (!core || core->IsDisposed() || !name) return 0;
    int idx = core->FindParam(name);
    if (idx < 0 || core->decls[idx].type != dxruby::SHADER_PARAM_TEXTURE) return 0;
    if (!rt || rt->IsDisposed()) return 0;
    core->states[idx].kind = dxruby::SHADER_VAL_TEXTURE;
    core->states[idx].tex = rt;
    core->states[idx].tex_is_rt = 1;
    return 1;
}

DXRUBY_EXPORT void dxruby_window_draw_shader_image(int x, int y, dxruby::Image* image, dxruby::ShaderCore* core, float z) {
    if (!image || !core) return;
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawShader(x, y, image, core, z);
}

DXRUBY_EXPORT void dxruby_window_draw_shader_rt(int x, int y, dxruby::RenderTarget* src, dxruby::ShaderCore* core, float z) {
    if (!src || !core) return;
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawShaderRT(x, y, src, core, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_shader_image(dxruby::RenderTarget* dst, int x, int y,
    dxruby::Image* image, dxruby::ShaderCore* core, float z) {
    if (dst) dst->DrawShader(x, y, image, core, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_shader_rt(dxruby::RenderTarget* dst, int x, int y,
    dxruby::RenderTarget* src, dxruby::ShaderCore* core, float z) {
    if (dst) dst->DrawShaderRT(x, y, src, core, z);
}

DXRUBY_EXPORT void dxruby_window_draw_shader_ex_image(int x, int y, dxruby::Image* image,
    dxruby::ShaderCore* core, float angle, float sx, float sy, float cx, float cy,
    int alpha, int blend, uint32_t color, float z) {
    if (!image || !core) return;
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawShaderEx(x, y, image, core, angle, sx, sy, cx, cy, alpha, blend, color, z);
}

DXRUBY_EXPORT void dxruby_window_draw_shader_ex_rt(int x, int y, dxruby::RenderTarget* src,
    dxruby::ShaderCore* core, float angle, float sx, float sy, float cx, float cy,
    int alpha, int blend, uint32_t color, float z) {
    if (!src || !core) return;
    if (dxruby::RenderTarget* rt = dxruby::Window::Instance().GetRenderTarget())
        rt->DrawShaderRTEx(x, y, src, core, angle, sx, sy, cx, cy, alpha, blend, color, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_shader_ex_image(dxruby::RenderTarget* dst, int x, int y,
    dxruby::Image* image, dxruby::ShaderCore* core, float angle, float sx, float sy, float cx, float cy,
    int alpha, int blend, uint32_t color, float z) {
    if (dst) dst->DrawShaderEx(x, y, image, core, angle, sx, sy, cx, cy, alpha, blend, color, z);
}

DXRUBY_EXPORT void dxruby_rendertarget_draw_shader_ex_rt(dxruby::RenderTarget* dst, int x, int y,
    dxruby::RenderTarget* src, dxruby::ShaderCore* core, float angle, float sx, float sy, float cx, float cy,
    int alpha, int blend, uint32_t color, float z) {
    if (dst) dst->DrawShaderRTEx(x, y, src, core, angle, sx, sy, cx, cy, alpha, blend, color, z);
}

} // extern "C"
