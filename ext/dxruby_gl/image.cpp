#include "image.h"
#include "font.h"

// FFI paths are UTF-8: on Windows let stb convert them to UTF-16 and use
// _wfopen (no effect elsewhere). Applies to every stbi_load/stbi_write_*
// caller (Image load/save, Window icon/screenshot).
#define STBI_WINDOWS_UTF8
#define STB_IMAGE_IMPLEMENTATION
#include <stb_image.h>

#define STBIW_WINDOWS_UTF8
#define STB_IMAGE_WRITE_IMPLEMENTATION
#include <stb_image_write.h>

#include <cstdio>

namespace dxruby {

Image::Image()
    : texture(nullptr)
    , x(0)
    , y(0)
    , width(0)
    , height(0)
    , disposed(false)
{
}

Image::~Image()
{
    if (!disposed) {
        Dispose();
    }
}

void Image::Dispose()
{
    if (texture) {
        texture->refcount--;
        if (texture->refcount == 0) {
            delete texture;
        }
        texture = nullptr;
    }
    disposed = true;
}

// --- Standalone functions ---

Image* Image_Create(int width, int height)
{
    Texture* tex = new Texture();
    if (!tex->Create(width, height, false)) {
        delete tex;
        return nullptr;
    }

    Image* img = new Image();
    img->texture = tex;
    img->x = 0;
    img->y = 0;
    img->width = width;
    img->height = height;

    return img;
}

Image* Image_LoadFromFile(const char* filename)
{
    int w, h, channels;
    uint8_t* data = stbi_load(filename, &w, &h, &channels, 4);
    if (!data) {
        return nullptr;
    }

    // stbi_load with desired_channels=4 always gives RGBA
    Texture* tex = new Texture();
    if (!tex->CreateFromData(w, h, data, w, h, 4)) {
        stbi_image_free(data);
        delete tex;
        return nullptr;
    }

    stbi_image_free(data);

    Image* img = new Image();
    img->texture = tex;
    img->x = 0;
    img->y = 0;
    img->width = w;
    img->height = h;

    return img;
}

bool Image_SaveToFile(Image* image, const char* filename, ImageFormat format)
{
    if (!image || !image->texture || image->disposed) {
        return false;
    }
    if (!image->texture->HasMirror()) {
        return false;
    }

    Texture* tex = image->texture;
    int w = image->width;
    int h = image->height;
    if (w <= 0 || h <= 0) {
        return false;
    }

    // Copy the view region (SliceShared-aware) from the CPU mirror.
    // No GL access and no upload: pure CPU read.
    std::vector<uint8_t> pixels((size_t)w * h * 4);
    const uint8_t* base = tex->PixelData();
    int tex_w = tex->width;
    for (int row = 0; row < h; row++) {
        size_t src = ((size_t)(image->y + row) * tex_w + image->x) * 4;
        memcpy(pixels.data() + (size_t)row * w * 4, base + src, (size_t)w * 4);
    }

    // No Y-flip needed: mirror row 0 = image top, as expected by stb writers.
    int stride = w * 4;
    int result = 0;
    switch (format) {
        case FORMAT_PNG:
            result = stbi_write_png(filename, w, h, 4, pixels.data(), stride);
            break;
        case FORMAT_BMP:
            result = stbi_write_bmp(filename, w, h, 4, pixels.data());
            break;
        case FORMAT_JPG:
            result = stbi_write_jpg(filename, w, h, 4, pixels.data(), 90);
            break;
        default:
            result = stbi_write_png(filename, w, h, 4, pixels.data(), stride);
            break;
    }

    return result != 0;
}

// ============================================================================
// Pixel access - CPU mirror is the master copy (lazy VRAM upload)
// ============================================================================

// Validity check for CPU-side access
static bool ImageCpuValid(const Image* image) {
    return image && image->texture && !image->disposed &&
           image->texture->HasMirror();
}

// Index of view-local (x, y) in the shared texture mirror (RGBA bytes)
static size_t MirrorIndex(const Image* image, int x, int y) {
    return ((size_t)(image->y + y) * image->texture->width +
            (size_t)(image->x + x)) * 4;
}

uint32_t Image_GetPixel(Image* image, int x, int y) {
    if (!ImageCpuValid(image)) return 0;
    if (x < 0 || x >= image->width || y < 0 || y >= image->height) return 0;

    const uint8_t* p = image->texture->PixelData() + MirrorIndex(image, x, y);
    uint8_t r = p[0];
    uint8_t g = p[1];
    uint8_t b = p[2];
    uint8_t a = p[3];
    return ComposeARGB(a, r, g, b);
}

void Image_SetPixel(Image* image, int x, int y, uint32_t color) {
    if (!ImageCpuValid(image)) return;
    if (x < 0 || x >= image->width || y < 0 || y >= image->height) return;

    uint8_t* p = image->texture->PixelData() + MirrorIndex(image, x, y);
    uint8_t pa, pr, pg, pb;
    DecomposeARGB(color, pa, pr, pg, pb);
    p[0] = pr;
    p[1] = pg;
    p[2] = pb;
    p[3] = pa;
    image->texture->MarkDirty();
}

void Image_Fill(Image* image, uint32_t color) {
    if (!ImageCpuValid(image)) return;

    uint8_t a, r, g, b;
    DecomposeARGB(color, a, r, g, b);

    uint8_t* base = image->texture->PixelData();
    int tex_w = image->texture->width;
    for (int row = 0; row < image->height; row++) {
        uint8_t* dst = base + ((size_t)(image->y + row) * tex_w + image->x) * 4;
        for (int col = 0; col < image->width; col++) {
            dst[col * 4 + 0] = r;
            dst[col * 4 + 1] = g;
            dst[col * 4 + 2] = b;
            dst[col * 4 + 3] = a;
        }
    }
    image->texture->MarkDirty();
}

void Image_Clear(Image* image) {
    Image_Fill(image, 0x00000000);  // Fully transparent
}

// ============================================================================
// Drawing on Image (CPU-side pixel operations)
// ============================================================================

// Helper: set view-local pixel directly in the shared CPU mirror (clipped)
static void SetPixelInMirror(Image* image, int x, int y, uint32_t color) {
    if (x < 0 || x >= image->width || y < 0 || y >= image->height) return;
    uint8_t* p = image->texture->PixelData() + MirrorIndex(image, x, y);
    uint8_t pa, pr, pg, pb;
    DecomposeARGB(color, pa, pr, pg, pb);
    p[0] = pr;
    p[1] = pg;
    p[2] = pb;
    p[3] = pa;
}

// Bresenham line algorithm (CPU mirror only, single dirty mark)
void Image_DrawLine(Image* image, int x1, int y1, int x2, int y2, uint32_t color) {
    if (!ImageCpuValid(image)) return;

    int dx = abs(x2 - x1), dy = abs(y2 - y1);
    int sx = x1 < x2 ? 1 : -1, sy = y1 < y2 ? 1 : -1;
    int err = dx - dy;

    while (true) {
        SetPixelInMirror(image, x1, y1, color);
        if (x1 == x2 && y1 == y2) break;
        int e2 = 2 * err;
        if (e2 > -dy) { err -= dy; x1 += sx; }
        if (e2 < dx) { err += dx; y1 += sy; }
    }

    image->texture->MarkDirty();
}

void Image_DrawBox(Image* image, int x1, int y1, int x2, int y2, uint32_t color) {
    Image_DrawLine(image, x1, y1, x2, y1, color);
    Image_DrawLine(image, x2, y1, x2, y2, color);
    Image_DrawLine(image, x2, y2, x1, y2, color);
    Image_DrawLine(image, x1, y2, x1, y1, color);
}

void Image_DrawBoxFill(Image* image, int x1, int y1, int x2, int y2, uint32_t color) {
    if (!ImageCpuValid(image)) return;

    // Normalize coordinates
    if (x1 > x2) std::swap(x1, x2);
    if (y1 > y2) std::swap(y1, y2);

    for (int y = y1; y <= y2; y++) {
        for (int x = x1; x <= x2; x++) {
            SetPixelInMirror(image, x, y, color);
        }
    }

    image->texture->MarkDirty();
}

// Midpoint circle algorithm
void Image_DrawCircle(Image* image, int cx, int cy, int r, uint32_t color) {
    if (!ImageCpuValid(image) || r <= 0) return;

    int x = r, y = 0, err = 1 - r;
    while (x >= y) {
        SetPixelInMirror(image, cx + x, cy + y, color);
        SetPixelInMirror(image, cx - x, cy + y, color);
        SetPixelInMirror(image, cx + x, cy - y, color);
        SetPixelInMirror(image, cx - x, cy - y, color);
        SetPixelInMirror(image, cx + y, cy + x, color);
        SetPixelInMirror(image, cx - y, cy + x, color);
        SetPixelInMirror(image, cx + y, cy - x, color);
        SetPixelInMirror(image, cx - y, cy - x, color);
        y++;
        if (err < 0) {
            err += 2 * y + 1;
        } else {
            x--;
            err += 2 * (y - x) + 1;
        }
    }

    image->texture->MarkDirty();
}

void Image_DrawCircleFill(Image* image, int cx, int cy, int r, uint32_t color) {
    if (!ImageCpuValid(image) || r <= 0) return;

    for (int y = -r; y <= r; y++) {
        for (int x = -r; x <= r; x++) {
            if (x * x + y * y <= r * r) {
                SetPixelInMirror(image, cx + x, cy + y, color);
            }
        }
    }

    image->texture->MarkDirty();
}

// ============================================================================
// Slice - create a sub-image
// ============================================================================

Image* Image_Slice(Image* image, int x, int y, int width, int height) {
    if (!ImageCpuValid(image)) return nullptr;
    if (width <= 0 || height <= 0) return nullptr;

    // Create new image (CPU mirror zeroed, dirty=true) and copy the region.
    Image* result = Image_Create(width, height);
    if (!result) return nullptr;

    const uint8_t* src_base = image->texture->PixelData();
    uint8_t* dst_base = result->texture->PixelData();
    int src_tex_w = image->texture->width;
    for (int row = 0; row < height; row++) {
        size_t src = ((size_t)(image->y + y + row) * src_tex_w + (image->x + x)) * 4;
        memcpy(dst_base + (size_t)row * width * 4, src_base + src, (size_t)width * 4);
    }
    result->texture->MarkDirty();
    return result;
}

Image* Image_SliceShared(Image* image, int x, int y, int width, int height) {
    if (!image || !image->texture || image->disposed) return nullptr;
    if (x < 0 || y < 0 || width <= 0 || height <= 0) return nullptr;
    if (x + width > image->width || y + height > image->height) return nullptr;

    Image* result = new Image();
    result->texture = image->texture;
    result->texture->refcount++;
    result->x = image->x + x;
    result->y = image->y + y;
    result->width = width;
    result->height = height;
    result->disposed = false;
    return result;
}

Image* Image_Dup(Image* image) {
    if (!image || !image->texture || image->disposed) return nullptr;
    return Image_Slice(image, 0, 0, image->width, image->height);
}

Image* Image_CreateFromArray(int width, int height, const uint32_t* colors) {
    if (width <= 0 || height <= 0 || !colors) return nullptr;
    Image* img = Image_Create(width, height);
    if (!img) return nullptr;
    uint8_t* dst = img->texture->PixelData();
    for (int i = 0; i < width * height; i++) {
        uint32_t c = colors[i];
        uint8_t pa, pr, pg, pb;
        DecomposeARGB(c, pa, pr, pg, pb);
        dst[i * 4 + 0] = pr;  // R
        dst[i * 4 + 1] = pg;  // G
        dst[i * 4 + 2] = pb;  // B
        dst[i * 4 + 3] = pa;  // A
    }
    img->texture->MarkDirty();
    return img;
}

Image* Image_LoadFromMemory(const uint8_t* data, size_t len) {
    if (!data || len == 0) return nullptr;
    int w, h, channels;
    uint8_t* px = stbi_load_from_memory(data, (int)len, &w, &h, &channels, 4);
    if (!px) return nullptr;
    Texture* tex = new Texture();
    if (!tex->CreateFromData(w, h, px, w, h, 4)) {
        stbi_image_free(px);
        delete tex;
        return nullptr;
    }
    stbi_image_free(px);
    Image* img = new Image();
    img->texture = tex;
    img->x = 0;
    img->y = 0;
    img->width = w;
    img->height = h;
    return img;
}

// ============================================================================
// Draw another image onto this image (CPU-side blit)
// ============================================================================

void Image_DrawImage(Image* dst, int dx, int dy, Image* src) {
    if (!dst || !src) return;
    Image_DrawImageRect(dst, dx, dy, src, 0, 0, src->width, src->height);
}

// Shared blit helpers (behavior-preserving extraction for
// Image_CopyRect / Image_DrawImageRect, which share clipping +
// source-snapshot logic and differ only in the final store).
struct ClippedBlit {
    int x, y, x1, y1, width, height;
};

// Ported from DXRuby Image_copyRect / Image_draw clipping. Returns false
// when nothing remains to blit.
static bool ClipBlitArgs(int dx, int dy, int sx, int sy, int w, int h,
                         int dst_w, int dst_h, int src_w, int src_h,
                         ClippedBlit* out) {
    int x = dx, y = dy, x1 = sx, y1 = sy, width = w, height = h;
    if (x < 0) { x1 -= x; width += x; x = 0; }
    if (y < 0) { y1 -= y; height += y; y = 0; }
    if (x1 < 0) { x -= x1; width += x1; x1 = 0; }
    if (y1 < 0) { y -= y1; height += y1; y1 = 0; }
    if (x + width > dst_w) width -= (x + width - dst_w);
    if (y + height > dst_h) height -= (y + height - dst_h);
    if (x1 + width > src_w) width -= (x1 + width - src_w);
    if (y1 + height > src_h) height -= (y1 + height - src_h);
    if (x >= dst_w || y >= dst_h ||
        x1 >= src_w || y1 >= src_h ||
        width <= 0 || height <= 0) return false;
    out->x = x;
    out->y = y;
    out->x1 = x1;
    out->y1 = y1;
    out->width = width;
    out->height = height;
    return true;
}

// Snapshot the source region so overlapping copies on a shared texture
// behave deterministically.
static void SnapshotSrcRegion(Image* src, int sx, int sy, int w, int h,
                              std::vector<uint8_t>* out) {
    out->resize((size_t)w * h * 4);
    const uint8_t* src_base = src->texture->PixelData();
    int src_tex_w = src->texture->width;
    for (int row = 0; row < h; row++) {
        size_t s = ((size_t)(src->y + sy + row) * src_tex_w + (src->x + sx)) * 4;
        memcpy(out->data() + (size_t)row * w * 4, src_base + s, (size_t)w * 4);
    }
}

void Image_CopyRect(Image* dst, int dx, int dy, Image* src,
                    int sx, int sy, int w, int h) {
    if (!dst || !dst->texture || dst->disposed) return;
    if (!src || !src->texture || src->disposed) return;
    if (dst == src) return;
    if (w <= 0 || h <= 0) return;

    ClippedBlit c;
    if (!ClipBlitArgs(dx, dy, sx, sy, w, h,
                      dst->width, dst->height, src->width, src->height, &c))
        return;

    if (!ImageCpuValid(src) || !ImageCpuValid(dst)) return;

    std::vector<uint8_t> src_pixels;
    SnapshotSrcRegion(src, c.x1, c.y1, c.width, c.height, &src_pixels);

    {
        uint8_t* dst_base = dst->texture->PixelData();
        int dst_tex_w = dst->texture->width;
        for (int row = 0; row < c.height; row++) {
            size_t d = ((size_t)(dst->y + c.y + row) * dst_tex_w + (dst->x + c.x)) * 4;
            memcpy(dst_base + d, src_pixels.data() + (size_t)row * c.width * 4, (size_t)c.width * 4);
        }
    }

    dst->texture->MarkDirty();
}

void Image_DrawImageRect(Image* dst, int dx, int dy, Image* src,
                         int sx, int sy, int w, int h) {
    if (!dst || !dst->texture || dst->disposed) return;
    if (!src || !src->texture || src->disposed) return;
    if (dst == src) return;
    if (w <= 0 || h <= 0) return;

    ClippedBlit c;
    if (!ClipBlitArgs(dx, dy, sx, sy, w, h,
                      dst->width, dst->height, src->width, src->height, &c))
        return;

    if (!ImageCpuValid(src) || !ImageCpuValid(dst)) return;

    std::vector<uint8_t> src_pixels;
    SnapshotSrcRegion(src, c.x1, c.y1, c.width, c.height, &src_pixels);

    uint8_t* dst_base = dst->texture->PixelData();
    int dst_tex_w = dst->texture->width;

    // Alpha-blended blit (DXRuby compatible)
    for (int sy2 = 0; sy2 < c.height; sy2++) {
        for (int sx2 = 0; sx2 < c.width; sx2++) {
            int src_idx = (sy2 * c.width + sx2) * 4;
            size_t dst_idx = ((size_t)(dst->y + c.y + sy2) * dst_tex_w + (dst->x + c.x + sx2)) * 4;

            uint8_t sa = src_pixels[src_idx + 3];
            if (sa == 0) continue;

            if (sa == 255) {
                dst_base[dst_idx + 0] = src_pixels[src_idx + 0];
                dst_base[dst_idx + 1] = src_pixels[src_idx + 1];
                dst_base[dst_idx + 2] = src_pixels[src_idx + 2];
                dst_base[dst_idx + 3] = src_pixels[src_idx + 3];
            } else {
                uint8_t sr = src_pixels[src_idx + 0];
                uint8_t sg = src_pixels[src_idx + 1];
                uint8_t sb = src_pixels[src_idx + 2];
                uint8_t dr = dst_base[dst_idx + 0];
                uint8_t dg = dst_base[dst_idx + 1];
                uint8_t db = dst_base[dst_idx + 2];
                uint8_t da = dst_base[dst_idx + 3];
                int alpha = (255 - sa) * da + sa * 255;
                if (alpha == 0) {
                    dst_base[dst_idx + 0] = 0;
                    dst_base[dst_idx + 1] = 0;
                    dst_base[dst_idx + 2] = 0;
                    dst_base[dst_idx + 3] = 0;
                } else {
                    dst_base[dst_idx + 0] = (uint8_t)(((int)sa * sr * 255 + (int)da * dr * (255 - sa)) / alpha);
                    dst_base[dst_idx + 1] = (uint8_t)(((int)sa * sg * 255 + (int)da * dg * (255 - sa)) / alpha);
                    dst_base[dst_idx + 2] = (uint8_t)(((int)sa * sb * 255 + (int)da * db * (255 - sa)) / alpha);
                    dst_base[dst_idx + 3] = (uint8_t)(alpha / 255);
                }
            }
        }
    }

    dst->texture->MarkDirty();
}

void Image_SetColorKey(Image* image, uint32_t rgb) {
    if (!ImageCpuValid(image)) return;
    uint8_t ta, tr, tg, tb;
    DecomposeARGB(rgb, ta, tr, tg, tb);
    (void)ta;

    uint8_t* base = image->texture->PixelData();
    int tex_w = image->texture->width;
    for (int row = 0; row < image->height; row++) {
        uint8_t* dst = base + ((size_t)(image->y + row) * tex_w + image->x) * 4;
        for (int col = 0; col < image->width; col++) {
            if (dst[col * 4 + 0] == tr &&
                dst[col * 4 + 1] == tg &&
                dst[col * 4 + 2] == tb) {
                dst[col * 4 + 3] = 0;
            }
        }
    }
    image->texture->MarkDirty();
}

// --- HLS (ported from DXRuby image.c) ---
static void ImgRGBToHSB(uint32_t rgb, int* hue, int* saturation, int* brightness) {
    uint8_t ra, rr, rg, rb;
    DecomposeARGB(rgb, ra, rr, rg, rb);
    (void)ra;
    float r = rr * kByteToFloatScale;
    float g = rg * kByteToFloatScale;
    float b = rb * kByteToFloatScale;
    float cmax = std::max(r, std::max(g, b));
    float cmin = std::min(r, std::min(g, b));
    float sum = cmax + cmin;
    float dif = cmax - cmin;
    float l = sum / 2.0f;
    float h = 0, s = 0;
    if (dif != 0.0f) {
        if (l <= 0.5f) s = dif / sum;
        else s = dif / (2.0f - sum);
        if (r == cmax) h = (g - b) / dif;
        if (g == cmax) h = 2.0f + (b - r) / dif;
        if (b == cmax) h = 4.0f + (r - g) / dif;
        h = h * 60.0f;
        if (h < 0.0f) h += 360.0f;
    }
    *hue = (int)h;
    *saturation = (int)(s * 100);
    *brightness = (int)(l * 100);
}

static int ImgHToRGB(float cmin, float cmax, int hue) {
    int h = hue % 360;
    if (h < 0) h += 360;
    if (h < 60) return (int)((cmin + (cmax - cmin) * h / 60) * 255);
    else if (h < 180) return (int)(cmax * 255);
    else if (h < 240) return (int)((cmin + (cmax - cmin) * (240 - h) / 60) * 255);
    else return (int)(cmin * 255);
}

static int ImgHSBToRGB(int hue, int saturation, int brightness) {
    float s = saturation / 100.0f;
    float l = brightness / 100.0f;
    int h = hue % 360;
    if (h < 0) h += 360;
    if (l < 0.0f) l = 0.0f;
    if (l > 1.0f) l = 1.0f;
    if (s < 0.0f) s = 0.0f;
    if (s > 1.0f) s = 1.0f;
    float cmin, cmax;
    if (l <= 0.5f) { cmin = l * (1.0f - s); cmax = 2.0f * l - cmin; }
    else { cmax = l * (1.0f - s) + s; cmin = 2.0f * l - cmax; }
    return (ImgHToRGB(cmin, cmax, h + 120) << 16) |
           (ImgHToRGB(cmin, cmax, h) << 8) |
           ImgHToRGB(cmin, cmax, h - 120);
}

Image* Image_ChangeHLS(Image* image, int dhue, int dlum, int dsat) {
    if (!ImageCpuValid(image)) return nullptr;
    Image* dst = Image_Dup(image);
    if (!dst) return nullptr;
    uint8_t* base = dst->texture->PixelData();
    int tex_w = dst->texture->width;
    for (int row = 0; row < dst->height; row++) {
        for (int col = 0; col < dst->width; col++) {
            uint8_t* p = base + ((size_t)(dst->y + row) * tex_w + (dst->x + col)) * 4;
            if (p[3] == 0) continue;
            uint32_t rgb = ((uint32_t)p[0] << 16) | ((uint32_t)p[1] << 8) | (uint32_t)p[2];
            int hue, sat, lum;
            ImgRGBToHSB(rgb, &hue, &sat, &lum);
            int colr = ImgHSBToRGB(hue + dhue, sat + dsat, lum + dlum);
            uint8_t ha, hr, hg, hb;
            DecomposeARGB(static_cast<uint32_t>(colr), ha, hr, hg, hb);
            p[0] = hr;
            p[1] = hg;
            p[2] = hb;
        }
    }
    dst->texture->MarkDirty();
    return dst;
}

Image* Image_Flush(Image* image, uint32_t color, bool is_argb) {
    if (!ImageCpuValid(image)) return nullptr;
    Image* dst = Image_Dup(image);
    if (!dst) return nullptr;
    uint8_t ca, cr, cg, cb;
    DecomposeARGB(color, ca, cr, cg, cb);
    uint8_t* base = dst->texture->PixelData();
    int tex_w = dst->texture->width;
    for (int row = 0; row < dst->height; row++) {
        for (int col = 0; col < dst->width; col++) {
            uint8_t* p = base + ((size_t)(dst->y + row) * tex_w + (dst->x + col)) * 4;
            if (p[3] == 0) continue;
            if (is_argb) {
                p[0] = cr;
                p[1] = cg;
                p[2] = cb;
                p[3] = ca;
            } else {
                p[0] = cr;
                p[1] = cg;
                p[2] = cb;
            }
        }
    }
    dst->texture->MarkDirty();
    return dst;
}

// ============================================================================
// Draw font text onto image (CPU-side)
// ============================================================================

// Helper: decode one UTF-8 codepoint
static int img_utf8_decode(const char* text, uint32_t* out_codepoint) {
    const uint8_t* p = reinterpret_cast<const uint8_t*>(text);
    uint32_t cp = 0;
    int bytes = 0;

    if (p[0] == 0) { *out_codepoint = 0; return 0; }
    if ((p[0] & 0x80) == 0x00) { cp = p[0]; bytes = 1; }
    else if ((p[0] & 0xE0) == 0xC0) { cp = (p[0] & 0x1F) << 6; cp |= (p[1] & 0x3F); bytes = 2; }
    else if ((p[0] & 0xF0) == 0xE0) { cp = (p[0] & 0x0F) << 12; cp |= (p[1] & 0x3F) << 6; cp |= (p[2] & 0x3F); bytes = 3; }
    else if ((p[0] & 0xF8) == 0xF0) { cp = (p[0] & 0x07) << 18; cp |= (p[1] & 0x3F) << 12; cp |= (p[2] & 0x3F) << 6; cp |= (p[3] & 0x3F); bytes = 4; }
    else { cp = p[0]; bytes = 1; }

    *out_codepoint = cp;
    return bytes;
}

void Image_DrawFont(Image* image, int x, int y, Font* font, const char* text, uint32_t color) {
    if (!ImageCpuValid(image)) return;
    if (!font || font->IsDisposed()) return;

    uint8_t* dst_base = image->texture->PixelData();
    int dst_tex_w = image->texture->width;

    // Decompose color
    uint8_t ca, cr, cg, cb;
    DecomposeARGB(color, ca, cr, cg, cb);
    float alpha_f = ca * kByteToFloatScale;

    // Iterate through UTF-8 text
    int cursor_x = x;
    const char* p = text;

    while (*p != '\0') {
        uint32_t codepoint;
        int bytes = img_utf8_decode(p, &codepoint);
        if (bytes == 0) break;
        p += bytes;

        // DXRuby parity: newlines are ignored (see GetWidthUTF8).
        // Otherwise stb_truetype renders the .notdef box (tofu).
        if (codepoint == '\r' || codepoint == '\n') continue;

        const Font::GlyphInfo* glyph = font->GetGlyph(codepoint, true);
        if (!glyph || glyph->width <= 0 || glyph->height <= 0) {
            cursor_x += glyph ? glyph->advance_x : 0;
            continue;
        }

        // Render glyph bitmap onto destination pixels
        // y はテキストの「上端」位置。glyph->offset_y はベースラインからの相対値（負の値が多い）。
        // ascender を加算してベースラインに変換する。
        int draw_x = cursor_x + glyph->offset_x;
        int draw_y = y + glyph->offset_y + font->GetAscender();

        for (int gy = 0; gy < glyph->height; gy++) {
            for (int gx = 0; gx < glyph->width; gx++) {
                int ddx = draw_x + gx;
                int ddy = draw_y + gy;
                if (ddx < 0 || ddx >= image->width || ddy < 0 || ddy >= image->height) continue;

                uint8_t glyph_alpha = glyph->bitmap[gy * glyph->width + gx];
                if (glyph_alpha == 0) continue;

                float ga = (glyph_alpha / 255.0f) * alpha_f;
                size_t dst_idx = ((size_t)(image->y + ddy) * dst_tex_w + (image->x + ddx)) * 4;

                if (ga >= 1.0f) {
                    dst_base[dst_idx + 0] = cr;
                    dst_base[dst_idx + 1] = cg;
                    dst_base[dst_idx + 2] = cb;
                    dst_base[dst_idx + 3] = ca;
                } else {
                    float inv = 1.0f - ga;
                    dst_base[dst_idx + 0] = (uint8_t)(cr * ga + dst_base[dst_idx + 0] * inv);
                    dst_base[dst_idx + 1] = (uint8_t)(cg * ga + dst_base[dst_idx + 1] * inv);
                    dst_base[dst_idx + 2] = (uint8_t)(cb * ga + dst_base[dst_idx + 2] * inv);
                    dst_base[dst_idx + 3] = (uint8_t)(ca * ga + dst_base[dst_idx + 3] * inv);
                }
            }
        }

        cursor_x += glyph->advance_x;
    }

    image->texture->MarkDirty();
}

// ============================================================================
// DrawTriangle / DrawTriangleFill (CPU-side)
// ============================================================================

// Draw triangle outline (3 lines)
void Image_DrawTriangle(Image* image,
                        int x1, int y1, int x2, int y2, int x3, int y3,
                        uint32_t color) {
    Image_DrawLine(image, x1, y1, x2, y2, color);
    Image_DrawLine(image, x2, y2, x3, y3, color);
    Image_DrawLine(image, x3, y3, x1, y1, color);
}

// Draw filled triangle using scanline algorithm
void Image_DrawTriangleFill(Image* image,
                             int x1, int y1, int x2, int y2, int x3, int y3,
                             uint32_t color) {
    if (!ImageCpuValid(image)) return;

    int w = image->width;
    int h = image->height;

    uint8_t* dst_base = image->texture->PixelData();
    int dst_tex_w = image->texture->width;
    int dst_ox = image->x;
    int dst_oy = image->y;

    // Decompose color (ARGB → RGBA bytes for storage)
    uint8_t ca, cr, cg, cb;
    DecomposeARGB(color, ca, cr, cg, cb);

    // Sort vertices by y (ascending)
    struct Pt { int x, y; };
    Pt pts[3] = {{x1,y1},{x2,y2},{x3,y3}};
    if (pts[0].y > pts[1].y) std::swap(pts[0], pts[1]);
    if (pts[1].y > pts[2].y) std::swap(pts[1], pts[2]);
    if (pts[0].y > pts[1].y) std::swap(pts[0], pts[1]);

    // Helper: fill a horizontal span
    auto fill_span = [&](int y, int xl, int xr) {
        if (y < 0 || y >= h) return;
        if (xl > xr) std::swap(xl, xr);
        xl = std::max(xl, 0);
        xr = std::min(xr, w - 1);
        for (int x = xl; x <= xr; x++) {
            size_t idx = ((size_t)(dst_oy + y) * dst_tex_w + (dst_ox + x)) * 4;
            dst_base[idx + 0] = cr;
            dst_base[idx + 1] = cg;
            dst_base[idx + 2] = cb;
            dst_base[idx + 3] = ca;
        }
    };

    // Edge interpolation helper (integer, fixed-point)
    // Returns x for a given y on the edge from (ax,ay)-(bx,by)
    auto edge_x = [](int ax, int ay, int bx, int by, int y) -> int {
        if (ay == by) return ax;
        return ax + (bx - ax) * (y - ay) / (by - ay);
    };

    // Flat-bottom triangle: pts[0] is top, pts[1] and pts[2] share bottom y
    // Flat-top triangle: pts[0] and pts[1] share top y, pts[2] is bottom
    // General: split at middle vertex y into flat-bottom + flat-top

    int y_top = pts[0].y, y_mid = pts[1].y, y_bot = pts[2].y;

    // Top part: y from y_top to y_mid
    for (int y = std::max(y_top, 0); y <= std::min(y_mid, h - 1); y++) {
        int xl = edge_x(pts[0].x, pts[0].y, pts[2].x, pts[2].y, y);
        int xr = edge_x(pts[0].x, pts[0].y, pts[1].x, pts[1].y, y);
        fill_span(y, xl, xr);
    }

    // Bottom part: y from y_mid to y_bot
    for (int y = std::max(y_mid, 0); y <= std::min(y_bot, h - 1); y++) {
        int xl = edge_x(pts[0].x, pts[0].y, pts[2].x, pts[2].y, y);
        int xr = edge_x(pts[1].x, pts[1].y, pts[2].x, pts[2].y, y);
        fill_span(y, xl, xr);
    }

    image->texture->MarkDirty();
}

// ============================================================================
// Perlin noise (ported from DXRuby image.c)
// ============================================================================

static int kPerlinPermutation[256] = {
    151,160,137,91,90,15,131,13,201,95,96,53,194,233,7,225,140,36,103,30,69,142,
    8,99,37,240,21,10,23,190,6,148,247,120,234,75,0,26,197,62,94,252,219,203,117,
    35,11,32,57,177,33,88,237,149,56,87,174,20,125,136,171,168,68,175,74,165,71,
    134,139,48,27,166,77,146,158,231,83,111,229,122,60,211,133,230,220,105,92,41,
    55,46,245,40,244,102,143,54,65,25,63,161,1,216,80,73,209,76,132,187,208,89,
    18,169,200,196,135,130,116,188,159,86,164,100,109,198,173,186,3,64,52,217,226,
    250,124,123,5,202,38,147,118,126,255,82,85,212,207,206,59,227,47,16,58,17,182,
    189,28,42,223,183,170,213,119,248,152,2,44,154,163,70,221,153,101,155,167,43,
    172,9,129,22,39,253,19,98,108,110,79,113,224,232,178,185,112,104,218,246,97,
    228,251,34,242,193,238,210,144,12,191,179,162,241,81,51,145,235,249,14,239,107,
    49,192,214,31,181,199,106,157,184,84,204,176,115,121,50,45,127,4,150,254,138,
    236,205,93,222,114,67,29,24,72,243,141,128,195,78,66,215,61,156,180
};

static int g_perlinp[512];
static bool g_perlin_init = false;

static void PerlinEnsureInit() {
    if (g_perlin_init) return;
    for (int i = 0; i < 256; i++) {
        g_perlinp[i] = g_perlinp[i + 256] = kPerlinPermutation[i];
    }
    g_perlin_init = true;
}

static double PerlinGrad(int hash, double x, double y, double z) {
    switch (hash & 0xF) {
        case 0x0: return  x + y;
        case 0x1: return -x + y;
        case 0x2: return  x - y;
        case 0x3: return -x - y;
        case 0x4: return  x + z;
        case 0x5: return -x + z;
        case 0x6: return  x - z;
        case 0x7: return -x - z;
        case 0x8: return  y + z;
        case 0x9: return -y + z;
        case 0xA: return  y - z;
        case 0xB: return -y - z;
        case 0xC: return  y + x;
        case 0xD: return -y + z;
        case 0xE: return  y - x;
        case 0xF: return -y - z;
        default: return 0;
    }
}

static double PerlinFade(double t) {
    return t * t * t * (t * (t * 6 - 15) + 10);
}

static double PerlinLerp(double a, double b, double x) {
    return a + x * (b - a);
}

static double PerlinRaw(double x, double y, double z,
                        int repeat_x, int repeat_y, int repeat_z) {
    PerlinEnsureInit();
    if (repeat_x <= 0) repeat_x = 256;
    if (repeat_y <= 0) repeat_y = 256;
    if (repeat_z <= 0) repeat_z = 256;
    int xi = ((int)x % repeat_x + repeat_x) % repeat_x;
    int yi = ((int)y % repeat_y + repeat_y) % repeat_y;
    int zi = ((int)z % repeat_z + repeat_z) % repeat_z;
    double xf = x - (int)x;
    double yf = y - (int)y;
    double zf = z - (int)z;
    // Note: original keeps fractional sign for negatives via (int) cast;
    // keep same behavior for compatibility.
    if (x < 0 && xf != 0) { xf += 1.0; xi = (xi - 1 + repeat_x) % repeat_x; }
    if (y < 0 && yf != 0) { yf += 1.0; yi = (yi - 1 + repeat_y) % repeat_y; }
    if (z < 0 && zf != 0) { zf += 1.0; zi = (zi - 1 + repeat_z) % repeat_z; }
    double u = PerlinFade(xf);
    double v = PerlinFade(yf);
    double w = PerlinFade(zf);

    int aaa = g_perlinp[g_perlinp[g_perlinp[xi] + yi] + zi];
    int aba = g_perlinp[g_perlinp[g_perlinp[xi] + (yi + 1) % repeat_y] + zi];
    int aab = g_perlinp[g_perlinp[g_perlinp[xi] + yi] + (zi + 1) % repeat_z];
    int abb = g_perlinp[g_perlinp[g_perlinp[xi] + (yi + 1) % repeat_y] + (zi + 1) % repeat_z];
    int baa = g_perlinp[g_perlinp[g_perlinp[(xi + 1) % repeat_x] + yi] + zi];
    int bba = g_perlinp[g_perlinp[g_perlinp[(xi + 1) % repeat_x] + (yi + 1) % repeat_y] + zi];
    int bab = g_perlinp[g_perlinp[g_perlinp[(xi + 1) % repeat_x] + yi] + (zi + 1) % repeat_z];
    int bbb = g_perlinp[g_perlinp[g_perlinp[(xi + 1) % repeat_x] + (yi + 1) % repeat_y] + (zi + 1) % repeat_z];

    double x1 = PerlinLerp(PerlinGrad(aaa, xf, yf, zf), PerlinGrad(baa, xf - 1, yf, zf), u);
    double x2 = PerlinLerp(PerlinGrad(aba, xf, yf - 1, zf), PerlinGrad(bba, xf - 1, yf - 1, zf), u);
    double y1 = PerlinLerp(x1, x2, v);
    x1 = PerlinLerp(PerlinGrad(aab, xf, yf, zf - 1), PerlinGrad(bab, xf - 1, yf, zf - 1), u);
    x2 = PerlinLerp(PerlinGrad(abb, xf, yf - 1, zf - 1), PerlinGrad(bbb, xf - 1, yf - 1, zf - 1), u);
    double y2 = PerlinLerp(x1, x2, v);
    return (PerlinLerp(y1, y2, w) + 1) / 2;
}

double Image_PerlinNoise(double x, double y, double z,
                         int repeat_x, int repeat_y, int repeat_z) {
    return PerlinRaw(x, y, z, repeat_x, repeat_y, repeat_z);
}

double Image_OctavePerlinNoise(double x, double y, double z, int octaves,
                               double persistence,
                               int repeat_x, int repeat_y, int repeat_z) {
    double total = 0;
    double frequency = 1;
    double amplitude = 1;
    double maxValue = 0;
    for (int i = 0; i < octaves; i++) {
        total += PerlinRaw(x * frequency, y * frequency, z * frequency,
                           repeat_x, repeat_y, repeat_z) * amplitude;
        maxValue += amplitude;
        amplitude *= persistence;
        frequency *= 2;
    }
    if (maxValue == 0) return 0;
    return total / maxValue;
}

double Image_CustomPerlinNoise(double x, double y, double z,
                               const double* freq_amp, int count,
                               int repeat_x, int repeat_y, int repeat_z) {
    double total = 0;
    double maxValue = 0;
    for (int i = 0; i < count; i++) {
        double frequency = freq_amp[i * 2 + 0];
        double amplitude = freq_amp[i * 2 + 1];
        total += PerlinRaw(x * frequency, y * frequency, z * frequency,
                           repeat_x, repeat_y, repeat_z) * amplitude;
        maxValue += amplitude;
    }
    if (maxValue == 0) return 0;
    return total / maxValue;
}

void Image_PerlinSeed(int seed) {
    srand(seed);
    for (int i = 0; i < 256; i++) {
        int v = rand() % 256;
        g_perlinp[i] = g_perlinp[i + 256] = v;
    }
    g_perlin_init = true;
}

} // namespace dxruby
