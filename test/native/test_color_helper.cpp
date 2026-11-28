// test_color_helper.cpp - header-only test for common.h color helpers
// Verifies DecomposeARGB / ComposeARGB / DecomposeARGBNormalized round-trip.
// Build (window-less, no GL/DLL needed):
//   g++ -std=c++17 -I ext/dxruby_gl test/native/test_color_helper.cpp -o test_color_helper
// Run: ./test_color_helper
#include <cstdio>
#include <cstdint>
#include <cmath>
#include "common.h"

static int failures = 0;
#define CHECK(cond) do { \
    if (!(cond)) { printf("FAIL %d: %s\n", __LINE__, #cond); failures++; } \
} while (0)

int main() {
    // 1. Round-trip Compose -> Decompose for edge values
    const uint32_t cases[] = {
        0x00000000u, 0xFFFFFFFFu, 0xFFFF0000u, 0xFF00FF00u,
        0xFF0000FFu, 0x80010203u, 0x12345678u, 0x00FFFFFFu,
    };
    for (uint32_t c : cases) {
        uint8_t a, r, g, b;
        dxruby::DecomposeARGB(c, a, r, g, b);
        uint32_t back = dxruby::ComposeARGB(a, r, g, b);
        CHECK(back == c);
        CHECK(a == ((c >> 24) & 0xFF));
        CHECK(r == ((c >> 16) & 0xFF));
        CHECK(g == ((c >> 8) & 0xFF));
        CHECK(b == (c & 0xFF));
    }

    // 2. Normalized decomposition matches byte/255
    {
        uint8_t a, r, g, b;
        dxruby::DecomposeARGB(0x80FF0000u, a, r, g, b);
        CHECK(a == 0x80 && r == 0xFF && g == 0x00 && b == 0x00);
        float fa, fr, fg, fb;
        dxruby::DecomposeARGBNormalized(0x80FF0000u, fa, fr, fg, fb);
        CHECK(fabs(fa - 128.0f / 255.0f) < 1e-6f);
        CHECK(fabs(fr - 1.0f) < 1e-6f);
        CHECK(fabs(fg - 0.0f) < 1e-6f);
        CHECK(fabs(fb - 0.0f) < 1e-6f);
    }

    // 3. Color struct agrees with helpers
    {
        dxruby::Color c = dxruby::Color::FromUint32(0x80112233u);
        CHECK(c.a == 0x80 && c.r == 0x11 && c.g == 0x22 && c.b == 0x33);
        CHECK(c.ToUint32() == 0x80112233u);
        uint8_t a, r, g, b;
        dxruby::DecomposeARGB(c.ToUint32(), a, r, g, b);
        CHECK(a == c.a && r == c.r && g == c.g && b == c.b);
    }

    // 4. Scale constant sanity
    CHECK(fabs(dxruby::kByteToFloatScale - 1.0f / 255.0f) < 1e-9f);
    CHECK(fabs(255.0f * dxruby::kByteToFloatScale - 1.0f) < 1e-5f);

    if (failures == 0) {
        printf("PASS test_color_helper (all checks passed)\n");
        return 0;
    }
    printf("%d FAILURES\n", failures);
    return 1;
}
