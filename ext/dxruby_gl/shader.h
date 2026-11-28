#ifndef DXRUBY_GL_SHADER_H_
#define DXRUBY_GL_SHADER_H_

#include "common.h"

namespace dxruby {

// Forward declarations
struct Image;
struct RenderTarget;

// Parameter types (must match Ruby side)
enum ShaderParamType {
    SHADER_PARAM_INT = 0,
    SHADER_PARAM_FLOAT = 1,
    SHADER_PARAM_TEXTURE = 2,
};

// Sampler wrap modes
enum ShaderWrap {
    SHADER_WRAP_CLAMP = 0,
    SHADER_WRAP_REPEAT = 1,
    SHADER_WRAP_BORDER = 2,
};

// Sampler filter modes
enum ShaderFilter {
    SHADER_FILTER_NEAREST = 0,
    SHADER_FILTER_LINEAR = 1,
};

// Limits for the fixed-size deferred-render snapshot (see picture.h)
enum {
    SHADER_MAX_PARAMS = 8,
    SHADER_MAX_ARR = 16,
    SHADER_MAX_NAME = 64,
};

// Per-parameter value kind selected by the last setter call
enum ShaderValueKind {
    SHADER_VAL_UNSET = 0,
    SHADER_VAL_INTS = 1,
    SHADER_VAL_FLOATS = 2,
    SHADER_VAL_MATRIX = 3,
    SHADER_VAL_VECTOR = 4,
    SHADER_VAL_TEXTURE = 5,
};

struct ShaderParamDecl {
    char name[SHADER_MAX_NAME];
    int type;  // ShaderParamType
};

struct ShaderParamState {
    int kind;  // ShaderValueKind
    int ivalues[SHADER_MAX_ARR];
    int icount;
    float fvalues[SHADER_MAX_ARR];
    int fcount;
    float mat[16];  // row-major (Ruby Matrix#to_a order)
    float vec[4];
    void* tex;      // Image* or RenderTarget*
    int tex_is_rt;  // 0 = Image, 1 = RenderTarget
};

// Fixed-size snapshot embedded in PictureShader (memcpy-safe, no heap).
struct ShaderSnapshot {
    int nparams;
    char names[SHADER_MAX_PARAMS][SHADER_MAX_NAME];
    int decl_type[SHADER_MAX_PARAMS];
    int kind[SHADER_MAX_PARAMS];
    int ivalues[SHADER_MAX_PARAMS][SHADER_MAX_ARR];
    int icount[SHADER_MAX_PARAMS];
    float fvalues[SHADER_MAX_PARAMS][SHADER_MAX_ARR];
    int fcount[SHADER_MAX_PARAMS];
    float mat[SHADER_MAX_PARAMS][16];
    float vec[SHADER_MAX_PARAMS][4];
    void* tex[SHADER_MAX_PARAMS];
    int tex_is_rt[SHADER_MAX_PARAMS];
};

// ShaderCore - compiled GLSL program + uniform value cache.
//
// The fragment source is a plain GLSL 330 fragment shader ("A:素のGLSLフラグメント").
// Required interface (vertex shader is shared, see shader.cpp):
//   in vec2 vTexCoord; in vec4 vColor; out vec4 FragColor;
//   uniform sampler2D tex0;  // draw source image (unit 0, auto-bound)
// Extra :texture params become "uniform sampler2D <name>;" bound to units 1..N
// in declaration order.
struct ShaderCore : LiveCounted<kLiveShaderCore> {
    unsigned int program;
    bool disposed;

    ShaderParamDecl decls[SHADER_MAX_PARAMS];
    int nparams;

    ShaderParamState states[SHADER_MAX_PARAMS];

    int wrap_s;  // ShaderWrap
    int wrap_t;  // ShaderWrap
    int filter;  // ShaderFilter

    ShaderCore();
    ~ShaderCore();

    void Dispose();
    bool IsDisposed() const { return disposed; }

    int FindParam(const char* name) const;

    // Compile + link. Returns true on success, false + log on failure.
    bool Compile(const char* frag_src, std::string& out_log);
};

// Render entry point used as Picture::render_func (deferred rendering).
void RenderShaderPicture(void* data);

} // namespace dxruby

#endif // DXRUBY_GL_SHADER_H_
