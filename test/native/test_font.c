/* test_font.c - Font rendering test for DXRuby-GL DLL
 * Tests: Font_Load, DrawFont, multiple sizes, colors, Japanese text
 * Build (from repo root, after rake compile so dxruby_gl.dll exists;
 * MinGW-gcc from RubyInstaller MSYS2; links the DLL directly):
 *   gcc test/native/test_font.c ext/dxruby_gl/dxruby_gl.dll -o test_font.exe
 * Run from a dir where dxruby_gl.dll is discoverable. Opens a window.
 */

#include <stdio.h>
#include <stdint.h>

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

DXRUBY_EXPORT void dxruby_draw_box_fill(int x1, int y1, int x2, int y2, uint32_t color, float z);
DXRUBY_EXPORT void dxruby_draw_line(int x1, int y1, int x2, int y2, uint32_t color, float z);

DXRUBY_EXPORT int dxruby_key_press(int key);

/* Font functions */
typedef struct dxruby_Font dxruby_Font;

DXRUBY_EXPORT dxruby_Font* dxruby_font_new(void);
DXRUBY_EXPORT int dxruby_font_load(dxruby_Font* font, const char* fontname, int size, int italic, int weight);
DXRUBY_EXPORT void dxruby_font_dispose(dxruby_Font* font);
DXRUBY_EXPORT int dxruby_font_get_size(dxruby_Font* font);
DXRUBY_EXPORT int dxruby_font_get_width(dxruby_Font* font, const char* text);
DXRUBY_EXPORT int dxruby_font_get_width_utf8(dxruby_Font* font, const char* text);

DXRUBY_EXPORT void dxruby_draw_font(int x, int y, dxruby_Font* font, const char* text, uint32_t color, float z);

int main(void) {
    printf("DXRuby-GL Font Test\n");

    if (!dxruby_window_init()) {
        printf("Failed to init window\n");
        return 1;
    }

    if (!dxruby_window_create(800, 600, 1)) {
        printf("Failed to create window\n");
        return 1;
    }

    dxruby_window_set_caption("DXRuby-GL Font Test");
    dxruby_window_set_fps(60);
    dxruby_window_set_bgcolor(16, 16, 32);

    /* Create fonts of different sizes */
    dxruby_Font* font16 = dxruby_font_new();
    dxruby_Font* font24 = dxruby_font_new();
    dxruby_Font* font32 = dxruby_font_new();
    dxruby_Font* font48 = dxruby_font_new();

    /* Try loading common Windows fonts */
    /* msgothic = MS Gothic, meiryo = Meiryo, consolas = Consolas */
    int loaded16 = dxruby_font_load(font16, "consolas", 16, 0, 0);
    int loaded24 = dxruby_font_load(font24, "consolas", 24, 0, 0);
    int loaded32 = dxruby_font_load(font32, "meiryo", 32, 0, 0);
    int loaded48 = dxruby_font_load(font48, "meiryo", 48, 0, 0);

    printf("Font 16px (consolas): %s\n", loaded16 ? "OK" : "FAILED");
    printf("Font 24px (consolas): %s\n", loaded24 ? "OK" : "FAILED");
    printf("Font 32px (meiryo):   %s\n", loaded32 ? "OK" : "FAILED");
    printf("Font 48px (meiryo):   %s\n", loaded48 ? "OK" : "FAILED");

    /* If meiryo failed, try msgothic */
    if (!loaded32) {
        loaded32 = dxruby_font_load(font32, "msgothic", 32, 0, 0);
        printf("Font 32px (msgothic): %s\n", loaded32 ? "OK" : "FAILED");
    }
    if (!loaded48) {
        loaded48 = dxruby_font_load(font48, "msgothic", 48, 0, 0);
        printf("Font 48px (msgothic): %s\n", loaded48 ? "OK" : "FAILED");
    }

    /* If all failed, try arial as last resort */
    if (!loaded16) dxruby_font_load(font16, "arial", 16, 0, 0);
    if (!loaded24) dxruby_font_load(font24, "arial", 24, 0, 0);
    if (!loaded32) dxruby_font_load(font32, "arial", 32, 0, 0);
    if (!loaded48) dxruby_font_load(font48, "arial", 48, 0, 0);

    int frame = 0;

    while (dxruby_window_loop_tick()) {
        frame++;

        /* Draw background panel */
        dxruby_draw_box_fill(0, 0, 800, 600, 0xFF101020, 0.0f);

        /* Title */
        dxruby_draw_box_fill(0, 0, 800, 40, 0xFF202040, 0.0f);

        /* Test 1: Different font sizes */
        if (loaded16) {
            dxruby_draw_font(10, 50, font16, "Font size 16 - Consolas", 0xFFFFFFFF, 0.0f);
        }
        if (loaded24) {
            dxruby_draw_font(10, 80, font24, "Font size 24 - Consolas", 0xFFCCCCCC, 0.0f);
        }
        if (loaded32) {
            dxruby_draw_font(10, 115, font32, "Font size 32", 0xFF00FFFF, 0.0f);
        }
        if (loaded48) {
            dxruby_draw_font(10, 160, font48, "Font 48px", 0xFF8888FF, 0.0f);
        }

        /* Test 2: Different colors (0xAARRGGBB format) */
        dxruby_draw_line(10, 230, 790, 230, 0xFF404060, 0.0f);
        if (loaded24) {
            dxruby_draw_font(10, 240, font24, "Red text", 0xFFFF0000, 0.0f);
            dxruby_draw_font(200, 240, font24, "Green text", 0xFF00FF00, 0.0f);
            dxruby_draw_font(400, 240, font24, "Blue text", 0xFF0000FF, 0.0f);
            dxruby_draw_font(550, 240, font24, "Yellow", 0xFFFFFF00, 0.0f);
        }

        /* Test 3: Semi-transparent text */
        dxruby_draw_line(10, 280, 790, 280, 0xFF404060, 0.0f);
        if (loaded24) {
            dxruby_draw_font(10, 290, font24, "Alpha=255 (opaque)", 0xFFFFFFFF, 0.0f);
            dxruby_draw_font(10, 320, font24, "Alpha=192", 0xC0FFFFFF, 0.0f);
            dxruby_draw_font(10, 350, font24, "Alpha=128", 0x80FFFFFF, 0.0f);
            dxruby_draw_font(10, 380, font24, "Alpha=64", 0x40FFFFFF, 0.0f);
        }

        /* Test 4: Numbers and special characters */
        dxruby_draw_line(10, 420, 790, 420, 0xFF404060, 0.0f);
        if (loaded24) {
            dxruby_draw_font(10, 430, font24, "0123456789", 0xFFFFFFFF, 0.0f);
            dxruby_draw_font(10, 460, font24, "!@#$%^&*()_+-=[]{}|;':\",./<>?", 0xFFAAAAAA, 0.0f);
        }

        /* Test 5: Japanese text (requires meiryo or msgothic) */
        dxruby_draw_line(10, 500, 790, 500, 0xFF404060, 0.0f);
        if (loaded32) {
            dxruby_draw_font(10, 510, font32, "\xe6\x97\xa5\xe6\x9c\xac\xe8\xaa\x9e\xe3\x83\x86\xe3\x82\xb9\xe3\x83\x88", 0xFFFFFF00, 0.0f);  /* 日本語テスト */
        }
        if (loaded24) {
            dxruby_draw_font(10, 550, font24, "\xe3\x81\x82\xe3\x81\x84\xe3\x81\x86\xe3\x81\x88\xe3\x81\x8a ABC \xe3\x81\x8b\xe3\x81\x8d\xe3\x81\x8f\xe3\x81\x91\xe3\x81\x93", 0xFFFF88FF, 0.0f);  /* あいうえお ABC かきくけこ - pink */
        }

        /* Test 6: Animated counter */
        if (loaded24) {
            char counter_text[64];
            snprintf(counter_text, sizeof(counter_text), "Frame: %d", frame);
            dxruby_draw_font(10, 580, font24, counter_text, 0xFF00FF00, 0.0f);
        }

        /* Check ESC key */
        if (dxruby_key_press(0x01)) { /* KEY_ESCAPE */
            dxruby_window_close();
            break;
        }

        dxruby_window_update();
    }

    /* Cleanup */
    dxruby_font_dispose(font16);
    dxruby_font_dispose(font24);
    dxruby_font_dispose(font32);
    dxruby_font_dispose(font48);

    printf("Font test completed! Frames: %d\n", frame);
    return 0;
}
