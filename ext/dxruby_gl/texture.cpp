#include "texture.h"
#include <glad/gl.h>

namespace dxruby {

Texture::Texture()
    : gl_id(0)
    , width(0)
    , height(0)
    , refcount(1)
    , render_target(false)
    , dirty(false)
{
}

Texture::~Texture()
{
    Release();
}

void Texture::Release()
{
    if (gl_id != 0) {
        glDeleteTextures(1, &gl_id);
        gl_id = 0;
    }
    pixels.clear();
    dirty = false;
    width = 0;
    height = 0;
    render_target = false;
}

bool Texture::Create(int w, int h, bool is_render_target)
{
    Release();

    if (w <= 0 || h <= 0) {
        return false;
    }

    glGenTextures(1, &gl_id);
    if (gl_id == 0) {
        return false;
    }

    glBindTexture(GL_TEXTURE_2D, gl_id);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, w, h, 0,
                 GL_RGBA, GL_UNSIGNED_BYTE, nullptr);

    // Default sampling is TEXF_POINT (GL_NEAREST): DXRuby-style crisp pixels.
    // The destination RenderTarget's min/mag filter overrides this at draw time
    // (see Texture::ApplyFilter).
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);

    if (is_render_target) {
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAX_LEVEL, 0);
    }

    glBindTexture(GL_TEXTURE_2D, 0);

    width = w;
    height = h;
    render_target = is_render_target;

    if (!is_render_target) {
        // CPU mirror is the master copy, zero-initialized (transparent).
        // VRAM holds garbage until the first EnsureUploaded().
        pixels.assign((size_t)w * h * 4, 0);
        dirty = true;
    } else {
        pixels.clear();
        dirty = false;
    }

    return true;
}

bool Texture::CreateFromData(int w, int h, const uint8_t* data,
                              int data_width, int data_height, int channels)
{
    (void)data_width;
    (void)data_height;
    Release();

    if (w <= 0 || h <= 0 || !data) {
        return false;
    }

    glGenTextures(1, &gl_id);
    if (gl_id == 0) {
        return false;
    }

    GLenum format = (channels == 3) ? GL_RGB : GL_RGBA;

    glBindTexture(GL_TEXTURE_2D, gl_id);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, w, h, 0,
                 format, GL_UNSIGNED_BYTE, data);

    // Default sampling is TEXF_POINT (GL_NEAREST); see Create() above.
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);

    glBindTexture(GL_TEXTURE_2D, 0);

    width = w;
    height = h;
    render_target = false;

    // Mirror the uploaded data on the CPU side (already in sync).
    size_t count = (size_t)w * h;
    pixels.resize(count * 4);
    if (channels == 3) {
        for (size_t i = 0; i < count; i++) {
            pixels[i * 4 + 0] = data[i * 3 + 0];
            pixels[i * 4 + 1] = data[i * 3 + 1];
            pixels[i * 4 + 2] = data[i * 3 + 2];
            pixels[i * 4 + 3] = 255;
        }
    } else {
        memcpy(pixels.data(), data, count * 4);
    }
    dirty = false;

    return true;
}

bool Texture::EnsureUploaded()
{
    if (render_target) {
        return true;
    }
    if (!dirty) {
        return true;
    }
    if (gl_id == 0) {
        return false;
    }
    if (pixels.size() != (size_t)width * height * 4) {
        return false;
    }
    glBindTexture(GL_TEXTURE_2D, gl_id);
    glTexSubImage2D(GL_TEXTURE_2D, 0, 0, 0, width, height,
                    GL_RGBA, GL_UNSIGNED_BYTE, pixels.data());
    glBindTexture(GL_TEXTURE_2D, 0);
    dirty = false;
    return true;
}

void Texture::ApplyFilter(unsigned int tex_id, int minfilter, int magfilter)
{
    if (tex_id == 0) return;
    GLint mini = (minfilter == 0 || minfilter == 1) ? GL_NEAREST : GL_LINEAR;
    GLint magi = (magfilter == 0 || magfilter == 1) ? GL_NEAREST : GL_LINEAR;
    glBindTexture(GL_TEXTURE_2D, tex_id);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, mini);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, magi);
    glBindTexture(GL_TEXTURE_2D, 0);
}

} // namespace dxruby
