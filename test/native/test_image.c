/* test_image.c - Image/Texture test for DXRuby-GL DLL
 * Tests: Image_Create, Image_LoadFromFile, DrawImage, DrawImageScale, DrawImageRot, DrawImageEx
 * Build (from repo root, after rake compile so dxruby_gl.dll exists;
 * MinGW-gcc from RubyInstaller MSYS2; links the DLL directly):
 *   gcc test/native/test_image.c ext/dxruby_gl/dxruby_gl.dll -o test_image.exe
 * Run from a dir where dxruby_gl.dll is discoverable. Opens a window.
 */

#include <stdio.h>
#include <stdint.h>
#include <string.h>
#include <math.h>

/* FFI exports from dxruby_gl.dll */
#define DXRUBY_EXPORT __declspec(dllimport)

DXRUBY_EXPORT int dxruby_window_init(void);
DXRUBY_EXPORT int dxruby_window_create(int width, int height, int windowed);
DXRUBY_EXPORT void dxruby_window_close(void);
DXRUBY_EXPORT int dxruby_window_loop_tick(void);
DXRUBY_EXPORT void dxruby_window_update(void);
DXRUBY_EXPORT void dxruby_window_set_caption(const char* title);
DXRUBY_EXPORT void dxruby_window_set_fps(int fps);
DXRUBY_EXPORT void dxruby_window_set_bgcolor(uint8_t r, uint8_t g, uint8_t b);

DXRUBY_EXPORT void dxruby_draw_line(int x1, int y1, int x2, int y2, uint32_t color, float z);
DXRUBY_EXPORT void dxruby_draw_box_fill(int x1, int y1, int x2, int y2, uint32_t color, float z);
DXRUBY_EXPORT void dxruby_draw_circle_fill(int cx, int cy, int r, uint32_t color, float z);

DXRUBY_EXPORT int dxruby_key_press(int key);

/* Image functions */
typedef struct dxruby_Image dxruby_Image;

DXRUBY_EXPORT dxruby_Image* dxruby_image_create(int width, int height);
DXRUBY_EXPORT dxruby_Image* dxruby_image_load(const char* filename);
DXRUBY_EXPORT int dxruby_image_save(dxruby_Image* image, const char* filename, int format);
DXRUBY_EXPORT void dxruby_image_dispose(dxruby_Image* image);
DXRUBY_EXPORT int dxruby_image_get_width(dxruby_Image* image);
DXRUBY_EXPORT int dxruby_image_get_height(dxruby_Image* image);

DXRUBY_EXPORT void dxruby_draw_image(int x, int y, dxruby_Image* image, float z);
DXRUBY_EXPORT void dxruby_draw_image_alpha(int x, int y, dxruby_Image* image, int alpha, float z);
DXRUBY_EXPORT void dxruby_draw_image_scale(int x, int y, dxruby_Image* image, float sx, float sy, float z);
DXRUBY_EXPORT void dxruby_draw_image_rot(int x, int y, dxruby_Image* image, float angle, float z);
DXRUBY_EXPORT void dxruby_draw_image_ex(int x, int y, dxruby_Image* image,
                                         float angle, float sx, float sy,
                                         float cx, float cy, int alpha, int blend, float z);

/* Generate a simple 64x64 test BMP file with a colored pattern */
static int generate_test_bmp(const char* filename) {
    int w = 64, h = 64;
    uint8_t pixels[64 * 64 * 4];

    /* Create a checkerboard pattern with colored quadrants */
    for (int y = 0; y < h; y++) {
        for (int x = 0; x < w; x++) {
            int idx = (y * w + x) * 4;
            int quadrant = (x < 32 ? 0 : 1) + (y < 32 ? 0 : 2);
            int checker = ((x / 8) + (y / 8)) % 2;

            switch (quadrant) {
            case 0: /* Top-left: Red/Orange checker */
                if (checker) {
                    pixels[idx + 0] = 255; pixels[idx + 1] = 0;   pixels[idx + 2] = 0;   pixels[idx + 3] = 255;
                } else {
                    pixels[idx + 0] = 255; pixels[idx + 1] = 128; pixels[idx + 2] = 0;   pixels[idx + 3] = 255;
                }
                break;
            case 1: /* Top-right: Green/Yellow checker */
                if (checker) {
                    pixels[idx + 0] = 0;   pixels[idx + 1] = 255; pixels[idx + 2] = 0;   pixels[idx + 3] = 255;
                } else {
                    pixels[idx + 0] = 255; pixels[idx + 1] = 255; pixels[idx + 2] = 0;   pixels[idx + 3] = 255;
                }
                break;
            case 2: /* Bottom-left: Blue/Cyan checker */
                if (checker) {
                    pixels[idx + 0] = 0;   pixels[idx + 1] = 0;   pixels[idx + 2] = 255; pixels[idx + 3] = 255;
                } else {
                    pixels[idx + 0] = 0;   pixels[idx + 1] = 255; pixels[idx + 2] = 255; pixels[idx + 3] = 255;
                }
                break;
            case 3: /* Bottom-right: Magenta/White checker */
                if (checker) {
                    pixels[idx + 0] = 255; pixels[idx + 1] = 0;   pixels[idx + 2] = 255; pixels[idx + 3] = 255;
                } else {
                    pixels[idx + 0] = 255; pixels[idx + 1] = 255; pixels[idx + 2] = 255; pixels[idx + 3] = 255;
                }
                break;
            }
        }
    }

    /* Write BMP file (BGRA format for BMP) */
    FILE* fp = fopen(filename, "wb");
    if (!fp) {
        fprintf(stderr, "Failed to create test BMP: %s\n", filename);
        return 0;
    }

    int row_size = w * 4;
    int padding = (4 - (row_size % 4)) % 4;
    int padded_row_size = row_size + padding;
    int pixel_data_size = padded_row_size * h;
    int file_size = 54 + pixel_data_size;  /* BMP header (14) + DIB header (40) */

    uint8_t header[54];
    memset(header, 0, 54);

    /* BMP file header */
    header[0] = 'B'; header[1] = 'M';
    header[2] = file_size & 0xFF; header[3] = (file_size >> 8) & 0xFF;
    header[4] = (file_size >> 16) & 0xFF; header[5] = (file_size >> 24) & 0xFF;
    header[10] = 54;  /* pixel data offset */

    /* DIB header (BITMAPINFOHEADER) */
    header[14] = 40;  /* header size */
    header[18] = w & 0xFF;  header[19] = (w >> 8) & 0xFF;
    header[22] = h & 0xFF;  header[23] = (h >> 8) & 0xFF;
    header[26] = 1;   /* planes */
    header[28] = 32;  /* bits per pixel */
    header[34] = pixel_data_size & 0xFF; header[35] = (pixel_data_size >> 8) & 0xFF;

    fwrite(header, 1, 54, fp);

    /* Write pixel data (BMP is bottom-up, BGRA) */
    uint8_t pad_bytes[4] = {0};
    for (int y = h - 1; y >= 0; y--) {
        for (int x = 0; x < w; x++) {
            int idx = (y * w + x) * 4;
            /* RGBA -> BGRA */
            uint8_t bgra[4] = {
                pixels[idx + 2],  /* B */
                pixels[idx + 1],  /* G */
                pixels[idx + 0],  /* R */
                pixels[idx + 3],  /* A */
            };
            fwrite(bgra, 1, 4, fp);
        }
        if (padding > 0) fwrite(pad_bytes, 1, padding, fp);
    }

    fclose(fp);
    printf("Generated test BMP: %s (%dx%d)\n", filename, w, h);
    return 1;
}

int main(void) {
    printf("DXRuby-GL Image Test\n");

    /* Generate test image file */
    const char* test_bmp = "test_pattern.bmp";
    if (!generate_test_bmp(test_bmp)) {
        printf("Failed to generate test BMP\n");
        return 1;
    }

    if (!dxruby_window_init()) {
        printf("Failed to init window\n");
        return 1;
    }

    if (!dxruby_window_create(800, 600, 1)) {
        printf("Failed to create window\n");
        return 1;
    }

    dxruby_window_set_caption("DXRuby-GL Image Test");
    dxruby_window_set_fps(60);
    dxruby_window_set_bgcolor(32, 32, 48);

    /* Load image from file */
    dxruby_Image* img = dxruby_image_load(test_bmp);
    if (!img) {
        printf("Failed to load test image!\n");
        return 1;
    }
    printf("Image loaded: %dx%d\n",
           dxruby_image_get_width(img),
           dxruby_image_get_height(img));

    /* Create an empty image */
    dxruby_Image* empty_img = dxruby_image_create(48, 48);
    if (!empty_img) {
        printf("Failed to create empty image!\n");
        return 1;
    }
    printf("Empty image created: %dx%d\n",
           dxruby_image_get_width(empty_img),
           dxruby_image_get_height(empty_img));

    /* Save the loaded image back to verify round-trip */
    if (dxruby_image_save(img, "test_save.png", 1)) {
        printf("Image saved as test_save.png\n");
    }

    int frame = 0;
    int test_mode = 0;  /* 0=normal, 1=scale, 2=rot, 3=ex */

    while (dxruby_window_loop_tick()) {
        frame++;

        /* Switch test mode with number keys */
        if (dxruby_key_press(0x02)) test_mode = 0;  /* KEY_1 */
        if (dxruby_key_press(0x03)) test_mode = 1;  /* KEY_2 */
        if (dxruby_key_press(0x04)) test_mode = 2;  /* KEY_3 */
        if (dxruby_key_press(0x05)) test_mode = 3;  /* KEY_4 */

        /* Draw section labels */
        dxruby_draw_box_fill(0, 0, 800, 30, 0xFF202020, 0.0f);

        switch (test_mode) {
        case 0: {
            /* --- Test 1: Basic DrawImage --- */
            dxruby_draw_image(10, 40, img, 0.0f);           /* Original size */
            dxruby_draw_image(100, 40, img, 0.0f);          /* Same, offset */
            dxruby_draw_image_alpha(200, 40, img, 128, 0.0f); /* Semi-transparent */

            /* Draw empty image (should be transparent/black) */
            dxruby_draw_image(300, 40, empty_img, 0.0f);

            /* Animated position */
            int ax = 400 + (int)(100.0f * sinf(frame * 0.05f));
            dxruby_draw_image(ax, 40, img, 0.0f);
            break;
        }
        case 1: {
            /* --- Test 2: DrawImageScale --- */
            dxruby_draw_image(10, 40, img, 0.0f);           /* Original for reference */
            dxruby_draw_image_scale(100, 40, img, 2.0f, 2.0f, 0.0f);  /* 2x scale */
            dxruby_draw_image_scale(250, 40, img, 0.5f, 0.5f, 0.0f);  /* 0.5x scale */
            dxruby_draw_image_scale(300, 40, img, 3.0f, 1.0f, 0.0f);  /* Horizontal stretch */

            /* Animated scale */
            float s = 1.0f + 0.5f * sinf(frame * 0.03f);
            dxruby_draw_image_scale(500, 40, img, s, s, 0.0f);
            break;
        }
        case 2: {
            /* --- Test 3: DrawImageRot --- */
            dxruby_draw_image(10, 40, img, 0.0f);           /* Original for reference */

            float angle = frame * 0.02f;
            dxruby_draw_image_rot(200, 100, img, angle, 0.0f);       /* Rotating */
            dxruby_draw_image_rot(400, 100, img, 3.14159f / 4, 0.0f); /* 45 degrees */
            dxruby_draw_image_rot(550, 100, img, 3.14159f / 2, 0.0f); /* 90 degrees */
            break;
        }
        case 3: {
            /* --- Test 4: DrawImageEx (scale + rotate) --- */
            dxruby_draw_image(10, 40, img, 0.0f);           /* Original for reference */

            float angle = frame * 0.02f;
            float s = 1.5f;

            /* Rotating + scaled, center = image center (32,32) */
            dxruby_draw_image_ex(200, 100, img, angle, s, s,
                                 32.0f, 32.0f, 255, 0, 0.0f);

            /* Rotating + scaled, center = (0,0) */
            dxruby_draw_image_ex(450, 100, img, angle, s, s,
                                 0.0f, 0.0f, 255, 0, 0.0f);

            /* Semi-transparent rotating */
            dxruby_draw_image_ex(600, 100, img, angle, 1.0f, 1.0f,
                                 32.0f, 32.0f, 128, 0, 0.0f);
            break;
        }
        }

        /* Draw reference markers */
        dxruby_draw_circle_fill(10, 580, 5, 0xFFFF0000, 0.0f);
        dxruby_draw_circle_fill(790, 580, 5, 0xFF00FF00, 0.0f);

        /* Check ESC key */
        if (dxruby_key_press(0x01)) { /* KEY_ESCAPE */
            dxruby_window_close();
            break;
        }

        dxruby_window_update();
    }

    /* Cleanup */
    dxruby_image_dispose(img);
    dxruby_image_dispose(empty_img);

    printf("Image test completed! Frames: %d\n", frame);
    return 0;
}
