#include "shader.h"
#include "renderer.h"
#include "render_target.h"
#include "picture.h"
#include "image.h"
#include <glad/gl.h>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <string>
#include <vector>

namespace dxruby {

// ============================================================================
// Shared vertex shader for user programs (B案: vTexCoord + vColor).
// Fragment must declare:
//   in vec2 vTexCoord; in vec4 vColor; out vec4 FragColor;
//   uniform sampler2D tex0;
// ============================================================================

static const char* kShaderVertSrc = R"(
#version 330 core
layout(location = 0) in vec2 aPos;
layout(location = 1) in vec2 aTexCoord;
layout(location = 2) in vec4 aColor;
out vec2 vTexCoord;
out vec4 vColor;
uniform mat4 uProjection;
void main() {
    gl_Position = uProjection * vec4(aPos, 0.0, 1.0);
    vTexCoord = aTexCoord;
    vColor = aColor;
}
)";

struct ShaderVertex {
    float x, y;
    float u, v;
    float r, g, b, a;
};

// Own VAO/VBO for shader quads (separate from Renderer internals).
static unsigned int s_vao = 0;
static unsigned int s_vbo = 0;

static void BuildOrtho(float* mat, float left, float right, float bottom, float top) {
    memset(mat, 0, sizeof(float) * 16);
    mat[0]  = 2.0f / (right - left);
    mat[5]  = 2.0f / (top - bottom);
    mat[10] = -1.0f;
    mat[12] = -(right + left) / (right - left);
    mat[13] = -(top + bottom) / (top - bottom);
    mat[14] = 0.0f;
    mat[15] = 1.0f;
}

static unsigned int CompileOne(const char* source, int type, std::string& out_log) {
    unsigned int sh = glCreateShader((GLenum)type);
    glShaderSource(sh, 1, &source, nullptr);
    glCompileShader(sh);
    GLint ok = 0;
    glGetShaderiv(sh, GL_COMPILE_STATUS, &ok);
    if (!ok) {
        char log[4096];
        glGetShaderInfoLog(sh, sizeof(log), nullptr, log);
        out_log += log;
        out_log += "\n";
        glDeleteShader(sh);
        return 0;
    }
    return sh;
}

// ============================================================================
// ShaderCore
// ============================================================================

ShaderCore::ShaderCore()
    : program(0)
    , disposed(false)
    , nparams(0)
    , wrap_s(SHADER_WRAP_CLAMP)
    , wrap_t(SHADER_WRAP_CLAMP)
    , filter(SHADER_FILTER_LINEAR) {
    memset(decls, 0, sizeof(decls));
    memset(states, 0, sizeof(states));
}

ShaderCore::~ShaderCore() {
    Dispose();
}

void ShaderCore::Dispose() {
    if (program != 0) {
        glDeleteProgram(program);
        program = 0;
    }
    disposed = true;
}

int ShaderCore::FindParam(const char* name) const {
    if (!name) return -1;
    for (int i = 0; i < nparams; i++) {
        if (strcmp(decls[i].name, name) == 0) return i;
    }
    return -1;
}

bool ShaderCore::Compile(const char* frag_src, std::string& out_log) {
    if (!frag_src || !frag_src[0]) {
        out_log = "empty fragment source";
        return false;
    }
    std::string frag;
    // Prepend #version if the user did not specify one.
    if (strstr(frag_src, "#version") == nullptr) {
        frag = "#version 330 core\n";
    }
    frag += frag_src;

    unsigned int vs = CompileOne(kShaderVertSrc, GL_VERTEX_SHADER, out_log);
    if (!vs) return false;
    unsigned int fs = CompileOne(frag.c_str(), GL_FRAGMENT_SHADER, out_log);
    if (!fs) {
        glDeleteShader(vs);
        return false;
    }
    unsigned int prog = glCreateProgram();
    glAttachShader(prog, vs);
    glAttachShader(prog, fs);
    glLinkProgram(prog);
    glDeleteShader(vs);
    glDeleteShader(fs);

    GLint ok = 0;
    glGetProgramiv(prog, GL_LINK_STATUS, &ok);
    if (!ok) {
        char log[4096];
        glGetProgramInfoLog(prog, sizeof(log), nullptr, log);
        out_log += log;
        out_log += "\n";
        glDeleteProgram(prog);
        return false;
    }
    if (program != 0) glDeleteProgram(program);
    program = prog;
    disposed = false;
    return true;
}

// ============================================================================
// Uniform application from a snapshot
// ============================================================================

static GLint ULoc(unsigned int prog, const char* name) {
    return glGetUniformLocation(prog, name);
}

// Ruby Matrix is row-major; transpose manually, upload column-major.
static void UploadMatrixT(const float* row_major, float* out_col_major) {
    for (int r = 0; r < 4; r++)
        for (int c = 0; c < 4; c++)
            out_col_major[c * 4 + r] = row_major[r * 4 + c];
}

static void ApplySnapshot(unsigned int prog, const ShaderSnapshot& snap,
                           std::vector<unsigned int>& bound_tex) {
    int unit = 1;  // unit 0 is tex0 (bound by caller)
    for (int i = 0; i < snap.nparams; i++) {
        const char* name = snap.names[i];
        GLint loc = ULoc(prog, name);
        int kind = snap.kind[i];
        if (kind == SHADER_VAL_UNSET) continue;

        if (kind == SHADER_VAL_TEXTURE) {
            unsigned int tex_id = 0;
            if (snap.tex[i]) {
                if (snap.tex_is_rt[i]) {
                    RenderTarget* rt = static_cast<RenderTarget*>(snap.tex[i]);
                    if (rt && !rt->IsDisposed() && rt->texture) {
                        if (!rt->picture_list.empty()) {
                            rt->Render(rt->fbo);
                            rt->ClearPictures();
                        }
                        tex_id = rt->texture->gl_id;
                    }
                } else {
                    Image* img = static_cast<Image*>(snap.tex[i]);
                    if (img && !img->IsDisposed() && img->texture) {
                        img->texture->EnsureUploaded();
                        tex_id = img->texture->gl_id;
                    }
                }
            }
            if (loc >= 0 && tex_id != 0) {
                glActiveTexture((GLenum)(GL_TEXTURE0 + unit));
                glBindTexture(GL_TEXTURE_2D, tex_id);
                glUniform1i(loc, unit);
                bound_tex.push_back(tex_id);
                unit++;
            }
            continue;
        }

        if (loc < 0) continue;  // optimized out; still counted unit above only for textures
        switch (kind) {
        case SHADER_VAL_INTS: {
            int n = snap.icount[i];
            if (n <= 0) break;
            if (n == 1) glUniform1i(loc, snap.ivalues[i][0]);
            else if (n == 2) glUniform2i(loc, snap.ivalues[i][0], snap.ivalues[i][1]);
            else if (n == 3) glUniform3i(loc, snap.ivalues[i][0], snap.ivalues[i][1], snap.ivalues[i][2]);
            else if (n == 4) glUniform4i(loc, snap.ivalues[i][0], snap.ivalues[i][1], snap.ivalues[i][2], snap.ivalues[i][3]);
            else glUniform1iv(loc, n, snap.ivalues[i]);
            break;
        }
        case SHADER_VAL_FLOATS: {
            int n = snap.fcount[i];
            if (n <= 0) break;
            if (n == 1) glUniform1f(loc, snap.fvalues[i][0]);
            else if (n == 2) glUniform2f(loc, snap.fvalues[i][0], snap.fvalues[i][1]);
            else if (n == 3) glUniform3f(loc, snap.fvalues[i][0], snap.fvalues[i][1], snap.fvalues[i][2]);
            else if (n == 4) glUniform4f(loc, snap.fvalues[i][0], snap.fvalues[i][1], snap.fvalues[i][2], snap.fvalues[i][3]);
            else glUniform1fv(loc, n, snap.fvalues[i]);
            break;
        }
        case SHADER_VAL_MATRIX: {
            float col[16];
            UploadMatrixT(snap.mat[i], col);
            glUniformMatrix4fv(loc, 1, GL_FALSE, col);
            break;
        }
        case SHADER_VAL_VECTOR:
            glUniform4f(loc, snap.vec[i][0], snap.vec[i][1], snap.vec[i][2], snap.vec[i][3]);
            break;
        default:
            break;
        }
    }
}

static int ToGLWrap(int w) {
    switch (w) {
    case SHADER_WRAP_REPEAT: return GL_REPEAT;
    case SHADER_WRAP_BORDER: return GL_CLAMP_TO_BORDER;
    case SHADER_WRAP_CLAMP:
    default: return GL_CLAMP_TO_EDGE;
    }
}

// Set sampler params on the texture bound to the CURRENT unit.
// Leaves the texture bound (caller manages unit bindings explicitly).
static void ApplySamplerState(unsigned int tex_id, int wrap_s, int wrap_t, int filter) {
    glBindTexture(GL_TEXTURE_2D, tex_id);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, ToGLWrap(wrap_s));
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, ToGLWrap(wrap_t));
    GLint f = (filter == SHADER_FILTER_NEAREST) ? GL_NEAREST : GL_LINEAR;
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, f);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, f);
    if (wrap_s == SHADER_WRAP_BORDER || wrap_t == SHADER_WRAP_BORDER) {
        const GLfloat border[4] = { 0.0f, 0.0f, 0.0f, 0.0f };
        glTexParameterfv(GL_TEXTURE_2D, GL_TEXTURE_BORDER_COLOR, border);
    }
}

static void RestoreSamplerState(unsigned int tex_id) {
    glBindTexture(GL_TEXTURE_2D, tex_id);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    // Restore the library default (TEXF_POINT == GL_NEAREST).
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST);
}

// ============================================================================
// Deferred-render entry point
// ============================================================================

// ============================================================================
// Deferred-render entry point (behavior-preserving split of phases)
// ============================================================================

// Resolved draw source: GL texture + UVs + logical size.
struct ShaderSource {
    unsigned int tex_id = 0;
    float tu1 = 0.0f, tv1 = 0.0f, tu2 = 1.0f, tv2 = 1.0f;
    float w = 0.0f, h = 0.0f;
};

// Resolve source texture + UVs (RT flush vs Image upload share). False = skip.
static bool ResolveShaderSource(PictureShader* p, ShaderSource* out) {
    if (p->src_is_rt) {
        RenderTarget* src = static_cast<RenderTarget*>(p->src);
        if (!src || src->IsDisposed() || !src->texture) return false;
        if (!src->picture_list.empty()) {
            src->Render(src->fbo);
            src->ClearPictures();
        }
        out->tex_id = src->texture->gl_id;
        out->w = (float)src->width;
        out->h = (float)src->height;
        out->tu1 = 0.0f; out->tv1 = 1.0f; out->tu2 = 1.0f; out->tv2 = 0.0f;  // V-flip (FBO texture)
    } else {
        Image* img = static_cast<Image*>(p->src);
        if (!img || img->IsDisposed() || !img->texture) return false;
        img->texture->EnsureUploaded();
        out->tex_id = img->texture->gl_id;
        out->w = (float)img->width;
        out->h = (float)img->height;
        out->tu1 = img->x / (float)img->texture->width;
        out->tv1 = img->y / (float)img->texture->height;
        out->tu2 = (img->x + img->width) / (float)img->texture->width;
        out->tv2 = (img->y + img->height) / (float)img->texture->height;
    }
    return out->tex_id != 0;
}

// Tinted vertex color for the draw (ex values or opaque white).
struct ShaderTint {
    float r = 1.0f, g = 1.0f, b = 1.0f, a = 1.0f;
};

// Bind program, upload projection + tex0 + snapshot params.
// Split for readability — GL order preserved.
static ShaderTint UploadShaderState(unsigned int prog, PictureShader* p,
                                    const ShaderSource& src,
                                    std::vector<unsigned int>* bound_extra) {
    // draw_shader: alpha=0xff, blend=0. draw_ex with :shader uses ex values.
    ShaderTint tint;
    int blend = 0;
    if (p->use_ex) {
        blend = p->ex_blend;
        float fa, fr, fg, fb;
        DecomposeARGBNormalized(p->ex_color, fa, fr, fg, fb);
        tint.r = fr;
        tint.g = fg;
        tint.b = fb;
        tint.a = p->ex_alpha * kByteToFloatScale;
    }
    Renderer::Instance().SetBlendMode(blend);

    glUseProgram(prog);

    // Projection: use the logical (DXRuby) size tracked by the Renderer,
    // not the physical GL_VIEWPORT (differs on Retina / High-DPI).
    float proj_w = (float)Renderer::Instance().GetLogicalWidth();
    float proj_h = (float)Renderer::Instance().GetLogicalHeight();
    if (proj_w <= 0 || proj_h <= 0) {
        GLint vp[4];
        glGetIntegerv(GL_VIEWPORT, vp);
        proj_w = (float)vp[2];
        proj_h = (float)vp[3];
    }
    float proj[16];
    BuildOrtho(proj, 0.0f, proj_w, proj_h, 0.0f);
    GLint locProj = ULoc(prog, "uProjection");
    if (locProj >= 0) glUniformMatrix4fv(locProj, 1, GL_FALSE, proj);

    // Bind tex0 to unit 0.
    glActiveTexture(GL_TEXTURE0);
    ApplySamplerState(src.tex_id, p->wrap_s, p->wrap_t, p->filter);
    glBindTexture(GL_TEXTURE_2D, src.tex_id);
    GLint locTex0 = ULoc(prog, "tex0");
    if (locTex0 >= 0) glUniform1i(locTex0, 0);

    // Extra params.
    ApplySnapshot(prog, p->snap, *bound_extra);
    for (size_t k = 0; k < bound_extra->size(); k++) {
        glActiveTexture((GLenum)(GL_TEXTURE0 + 1 + (int)k));
        glBindTexture(GL_TEXTURE_2D, (*bound_extra)[k]);
        ApplySamplerState((*bound_extra)[k], p->wrap_s, p->wrap_t, p->filter);
    }
    return tint;
}

// Emit the transformed quad and draw it.
static void EmitShaderQuad(PictureShader* p, const ShaderSource& src,
                           const ShaderTint& tint) {
    float w = src.w, h = src.h;
    // Quad geometry. draw_ex with :shader applies rotation/scale/center
    // (same CPU transform as Renderer::DrawTexturedQuadEx).
    float qx0, qy0, qx1, qy1, qx2, qy2, qx3, qy3;
    if (p->use_ex) {
        float cx = p->centerx < 0 ? w / 2.0f : p->centerx;
        float cy = p->centery < 0 ? h / 2.0f : p->centery;
        const float rad = p->angle * 3.14159265358979323846f / 180.0f;
        const float cosA = cosf(rad);
        const float sinA = sinf(rad);
        const float sx = p->scalex;
        const float sy = p->scaley;
        auto tx = [&](float px, float py, float& ox, float& oy) {
            float dx = (px - cx) * sx;
            float dy = (py - cy) * sy;
            ox = dx * cosA - dy * sinA + cx + (float)p->x;
            oy = dx * sinA + dy * cosA + cy + (float)p->y;
        };
        tx(0.0f, 0.0f, qx0, qy0);
        tx(w, 0.0f, qx1, qy1);
        tx(w, h, qx2, qy2);
        tx(0.0f, h, qx3, qy3);
    } else {
        qx0 = (float)p->x;     qy0 = (float)p->y;
        qx1 = (float)p->x + w; qy1 = (float)p->y;
        qx2 = (float)p->x + w; qy2 = (float)p->y + h;
        qx3 = (float)p->x;     qy3 = (float)p->y + h;
    }
    if (s_vao == 0) {
        glGenVertexArrays(1, &s_vao);
        glGenBuffers(1, &s_vbo);
        glBindVertexArray(s_vao);
        glBindBuffer(GL_ARRAY_BUFFER, s_vbo);
        glBufferData(GL_ARRAY_BUFFER, 65536, nullptr, GL_DYNAMIC_DRAW);
        glBindVertexArray(0);
    }
    float vcr = tint.r, vcg = tint.g, vcb = tint.b, vca = tint.a;
    ShaderVertex verts[6] = {
        { qx0, qy0, src.tu1, src.tv1, vcr, vcg, vcb, vca },
        { qx1, qy1, src.tu2, src.tv1, vcr, vcg, vcb, vca },
        { qx2, qy2, src.tu2, src.tv2, vcr, vcg, vcb, vca },
        { qx0, qy0, src.tu1, src.tv1, vcr, vcg, vcb, vca },
        { qx2, qy2, src.tu2, src.tv2, vcr, vcg, vcb, vca },
        { qx3, qy3, src.tu1, src.tv2, vcr, vcg, vcb, vca },
    };
    glBindVertexArray(s_vao);
    glBindBuffer(GL_ARRAY_BUFFER, s_vbo);
    glBufferData(GL_ARRAY_BUFFER, sizeof(verts), verts, GL_DYNAMIC_DRAW);
    glEnableVertexAttribArray(0);
    glEnableVertexAttribArray(1);
    glEnableVertexAttribArray(2);
    glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, sizeof(ShaderVertex), (void*)0);
    glVertexAttribPointer(1, 2, GL_FLOAT, GL_FALSE, sizeof(ShaderVertex), (void*)(2 * sizeof(float)));
    glVertexAttribPointer(2, 4, GL_FLOAT, GL_FALSE, sizeof(ShaderVertex), (void*)(4 * sizeof(float)));
    glDrawArrays(GL_TRIANGLES, 0, 6);
    glDisableVertexAttribArray(0);
    glDisableVertexAttribArray(1);
    glDisableVertexAttribArray(2);
    glBindVertexArray(0);
}

// Restore sampler state (textures are shared objects) + unbind used units.
static void RestoreShaderState(unsigned int tex_id,
                               const std::vector<unsigned int>& bound_extra) {
    for (size_t k = 0; k < bound_extra.size(); k++) {
        glActiveTexture((GLenum)(GL_TEXTURE0 + 1 + (int)k));
        RestoreSamplerState(bound_extra[k]);
        glBindTexture(GL_TEXTURE_2D, 0);
    }
    glActiveTexture(GL_TEXTURE0);
    RestoreSamplerState(tex_id);
    glBindTexture(GL_TEXTURE_2D, 0);
    glUseProgram(0);
}

void RenderShaderPicture(void* data) {
    PictureShader* p = static_cast<PictureShader*>(data);
    ShaderCore* core = static_cast<ShaderCore*>(p->core);
    if (!core || core->IsDisposed() || core->program == 0) return;

    ShaderSource src;
    if (!ResolveShaderSource(p, &src)) return;

    std::vector<unsigned int> bound_extra;
    ShaderTint tint = UploadShaderState(core->program, p, src, &bound_extra);

    EmitShaderQuad(p, src, tint);

    RestoreShaderState(src.tex_id, bound_extra);

    Renderer::Instance().ResetBlendMode();
}

} // namespace dxruby
