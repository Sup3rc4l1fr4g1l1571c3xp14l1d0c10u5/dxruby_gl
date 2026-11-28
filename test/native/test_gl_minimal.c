/* test_gl_minimal.c - Minimal OpenGL 3.3 test to verify rendering works
 * This bypasses the DXRuby-GL library entirely to test raw GL rendering.
 * Build (from repo root, after rake compile so the CMake-built GLFW exists;
 * MinGW-gcc from RubyInstaller MSYS2):
 *   gcc -I ext/dxruby_gl/vendor/glad/include -I ext/dxruby_gl/vendor/glfw-3.5.1/include test/native/test_gl_minimal.c ext/dxruby_gl/build/vendor/glfw-3.5.1/src/libglfw3.a -lopengl32 -lgdi32 -luser32 -lkernel32 -o test_gl_minimal.exe
 * Opens a window.
 */
#include <stdio.h>
#define GLAD_GL_IMPLEMENTATION
#include <glad/gl.h>
#define GLFW_INCLUDE_NONE
#include <GLFW/glfw3.h>

static const char* kVertSrc = R"(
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

static const char* kFragSrc = R"(
#version 330 core
in vec4 vColor;
out vec4 FragColor;
void main() {
    FragColor = vColor;
}
)";

struct ColorVertex {
    float x, y;
    float r, g, b, a;
};

static void BuildOrtho(float* mat, float left, float right, float bottom, float top) {
    for (int i = 0; i < 16; i++) mat[i] = 0.0f;
    mat[0]  = 2.0f / (right - left);
    mat[5]  = 2.0f / (top - bottom);
    mat[10] = -1.0f;
    mat[12] = -(right + left) / (right - left);
    mat[13] = -(top + bottom) / (top - bottom);
    mat[15] = 1.0f;
}

int main(void) {
    if (!glfwInit()) {
        printf("glfwInit failed\n");
        return 1;
    }

    glfwWindowHint(GLFW_CONTEXT_VERSION_MAJOR, 3);
    glfwWindowHint(GLFW_CONTEXT_VERSION_MINOR, 3);
    glfwWindowHint(GLFW_OPENGL_PROFILE, GLFW_OPENGL_CORE_PROFILE);

    GLFWwindow* win = glfwCreateWindow(640, 480, "GL Minimal Test", NULL, NULL);
    if (!win) {
        printf("glfwCreateWindow failed\n");
        glfwTerminate();
        return 1;
    }

    glfwMakeContextCurrent(win);

    int ver = gladLoadGL(glfwGetProcAddress);
    if (!ver) {
        printf("gladLoadGL failed\n");
        glfwTerminate();
        return 1;
    }
    printf("OpenGL %d.%d\n", GLAD_VERSION_MAJOR(ver), GLAD_VERSION_MINOR(ver));

    // Compile shaders
    GLuint vs = glCreateShader(GL_VERTEX_SHADER);
    glShaderSource(vs, 1, &kVertSrc, NULL);
    glCompileShader(vs);
    GLint ok;
    glGetShaderiv(vs, GL_COMPILE_STATUS, &ok);
    if (!ok) { char log[512]; glGetShaderInfoLog(vs, 512, NULL, log); printf("VS error: %s\n", log); }

    GLuint fs = glCreateShader(GL_FRAGMENT_SHADER);
    glShaderSource(fs, 1, &kFragSrc, NULL);
    glCompileShader(fs);
    glGetShaderiv(fs, GL_COMPILE_STATUS, &ok);
    if (!ok) { char log[512]; glGetShaderInfoLog(fs, 512, NULL, log); printf("FS error: %s\n", log); }

    GLuint prog = glCreateProgram();
    glAttachShader(prog, vs);
    glAttachShader(prog, fs);
    glLinkProgram(prog);
    glGetProgramiv(prog, GL_LINK_STATUS, &ok);
    if (!ok) { char log[512]; glGetProgramInfoLog(prog, 512, NULL, log); printf("Link error: %s\n", log); }

    glDeleteShader(vs);
    glDeleteShader(fs);

    printf("Shader program: %u\n", prog);

    // Create VAO + VBO
    GLuint vao, vbo;
    glGenVertexArrays(1, &vao);
    glGenBuffers(1, &vbo);

    printf("VAO=%u VBO=%u\n", vao, vbo);

    while (!glfwWindowShouldClose(win)) {
        glfwPollEvents();

        // Red box
        struct ColorVertex verts[6] = {
            { 10.0f, 10.0f, 1.0f, 0.0f, 0.0f, 1.0f },
            { 200.0f, 10.0f, 1.0f, 0.0f, 0.0f, 1.0f },
            { 200.0f, 200.0f, 1.0f, 0.0f, 0.0f, 1.0f },
            { 10.0f, 10.0f, 1.0f, 0.0f, 0.0f, 1.0f },
            { 200.0f, 200.0f, 1.0f, 0.0f, 0.0f, 1.0f },
            { 10.0f, 200.0f, 1.0f, 0.0f, 0.0f, 1.0f },
        };

        glViewport(0, 0, 640, 480);
        glClearColor(0.0f, 0.0f, 0.0f, 1.0f);
        glClear(GL_COLOR_BUFFER_BIT);

        glUseProgram(prog);

        float proj[16];
        BuildOrtho(proj, 0.0f, 640.0f, 480.0f, 0.0f);
        GLint loc = glGetUniformLocation(prog, "uProjection");
        glUniformMatrix4fv(loc, 1, GL_FALSE, proj);

        glBindVertexArray(vao);
        glBindBuffer(GL_ARRAY_BUFFER, vbo);
        glBufferData(GL_ARRAY_BUFFER, sizeof(verts), verts, GL_DYNAMIC_DRAW);

        glEnableVertexAttribArray(0);
        glEnableVertexAttribArray(1);
        glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, sizeof(struct ColorVertex), (void*)0);
        glVertexAttribPointer(1, 4, GL_FLOAT, GL_FALSE, sizeof(struct ColorVertex), (void*)(2 * sizeof(float)));

        glDrawArrays(GL_TRIANGLES, 0, 6);

        GLenum err = glGetError();
        if (err != GL_NO_ERROR) {
            printf("GL error after draw: 0x%04X\n", err);
        }

        glDisableVertexAttribArray(0);
        glDisableVertexAttribArray(1);
        glBindVertexArray(0);

        glfwSwapBuffers(win);

        if (glfwGetKey(win, GLFW_KEY_ESCAPE) == GLFW_PRESS) {
            break;
        }
    }

    glDeleteProgram(prog);
    glDeleteVertexArrays(1, &vao);
    glDeleteBuffers(1, &vbo);
    glfwDestroyWindow(win);
    glfwTerminate();

    printf("Done\n");
    return 0;
}
