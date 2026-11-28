#include "render_target.h"
#include "renderer.h"
#include "picture.h"
#include "image.h"
#include "font.h"
#include "shader.h"
#include "window.h"
#include <glad/gl.h>
#include <algorithm>
#include <cstring>
#include <unordered_map>

namespace dxruby {

// ============================================================================
// Active destination filter (set by Render/RenderScreen, consumed by Render*).
// OpenGL sampler state lives on the source texture object, so the destination
// RenderTarget's min/mag filter is applied to each source texture at draw time
// (D3D sampler-state equivalent). Shader-driven draws and font glyphs are out
// of scope: shaders use their own sampler_opts, glyphs stay GL_LINEAR.
// ============================================================================
static int s_active_minfilter = FILTER_POINT;
static int s_active_magfilter = FILTER_POINT;

static void ApplyCurrentFilter(unsigned int tex_id) {
    Texture::ApplyFilter(tex_id, s_active_minfilter, s_active_magfilter);
}

// ============================================================================
// Static render functions - called during deferred rendering
// ============================================================================

static void RenderLine(void* data) {
    PictureLine* p = static_cast<PictureLine*>(data);
    Renderer::Instance().DrawLine(p->x1, p->y1, p->x2, p->y2, p->color, p->blendflag);
}

static void RenderBoxFill(void* data) {
    PictureBoxFill* p = static_cast<PictureBoxFill*>(data);
    Renderer::Instance().DrawBoxFill(p->x1, p->y1, p->x2, p->y2, p->color, p->blendflag);
}

static void RenderCircle(void* data) {
    PictureCircle* p = static_cast<PictureCircle*>(data);
    Renderer::Instance().DrawCircle(p->cx, p->cy, p->r, p->color, p->alpha, p->blendflag);
}

static void RenderCircleFill(void* data) {
    PictureCircle* p = static_cast<PictureCircle*>(data);
    Renderer::Instance().DrawCircleFill(p->cx, p->cy, p->r, p->color, p->alpha, p->blendflag);
}

static void RenderDraw(void* data) {
    PictureDraw* p = static_cast<PictureDraw*>(data);
    Image* img = static_cast<Image*>(p->image);
    if (!img || img->IsDisposed()) return;

    Texture* tex = img->texture;
    // Lazy VRAM upload: sync CPU mirror only when actually drawn.
    tex->EnsureUploaded();
    ApplyCurrentFilter(tex->gl_id);
    float tu1 = img->x / (float)tex->width;
    float tv1 = img->y / (float)tex->height;
    float tu2 = (img->x + img->width) / (float)tex->width;
    float tv2 = (img->y + img->height) / (float)tex->height;

    Renderer::Instance().DrawTexturedQuad(tex->gl_id,
        (float)p->x, (float)p->y, (float)img->width, (float)img->height,
        tu1, tv1, tu2, tv2,
        p->alpha, p->blendflag);
}

static void RenderDrawEx(void* data) {
    PictureDrawEx* p = static_cast<PictureDrawEx*>(data);
    Image* img = static_cast<Image*>(p->image);
    if (!img || img->IsDisposed()) return;

    Texture* tex = img->texture;
    // Lazy VRAM upload: sync CPU mirror only when actually drawn.
    tex->EnsureUploaded();
    ApplyCurrentFilter(tex->gl_id);
    float tu1 = img->x / (float)tex->width;
    float tv1 = img->y / (float)tex->height;
    float tu2 = (img->x + img->width) / (float)tex->width;
    float tv2 = (img->y + img->height) / (float)tex->height;

    // DXRuby parity: nil center (-1 sentinel) means image center
    float cx = p->centerx < 0 ? (float)img->width / 2.0f : p->centerx;
    float cy = p->centery < 0 ? (float)img->height / 2.0f : p->centery;

    Renderer::Instance().DrawTexturedQuadEx(tex->gl_id,
        (float)p->x, (float)p->y, (float)img->width, (float)img->height,
        tu1, tv1, tu2, tv2,
        p->angle, p->scalex, p->scaley,
        cx, cy,
        p->alpha, p->blendflag, p->color);
}

static void RenderTile(void* data) {
    PictureTile* p = static_cast<PictureTile*>(data);
    Image** mapdata = static_cast<Image**>(p->mapdata_array);
    int* map = static_cast<int*>(p->map_array);

    // Get tile dimensions from the first image in mapdata
    int tile_w = 32, tile_h = 32;
    for (int i = 0; i < p->mapdata_count; i++) {
        if (mapdata[i] && !mapdata[i]->IsDisposed()) {
            tile_w = mapdata[i]->width;
            tile_h = mapdata[i]->height;
            break;
        }
    }

    // start_x/start_y are pixel scroll offsets
    // Calculate starting tile position in map data
    int start_tile_x = p->startx / tile_w;
    int start_tile_y = p->starty / tile_h;
    int offset_x = p->startx % tile_w;
    int offset_y = p->starty % tile_h;

    // Handle negative scroll offsets
    if (p->startx < 0) {
        start_tile_x = (p->startx - tile_w + 1) / tile_w;
        offset_x = p->startx - start_tile_x * tile_w;
    }
    if (p->starty < 0) {
        start_tile_y = (p->starty - tile_h + 1) / tile_h;
        offset_y = p->starty - start_tile_y * tile_h;
    }

    // size_x/size_y are the number of tiles to draw on screen.
    // When there is a scroll offset, one extra tile is needed to fill the edge.
    int draw_sx = p->sizex + (offset_x > 0 ? 1 : 0);
    int draw_sy = p->sizey + (offset_y > 0 ? 1 : 0);

    for (int sy = 0; sy < draw_sy; sy++) {
        for (int sx = 0; sx < draw_sx; sx++) {
            int my = start_tile_y + sy;
            int mx = start_tile_x + sx;

            // Wrap map coordinates
            if (p->map_w > 0) mx = ((mx % p->map_w) + p->map_w) % p->map_w;
            if (p->map_h > 0) my = ((my % p->map_h) + p->map_h) % p->map_h;

            if (mx < 0 || mx >= p->map_w || my < 0 || my >= p->map_h) continue;

            int idx = map[my * p->map_w + mx];
            if (idx < 0 || idx >= p->mapdata_count) continue;

            Image* img = mapdata[idx];
            if (!img || img->IsDisposed()) continue;

            int draw_x = p->basex + sx * tile_w - offset_x;
            int draw_y = p->basey + sy * tile_h - offset_y;

            Texture* tex = img->texture;
            // Lazy VRAM upload per tile image.
            tex->EnsureUploaded();
            ApplyCurrentFilter(tex->gl_id);
            float tu1 = img->x / (float)tex->width;
            float tv1 = img->y / (float)tex->height;
            float tu2 = (img->x + img->width) / (float)tex->width;
            float tv2 = (img->y + img->height) / (float)tex->height;

            Renderer::Instance().DrawTexturedQuad(tex->gl_id,
                (float)draw_x, (float)draw_y, (float)img->width, (float)img->height,
                tu1, tv1, tu2, tv2,
                p->alpha, p->blendflag);
        }
    }
}

static void RenderMorph(void* data) {
    PictureMorph* p = static_cast<PictureMorph*>(data);
    Image* image = static_cast<Image*>(p->image);
    if (!image || image->IsDisposed()) return;

    Texture* tex = image->texture;
    // Lazy VRAM upload: sync CPU mirror only when actually drawn.
    tex->EnsureUploaded();
    ApplyCurrentFilter(tex->gl_id);
    float tu1 = image->x / (float)tex->width;
    float tv1 = image->y / (float)tex->height;
    float tu2 = (image->x + image->width) / (float)tex->width;
    float tv2 = (image->y + image->height) / (float)tex->height;

    Renderer::Instance().DrawMorphedQuad(tex->gl_id,
        p->x1, p->y1, p->x2, p->y2, p->x3, p->y3, p->x4, p->y4,
        tu1, tv1, tu2, tv2,
        p->dividex, p->dividey,
        p->alpha, p->blendflag);
}

static void RenderMorphTexture(void* data) {
    PictureMorph* p = static_cast<PictureMorph*>(data);
    unsigned int tex_id = (unsigned int)(uintptr_t)p->image;
    if (tex_id == 0) return;
    ApplyCurrentFilter(tex_id);
    // Full texture with V-flip (FBO texture)
    Renderer::Instance().DrawMorphedQuad(tex_id,
        p->x1, p->y1, p->x2, p->y2, p->x3, p->y3, p->x4, p->y4,
        0.0f, 1.0f, 1.0f, 0.0f,
        p->dividex, p->dividey,
        p->alpha, p->blendflag);
}

// ============================================================================
// Glyph texture cache for font rendering
// ============================================================================

struct GlyphCacheKey {
    const void* font;     // Font pointer (identity)
    uint32_t codepoint;

    bool operator==(const GlyphCacheKey& o) const {
        return font == o.font && codepoint == o.codepoint;
    }
};

struct GlyphCacheKeyHash {
    size_t operator()(const GlyphCacheKey& k) const {
        return std::hash<const void*>()(k.font) ^ (std::hash<uint32_t>()(k.codepoint) << 1);
    }
};

struct GlyphCacheEntry {
    unsigned int tex_id;  // OpenGL texture ID
    int width, height;    // Glyph bitmap dimensions
    int offset_x, offset_y;  // Glyph offset from baseline
    int advance_x;        // Horizontal advance
};

static std::unordered_map<GlyphCacheKey, GlyphCacheEntry, GlyphCacheKeyHash> s_glyph_cache;

static const GlyphCacheEntry* GetCachedGlyph(Font* font, uint32_t codepoint) {
    GlyphCacheKey key = { font, codepoint };
    auto it = s_glyph_cache.find(key);
    if (it != s_glyph_cache.end()) {
        return &it->second;
    }

    // Render glyph bitmap
    const Font::GlyphInfo* glyph = font->GetGlyph(codepoint, true);
    if (!glyph || glyph->width <= 0 || glyph->height <= 0) {
        // Space or missing glyph - cache with tex_id=0
        GlyphCacheEntry entry = {};
        entry.tex_id = 0;
        entry.width = 0;
        entry.height = 0;
        entry.offset_x = 0;
        entry.offset_y = 0;
        entry.advance_x = glyph ? glyph->advance_x : 0;
        auto result = s_glyph_cache.emplace(key, entry);
        return &result.first->second;
    }

    // Convert alpha-only bitmap to RGBA for OpenGL texture
    int w = glyph->width;
    int h = glyph->height;
    std::vector<uint8_t> rgba(w * h * 4, 0);
    for (int i = 0; i < w * h; i++) {
        rgba[i * 4 + 0] = 255;  // R
        rgba[i * 4 + 1] = 255;  // G
        rgba[i * 4 + 2] = 255;  // B
        rgba[i * 4 + 3] = glyph->bitmap[i];  // A
    }

    // Create OpenGL texture
    unsigned int tex_id = 0;
    glGenTextures(1, &tex_id);
    glBindTexture(GL_TEXTURE_2D, tex_id);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, w, h, 0,
                 GL_RGBA, GL_UNSIGNED_BYTE, rgba.data());
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    glBindTexture(GL_TEXTURE_2D, 0);

    // Cache entry
    GlyphCacheEntry entry = {};
    entry.tex_id = tex_id;
    entry.width = w;
    entry.height = h;
    entry.offset_x = glyph->offset_x;
    entry.offset_y = glyph->offset_y;
    entry.advance_x = glyph->advance_x;

    auto result = s_glyph_cache.emplace(key, entry);
    return &result.first->second;
}

int GlyphCache_Size() {
    return (int)s_glyph_cache.size();
}

void GlyphCache_Clear(bool delete_textures) {
    if (delete_textures) {
        for (auto& kv : s_glyph_cache) {
            if (kv.second.tex_id != 0) glDeleteTextures(1, &kv.second.tex_id);
        }
    }
    s_glyph_cache.clear();
}

void GlyphCache_PurgeFont(const Font* font) {
    if (s_glyph_cache.empty()) return;
    // GL calls need the context: after Window::Shutdown only the entries go
    // (the textures died with the context).
    bool has_context = Window::Instance().GetGLFWWindow() != nullptr;
    for (auto it = s_glyph_cache.begin(); it != s_glyph_cache.end(); ) {
        if (it->first.font == font) {
            if (has_context && it->second.tex_id != 0) {
                glDeleteTextures(1, &it->second.tex_id);
            }
            it = s_glyph_cache.erase(it);
        } else {
            ++it;
        }
    }
}

// Helper: decode one UTF-8 codepoint, return number of bytes consumed
static int utf8_decode_rt(const char* text, uint32_t* out_codepoint)
{
    const uint8_t* p = reinterpret_cast<const uint8_t*>(text);
    uint32_t cp = 0;
    int bytes = 0;

    if (p[0] == 0) {
        *out_codepoint = 0;
        return 0;
    }

    if ((p[0] & 0x80) == 0x00) {
        cp = p[0];
        bytes = 1;
    } else if ((p[0] & 0xE0) == 0xC0) {
        cp = (p[0] & 0x1F) << 6;
        cp |= (p[1] & 0x3F);
        bytes = 2;
    } else if ((p[0] & 0xF0) == 0xE0) {
        cp = (p[0] & 0x0F) << 12;
        cp |= (p[1] & 0x3F) << 6;
        cp |= (p[2] & 0x3F);
        bytes = 3;
    } else if ((p[0] & 0xF8) == 0xF0) {
        cp = (p[0] & 0x07) << 18;
        cp |= (p[1] & 0x3F) << 12;
        cp |= (p[2] & 0x3F) << 6;
        cp |= (p[3] & 0x3F);
        bytes = 4;
    } else {
        cp = p[0];
        bytes = 1;
    }

    *out_codepoint = cp;
    return bytes;
}

static void RenderFont(void* data) {
    PictureFont* p = static_cast<PictureFont*>(data);
    Font* font = static_cast<Font*>(p->font);
    if (!font || font->IsDisposed()) return;

    // Decompose color for alpha and color tint
    float ca;
    uint32_t color_tint;
    {
        uint32_t color = p->color;
        uint8_t aa, ar, ag, ab2;
        DecomposeARGB(color, aa, ar, ag, ab2);
        ca = aa * kByteToFloatScale;
        color_tint = color;
    }

    // Helper lambda to render glyphs at a given offset with a given color
    auto render_glyphs = [&](int offset_x, int offset_y, uint32_t glyph_color, float glyph_alpha) {
        float ga;
        uint32_t gtint;
        {
            uint8_t aa, ar, ag, ab2;
            DecomposeARGB(glyph_color, aa, ar, ag, ab2);
            ga = aa * kByteToFloatScale * glyph_alpha;
            gtint = glyph_color;
        }

        int cursor_x = p->x + offset_x;
        const char* text = p->text;

        while (*text != '\0') {
            uint32_t codepoint;
            int bytes = utf8_decode_rt(text, &codepoint);
            if (bytes == 0) break;
            text += bytes;

            // DXRuby parity: newlines are ignored (see GetWidthUTF8).
            // Otherwise stb_truetype renders the .notdef box (tofu).
            if (codepoint == '\r' || codepoint == '\n') continue;

            const GlyphCacheEntry* glyph = GetCachedGlyph(font, codepoint);
            if (!glyph || glyph->tex_id == 0) {
                if (glyph) cursor_x += glyph->advance_x;
                continue;
            }

            float draw_x = (float)(cursor_x + glyph->offset_x);
            // y はテキストの「上端」位置。ascender を加算してベースライン→上端座標変換。
            float draw_y = (float)(p->y + offset_y + glyph->offset_y + font->GetAscender());
            float draw_w = (float)glyph->width;
            float draw_h = (float)glyph->height;

            Renderer::Instance().DrawTexturedQuad(glyph->tex_id,
                draw_x, draw_y, draw_w, draw_h,
                0.0f, 0.0f, 1.0f, 1.0f,
                (int)(ga * 255.0f), p->blendflag, gtint);

            cursor_x += glyph->advance_x;
        }
    };

    // 1. Shadow pass (if enabled)
    if (p->shadow_flag) {
        render_glyphs(p->shadow_x, p->shadow_y, p->shadow_color, ca);
    }

    // 2. Edge/outline pass (if edge_width > 0)
    if (p->edge_width > 0) {
        int ew = p->edge_width;
        // Render edge in 8 directions around each glyph
        for (int dy = -ew; dy <= ew; dy++) {
            for (int dx = -ew; dx <= ew; dx++) {
                if (dx == 0 && dy == 0) continue;
                // Only render pixels within the edge radius
                if (dx * dx + dy * dy > ew * ew + ew) continue;
                render_glyphs(dx, dy, p->edge_color, ca);
            }
        }
    }

    // 3. Fill pass (main text)
    render_glyphs(0, 0, p->color, 1.0f);
}

static void RenderTexture(void* data) {
    PictureTexture* p = static_cast<PictureTexture*>(data);
    if (p->tex_id == 0) return;
    ApplyCurrentFilter(p->tex_id);

    // Calculate texture coordinates (full texture)
    // OpenGL FBO renders with Y-up, but screen is Y-down,
    // so we need to flip the V coordinate
    float tu1 = 0.0f, tv1 = 1.0f;  // Flip V: start from bottom
    float tu2 = 1.0f, tv2 = 0.0f;  // Flip V: end at top

    // DXRuby parity: nil center (-1 sentinel) means texture center
    float cx = p->centerx < 0 ? (float)p->draw_width / 2.0f : p->centerx;
    float cy = p->centery < 0 ? (float)p->draw_height / 2.0f : p->centery;

    bool is_simple = (p->angle == 0.0f && p->scalex == 1.0f && p->scaley == 1.0f);
    if (is_simple) {
        Renderer::Instance().DrawTexturedQuad(p->tex_id,
            (float)p->x, (float)p->y, (float)p->draw_width, (float)p->draw_height,
            tu1, tv1, tu2, tv2,
            p->alpha, p->blendflag, p->color);
    } else {
        Renderer::Instance().DrawTexturedQuadEx(p->tex_id,
            (float)p->x, (float)p->y, (float)p->draw_width, (float)p->draw_height,
            tu1, tv1, tu2, tv2,
            p->angle, p->scalex, p->scaley,
            cx, cy,
            p->alpha, p->blendflag, p->color);
    }
}

// ============================================================================
// RenderTarget implementation
// ============================================================================

RenderTarget::RenderTarget()
    : texture(nullptr)
    , fbo(0)
    , x(0)
    , y(0)
    , width(0)
    , height(0)
    , disposed(false)
    , minfilter(FILTER_POINT)
    , magfilter(FILTER_POINT)
    , bgcolor(0, 0, 0, 0)  // Transparent black (DXRuby default)
    , clearflag(1)
    , ox(0)
    , oy(0)
    , decide_picture_count(0)
    , decide_data_size(0)
{
}

RenderTarget::~RenderTarget() {
    Dispose();
}

void RenderTarget::Dispose() {
    if (disposed) return;

    if (fbo != 0) {
        glDeleteFramebuffers(1, &fbo);
        fbo = 0;
    }

    if (texture) {
        texture->Release();
        delete texture;
        texture = nullptr;
    }

    ClearPictures();
    disposed = true;
}

bool RenderTarget::Create(int w, int h) {
    width = w;
    height = h;

    // Create texture for render target
    texture = new Texture();
    if (!texture->Create(w, h, true)) {
        delete texture;
        texture = nullptr;
        return false;
    }

    // Create framebuffer object
    glGenFramebuffers(1, &fbo);
    glBindFramebuffer(GL_FRAMEBUFFER, fbo);
    glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D,
                           texture->gl_id, 0);

    // Check framebuffer completeness
    GLenum status = glCheckFramebufferStatus(GL_FRAMEBUFFER);
    if (status != GL_FRAMEBUFFER_COMPLETE) {
        glBindFramebuffer(GL_FRAMEBUFFER, 0);
        glDeleteFramebuffers(1, &fbo);
        fbo = 0;
        texture->Release();
        delete texture;
        texture = nullptr;
        return false;
    }

    glBindFramebuffer(GL_FRAMEBUFFER, 0);

    // Set background color to black with alpha=255
    bgcolor = Color(0, 0, 0, 0);  // Transparent black (DXRuby default)

    // Reserve picture data storage to minimize reallocations
    picture_data.reserve(65536);

    return true;
}

// ============================================================================
// Deferred rendering - picture list management
// ============================================================================

void* RenderTarget::AllocPictureData(size_t size) {
    uint8_t* old_base = picture_data.data();

    // Align to 8 bytes for safe struct alignment
    size_t offset = picture_data.size();
    size_t aligned_offset = (offset + 7) & ~(size_t)7;
    if (aligned_offset > offset) {
        picture_data.resize(aligned_offset, 0);
    }
    picture_data.resize(aligned_offset + size, 0);

    uint8_t* new_base = picture_data.data();

    // Fix up existing picture_list pointers if vector reallocated
    if (old_base && old_base != new_base && !picture_list.empty()) {
        ptrdiff_t diff = new_base - old_base;
        for (auto& entry : picture_list) {
            entry.picture = reinterpret_cast<Picture*>(
                reinterpret_cast<uint8_t*>(entry.picture) + diff);
        }
    }

    return new_base + aligned_offset;
}

void RenderTarget::AddPicture(Picture* pic, float z) {
    picture_list.push_back({z, pic});
}

void RenderTarget::ClearPictures() {
    picture_list.clear();
    picture_data.clear();
    decide_picture_count = 0;
    decide_data_size = 0;
}

void RenderTarget::Decide() {
    if (disposed) return;
    decide_picture_count = picture_list.size();
    decide_data_size = picture_data.size();
}

void RenderTarget::Discard() {
    if (disposed) return;
    if (decide_picture_count > picture_list.size()) {
        decide_picture_count = picture_list.size();
    }
    if (decide_data_size > picture_data.size()) {
        decide_data_size = picture_data.size();
    }
    // Truncation does not reallocate, so existing Picture* pointers stay valid
    picture_list.resize(decide_picture_count);
    picture_data.resize(decide_data_size);
}

void RenderTarget::SortPictures() {
    // Stable sort by z value ascending (like DXRuby's merge sort behavior)
    std::stable_sort(picture_list.begin(), picture_list.end(),
        [](const PictureListEntry& a, const PictureListEntry& b) {
            return a.z < b.z;
        });
}

void RenderTarget::Render(unsigned int target_fbo) {
    SortPictures();

    s_active_minfilter = minfilter;
    s_active_magfilter = magfilter;

    Renderer& renderer = Renderer::Instance();
    renderer.BeginRenderTarget(target_fbo, width, height);

    // Clear with background color if clearflag is set
    if (clearflag) {
        renderer.Clear(bgcolor.a, bgcolor.r, bgcolor.g, bgcolor.b);
    }

    // Render all pictures in z-order
    for (auto& entry : picture_list) {
        if (entry.picture && entry.picture->render_func) {
            entry.picture->render_func(entry.picture);
        }
    }

    renderer.EndRenderTarget();
}

// High-DPI screen path (Retina): physical framebuffer pixels for glViewport,
// logical width/height for the projection so DXRuby coords stay 1:1.
void RenderTarget::RenderScreen(unsigned int target_fbo, int fbw, int fbh) {
    SortPictures();

    s_active_minfilter = minfilter;
    s_active_magfilter = magfilter;

    Renderer& renderer = Renderer::Instance();
    renderer.BeginScreenTarget(target_fbo, fbw, fbh, width, height);

    if (clearflag) {
        renderer.Clear(bgcolor.a, bgcolor.r, bgcolor.g, bgcolor.b);
    }

    for (auto& entry : picture_list) {
        if (entry.picture && entry.picture->render_func) {
            entry.picture->render_func(entry.picture);
        }
    }

    renderer.EndRenderTarget();
}

void RenderTarget::Clear() {
    Renderer& renderer = Renderer::Instance();
    renderer.BeginRenderTarget(fbo, width, height);
    renderer.Clear(bgcolor.a, bgcolor.r, bgcolor.g, bgcolor.b);
    renderer.EndRenderTarget();
}

void RenderTarget::Resize(int new_width, int new_height) {
    if (new_width <= 0 || new_height <= 0) return;
    if (new_width == width && new_height == height) return;

    // Recreate texture and FBO
    if (texture) {
        glDeleteTextures(1, &texture->gl_id);
        delete texture;
    }
    if (fbo) {
        glDeleteFramebuffers(1, &fbo);
    }

    width = new_width;
    height = new_height;

    // Create new texture
    texture = new Texture();
    texture->Create(width, height, true);

    // Create new FBO
    glGenFramebuffers(1, &fbo);
    glBindFramebuffer(GL_FRAMEBUFFER, fbo);
    glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, texture->gl_id, 0);
    glBindFramebuffer(GL_FRAMEBUFFER, 0);

    // Clear the new render target
    Clear();
}

void RenderTarget::SetBgColor(uint8_t a, uint8_t r, uint8_t g, uint8_t b) {
    bgcolor.a = a;
    bgcolor.r = r;
    bgcolor.g = g;
    bgcolor.b = b;
}

// ============================================================================
// Draw primitives - each creates a Picture, copies to picture_data,
// and adds to the deferred picture_list
// ============================================================================

void RenderTarget::DrawPixel(int x, int y, uint32_t color, float z) {
    // A pixel is a 1x1 line
    DrawLine(x, y, x + 1, y + 1, color, z);
}

void RenderTarget::DrawLine(int x1, int y1, int x2, int y2, uint32_t color, float z) {
    PictureLine pic = {};
    pic.render_func = RenderLine;
    pic.blendflag = 0;
    pic.alpha = 255;
    pic.z = z;
    pic.x1 = x1 - ox;
    pic.y1 = y1 - oy;
    pic.x2 = x2 - ox;
    pic.y2 = y2 - oy;
    pic.color = color;

    void* data = AllocPictureData(sizeof(PictureLine));
    memcpy(data, &pic, sizeof(PictureLine));
    AddPicture(static_cast<Picture*>(data), z);
}

void RenderTarget::DrawBox(int x1, int y1, int x2, int y2, uint32_t color, float z) {
    // Draw 4 lines forming a box outline
    DrawLine(x1, y1, x2, y1, color, z);  // Top
    DrawLine(x2, y1, x2, y2, color, z);  // Right
    DrawLine(x2, y2, x1, y2, color, z);  // Bottom
    DrawLine(x1, y2, x1, y1, color, z);  // Left
}

void RenderTarget::DrawBoxFill(int x1, int y1, int x2, int y2, uint32_t color, float z) {
    PictureBoxFill pic = {};
    pic.render_func = RenderBoxFill;
    pic.blendflag = 0;
    pic.alpha = 255;
    pic.z = z;
    pic.x1 = x1 - ox;
    pic.y1 = y1 - oy;
    pic.x2 = x2 - ox;
    pic.y2 = y2 - oy;
    pic.color = color;

    void* data = AllocPictureData(sizeof(PictureBoxFill));
    memcpy(data, &pic, sizeof(PictureBoxFill));
    AddPicture(static_cast<Picture*>(data), z);
}

void RenderTarget::DrawCircle(int cx, int cy, int r, uint32_t color, float z) {
    PictureCircle pic = {};
    pic.render_func = RenderCircle;
    pic.blendflag = 0;
    pic.alpha = 255;
    pic.z = z;
    pic.cx = cx - ox;
    pic.cy = cy - oy;
    pic.r = r;
    pic.color = color;

    void* data = AllocPictureData(sizeof(PictureCircle));
    memcpy(data, &pic, sizeof(PictureCircle));
    AddPicture(static_cast<Picture*>(data), z);
}

void RenderTarget::DrawCircleFill(int cx, int cy, int r, uint32_t color, float z) {
    PictureCircle pic = {};
    pic.render_func = RenderCircleFill;
    pic.blendflag = 0;
    pic.alpha = 255;
    pic.z = z;
    pic.cx = cx - ox;
    pic.cy = cy - oy;
    pic.r = r;
    pic.color = color;

    void* data = AllocPictureData(sizeof(PictureCircle));
    memcpy(data, &pic, sizeof(PictureCircle));
    AddPicture(static_cast<Picture*>(data), z);
}

void RenderTarget::DrawImage(int x, int y, Image* image, float z, int alpha, int blend) {
    PictureDraw pic = {};
    pic.render_func = RenderDraw;
    pic.blendflag = blend;
    pic.alpha = alpha;
    pic.z = z;
    pic.x = x - ox;
    pic.y = y - oy;
    pic.image = image;

    void* data = AllocPictureData(sizeof(PictureDraw));
    memcpy(data, &pic, sizeof(PictureDraw));
    AddPicture(static_cast<Picture*>(data), z);
}

void RenderTarget::DrawImageAlpha(int x, int y, Image* image, int alpha, float z) {
    DrawImage(x, y, image, z, alpha, 0);
}

void RenderTarget::DrawImageAdd(int x, int y, Image* image, float z) {
    DrawImage(x, y, image, z, 255, BLEND_ADD);
}

void RenderTarget::DrawImageSub(int x, int y, Image* image, float z) {
    DrawImage(x, y, image, z, 255, BLEND_SUB);
}

void RenderTarget::DrawImageScale(int x, int y, Image* image, float sx, float sy,
                                   float cx, float cy, float z) {
    PictureDrawEx pic = {};
    pic.render_func = RenderDrawEx;
    pic.blendflag = 0;
    pic.alpha = 255;
    pic.z = z;
    pic.x = x - ox;
    pic.y = y - oy;
    pic.angle = 0.0f;
    pic.scalex = sx;
    pic.scaley = sy;
    pic.centerx = cx;
    pic.centery = cy;
    pic.color = 0xFFFFFFFF;
    pic.image = image;

    void* data = AllocPictureData(sizeof(PictureDrawEx));
    memcpy(data, &pic, sizeof(PictureDrawEx));
    AddPicture(static_cast<Picture*>(data), z);
}

void RenderTarget::DrawImageRot(int x, int y, Image* image, float angle,
                                 float cx, float cy, float z) {
    PictureDrawEx pic = {};
    pic.render_func = RenderDrawEx;
    pic.blendflag = 0;
    pic.alpha = 255;
    pic.z = z;
    pic.x = x - ox;
    pic.y = y - oy;
    pic.angle = angle;
    pic.scalex = 1.0f;
    pic.scaley = 1.0f;
    pic.centerx = cx;
    pic.centery = cy;
    pic.color = 0xFFFFFFFF;
    pic.image = image;

    void* data = AllocPictureData(sizeof(PictureDrawEx));
    memcpy(data, &pic, sizeof(PictureDrawEx));
    AddPicture(static_cast<Picture*>(data), z);
}

void RenderTarget::DrawImageEx(int x, int y, Image* image, float angle, float sx, float sy,
                                float cx, float cy, int alpha, int blend, float z,
                                uint32_t color) {
    PictureDrawEx pic = {};
    pic.render_func = RenderDrawEx;
    pic.blendflag = blend;
    pic.alpha = alpha;
    pic.z = z;
    pic.x = x - ox;
    pic.y = y - oy;
    pic.angle = angle;
    pic.scalex = sx;
    pic.scaley = sy;
    pic.centerx = cx;
    pic.centery = cy;
    pic.color = color;
    pic.image = image;

    void* data = AllocPictureData(sizeof(PictureDrawEx));
    memcpy(data, &pic, sizeof(PictureDrawEx));
    AddPicture(static_cast<Picture*>(data), z);
}

void RenderTarget::DrawTile(int base_x, int base_y, int sizex, int sizey,
                             int startx, int starty,
                             Image** mapdata, int mapdata_count,
                             int* map, int map_w, int map_h,
                             float z) {
    PictureTile pic = {};
    pic.render_func = RenderTile;
    pic.blendflag = 0;
    pic.alpha = 255;
    pic.z = z;
    pic.basex = base_x - ox;
    pic.basey = base_y - oy;
    pic.sizex = sizex;
    pic.sizey = sizey;
    pic.startx = startx;
    pic.starty = starty;
    pic.mapdata_array = mapdata;
    pic.mapdata_count = mapdata_count;
    pic.map_array = map;
    pic.map_w = map_w;
    pic.map_h = map_h;

    void* data = AllocPictureData(sizeof(PictureTile));
    memcpy(data, &pic, sizeof(PictureTile));
    AddPicture(static_cast<Picture*>(data), z);
}

void RenderTarget::DrawFont(int x, int y, Font* font, const char* text, uint32_t color, float z) {
    PictureFont pic = {};
    pic.render_func = RenderFont;
    pic.blendflag = 0;
    pic.alpha = 255;
    pic.z = z;
    pic.x = x - ox;
    pic.y = y - oy;
    pic.font = font;
    pic.color = color;
    pic.edge_width = 0;
    pic.edge_color = 0xFF000000;
    pic.shadow_flag = 0;
    pic.shadow_x = 0;
    pic.shadow_y = 0;
    pic.shadow_color = 0xFF000000;
    // Copy text (truncate if too long)
    strncpy(pic.text, text, sizeof(pic.text) - 1);
    pic.text[sizeof(pic.text) - 1] = '\0';

    void* data = AllocPictureData(sizeof(PictureFont));
    memcpy(data, &pic, sizeof(PictureFont));
    AddPicture(static_cast<Picture*>(data), z);
}

void RenderTarget::DrawFontEx(int x, int y, Font* font, const char* text, uint32_t color,
                               int edge_width, uint32_t edge_color, int shadow_flag,
                               int shadow_x, int shadow_y, uint32_t shadow_color, float z) {
    PictureFont pic = {};
    pic.render_func = RenderFont;
    pic.blendflag = 0;
    pic.alpha = 255;
    pic.z = z;
    pic.x = x - ox;
    pic.y = y - oy;
    pic.font = font;
    pic.color = color;
    pic.edge_width = edge_width;
    pic.edge_color = edge_color;
    pic.shadow_flag = shadow_flag;
    pic.shadow_x = shadow_x;
    pic.shadow_y = shadow_y;
    pic.shadow_color = shadow_color;
    // Copy text (truncate if too long)
    strncpy(pic.text, text, sizeof(pic.text) - 1);
    pic.text[sizeof(pic.text) - 1] = '\0';

    void* data = AllocPictureData(sizeof(PictureFont));
    memcpy(data, &pic, sizeof(PictureFont));
    AddPicture(static_cast<Picture*>(data), z);
}

void RenderTarget::DrawMorph(float x1, float y1, float x2, float y2,
                               float x3, float y3, float x4, float y4,
                               Image* image, int dividex, int dividey,
                               int alpha, int blend, float z) {
    if (!image || image->IsDisposed()) return;

    PictureMorph pic = {};
    pic.render_func = RenderMorph;
    pic.blendflag = blend;
    pic.alpha = alpha;
    pic.z = z;
    pic.x1 = x1 - ox; pic.y1 = y1 - oy;
    pic.x2 = x2 - ox; pic.y2 = y2 - oy;
    pic.x3 = x3 - ox; pic.y3 = y3 - oy;
    pic.x4 = x4 - ox; pic.y4 = y4 - oy;
    pic.dividex = dividex;
    pic.dividey = dividey;
    pic.image = image;

    void* data = AllocPictureData(sizeof(PictureMorph));
    memcpy(data, &pic, sizeof(PictureMorph));
    AddPicture(static_cast<Picture*>(data), z);
}

void RenderTarget::DrawTexture(int x, int y, Texture* tex, int tex_w, int tex_h, float z) {
    if (!tex) return;

    PictureTexture pic = {};
    pic.render_func = RenderTexture;
    pic.blendflag = 0;
    pic.alpha = 255;
    pic.z = z;
    pic.x = x - ox;
    pic.y = y - oy;
    pic.tex_id = tex->gl_id;
    pic.tex_width = tex->width;
    pic.tex_height = tex->height;
    pic.draw_width = tex_w;
    pic.draw_height = tex_h;
    pic.angle = 0.0f;
    pic.scalex = 1.0f;
    pic.scaley = 1.0f;
    pic.centerx = -1.0f;
    pic.centery = -1.0f;
    pic.color = 0xFFFFFFFF;

    void* data = AllocPictureData(sizeof(PictureTexture));
    memcpy(data, &pic, sizeof(PictureTexture));
    AddPicture(static_cast<Picture*>(data), z);
}

void RenderTarget::DrawTextureEx(int x, int y, Texture* tex, int tex_w, int tex_h,
                                 float angle, float sx, float sy, float cx, float cy,
                                 int alpha, int blend, float z, uint32_t color) {
    if (!tex) return;

    PictureTexture pic = {};
    pic.render_func = RenderTexture;
    pic.blendflag = blend;
    pic.alpha = alpha;
    pic.z = z;
    pic.x = x - ox;
    pic.y = y - oy;
    pic.tex_id = tex->gl_id;
    pic.tex_width = tex->width;
    pic.tex_height = tex->height;
    pic.draw_width = tex_w;
    pic.draw_height = tex_h;
    pic.angle = angle;
    pic.scalex = sx;
    pic.scaley = sy;
    pic.centerx = cx;
    pic.centery = cy;
    pic.color = color;

    void* data = AllocPictureData(sizeof(PictureTexture));
    memcpy(data, &pic, sizeof(PictureTexture));
    AddPicture(static_cast<Picture*>(data), z);
}

void RenderTarget::DrawMorphTexture(float x1, float y1, float x2, float y2,
                                      float x3, float y3, float x4, float y4,
                                      RenderTarget* src, int dividex, int dividey,
                                      int alpha, int blend, float z) {
    if (!src || src->IsDisposed() || !src->texture) return;
    if (src == this) return;
    if (!src->picture_list.empty()) {
        src->Render(src->fbo);
        src->ClearPictures();
    }
    PictureMorph pic = {};
    pic.render_func = RenderMorphTexture;
    pic.blendflag = blend;
    pic.alpha = alpha;
    pic.z = z;
    pic.x1 = x1 - ox; pic.y1 = y1 - oy;
    pic.x2 = x2 - ox; pic.y2 = y2 - oy;
    pic.x3 = x3 - ox; pic.y3 = y3 - oy;
    pic.x4 = x4 - ox; pic.y4 = y4 - oy;
    pic.dividex = dividex;
    pic.dividey = dividey;
    pic.image = reinterpret_cast<Image*>(static_cast<uintptr_t>(src->texture->gl_id));
    void* data = AllocPictureData(sizeof(PictureMorph));
    memcpy(data, &pic, sizeof(PictureMorph));
    AddPicture(static_cast<Picture*>(data), z);
}

static void FillShaderPicture(PictureShader& pic, RenderTarget* dst,
                              int x, int y, void* src, int src_is_rt,
                              ShaderCore* core, float z) {
    pic.render_func = RenderShaderPicture;
    pic.blendflag = 0;
    pic.alpha = 255;
    pic.z = z;
    pic.x = x - dst->ox;
    pic.y = y - dst->oy;
    pic.core = core;
    pic.src = src;
    pic.src_is_rt = src_is_rt;
    pic.wrap_s = core->wrap_s;
    pic.wrap_t = core->wrap_t;
    pic.filter = core->filter;
    pic.use_ex = 0;
    pic.angle = 0.0f;
    pic.scalex = 1.0f;
    pic.scaley = 1.0f;
    pic.centerx = -1.0f;
    pic.centery = -1.0f;
    pic.ex_alpha = 255;
    pic.ex_blend = 0;
    pic.ex_color = 0xFFFFFFFF;
    // Deep-copy current uniform values (queue-time snapshot).
    pic.snap.nparams = core->nparams;
    for (int i = 0; i < core->nparams; i++) {
        strncpy(pic.snap.names[i], core->decls[i].name, SHADER_MAX_NAME - 1);
        pic.snap.names[i][SHADER_MAX_NAME - 1] = '\0';
        pic.snap.decl_type[i] = core->decls[i].type;
        pic.snap.kind[i] = core->states[i].kind;
        pic.snap.icount[i] = core->states[i].icount;
        pic.snap.fcount[i] = core->states[i].fcount;
        memcpy(pic.snap.ivalues[i], core->states[i].ivalues, sizeof(pic.snap.ivalues[i]));
        memcpy(pic.snap.fvalues[i], core->states[i].fvalues, sizeof(pic.snap.fvalues[i]));
        memcpy(pic.snap.mat[i], core->states[i].mat, sizeof(pic.snap.mat[i]));
        memcpy(pic.snap.vec[i], core->states[i].vec, sizeof(pic.snap.vec[i]));
        pic.snap.tex[i] = core->states[i].tex;
        pic.snap.tex_is_rt[i] = core->states[i].tex_is_rt;
    }
}

void RenderTarget::DrawShader(int x, int y, Image* image, ShaderCore* core, float z) {
    if (!image || image->IsDisposed() || !core || core->IsDisposed()) return;
    PictureShader pic = {};
    FillShaderPicture(pic, this, x, y, image, 0, core, z);

    void* data = AllocPictureData(sizeof(PictureShader));
    memcpy(data, &pic, sizeof(PictureShader));
    AddPicture(static_cast<Picture*>(data), z);
}

void RenderTarget::DrawShaderRT(int x, int y, RenderTarget* src, ShaderCore* core, float z) {
    if (!src || src->IsDisposed() || !src->texture || !core || core->IsDisposed()) return;
    if (src == this) return;
    if (!src->picture_list.empty()) {
        src->Render(src->fbo);
        src->ClearPictures();
    }
    PictureShader pic = {};
    FillShaderPicture(pic, this, x, y, src, 1, core, z);

    void* data = AllocPictureData(sizeof(PictureShader));
    memcpy(data, &pic, sizeof(PictureShader));
    AddPicture(static_cast<Picture*>(data), z);
}

void RenderTarget::DrawShaderEx(int x, int y, Image* image, ShaderCore* core,
                                float angle, float sx, float sy, float cx, float cy,
                                int alpha, int blend, uint32_t color, float z) {
    if (!image || image->IsDisposed() || !core || core->IsDisposed()) return;
    PictureShader pic = {};
    FillShaderPicture(pic, this, x, y, image, 0, core, z);
    pic.use_ex = 1;
    pic.angle = angle;
    pic.scalex = sx;
    pic.scaley = sy;
    pic.centerx = cx;
    pic.centery = cy;
    pic.ex_alpha = alpha;
    pic.ex_blend = blend;
    pic.ex_color = color;

    void* data = AllocPictureData(sizeof(PictureShader));
    memcpy(data, &pic, sizeof(PictureShader));
    AddPicture(static_cast<Picture*>(data), z);
}

void RenderTarget::DrawShaderRTEx(int x, int y, RenderTarget* src, ShaderCore* core,
                                  float angle, float sx, float sy, float cx, float cy,
                                  int alpha, int blend, uint32_t color, float z) {
    if (!src || src->IsDisposed() || !src->texture || !core || core->IsDisposed()) return;
    if (src == this) return;
    if (!src->picture_list.empty()) {
        src->Render(src->fbo);
        src->ClearPictures();
    }
    PictureShader pic = {};
    FillShaderPicture(pic, this, x, y, src, 1, core, z);
    pic.use_ex = 1;
    pic.angle = angle;
    pic.scalex = sx;
    pic.scaley = sy;
    pic.centerx = cx;
    pic.centery = cy;
    pic.ex_alpha = alpha;
    pic.ex_blend = blend;
    pic.ex_color = color;

    void* data = AllocPictureData(sizeof(PictureShader));
    memcpy(data, &pic, sizeof(PictureShader));
    AddPicture(static_cast<Picture*>(data), z);
}

void RenderTarget::DrawRenderTarget(int x, int y, RenderTarget* src, float z) {
    if (!src || src->IsDisposed() || !src->texture) return;
    if (src == this) return;
    // DXRuby parity (RenderTerget_auto_update): flush pending pictures first
    if (!src->picture_list.empty()) {
        src->Render(src->fbo);
        src->ClearPictures();
    }
    DrawTexture(x, y, src->texture, src->width, src->height, z);
}

void RenderTarget::DrawRenderTargetEx(int x, int y, RenderTarget* src,
                                      float angle, float sx, float sy,
                                      float cx, float cy,
                                      int alpha, int blend, float z,
                                      uint32_t color) {
    if (!src || src->IsDisposed() || !src->texture) return;
    if (src == this) return;
    if (!src->picture_list.empty()) {
        src->Render(src->fbo);
        src->ClearPictures();
    }
    DrawTextureEx(x, y, src->texture, src->width, src->height,
                  angle, sx, sy, cx, cy, alpha, blend, z, color);
}

Image* RenderTarget::ToImage() {
    if (disposed || !texture) return nullptr;

    // First, render any pending pictures
    if (!picture_list.empty()) {
        Render(fbo);
        ClearPictures();
    }

    // Read pixels from FBO texture
    std::vector<uint8_t> pixels(width * height * 4);
    glBindTexture(GL_TEXTURE_2D, texture->gl_id);
    glGetTexImage(GL_TEXTURE_2D, 0, GL_RGBA, GL_UNSIGNED_BYTE, pixels.data());
    glBindTexture(GL_TEXTURE_2D, 0);

    // Flip vertically (OpenGL Y-up → image Y-down)
    std::vector<uint8_t> flipped(width * height * 4);
    int stride = width * 4;
    for (int row = 0; row < height; row++) {
        memcpy(flipped.data() + row * stride,
               pixels.data() + (height - 1 - row) * stride,
               stride);
    }

    // Create new Image (CPU mirror zeroed, dirty=true) and fill the mirror.
    // VRAM upload is deferred to the next EnsureUploaded() on draw.
    Image* img = Image_Create(width, height);
    if (!img) return nullptr;

    Texture* tex = img->texture;
    memcpy(tex->PixelData(), flipped.data(), (size_t)width * height * 4);
    tex->MarkDirty();

    return img;
}

} // namespace dxruby
