#ifndef DXRUBY_GL_COMMON_H_
#define DXRUBY_GL_COMMON_H_

#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <cmath>
#include <vector>
#include <string>
#include <functional>
#include <memory>
#include <algorithm>

#ifdef _WIN32
  #define DXRUBY_EXPORT __declspec(dllexport)
#else
  #define DXRUBY_EXPORT __attribute__((visibility("default")))
#endif

namespace dxruby {

// Color structure (ARGB, compatible with DXRuby)
struct Color {
    uint8_t a, r, g, b;
    Color() : a(255), r(0), g(0), b(0) {}
    Color(uint8_t a_, uint8_t r_, uint8_t g_, uint8_t b_) : a(a_), r(r_), g(g_), b(b_) {}
    uint32_t ToUint32() const {
        return ((uint32_t)a << 24) | ((uint32_t)r << 16) | ((uint32_t)g << 8) | (uint32_t)b;
    }
    static Color FromUint32(uint32_t c) {
        return Color((c >> 24) & 0xff, (c >> 16) & 0xff, (c >> 8) & 0xff, c & 0xff);
    }
};

// Blend modes (compatible with DXRuby)
enum BlendMode {
    BLEND_DEFAULT = 0,
    BLEND_NONE    = 1,
    BLEND_ADD     = 4,
    BLEND_ADD2    = 5,
    BLEND_SUB     = 6,
    BLEND_SUB2    = 7,
};

// Texture filter modes (D3DTEXTUREFILTERTYPE compatible values)
enum FilterMode {
    FILTER_NONE         = 0,
    FILTER_POINT        = 1,  // D3DTEXF_POINT
    FILTER_LINEAR       = 2,  // D3DTEXF_LINEAR
    FILTER_GAUSSIANQUAD = 7,  // D3DTEXF_GAUSSIANQUAD
};

// Image format constants (compatible with DXRuby)
enum ImageFormat {
    FORMAT_JPEG = 0,
    FORMAT_JPG  = 0,
    FORMAT_PNG  = 1,
    FORMAT_BMP  = 2,
    FORMAT_DDS  = 3,
};

// Byte (0-255) <-> float (0.0-1.0) scale for color channels.
constexpr float kByteToFloatScale = 1.0f / 255.0f;

// Decompose 0xAARRGGBB into bytes. Canonical (a, r, g, b) order.
inline void DecomposeARGB(uint32_t c, uint8_t& a, uint8_t& r, uint8_t& g, uint8_t& b) {
    a = static_cast<uint8_t>((c >> 24) & 0xFF);
    r = static_cast<uint8_t>((c >> 16) & 0xFF);
    g = static_cast<uint8_t>((c >> 8) & 0xFF);
    b = static_cast<uint8_t>(c & 0xFF);
}

// Decompose 0xAARRGGBB into normalized floats. Canonical (a, r, g, b) order.
inline void DecomposeARGBNormalized(uint32_t c, float& a, float& r, float& g, float& b) {
    uint8_t ba, br, bg, bb;
    DecomposeARGB(c, ba, br, bg, bb);
    a = ba * kByteToFloatScale;
    r = br * kByteToFloatScale;
    g = bg * kByteToFloatScale;
    b = bb * kByteToFloatScale;
}

// ---------------------------------------------------------------------------
// Live-object counters (diagnostics for native lifetime / GC release tests).
// Native objects handed to Ruby inherit LiveCounted<K>; the empty base adds
// no storage (empty base optimization), so struct layouts are unchanged.
// Single-threaded by design (all owners live on the GL/main thread).
// ---------------------------------------------------------------------------
enum LiveKind {
    kLiveImage = 0,
    kLiveRenderTarget = 1,
    kLiveFont = 2,
    kLiveSprite = 3,
    kLiveShaderCore = 4,
    kLiveKindCount = 5
};

inline int g_live_counts[kLiveKindCount] = {0, 0, 0, 0, 0};

template <int K>
struct LiveCounted {
    LiveCounted() { ++g_live_counts[K]; }
    LiveCounted(const LiveCounted&) { ++g_live_counts[K]; }
    LiveCounted& operator=(const LiveCounted&) { return *this; }
    ~LiveCounted() { --g_live_counts[K]; }
};

// Compose bytes into 0xAARRGGBB.
inline uint32_t ComposeARGB(uint8_t a, uint8_t r, uint8_t g, uint8_t b) {
    return (static_cast<uint32_t>(a) << 24) |
           (static_cast<uint32_t>(r) << 16) |
           (static_cast<uint32_t>(g) << 8) |
           static_cast<uint32_t>(b);
}

} // namespace dxruby

#endif // DXRUBY_GL_COMMON_H_
