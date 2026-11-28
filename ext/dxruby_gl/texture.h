#ifndef DXRUBY_GL_TEXTURE_H_
#define DXRUBY_GL_TEXTURE_H_

#include "common.h"

namespace dxruby {

// OpenGL texture wrapper
// Image textures are CPU-owned: pixels is the master copy (RGBA, row 0 = image top),
// VRAM is a lazy copy synced via EnsureUploaded() when dirty.
// RenderTarget textures are GPU-owned: pixels stays empty, dirty is unused.
struct Texture {
    unsigned int gl_id;    // OpenGL texture ID
    int width;             // Actual texture width (may be power-of-2 padded)
    int height;            // Actual texture height
    int refcount;
    bool render_target;            // true: GPU-owned (FBO), no CPU mirror
    std::vector<uint8_t> pixels;   // CPU mirror for Image textures (w*h*4 RGBA)
    bool dirty;                    // true: pixels newer than VRAM, needs upload

    Texture();
    ~Texture();

    void Release();
    bool Create(int w, int h, bool render_target = false);
    bool CreateFromData(int w, int h, const uint8_t* data, int data_width, int data_height, int channels = 4);

    void MarkDirty() { if (!render_target) dirty = true; }
    // Upload pixels to VRAM if dirty. Requires current GL context.
    // Returns true if VRAM is now in sync (or nothing to do).
    bool EnsureUploaded();
    // Apply DXRuby filter modes (common.h FilterMode) to a GL texture.
    // FILTER_NONE(0)/FILTER_POINT(1) -> GL_NEAREST, others -> GL_LINEAR
    // (FILTER_GAUSSIANQUAD has no mipmap-less GL equivalent; falls back to LINEAR).
    // Requires current GL context.
    static void ApplyFilter(unsigned int tex_id, int minfilter, int magfilter);
    // Direct access to the CPU mirror (Image textures only)
    uint8_t* PixelData() { return pixels.data(); }
    const uint8_t* PixelData() const { return pixels.data(); }
    bool HasMirror() const { return !render_target && !pixels.empty(); }
};

} // namespace dxruby

#endif // DXRUBY_GL_TEXTURE_H_
