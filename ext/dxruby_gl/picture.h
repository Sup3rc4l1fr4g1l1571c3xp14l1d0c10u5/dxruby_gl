#ifndef DXRUBY_GL_PICTURE_H_
#define DXRUBY_GL_PICTURE_H_

#include "common.h"
#include "shader.h"

namespace dxruby {

// Base picture structure for deferred rendering
struct Picture {
    void (*render_func)(void*);  // Render function pointer
    int blendflag;
    int alpha;
    float z;
};

// Picture: draw line / pixel / box
struct PictureLine : Picture {
    int x1, y1, x2, y2;
    uint32_t color;
};

// Picture: draw filled box
struct PictureBoxFill : Picture {
    int x1, y1, x2, y2;
    uint32_t color;
};

// Picture: draw circle
struct PictureCircle : Picture {
    int cx, cy, r;
    uint32_t color;
};

// Picture: draw image
struct PictureDraw : Picture {
    int x, y;
    void* image;  // Image*
};

// Picture: draw image with transform
struct PictureDrawEx : Picture {
    int x, y;
    float angle;
    float scalex, scaley;
    float centerx, centery;
    uint32_t color;  // tint (0xAARRGGBB), default white
    void* image;  // Image*
};

// Picture: draw morph (4-point transform)
struct PictureMorph : Picture {
    float x1, y1, x2, y2, x3, y3, x4, y4;
    int dividex, dividey;
    uint8_t cr, cg, cb;
    int colorflag;
    void* image;  // Image*
};

// Picture: draw tile
struct PictureTile : Picture {
    int basex, basey;
    int sizex, sizey;
    int startx, starty;
    void* mapdata_array;  // Image**
    int mapdata_count;
    void* map_array;      // int*
    int map_w, map_h;
};

// Picture: draw font text
struct PictureFont : Picture {
    int x, y;
    void* font;       // Font*
    char text[256];   // UTF-8 text (truncated if too long)
    uint32_t color;   // DXRuby color (0xAARRGGBB)
    // Extended font fields (draw_font_ex)
    int edge_width;       // Edge/outline width in pixels (0 = no edge)
    uint32_t edge_color;  // Edge color (0xAARRGGBB)
    int shadow_flag;      // 1 = draw shadow, 0 = no shadow
    int shadow_x;         // Shadow X offset
    int shadow_y;         // Shadow Y offset
    uint32_t shadow_color;// Shadow color (0xAARRGGBB)
};

// Picture: draw image with user GLSL shader (draw_shader / draw_ex with :shader)
struct PictureShader : Picture {
    int x, y;
    void* core;     // ShaderCore*
    void* src;      // Image* or RenderTarget*
    int src_is_rt;  // 0 = Image, 1 = RenderTarget
    int wrap_s;     // ShaderWrap
    int wrap_t;     // ShaderWrap
    int filter;     // ShaderFilter
    ShaderSnapshot snap;  // deep copy of uniform values at queue time
    // Extended transform (draw_ex with :shader; use_ex=0 means plain draw_shader)
    int use_ex;
    float angle;
    float scalex, scaley;
    float centerx, centery;  // < 0 means image center (auto)
    int ex_alpha;
    int ex_blend;
    uint32_t ex_color;  // tint (0xAARRGGBB)
};

// Picture: draw texture directly (for RenderTarget-to-RenderTarget blitting)
struct PictureTexture : Picture {
    int x, y;
    unsigned int tex_id;  // OpenGL texture ID
    int tex_width;        // Texture pixel width
    int tex_height;       // Texture pixel height
    int draw_width;       // Draw width
    int draw_height;      // Draw height
    // Extended transform (for scale/rot/ex of RenderTarget sources)
    float angle;
    float scalex, scaley;
    float centerx, centery;
    uint32_t color;       // tint (0xAARRGGBB)
};

} // namespace dxruby

#endif // DXRUBY_GL_PICTURE_H_
