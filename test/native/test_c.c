/* test_c.c - Basic C test for DXRuby-GL DLL
 * Tests window creation, drawing primitives, and input
 * Build (from repo root, after rake compile so dxruby_gl.dll exists;
 * MinGW-gcc from RubyInstaller MSYS2; links the DLL directly):
 *   gcc test/native/test_c.c ext/dxruby_gl/dxruby_gl.dll -o test_c.exe
 * Run from a dir where dxruby_gl.dll is discoverable (e.g. copy it next
 * to the exe). Opens a window.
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
DXRUBY_EXPORT int dxruby_window_get_width(void);
DXRUBY_EXPORT int dxruby_window_get_height(void);
DXRUBY_EXPORT int dxruby_window_get_fps(void);
DXRUBY_EXPORT void dxruby_window_set_fps(int fps);
DXRUBY_EXPORT void dxruby_window_set_caption(const char* title);
DXRUBY_EXPORT void dxruby_window_set_bgcolor(uint8_t r, uint8_t g, uint8_t b);
DXRUBY_EXPORT int dxruby_window_is_active(void);

DXRUBY_EXPORT void dxruby_draw_line(int x1, int y1, int x2, int y2, uint32_t color, float z);
DXRUBY_EXPORT void dxruby_draw_box_fill(int x1, int y1, int x2, int y2, uint32_t color, float z);
DXRUBY_EXPORT void dxruby_draw_circle(int cx, int cy, int r, uint32_t color, float z);
DXRUBY_EXPORT void dxruby_draw_circle_fill(int cx, int cy, int r, uint32_t color, float z);

DXRUBY_EXPORT int dxruby_key_press(int key);

int main(void) {
    printf("DXRuby-GL C Test\n");

    if (!dxruby_window_init()) {
        printf("Failed to init window\n");
        return 1;
    }

    if (!dxruby_window_create(640, 480, 1)) {
        printf("Failed to create window\n");
        return 1;
    }

    dxruby_window_set_caption("DXRuby-GL C Test");
    dxruby_window_set_fps(60);

    int frame = 0;

    while (dxruby_window_loop_tick()) {
        frame++;

        /* Draw colored boxes */
        dxruby_draw_box_fill(10, 10, 100, 100, 0xFFFF0000, 0.0f);  /* Red */
        dxruby_draw_box_fill(110, 10, 200, 100, 0xFF00FF00, 0.0f); /* Green */
        dxruby_draw_box_fill(210, 10, 300, 100, 0xFF0000FF, 0.0f); /* Blue */

        /* Draw line */
        dxruby_draw_line(10, 120, 300, 120, 0xFFFFFFFF, 0.0f);

        /* Draw circles */
        dxruby_draw_circle(50, 200, 30, 0xFFFFFF00, 0.0f);
        dxruby_draw_circle_fill(150, 200, 30, 0xFF00FFFF, 0.0f);

        /* Animated circle */
        int cx = 320 + (int)(200.0f * (frame / 60.0f)) % 640;
        dxruby_draw_circle_fill(cx, 350, 20, 0xFFFF00FF, 0.0f);

        /* Check ESC key */
        if (dxruby_key_press(0x01)) { /* KEY_ESCAPE */
            dxruby_window_close();
            break;
        }

        dxruby_window_update();
    }

    printf("Test completed! Frames: %d\n", frame);
    return 0;
}
