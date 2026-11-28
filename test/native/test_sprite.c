// test_sprite.c - Sprite and Collision test program
// Tests: Sprite creation, drawing, collision detection (all type combinations)
// Uses only FFI C exports - no C++ headers
// Build (from repo root, after rake compile so dxruby_gl.dll exists;
// MinGW-gcc from RubyInstaller MSYS2; links the DLL directly):
//   gcc test/native/test_sprite.c ext/dxruby_gl/dxruby_gl.dll -o test_sprite.exe
// Run from a dir where dxruby_gl.dll is discoverable. Opens a window.

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>

// FFI declarations (matching dxruby_gl.cpp exports)
#ifdef __cplusplus
extern "C" {
#endif

// Font
typedef struct dxruby_Font dxruby_Font;
dxruby_Font* dxruby_font_load(const char* name, int size);
void dxruby_font_dispose(dxruby_Font* font);

// Window
void dxruby_window_create(int width, int height, const char* title);
int  dxruby_window_loop_tick();
void dxruby_window_close();
void dxruby_window_update();

// Render - use dxruby_draw_* functions
void dxruby_draw_box_fill(int x1, int y1, int x2, int y2, uint32_t color, float z);
void dxruby_draw_circle_fill(int cx, int cy, int r, uint32_t color, float z);
void dxruby_draw_font(int x, int y, const char* text, dxruby_Font* font, uint32_t color, float z);

// Input
int  dxruby_key_down(int key);

// Render - use dxruby_draw_* functions

// Sprite
typedef struct dxruby_Sprite dxruby_Sprite;
dxruby_Sprite* dxruby_sprite_new();
void dxruby_sprite_dispose(dxruby_Sprite* sprite);
void dxruby_sprite_set_x(dxruby_Sprite* sprite, float val);
float dxruby_sprite_get_x(dxruby_Sprite* sprite);
void dxruby_sprite_set_y(dxruby_Sprite* sprite, float val);
float dxruby_sprite_get_y(dxruby_Sprite* sprite);
void dxruby_sprite_set_z(dxruby_Sprite* sprite, float val);
void dxruby_sprite_set_image(dxruby_Sprite* sprite, void* image);
void dxruby_sprite_set_angle(dxruby_Sprite* sprite, float val);
void dxruby_sprite_set_scale_x(dxruby_Sprite* sprite, float val);
void dxruby_sprite_set_scale_y(dxruby_Sprite* sprite, float val);
void dxruby_sprite_set_center_x(dxruby_Sprite* sprite, float val);
void dxruby_sprite_set_center_y(dxruby_Sprite* sprite, float val);
void dxruby_sprite_set_alpha(dxruby_Sprite* sprite, int val);
void dxruby_sprite_set_visible(dxruby_Sprite* sprite, int val);
void dxruby_sprite_draw(dxruby_Sprite* sprite);
void dxruby_sprite_vanish(dxruby_Sprite* sprite);
int  dxruby_sprite_vanished(dxruby_Sprite* sprite);
void dxruby_sprite_set_collision_enable(dxruby_Sprite* sprite, int val);
void dxruby_sprite_set_collision_sync(dxruby_Sprite* sprite, int val);
void dxruby_sprite_set_collision_point(dxruby_Sprite* sprite, float px, float py);
void dxruby_sprite_set_collision_circle(dxruby_Sprite* sprite, float cx, float cy, float r);
void dxruby_sprite_set_collision_rect(dxruby_Sprite* sprite, float x1, float y1, float x2, float y2);
void dxruby_sprite_set_collision_triangle(dxruby_Sprite* sprite, float x1, float y1, float x2, float y2, float x3, float y3);
void dxruby_sprite_set_collision_default(dxruby_Sprite* sprite);
int  dxruby_sprite_collide(dxruby_Sprite* a, dxruby_Sprite* b);

#ifdef __cplusplus
}
#endif

// ============================================================================
// Test: Collision detection (no window needed)
// ============================================================================

void test_collision_unit() {
    printf("=== Collision Unit Tests ===\n");
    int pass = 0, fail = 0;

    dxruby_Sprite* a = dxruby_sprite_new();
    dxruby_Sprite* b = dxruby_sprite_new();

    // --- Rect vs Rect ---
    printf("Rect vs Rect: ");
    dxruby_sprite_set_x(a, 100); dxruby_sprite_set_y(a, 100);
    dxruby_sprite_set_x(b, 150); dxruby_sprite_set_y(b, 150);
    dxruby_sprite_set_collision_rect(a, 0, 0, 50, 50);
    dxruby_sprite_set_collision_rect(b, 0, 0, 50, 50);
    dxruby_sprite_set_collision_enable(a, 1);
    dxruby_sprite_set_collision_enable(b, 1);

    if (dxruby_sprite_collide(a, b)) {
        printf("OVERLAP PASS, "); pass++;
    } else {
        printf("OVERLAP FAIL, "); fail++;
    }

    dxruby_sprite_set_x(b, 200); dxruby_sprite_set_y(b, 200);
    if (!dxruby_sprite_collide(a, b)) {
        printf("NO-OVERLAP PASS\n"); pass++;
    } else {
        printf("NO-OVERLAP FAIL\n"); fail++;
    }

    // --- Circle vs Circle ---
    printf("Circle vs Circle: ");
    dxruby_sprite_set_x(a, 100); dxruby_sprite_set_y(a, 100);
    dxruby_sprite_set_x(b, 130); dxruby_sprite_set_y(b, 130);
    dxruby_sprite_set_collision_circle(a, 25, 25, 25);
    dxruby_sprite_set_collision_circle(b, 25, 25, 25);

    if (dxruby_sprite_collide(a, b)) {
        printf("OVERLAP PASS, "); pass++;
    } else {
        printf("OVERLAP FAIL, "); fail++;
    }

    dxruby_sprite_set_x(b, 200); dxruby_sprite_set_y(b, 200);
    if (!dxruby_sprite_collide(a, b)) {
        printf("NO-OVERLAP PASS\n"); pass++;
    } else {
        printf("NO-OVERLAP FAIL\n"); fail++;
    }

    // --- Point vs Circle ---
    printf("Point vs Circle: ");
    dxruby_sprite_set_x(a, 100); dxruby_sprite_set_y(a, 100);
    dxruby_sprite_set_x(b, 110); dxruby_sprite_set_y(b, 110);
    dxruby_sprite_set_collision_point(a, 0, 0);
    dxruby_sprite_set_collision_circle(b, 0, 0, 20);

    if (dxruby_sprite_collide(a, b)) {
        printf("INSIDE PASS, "); pass++;
    } else {
        printf("INSIDE FAIL, "); fail++;
    }

    dxruby_sprite_set_x(a, 200); dxruby_sprite_set_y(a, 200);
    if (!dxruby_sprite_collide(a, b)) {
        printf("OUTSIDE PASS\n"); pass++;
    } else {
        printf("OUTSIDE FAIL\n"); fail++;
    }

    // --- Point vs Rect ---
    printf("Point vs Rect: ");
    dxruby_sprite_set_x(a, 110); dxruby_sprite_set_y(a, 110);
    dxruby_sprite_set_x(b, 100); dxruby_sprite_set_y(b, 100);
    dxruby_sprite_set_collision_point(a, 0, 0);
    dxruby_sprite_set_collision_rect(b, 0, 0, 30, 30);

    if (dxruby_sprite_collide(a, b)) {
        printf("INSIDE PASS, "); pass++;
    } else {
        printf("INSIDE FAIL, "); fail++;
    }

    dxruby_sprite_set_x(a, 50); dxruby_sprite_set_y(a, 50);
    if (!dxruby_sprite_collide(a, b)) {
        printf("OUTSIDE PASS\n"); pass++;
    } else {
        printf("OUTSIDE FAIL\n"); fail++;
    }

    // --- Circle vs Rect ---
    printf("Circle vs Rect: ");
    dxruby_sprite_set_x(a, 100); dxruby_sprite_set_y(a, 100);
    dxruby_sprite_set_x(b, 110); dxruby_sprite_set_y(b, 110);
    dxruby_sprite_set_collision_circle(a, 0, 0, 25);
    dxruby_sprite_set_collision_rect(b, 0, 0, 30, 30);

    if (dxruby_sprite_collide(a, b)) {
        printf("OVERLAP PASS, "); pass++;
    } else {
        printf("OVERLAP FAIL, "); fail++;
    }

    dxruby_sprite_set_x(b, 200); dxruby_sprite_set_y(b, 200);
    if (!dxruby_sprite_collide(a, b)) {
        printf("NO-OVERLAP PASS\n"); pass++;
    } else {
        printf("NO-OVERLAP FAIL\n"); fail++;
    }

    // --- Triangle vs Triangle ---
    printf("Triangle vs Triangle: ");
    dxruby_sprite_set_x(a, 100); dxruby_sprite_set_y(a, 100);
    dxruby_sprite_set_x(b, 110); dxruby_sprite_set_y(b, 110);
    dxruby_sprite_set_collision_triangle(a, 0, 0, 40, 0, 20, 40);
    dxruby_sprite_set_collision_triangle(b, 0, 0, 40, 0, 20, 40);

    if (dxruby_sprite_collide(a, b)) {
        printf("OVERLAP PASS, "); pass++;
    } else {
        printf("OVERLAP FAIL, "); fail++;
    }

    dxruby_sprite_set_x(b, 200); dxruby_sprite_set_y(b, 200);
    if (!dxruby_sprite_collide(a, b)) {
        printf("NO-OVERLAP PASS\n"); pass++;
    } else {
        printf("NO-OVERLAP FAIL\n"); fail++;
    }

    // --- Vanish test ---
    printf("Vanish: ");
    dxruby_sprite_set_x(a, 100); dxruby_sprite_set_y(a, 100);
    dxruby_sprite_set_x(b, 100); dxruby_sprite_set_y(b, 100);
    dxruby_sprite_set_collision_rect(a, 0, 0, 50, 50);
    dxruby_sprite_set_collision_rect(b, 0, 0, 50, 50);
    dxruby_sprite_vanish(a);
    if (!dxruby_sprite_collide(a, b)) {
        printf("PASS (vanished sprite doesn't collide)\n"); pass++;
    } else {
        printf("FAIL\n"); fail++;
    }

    // --- Collision enable test ---
    printf("Collision enable: ");
    dxruby_Sprite* c = dxruby_sprite_new();
    dxruby_Sprite* d = dxruby_sprite_new();
    dxruby_sprite_set_x(c, 100); dxruby_sprite_set_y(c, 100);
    dxruby_sprite_set_x(d, 100); dxruby_sprite_set_y(d, 100);
    dxruby_sprite_set_collision_rect(c, 0, 0, 50, 50);
    dxruby_sprite_set_collision_rect(d, 0, 0, 50, 50);
    dxruby_sprite_set_collision_enable(c, 0);
    if (!dxruby_sprite_collide(c, d)) {
        printf("PASS (disabled sprite doesn't collide)\n"); pass++;
    } else {
        printf("FAIL\n"); fail++;
    }

    dxruby_sprite_dispose(a);
    dxruby_sprite_dispose(b);
    dxruby_sprite_dispose(c);
    dxruby_sprite_dispose(d);

    printf("Results: %d passed, %d failed\n\n", pass, fail);
}

// ============================================================================
// Test: Visual Sprite demo (requires window)
// ============================================================================

void test_sprite_visual() {
    printf("=== Sprite Visual Test ===\n");
    printf("WASD: Move player | Touch enemy to vanish | ESC: Exit\n\n");

    dxruby_window_create(800, 600, "Sprite Test");

    dxruby_Font* font = dxruby_font_load("consolas", 20);

    // Player sprite (rect collision)
    dxruby_Sprite* player = dxruby_sprite_new();
    dxruby_sprite_set_x(player, 400); dxruby_sprite_set_y(player, 300);
    dxruby_sprite_set_collision_rect(player, 0, 0, 40, 40);
    dxruby_sprite_set_collision_enable(player, 1);

    // Enemy sprites (circle collision)
    #define ENEMY_COUNT 5
    dxruby_Sprite* enemies[ENEMY_COUNT];
    float enemy_x[ENEMY_COUNT] = { 100, 250, 500, 650, 400 };
    float enemy_y[ENEMY_COUNT] = { 100, 200, 150, 300, 450 };
    float enemy_vx[ENEMY_COUNT] = { 1.5f, -1.0f, 0.8f, -1.2f, 1.0f };
    float enemy_vy[ENEMY_COUNT] = { 0.8f, 1.2f, -1.0f, 0.5f, -0.8f };

    for (int i = 0; i < ENEMY_COUNT; i++) {
        enemies[i] = dxruby_sprite_new();
        dxruby_sprite_set_x(enemies[i], enemy_x[i]);
        dxruby_sprite_set_y(enemies[i], enemy_y[i]);
        dxruby_sprite_set_collision_circle(enemies[i], 20, 20, 20);
        dxruby_sprite_set_collision_enable(enemies[i], 1);
    }

    float px = 400, py = 300;

    while (dxruby_window_loop_tick()) {
        // Input
        if (dxruby_key_down(0x57)) py -= 3.0f; // W
        if (dxruby_key_down(0x53)) py += 3.0f; // S
        if (dxruby_key_down(0x41)) px -= 3.0f; // A
        if (dxruby_key_down(0x44)) px += 3.0f; // D
        if (dxruby_key_down(0x1B)) break;       // ESC

        // Clamp
        if (px < 0) px = 0;
        if (px > 760) px = 760;
        if (py < 0) py = 0;
        if (py > 560) py = 560;

        dxruby_sprite_set_x(player, px);
        dxruby_sprite_set_y(player, py);

        // Update enemies (bounce)
        for (int i = 0; i < ENEMY_COUNT; i++) {
            if (dxruby_sprite_vanished(enemies[i])) continue;
            enemy_x[i] += enemy_vx[i];
            enemy_y[i] += enemy_vy[i];
            if (enemy_x[i] < 0 || enemy_x[i] > 760) enemy_vx[i] *= -1;
            if (enemy_y[i] < 0 || enemy_y[i] > 560) enemy_vy[i] *= -1;
            dxruby_sprite_set_x(enemies[i], enemy_x[i]);
            dxruby_sprite_set_y(enemies[i], enemy_y[i]);
        }

        // Collision check
        int hit = 0;
        for (int i = 0; i < ENEMY_COUNT; i++) {
            if (dxruby_sprite_vanished(enemies[i])) continue;
            if (dxruby_sprite_collide(player, enemies[i])) {
                dxruby_sprite_vanish(enemies[i]);
                hit = 1;
            }
        }

        // Render
        dxruby_window_update();

        // Draw player (blue rect, red on hit)
        uint32_t player_color = hit ? 0xFFFF4444 : 0xFF4488FF;
        dxruby_draw_box_fill((int)px, (int)py, (int)px + 40, (int)py + 40, player_color, 0.0f);

        // Draw enemies (green circles)
        for (int i = 0; i < ENEMY_COUNT; i++) {
            if (dxruby_sprite_vanished(enemies[i])) continue;
            dxruby_draw_circle_fill((int)enemy_x[i] + 20, (int)enemy_y[i] + 20, 20, 0xFF44FF44, 0.0f);
        }

        // Status text
        char buf[256];
        int alive = 0;
        for (int i = 0; i < ENEMY_COUNT; i++) {
            if (!dxruby_sprite_vanished(enemies[i])) alive++;
        }
        snprintf(buf, sizeof(buf), "Player: (%.0f, %.0f)  Enemies: %d/%d  WASD:Move",
                 px, py, alive, ENEMY_COUNT);
        dxruby_draw_font(10, 10, buf, font, 0xFFFFFFFF, 0.1f);

        if (alive == 0) {
            dxruby_draw_font(300, 280, "ALL CLEAR!", font, 0xFFFFFF00, 0.2f);
        }
    }

    dxruby_sprite_dispose(player);
    for (int i = 0; i < ENEMY_COUNT; i++) {
        dxruby_sprite_dispose(enemies[i]);
    }
    dxruby_font_dispose(font);
    dxruby_window_close();

    printf("Visual test completed.\n");
}

// ============================================================================
// Main
// ============================================================================

int main(int argc, char* argv[]) {
    printf("DXRuby-GL Sprite & Collision Test\n");
    printf("=================================\n\n");

    // Unit tests (no window)
    test_collision_unit();

    // Visual test (with window)
    if (argc < 2 || strcmp(argv[1], "--no-window") != 0) {
        test_sprite_visual();
    } else {
        printf("Skipping visual test (--no-window)\n");
    }

    return 0;
}
