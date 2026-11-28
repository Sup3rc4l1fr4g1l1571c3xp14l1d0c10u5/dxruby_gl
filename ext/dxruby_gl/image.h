#ifndef DXRUBY_GL_IMAGE_H_
#define DXRUBY_GL_IMAGE_H_

#include "common.h"
#include "texture.h"

namespace dxruby {

// Forward declarations
class Font;

// Image object - represents a drawable image region
struct Image : LiveCounted<kLiveImage> {
    Texture* texture;
    int x;       // x offset in texture
    int y;       // y offset in texture
    int width;   // image width
    int height;  // image height
    bool disposed;

    Image();
    ~Image();

    void Dispose();
    bool IsDisposed() const { return disposed; }
};

// Standalone Image functions
Image* Image_Create(int width, int height);
Image* Image_LoadFromFile(const char* filename);
bool Image_SaveToFile(Image* image, const char* filename, ImageFormat format);

// Pixel access
uint32_t Image_GetPixel(Image* image, int x, int y);
void Image_SetPixel(Image* image, int x, int y, uint32_t color);
void Image_Fill(Image* image, uint32_t color);
void Image_Clear(Image* image);

// Drawing on Image (CPU-side pixel operations)
void Image_DrawLine(Image* image, int x1, int y1, int x2, int y2, uint32_t color);
void Image_DrawBox(Image* image, int x1, int y1, int x2, int y2, uint32_t color);
void Image_DrawBoxFill(Image* image, int x1, int y1, int x2, int y2, uint32_t color);
void Image_DrawCircle(Image* image, int cx, int cy, int r, uint32_t color);
void Image_DrawCircleFill(Image* image, int cx, int cy, int r, uint32_t color);
void Image_DrawTriangle(Image* image, int x1, int y1, int x2, int y2, int x3, int y3, uint32_t color);
void Image_DrawTriangleFill(Image* image, int x1, int y1, int x2, int y2, int x3, int y3, uint32_t color);

// Slice (create sub-image)
Image* Image_Slice(Image* image, int x, int y, int width, int height);
// Slice shared view (no pixel copy, shares texture with offset)
Image* Image_SliceShared(Image* image, int x, int y, int width, int height);
// Deep copy
Image* Image_Dup(Image* image);

// Draw another image onto this image
void Image_DrawImage(Image* dst, int dx, int dy, Image* src);
void Image_CopyRect(Image* dst, int dx, int dy, Image* src,
                    int sx, int sy, int w, int h);
void Image_DrawImageRect(Image* dst, int dx, int dy, Image* src,
                         int sx, int sy, int w, int h);

// Create from ARGB pixel array (array of 0xAARRGGBB, size w*h)
Image* Image_CreateFromArray(int width, int height, const uint32_t* colors);
// Load from memory buffer (e.g. PNG/JPG bytes)
Image* Image_LoadFromMemory(const uint8_t* data, size_t len);

// Color key / HLS / flush
void Image_SetColorKey(Image* image, uint32_t rgb);
Image* Image_ChangeHLS(Image* image, int dhue, int dlum, int dsat);
Image* Image_Flush(Image* image, uint32_t color, bool is_argb);

// Perlin noise (DXRuby compatible)
double Image_PerlinNoise(double x, double y, double z,
                         int repeat_x, int repeat_y, int repeat_z);
double Image_OctavePerlinNoise(double x, double y, double z, int octaves,
                               double persistence,
                               int repeat_x, int repeat_y, int repeat_z);
double Image_CustomPerlinNoise(double x, double y, double z,
                               const double* freq_amp, int count,
                               int repeat_x, int repeat_y, int repeat_z);
void Image_PerlinSeed(int seed);

// Draw font text onto image (CPU-side)
void Image_DrawFont(Image* image, int x, int y, Font* font, const char* text, uint32_t color);

} // namespace dxruby

#endif // DXRUBY_GL_IMAGE_H_
