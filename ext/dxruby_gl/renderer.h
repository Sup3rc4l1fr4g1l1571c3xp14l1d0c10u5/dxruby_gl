#ifndef DXRUBY_GL_RENDERER_H_
#define DXRUBY_GL_RENDERER_H_

#include "common.h"

namespace dxruby {

// OpenGL renderer - handles all low-level GL drawing
class Renderer {
public:
    static Renderer& Instance();

    bool Init();
    void Shutdown();

    // Setup for rendering to a render target (or screen)
    // NOTE: width/height double as the logical (projection) size.
    void BeginRenderTarget(unsigned int fbo, int width, int height);
    // Setup for rendering to the screen (default framebuffer) on High-DPI:
    // glViewport uses physical pixels (fbw/fbh from glfwGetFramebufferSize),
    // while the orthographic projection uses logical coords (logical_w/h).
    void BeginScreenTarget(unsigned int fbo, int fbw, int fbh,
                           int logical_w, int logical_h);
    void EndRenderTarget();

    // Logical (DXRuby coordinate) size used for the projection matrix.
    // Falls back to the physical viewport size when no screen target is active.
    int GetLogicalWidth() const;
    int GetLogicalHeight() const;

    // Primitive rendering (immediate mode via VBO)
    void DrawLine(int x1, int y1, int x2, int y2, uint32_t color, int blend = 0);
    void DrawBoxFill(int x1, int y1, int x2, int y2, uint32_t color, int blend = 0);
    void DrawCircle(int cx, int cy, int r, uint32_t color, int alpha, int blend = 0);
    void DrawCircleFill(int cx, int cy, int r, uint32_t color, int alpha, int blend = 0);

    // Textured quad rendering
    void DrawTexturedQuad(unsigned int tex_id,
                          float x, float y, float w, float h,
                          float tu1, float tv1, float tu2, float tv2,
                          int alpha = 255, int blend = 0,
                          uint32_t color = 0xFFFFFFFF);

    // Textured quad with transform
    void DrawTexturedQuadEx(unsigned int tex_id,
                            float x, float y,
                            float w, float h,
                            float tu1, float tv1, float tu2, float tv2,
                            float angle, float sx, float sy,
                            float cx, float cy,
                            int alpha = 255, int blend = 0,
                            uint32_t color = 0xFFFFFFFF);

    // Morphed quad (4-point perspective transform)
    void DrawMorphedQuad(unsigned int tex_id,
                         float x1, float y1, float x2, float y2,
                         float x3, float y3, float x4, float y4,
                         float tu1, float tv1, float tu2, float tv2,
                         int dividex, int dividey,
                         int alpha = 255, int blend = 0,
                         uint32_t color = 0xFFFFFFFF);

    // Set blend mode
    void SetBlendMode(int blend);
    void ResetBlendMode();

    // Set viewport
    void SetViewport(int x, int y, int width, int height);

    // Clear
    void Clear(uint8_t a, uint8_t r, uint8_t g, uint8_t b);

private:
    Renderer();
    ~Renderer();
    Renderer(const Renderer&) = delete;
    Renderer& operator=(const Renderer&) = delete;

    bool CompileShaders();
    unsigned int CompileShader(const char* source, int type);
    unsigned int LinkProgram(unsigned int vs, unsigned int fs);

    // Shared SDF-circle quad emitter (behavior-preserving extraction for
    // DrawCircle / DrawCircleFill). line_width < 0 skips uLineWidth
    // (fill shader has no such uniform).
    void DrawCircleQuad(unsigned int program, int cx, int cy, int r,
                        float cr, float cg, float cb, float ca,
                        float line_width);

    // Shader programs
    unsigned int shader_color_;      // Flat color shader
    unsigned int shader_texture_;    // Textured shader
    unsigned int shader_circle_;     // Circle SDF shader
    unsigned int shader_circlefill_; // Filled circle SDF shader

    // VAO/VBO for quad rendering
    unsigned int vao_;
    unsigned int vbo_;

    // Current state
    int current_blend_;
    int vp_x_, vp_y_, vp_w_, vp_h_;
    // Logical coordinate space for uProjection (may differ from vp_* on Retina).
    int logic_w_, logic_h_;
};

} // namespace dxruby

#endif // DXRUBY_GL_RENDERER_H_
