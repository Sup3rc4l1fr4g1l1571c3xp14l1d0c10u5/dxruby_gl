#define GLAD_GL_IMPLEMENTATION
#include <glad/gl.h>
// NOTE: GLFW_INCLUDE_NONE is defined globally via CMakeLists.
#include <GLFW/glfw3.h>

#include "renderer.h"
#include <cstdio>
#include <cstring>
#include <cmath>

namespace dxruby {

// Degrees to radians constant
static const float kDegToRad = 3.14159265358979323846f / 180.0f;

// ============================================================================
// Shader source code (GLSL 330 core)
// ============================================================================

// --- Color shader (flat color lines/boxes) ---
static const char* kColorVertSrc = R"(
#version 330 core
layout(location = 0) in vec2 aPos;
layout(location = 1) in vec4 aColor;
out vec4 vColor;
uniform mat4 uProjection;
void main() {
    gl_Position = uProjection * vec4(aPos, 0.0, 1.0);
    vColor = aColor;
}
)";

static const char* kColorFragSrc = R"(
#version 330 core
in vec4 vColor;
out vec4 FragColor;
void main() {
    FragColor = vColor;
}
)";

// --- Texture shader (textured quads with alpha) ---
static const char* kTextureVertSrc = R"(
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

static const char* kTextureFragSrc = R"(
#version 330 core
in vec2 vTexCoord;
in vec4 vColor;
out vec4 FragColor;
uniform sampler2D uTexture;
void main() {
    FragColor = texture(uTexture, vTexCoord) * vColor;
}
)";

// --- Circle SDF shader (circle outline) ---
static const char* kCircleVertSrc = R"(
#version 330 core
layout(location = 0) in vec2 aPos;
out vec2 vLocalPos;
uniform mat4 uProjection;
uniform vec2 uCenter;
uniform float uRadius;
void main() {
    vLocalPos = aPos - uCenter;
    gl_Position = uProjection * vec4(aPos, 0.0, 1.0);
}
)";

static const char* kCircleFragSrc = R"(
#version 330 core
in vec2 vLocalPos;
out vec4 FragColor;
uniform float uRadius;
uniform float uLineWidth;
uniform vec4 uColor;
void main() {
    float dist = length(vLocalPos);
    float outer = uRadius;
    float inner = uRadius - uLineWidth;
    // Anti-aliased SDF circle outline
    float aa = fwidth(dist);
    float outerEdge = 1.0 - smoothstep(outer - aa, outer + aa, dist);
    float innerEdge = smoothstep(inner - aa, inner + aa, dist);
    float alpha = outerEdge * innerEdge;
    FragColor = vec4(uColor.rgb, uColor.a * alpha);
}
)";

// --- Circle fill SDF shader (filled circle) ---
static const char* kCircleFillVertSrc = R"(
#version 330 core
layout(location = 0) in vec2 aPos;
out vec2 vLocalPos;
uniform mat4 uProjection;
uniform vec2 uCenter;
uniform float uRadius;
void main() {
    vLocalPos = aPos - uCenter;
    gl_Position = uProjection * vec4(aPos, 0.0, 1.0);
}
)";

static const char* kCircleFillFragSrc = R"(
#version 330 core
in vec2 vLocalPos;
out vec4 FragColor;
uniform float uRadius;
uniform vec4 uColor;
void main() {
    float dist = length(vLocalPos);
    // Anti-aliased SDF filled circle
    float aa = fwidth(dist);
    float alpha = 1.0 - smoothstep(uRadius - aa, uRadius + aa, dist);
    FragColor = vec4(uColor.rgb, uColor.a * alpha);
}
)";

// ============================================================================
// Vertex structures
// ============================================================================

struct ColorVertex {
    float x, y;        // position
    float r, g, b, a;  // color
};

struct TextureVertex {
    float x, y;        // position
    float u, v;        // texcoord
    float r, g, b, a;  // color
};

struct CircleVertex {
    float x, y;        // position (no per-vertex color/texcoord)
};

// ============================================================================
// Helper: build orthographic projection matrix (column-major for OpenGL)
// ============================================================================
static void BuildOrthoProjection(float* mat, float left, float right, float bottom, float top) {
    memset(mat, 0, sizeof(float) * 16);
    mat[0]  = 2.0f / (right - left);
    mat[5]  = 2.0f / (top - bottom);
    mat[10] = -1.0f;
    mat[12] = -(right + left) / (right - left);
    mat[13] = -(top + bottom) / (top - bottom);
    mat[14] = 0.0f;
    mat[15] = 1.0f;
}

// ============================================================================
// Singleton
// ============================================================================
// Intentionally leaked (see Window::Instance): ~Renderer -> Shutdown would
// issue GL calls from a static destructor, after the context may be gone.
Renderer& Renderer::Instance() {
    static Renderer* instance = new Renderer();
    return *instance;
}

Renderer::Renderer()
    : shader_color_(0)
    , shader_texture_(0)
    , shader_circle_(0)
    , shader_circlefill_(0)
    , vao_(0)
    , vbo_(0)
    , current_blend_(BLEND_DEFAULT)
    , vp_x_(0), vp_y_(0), vp_w_(0), vp_h_(0)
    , logic_w_(0), logic_h_(0) {
}

Renderer::~Renderer() {
    Shutdown();
}

// ============================================================================
// Init / Shutdown
// ============================================================================
bool Renderer::Init() {
    if (shader_color_ != 0) return true;  // already initialized

    if (!CompileShaders()) {
        fprintf(stderr, "[DXRuby] CompileShaders FAILED!\n");
        return false;
    }
    fprintf(stderr, "[DXRuby] Shaders compiled OK: color=%u texture=%u circle=%u circlefill=%u\n",
            shader_color_, shader_texture_, shader_circle_, shader_circlefill_);

    // Create VAO
    glGenVertexArrays(1, &vao_);
    glBindVertexArray(vao_);

    // Create VBO - large enough for streaming
    glGenBuffers(1, &vbo_);
    glBindBuffer(GL_ARRAY_BUFFER, vbo_);
    // Pre-allocate 64KB for streaming
    glBufferData(GL_ARRAY_BUFFER, 65536, nullptr, GL_DYNAMIC_DRAW);

    glBindVertexArray(0);

    // Initial GL state
    glEnable(GL_BLEND);
    glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
    glDisable(GL_CULL_FACE);    // No face culling for 2D rendering
    glDisable(GL_DEPTH_TEST);   // No depth testing for 2D rendering
    // glEnable(GL_SCISSOR_TEST); // Disabled - may cause issues with some drivers

    return true;
}

void Renderer::Shutdown() {
    if (shader_color_) { glDeleteProgram(shader_color_); shader_color_ = 0; }
    if (shader_texture_) { glDeleteProgram(shader_texture_); shader_texture_ = 0; }
    if (shader_circle_) { glDeleteProgram(shader_circle_); shader_circle_ = 0; }
    if (shader_circlefill_) { glDeleteProgram(shader_circlefill_); shader_circlefill_ = 0; }
    if (vao_) { glDeleteVertexArrays(1, &vao_); vao_ = 0; }
    if (vbo_) { glDeleteBuffers(1, &vbo_); vbo_ = 0; }
}

// ============================================================================
// Shader compilation
// ============================================================================
unsigned int Renderer::CompileShader(const char* source, int type) {
    GLuint shader = glCreateShader(type);
    glShaderSource(shader, 1, &source, nullptr);
    glCompileShader(shader);

    GLint success = 0;
    glGetShaderiv(shader, GL_COMPILE_STATUS, &success);
    if (!success) {
        char log[1024];
        glGetShaderInfoLog(shader, sizeof(log), nullptr, log);
        fprintf(stderr, "[DXRuby] Shader compile error:\n%s\n", log);
        glDeleteShader(shader);
        return 0;
    }
    return shader;
}

unsigned int Renderer::LinkProgram(unsigned int vs, unsigned int fs) {
    GLuint program = glCreateProgram();
    glAttachShader(program, vs);
    glAttachShader(program, fs);
    glLinkProgram(program);

    GLint success = 0;
    glGetProgramiv(program, GL_LINK_STATUS, &success);
    if (!success) {
        char log[1024];
        glGetProgramInfoLog(program, sizeof(log), nullptr, log);
        fprintf(stderr, "[DXRuby] Shader link error:\n%s\n", log);
        glDeleteProgram(program);
        return 0;
    }
    return program;
}

bool Renderer::CompileShaders() {
    // Color shader
    {
        GLuint vs = CompileShader(kColorVertSrc, GL_VERTEX_SHADER);
        GLuint fs = CompileShader(kColorFragSrc, GL_FRAGMENT_SHADER);
        if (!vs || !fs) return false;
        shader_color_ = LinkProgram(vs, fs);
        glDeleteShader(vs);
        glDeleteShader(fs);
        if (!shader_color_) return false;
    }

    // Texture shader
    {
        GLuint vs = CompileShader(kTextureVertSrc, GL_VERTEX_SHADER);
        GLuint fs = CompileShader(kTextureFragSrc, GL_FRAGMENT_SHADER);
        if (!vs || !fs) return false;
        shader_texture_ = LinkProgram(vs, fs);
        glDeleteShader(vs);
        glDeleteShader(fs);
        if (!shader_texture_) return false;
    }

    // Circle SDF shader
    {
        GLuint vs = CompileShader(kCircleVertSrc, GL_VERTEX_SHADER);
        GLuint fs = CompileShader(kCircleFragSrc, GL_FRAGMENT_SHADER);
        if (!vs || !fs) return false;
        shader_circle_ = LinkProgram(vs, fs);
        glDeleteShader(vs);
        glDeleteShader(fs);
        if (!shader_circle_) return false;
    }

    // Circle fill SDF shader
    {
        GLuint vs = CompileShader(kCircleFillVertSrc, GL_VERTEX_SHADER);
        GLuint fs = CompileShader(kCircleFillFragSrc, GL_FRAGMENT_SHADER);
        if (!vs || !fs) return false;
        shader_circlefill_ = LinkProgram(vs, fs);
        glDeleteShader(vs);
        glDeleteShader(fs);
        if (!shader_circlefill_) return false;
    }

    return true;
}

// ============================================================================
// Blend mode
// ============================================================================
void Renderer::SetBlendMode(int blend) {
    current_blend_ = blend;
    switch (blend) {
    case BLEND_NONE:
        glBlendFunc(GL_ONE, GL_ZERO);
        break;
    case BLEND_ADD:
        glBlendFunc(GL_SRC_ALPHA, GL_ONE);
        break;
    case BLEND_ADD2:
        glBlendFunc(GL_ONE, GL_ONE);
        break;
    case BLEND_SUB:
        glBlendFuncSeparate(GL_ZERO, GL_ONE_MINUS_SRC_COLOR, GL_ZERO, GL_ONE_MINUS_SRC_ALPHA);
        break;
    case BLEND_SUB2:
        glBlendFuncSeparate(GL_ZERO, GL_ONE_MINUS_SRC_COLOR, GL_ZERO, GL_ONE);
        break;
    case BLEND_DEFAULT:
    default:
        glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
        break;
    }
}

void Renderer::ResetBlendMode() {
    SetBlendMode(BLEND_DEFAULT);
}

// ============================================================================
// Viewport / Render target
// ============================================================================
void Renderer::SetViewport(int x, int y, int width, int height) {
    vp_x_ = x;
    vp_y_ = y;
    vp_w_ = width;
    vp_h_ = height;
    // Offscreen targets: logical == physical.
    logic_w_ = width;
    logic_h_ = height;
    glViewport(x, y, width, height);
    // glScissor(x, y, width, height);  // disabled with scissor test
}

void Renderer::BeginRenderTarget(unsigned int fbo, int width, int height) {
    glBindFramebuffer(GL_FRAMEBUFFER, fbo);
    SetViewport(0, 0, width, height);
}

// High-DPI screen path: viewport covers the full physical framebuffer
// (glfwGetFramebufferSize), projection stays in logical (DXRuby) coords.
// Must be called every frame (no resize callback) since content-scale can
// change when the window moves between displays.
void Renderer::BeginScreenTarget(unsigned int fbo, int fbw, int fbh,
                                 int logical_w, int logical_h) {
    if (fbw <= 0) fbw = logical_w;
    if (fbh <= 0) fbh = logical_h;
    if (logical_w <= 0) logical_w = fbw;
    if (logical_h <= 0) logical_h = fbh;
    glBindFramebuffer(GL_FRAMEBUFFER, fbo);
    vp_x_ = 0;
    vp_y_ = 0;
    vp_w_ = fbw;
    vp_h_ = fbh;
    logic_w_ = logical_w;
    logic_h_ = logical_h;
    glViewport(0, 0, fbw, fbh);
}

int Renderer::GetLogicalWidth() const {
    return logic_w_ > 0 ? logic_w_ : vp_w_;
}

int Renderer::GetLogicalHeight() const {
    return logic_h_ > 0 ? logic_h_ : vp_h_;
}

void Renderer::EndRenderTarget() {
    glBindFramebuffer(GL_FRAMEBUFFER, 0);
}

// ============================================================================
// Clear
// ============================================================================
void Renderer::Clear(uint8_t a, uint8_t r, uint8_t g, uint8_t b) {
    glClearColor(r / 255.0f, g / 255.0f, b / 255.0f, a / 255.0f);
    glClear(GL_COLOR_BUFFER_BIT);
}

// ============================================================================
// Helper: decompose DXRuby color (0xAARRGGBB) to float components
// ============================================================================
static inline void DecomposeColor(uint32_t color, float& r, float& g, float& b, float& a) {
    float fa, fr, fg, fb;
    DecomposeARGBNormalized(color, fa, fr, fg, fb);
    r = fr;
    g = fg;
    b = fb;
    a = fa;
}

// ============================================================================
// DrawLine
// ============================================================================
void Renderer::DrawLine(int x1, int y1, int x2, int y2, uint32_t color, int blend) {
    SetBlendMode(blend);

    float r, g, b, a;
    DecomposeColor(color, r, g, b, a);

    // Two vertices for a line
    ColorVertex verts[2] = {
        { (float)x1, (float)y1, r, g, b, a },
        { (float)x2, (float)y2, r, g, b, a },
    };

    glUseProgram(shader_color_);

    // Set projection
    float proj[16];
    BuildOrthoProjection(proj, 0.0f, (float)GetLogicalWidth(), (float)GetLogicalHeight(), 0.0f);
    GLint loc = glGetUniformLocation(shader_color_, "uProjection");
    glUniformMatrix4fv(loc, 1, GL_FALSE, proj);

    // Upload vertices
    glBindVertexArray(vao_);
    glBindBuffer(GL_ARRAY_BUFFER, vbo_);
    glBufferData(GL_ARRAY_BUFFER, sizeof(verts), verts, GL_DYNAMIC_DRAW);

    // ColorVertex layout: location 0 = pos(vec2), location 1 = color(vec4)
    glEnableVertexAttribArray(0);
    glEnableVertexAttribArray(1);
    glDisableVertexAttribArray(2);  // Not used by color shader
    glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, sizeof(ColorVertex), (void*)0);
    glVertexAttribPointer(1, 4, GL_FLOAT, GL_FALSE, sizeof(ColorVertex), (void*)(2 * sizeof(float)));

    glDrawArrays(GL_LINES, 0, 2);

    glDisableVertexAttribArray(0);
    glDisableVertexAttribArray(1);
    glBindVertexArray(0);

    ResetBlendMode();
}

// ============================================================================
// DrawBoxFill
// ============================================================================
void Renderer::DrawBoxFill(int x1, int y1, int x2, int y2, uint32_t color, int blend) {
    SetBlendMode(blend);

    float r, g, b, a;
    DecomposeColor(color, r, g, b, a);

    // Two triangles forming a quad (6 vertices)
    ColorVertex verts[6] = {
        { (float)x1, (float)y1, r, g, b, a },
        { (float)x2, (float)y1, r, g, b, a },
        { (float)x2, (float)y2, r, g, b, a },

        { (float)x1, (float)y1, r, g, b, a },
        { (float)x2, (float)y2, r, g, b, a },
        { (float)x1, (float)y2, r, g, b, a },
    };

    glUseProgram(shader_color_);

    float proj[16];
    BuildOrthoProjection(proj, 0.0f, (float)GetLogicalWidth(), (float)GetLogicalHeight(), 0.0f);
    GLint loc = glGetUniformLocation(shader_color_, "uProjection");
    glUniformMatrix4fv(loc, 1, GL_FALSE, proj);

    glBindVertexArray(vao_);
    glBindBuffer(GL_ARRAY_BUFFER, vbo_);
    glBufferData(GL_ARRAY_BUFFER, sizeof(verts), verts, GL_DYNAMIC_DRAW);

    // ColorVertex layout: location 0 = pos(vec2), location 1 = color(vec4)
    glEnableVertexAttribArray(0);
    glEnableVertexAttribArray(1);
    glDisableVertexAttribArray(2);  // Not used by color shader
    glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, sizeof(ColorVertex), (void*)0);
    glVertexAttribPointer(1, 4, GL_FLOAT, GL_FALSE, sizeof(ColorVertex), (void*)(2 * sizeof(float)));

    glDrawArrays(GL_TRIANGLES, 0, 6);

    glDisableVertexAttribArray(0);
    glDisableVertexAttribArray(1);
    glBindVertexArray(0);

    ResetBlendMode();
}

// ============================================================================
// DrawCircle (outline using SDF shader)
// ============================================================================
// AA padding around the circle bounding quad (SDF edge smoothing margin).
static constexpr float kCircleAAPad = 2.0f;
// Outline width for DrawCircle (1 logical pixel).
static constexpr float kCircleLineWidth = 1.0f;

void Renderer::DrawCircleQuad(unsigned int program, int cx, int cy, int r,
                              float cr, float cg, float cb, float ca,
                              float line_width) {
    // Bounding box of the circle (with some padding for AA)
    float pad = kCircleAAPad;
    float fx = (float)(cx - r) - pad;
    float fy = (float)(cy - r) - pad;
    float fw = (float)(r * 2) + pad * 2;
    float fh = (float)(r * 2) + pad * 2;

    // Two triangles forming a quad
    CircleVertex verts[6] = {
        { fx,      fy },
        { fx + fw, fy },
        { fx + fw, fy + fh },

        { fx,      fy },
        { fx + fw, fy + fh },
        { fx,      fy + fh },
    };

    glUseProgram(program);

    float proj[16];
    BuildOrthoProjection(proj, 0.0f, (float)GetLogicalWidth(), (float)GetLogicalHeight(), 0.0f);
    GLint locProj = glGetUniformLocation(program, "uProjection");
    glUniformMatrix4fv(locProj, 1, GL_FALSE, proj);

    GLint locCenter = glGetUniformLocation(program, "uCenter");
    glUniform2f(locCenter, (float)cx, (float)cy);

    GLint locRadius = glGetUniformLocation(program, "uRadius");
    glUniform1f(locRadius, (float)r);

    if (line_width >= 0.0f) {
        GLint locLineWidth = glGetUniformLocation(program, "uLineWidth");
        glUniform1f(locLineWidth, line_width);
    }

    GLint locColor = glGetUniformLocation(program, "uColor");
    glUniform4f(locColor, cr, cg, cb, ca);

    glBindVertexArray(vao_);
    glBindBuffer(GL_ARRAY_BUFFER, vbo_);
    glBufferData(GL_ARRAY_BUFFER, sizeof(verts), verts, GL_DYNAMIC_DRAW);

    // CircleVertex layout: location 0 = pos(vec2) only
    glEnableVertexAttribArray(0);
    glDisableVertexAttribArray(1);  // Not used by circle shader
    glDisableVertexAttribArray(2);  // Not used by circle shader
    glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, sizeof(CircleVertex), (void*)0);

    glDrawArrays(GL_TRIANGLES, 0, 6);

    glDisableVertexAttribArray(0);
    glBindVertexArray(0);
}

void Renderer::DrawCircle(int cx, int cy, int r, uint32_t color, int alpha, int blend) {
    SetBlendMode(blend);

    float cr, cg, cb, ca;
    DecomposeColor(color, cr, cg, cb, ca);
    // Override alpha with the explicit alpha parameter
    ca = alpha * kByteToFloatScale;

    DrawCircleQuad(shader_circle_, cx, cy, r, cr, cg, cb, ca, kCircleLineWidth);

    ResetBlendMode();
}

// ============================================================================
// DrawCircleFill (filled circle using SDF shader)
// ============================================================================
void Renderer::DrawCircleFill(int cx, int cy, int r, uint32_t color, int alpha, int blend) {
    SetBlendMode(blend);

    float cr, cg, cb, ca;
    DecomposeColor(color, cr, cg, cb, ca);
    ca = alpha * kByteToFloatScale;

    DrawCircleQuad(shader_circlefill_, cx, cy, r, cr, cg, cb, ca, -1.0f);

    ResetBlendMode();
}

// ============================================================================
// DrawTexturedQuad
// ============================================================================
void Renderer::DrawTexturedQuad(unsigned int tex_id,
                                float x, float y, float w, float h,
                                float tu1, float tv1, float tu2, float tv2,
                                int alpha, int blend,
                                uint32_t color) {
    SetBlendMode(blend);

    float a = alpha / 255.0f;
    float cr, cg, cb, ca;
    DecomposeColor(color, cr, cg, cb, ca);
    // Use alpha from parameter, RGB from color tint
    float vr = cr, vg = cg, vb = cb;

    TextureVertex verts[6] = {
        // Triangle 1
        { x,     y,     tu1, tv1, vr, vg, vb, a },
        { x + w, y,     tu2, tv1, vr, vg, vb, a },
        { x + w, y + h, tu2, tv2, vr, vg, vb, a },
        // Triangle 2
        { x,     y,     tu1, tv1, vr, vg, vb, a },
        { x + w, y + h, tu2, tv2, vr, vg, vb, a },
        { x,     y + h, tu1, tv2, vr, vg, vb, a },
    };

    glUseProgram(shader_texture_);

    float proj[16];
    BuildOrthoProjection(proj, 0.0f, (float)GetLogicalWidth(), (float)GetLogicalHeight(), 0.0f);
    GLint locProj = glGetUniformLocation(shader_texture_, "uProjection");
    glUniformMatrix4fv(locProj, 1, GL_FALSE, proj);

    // Bind texture
    glActiveTexture(GL_TEXTURE0);
    glBindTexture(GL_TEXTURE_2D, tex_id);
    GLint locTex = glGetUniformLocation(shader_texture_, "uTexture");
    glUniform1i(locTex, 0);

    glBindVertexArray(vao_);
    glBindBuffer(GL_ARRAY_BUFFER, vbo_);
    glBufferData(GL_ARRAY_BUFFER, sizeof(verts), verts, GL_DYNAMIC_DRAW);

    // position (location 0), texcoord (location 1), color (location 2)
    glEnableVertexAttribArray(0);
    glEnableVertexAttribArray(1);
    glEnableVertexAttribArray(2);
    glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, sizeof(TextureVertex), (void*)0);
    glVertexAttribPointer(1, 2, GL_FLOAT, GL_FALSE, sizeof(TextureVertex), (void*)(2 * sizeof(float)));
    glVertexAttribPointer(2, 4, GL_FLOAT, GL_FALSE, sizeof(TextureVertex), (void*)(4 * sizeof(float)));

    glDrawArrays(GL_TRIANGLES, 0, 6);

    glDisableVertexAttribArray(0);
    glDisableVertexAttribArray(1);
    glDisableVertexAttribArray(2);
    glBindVertexArray(0);

    glBindTexture(GL_TEXTURE_2D, 0);
    ResetBlendMode();
}

// ============================================================================
// DrawTexturedQuadEx (with rotation and scale)
// ============================================================================
void Renderer::DrawTexturedQuadEx(unsigned int tex_id,
                                  float x, float y,
                                  float w, float h,
                                  float tu1, float tv1, float tu2, float tv2,
                                  float angle, float sx, float sy,
                                  float cx, float cy,
                                  int alpha, int blend,
                                  uint32_t color) {
    SetBlendMode(blend);

    float a = alpha / 255.0f;
    float cr, cg, cb, ca;
    DecomposeColor(color, cr, cg, cb, ca);
    float vr = cr, vg = cg, vb = cb;

    // Compute rotation matrix: convert degrees → radians (DXRuby uses degrees)
    float radians = angle * kDegToRad;
    float cosA = cosf(radians);
    float sinA = sinf(radians);

    // Transform function: rotate around (cx, cy) then scale, then translate
    // The center of rotation in local space is (cx, cy) relative to the quad origin
    auto transform = [&](float px, float py) -> std::pair<float, float> {
        // Translate to origin (center of rotation)
        float dx = px - cx;
        float dy = py - cy;
        // Scale
        dx *= sx;
        dy *= sy;
        // Rotate
        float rx = dx * cosA - dy * sinA;
        float ry = dx * sinA + dy * cosA;
        // Translate back
        return { rx + cx + x, ry + cy + y };
    };

    // Four corners of the quad
    auto [x0, y0] = transform(0.0f, 0.0f);
    auto [x1, y1] = transform(w, 0.0f);
    auto [x2, y2] = transform(w, h);
    auto [x3, y3] = transform(0.0f, h);

    TextureVertex verts[6] = {
        // Triangle 1
        { x0, y0, tu1, tv1, 1.0f, 1.0f, 1.0f, a },
        { x1, y1, tu2, tv1, 1.0f, 1.0f, 1.0f, a },
        { x2, y2, tu2, tv2, 1.0f, 1.0f, 1.0f, a },
        // Triangle 2
        { x0, y0, tu1, tv1, 1.0f, 1.0f, 1.0f, a },
        { x2, y2, tu2, tv2, 1.0f, 1.0f, 1.0f, a },
        { x3, y3, tu1, tv2, 1.0f, 1.0f, 1.0f, a },
    };

    glUseProgram(shader_texture_);

    float proj[16];
    BuildOrthoProjection(proj, 0.0f, (float)GetLogicalWidth(), (float)GetLogicalHeight(), 0.0f);
    GLint locProj = glGetUniformLocation(shader_texture_, "uProjection");
    glUniformMatrix4fv(locProj, 1, GL_FALSE, proj);

    glActiveTexture(GL_TEXTURE0);
    glBindTexture(GL_TEXTURE_2D, tex_id);
    GLint locTex = glGetUniformLocation(shader_texture_, "uTexture");
    glUniform1i(locTex, 0);

    glBindVertexArray(vao_);
    glBindBuffer(GL_ARRAY_BUFFER, vbo_);
    glBufferData(GL_ARRAY_BUFFER, sizeof(verts), verts, GL_DYNAMIC_DRAW);

    glEnableVertexAttribArray(0);
    glEnableVertexAttribArray(1);
    glEnableVertexAttribArray(2);
    glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, sizeof(TextureVertex), (void*)0);
    glVertexAttribPointer(1, 2, GL_FLOAT, GL_FALSE, sizeof(TextureVertex), (void*)(2 * sizeof(float)));
    glVertexAttribPointer(2, 4, GL_FLOAT, GL_FALSE, sizeof(TextureVertex), (void*)(4 * sizeof(float)));

    glDrawArrays(GL_TRIANGLES, 0, 6);

    glDisableVertexAttribArray(0);
    glDisableVertexAttribArray(1);
    glDisableVertexAttribArray(2);
    glBindVertexArray(0);

    glBindTexture(GL_TEXTURE_2D, 0);
    ResetBlendMode();
}

void Renderer::DrawMorphedQuad(unsigned int tex_id,
                                float x1, float y1, float x2, float y2,
                                float x3, float y3, float x4, float y4,
                                float tu1, float tv1, float tu2, float tv2,
                                int dividex, int dividey,
                                int alpha, int blend,
                                uint32_t color) {
    SetBlendMode(blend);

    float a = alpha / 255.0f;
    float cr, cg, cb, ca;
    DecomposeColor(color, cr, cg, cb, ca);

    // Bilinear interpolation between 4 corners
    // P0=(x1,y1) P1=(x2,y2) P2=(x3,y3) P3=(x4,y4)
    // Subdivide into dividex * dividey quads
    int dx = (dividex < 1) ? 1 : dividex;
    int dy = (dividey < 1) ? 1 : dividey;

    auto lerp = [](float a, float b, float t) -> float { return a + (b - a) * t; };

    // Get interpolated position at (u, v) where u,v in [0,1]
    auto getPos = [&](float u, float v) -> std::pair<float, float> {
        float top_x = lerp(x1, x2, u);
        float top_y = lerp(y1, y2, u);
        float bot_x = lerp(x4, x3, u);
        float bot_y = lerp(y4, y3, u);
        return { lerp(top_x, bot_x, v), lerp(top_y, bot_y, v) };
    };

    glUseProgram(shader_texture_);

    float proj[16];
    BuildOrthoProjection(proj, 0.0f, (float)GetLogicalWidth(), (float)GetLogicalHeight(), 0.0f);
    GLint locProj = glGetUniformLocation(shader_texture_, "uProjection");
    glUniformMatrix4fv(locProj, 1, GL_FALSE, proj);

    glActiveTexture(GL_TEXTURE0);
    glBindTexture(GL_TEXTURE_2D, tex_id);
    GLint locTex = glGetUniformLocation(shader_texture_, "uTexture");
    glUniform1i(locTex, 0);

    glBindVertexArray(vao_);
    glBindBuffer(GL_ARRAY_BUFFER, vbo_);

    // Draw each subdivided quad as 2 triangles
    for (int iy = 0; iy < dy; iy++) {
        for (int ix = 0; ix < dx; ix++) {
            float u0 = (float)ix / dx;
            float u1 = (float)(ix + 1) / dx;
            float v0 = (float)iy / dy;
            float v1 = (float)(iy + 1) / dy;

            auto [px0, py0] = getPos(u0, v0);
            auto [px1, py1] = getPos(u1, v0);
            auto [px2, py2] = getPos(u1, v1);
            auto [px3, py3] = getPos(u0, v1);

            float s0 = lerp(tu1, tu2, u0);
            float s1 = lerp(tu1, tu2, u1);
            float t0 = lerp(tv1, tv2, v0);
            float t1 = lerp(tv1, tv2, v1);

            TextureVertex verts[6] = {
                { px0, py0, s0, t0, 1.0f, 1.0f, 1.0f, a },
                { px1, py1, s1, t0, 1.0f, 1.0f, 1.0f, a },
                { px2, py2, s1, t1, 1.0f, 1.0f, 1.0f, a },
                { px0, py0, s0, t0, 1.0f, 1.0f, 1.0f, a },
                { px2, py2, s1, t1, 1.0f, 1.0f, 1.0f, a },
                { px3, py3, s0, t1, 1.0f, 1.0f, 1.0f, a },
            };

            glBufferData(GL_ARRAY_BUFFER, sizeof(verts), verts, GL_DYNAMIC_DRAW);

            glEnableVertexAttribArray(0);
            glEnableVertexAttribArray(1);
            glEnableVertexAttribArray(2);
            glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, sizeof(TextureVertex), (void*)0);
            glVertexAttribPointer(1, 2, GL_FLOAT, GL_FALSE, sizeof(TextureVertex), (void*)(2 * sizeof(float)));
            glVertexAttribPointer(2, 4, GL_FLOAT, GL_FALSE, sizeof(TextureVertex), (void*)(4 * sizeof(float)));

            glDrawArrays(GL_TRIANGLES, 0, 6);
        }
    }

    glDisableVertexAttribArray(0);
    glDisableVertexAttribArray(1);
    glDisableVertexAttribArray(2);
    glBindVertexArray(0);

    glBindTexture(GL_TEXTURE_2D, 0);
    ResetBlendMode();
}

} // namespace dxruby
