#ifndef DXRUBY_GL_RENDERTARGET_H_
#define DXRUBY_GL_RENDERTARGET_H_

#include "common.h"
#include "texture.h"

namespace dxruby {

// Forward declarations
struct Picture;
class Font;
struct Image;
struct ShaderCore;

// Picture list entry for deferred rendering
struct PictureListEntry {
    float z;
    Picture* picture;
};

// RenderTarget - offscreen rendering surface with deferred draw list
struct RenderTarget : LiveCounted<kLiveRenderTarget> {
    Texture* texture;
    unsigned int fbo;        // Framebuffer Object ID
    int x;
    int y;
    int width;
    int height;
    bool disposed;

    // Deferred rendering picture list
    std::vector<PictureListEntry> picture_list;
    std::vector<uint8_t> picture_data;  // Contiguous storage for Picture structs

    int minfilter;
    int magfilter;

    // Background clear color
    Color bgcolor;

    int clearflag;
    int ox;  // View offset X
    int oy;  // View offset Y

    // discard/decide support (DXRuby parity): save/restore point of picture list
    size_t decide_picture_count;
    size_t decide_data_size;

    RenderTarget();
    ~RenderTarget();

    void Dispose();
    bool IsDisposed() const { return disposed; }
    bool Create(int w, int h);

    // Deferred rendering
    void* AllocPictureData(size_t size);
    void AddPicture(Picture* pic, float z);
    void ClearPictures();
    void Discard();
    void Decide();
    void SortPictures();
    void Render(unsigned int target_fbo = 0);
    // High-DPI screen render: viewport = physical fb pixels, projection = logical w/h.
    void RenderScreen(unsigned int target_fbo, int fbw, int fbh);
    void Clear();
    void Resize(int new_width, int new_height);
    void SetBgColor(uint8_t a, uint8_t r, uint8_t g, uint8_t b);
    Color GetBgColor() const { return bgcolor; }
    int GetMinFilter() const { return minfilter; }
    void SetMinFilter(int f) { minfilter = f; }
    int GetMagFilter() const { return magfilter; }
    void SetMagFilter(int f) { magfilter = f; }
    int GetOx() const { return ox; }
    void SetOx(int v) { ox = v; }
    int GetOy() const { return oy; }
    void SetOy(int v) { oy = v; }

    // Draw primitives (add to picture list)
    void DrawPixel(int x, int y, uint32_t color, float z = 0.0f);
    void DrawLine(int x1, int y1, int x2, int y2, uint32_t color, float z = 0.0f);
    void DrawBox(int x1, int y1, int x2, int y2, uint32_t color, float z = 0.0f);
    void DrawBoxFill(int x1, int y1, int x2, int y2, uint32_t color, float z = 0.0f);
    void DrawCircle(int cx, int cy, int r, uint32_t color, float z = 0.0f);
    void DrawCircleFill(int cx, int cy, int r, uint32_t color, float z = 0.0f);
    void DrawImage(int x, int y, Image* image, float z = 0.0f, int alpha = 255, int blend = 0);
    void DrawImageAlpha(int x, int y, Image* image, int alpha, float z = 0.0f);
    void DrawImageAdd(int x, int y, Image* image, float z = 0.0f);
    void DrawImageSub(int x, int y, Image* image, float z = 0.0f);
    void DrawImageScale(int x, int y, Image* image, float sx, float sy, float cx = -1, float cy = -1, float z = 0.0f);
    void DrawImageRot(int x, int y, Image* image, float angle, float cx = -1, float cy = -1, float z = 0.0f);
    void DrawImageEx(int x, int y, Image* image, float angle, float sx, float sy,
                     float cx, float cy, int alpha, int blend, float z = 0.0f,
                     uint32_t color = 0xFFFFFFFF);
    void DrawTile(int base_x, int base_y, int sizex, int sizey,
                  int startx, int starty,
                  Image** mapdata, int mapdata_count,
                  int* map, int map_w, int map_h,
                  float z = 0.0f);

    // Font text rendering
    void DrawFont(int x, int y, Font* font, const char* text, uint32_t color, float z = 0.0f);
    void DrawFontEx(int x, int y, Font* font, const char* text, uint32_t color,
                    int edge_width, uint32_t edge_color, int shadow_flag,
                    int shadow_x, int shadow_y, uint32_t shadow_color, float z = 0.0f);
    void DrawMorph(float x1, float y1, float x2, float y2,
                   float x3, float y3, float x4, float y4,
                   Image* image, int dividex, int dividey,
                   int alpha = 255, int blend = 0, float z = 0.0f);

    // Draw a texture directly (for RenderTarget-to-RenderTarget blitting)
    void DrawTexture(int x, int y, Texture* tex, int tex_w, int tex_h, float z = 0.0f);
    void DrawTextureEx(int x, int y, Texture* tex, int tex_w, int tex_h,
                       float angle, float sx, float sy, float cx, float cy,
                       int alpha, int blend, float z = 0.0f,
                       uint32_t color = 0xFFFFFFFF);
    void DrawMorphTexture(float x1, float y1, float x2, float y2,
                          float x3, float y3, float x4, float y4,
                          RenderTarget* src, int dividex, int dividey,
                          int alpha = 255, int blend = 0, float z = 0.0f);
    // Draw with user GLSL shader (draw_shader; deferred, z-sorted)
    void DrawShader(int x, int y, Image* image, ShaderCore* core, float z = 0.0f);
    void DrawShaderRT(int x, int y, RenderTarget* src, ShaderCore* core, float z = 0.0f);
    // Draw with user GLSL shader + transform (draw_ex with :shader)
    void DrawShaderEx(int x, int y, Image* image, ShaderCore* core,
                      float angle, float sx, float sy, float cx, float cy,
                      int alpha, int blend, uint32_t color, float z = 0.0f);
    void DrawShaderRTEx(int x, int y, RenderTarget* src, ShaderCore* core,
                        float angle, float sx, float sy, float cx, float cy,
                        int alpha, int blend, uint32_t color, float z = 0.0f);
    // Draw another RenderTarget (auto-renders src if it has pending pictures)
    void DrawRenderTarget(int x, int y, RenderTarget* src, float z = 0.0f);
    void DrawRenderTargetEx(int x, int y, RenderTarget* src,
                            float angle, float sx, float sy, float cx, float cy,
                            int alpha, int blend, float z = 0.0f,
                            uint32_t color = 0xFFFFFFFF);

    // Convert to Image (reads pixels from FBO texture)
    Image* ToImage();
};

// Glyph texture cache of the deferred font renderer (render_target.cpp).
// Entries are keyed by Font*, so they must not outlive the font: a freed
// Font's address is reused by later fonts, which would then draw the old
// font's glyphs.
// Drop every entry of font (GL textures are deleted when a context exists).
void GlyphCache_PurgeFont(const Font* font);
// Drop all entries; delete_textures only while the GL context is current.
void GlyphCache_Clear(bool delete_textures);
// Number of cached glyph entries (diagnostics/tests).
int GlyphCache_Size();

} // namespace dxruby

#endif // DXRUBY_GL_RENDERTARGET_H_
