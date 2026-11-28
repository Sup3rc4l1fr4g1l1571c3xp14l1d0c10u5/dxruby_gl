// test/native/test_input_trigger.cpp - Headless state-machine test for Input triggers
//
// Opens no window. Injects synthetic GLFW press/release events directly into
// dxruby::Input and verifies single-frame push/release semantics, repeat and
// set_config mapping. Exit code 0 = success, 1 = failure.
//
// Build (from repo root, after rake compile so the CMake-built GLFW exists;
// MinGW-g++ from RubyInstaller MSYS2. Exit code 0 = success):
//   g++ -std=c++17 -I ext/dxruby_gl -I ext/dxruby_gl/vendor/glfw-3.5.1/include test/native/test_input_trigger.cpp ext/dxruby_gl/input.cpp ext/dxruby_gl/build/vendor/glfw-3.5.1/src/libglfw3.a -lopengl32 -lgdi32 -luser32 -lkernel32 -o test_input_trigger.exe
#include <cstdio>
#include <GLFW/glfw3.h>
#include "input.h"

static int failures = 0;
static int checks = 0;
#define CHECK(desc, cond) do { \
    checks++; \
    if (cond) { printf("OK   %s\n", desc); } \
    else { failures++; printf("FAIL %s\n", desc); } \
} while (0)

int main() {
    if (!glfwInit()) { printf("glfwInit failed; abort\n"); return 2; }
    dxruby::Input& in = dxruby::Input::Instance();
    in.Init();

    // ---- Mouse left button: press -------------------------------------
    in.GLFWMouseButtonCallback(0, GLFW_PRESS);
    in.Update();
    CHECK("mouse press: MousePress(0)==true", in.MousePress(0));
    CHECK("mouse press: MouseDown(0)==true (single frame)", in.MouseDown(0));
    CHECK("mouse press: MouseUp(0)==false", !in.MouseUp(0));
    in.Update();
    CHECK("mouse hold: MousePress(0)==true", in.MousePress(0));
    CHECK("mouse hold: MouseDown(0)==false (consumed)", !in.MouseDown(0));
    // ---- Mouse left button: release -----------------------------------
    in.GLFWMouseButtonCallback(0, GLFW_RELEASE);
    in.Update();
    CHECK("mouse release: MousePress(0)==false", !in.MousePress(0));
    CHECK("mouse release: MouseUp(0)==true (single frame)", in.MouseUp(0));
    in.Update();
    CHECK("mouse idle: MouseUp(0)==false (consumed)", !in.MouseUp(0));

    // ---- Mouse right button -------------------------------------------
    in.GLFWMouseButtonCallback(1, GLFW_PRESS);
    in.Update();
    CHECK("mouse R press: MouseDown(1)==true", in.MouseDown(1));
    CHECK("mouse R press: MouseDown(0)==false", !in.MouseDown(0));
    in.GLFWMouseButtonCallback(1, GLFW_RELEASE);
    in.Update();
    CHECK("mouse R release: MouseUp(1)==true", in.MouseUp(1));

    // ---- Keyboard Z (DIK 0x2C) -----------------------------------------
    in.GLFWKeyCallback(GLFW_KEY_Z, GLFW_PRESS);
    in.Update();
    CHECK("key Z press: KeyDown==true", in.KeyDown(0x2C));
    CHECK("key Z press: KeyPress==true", in.KeyPress(0x2C));
    CHECK("key Z press: KeyPush==true (first frame)", in.KeyPush(0x2C));
    in.Update();
    CHECK("key Z hold: KeyDown==false", !in.KeyDown(0x2C));
    CHECK("key Z hold: KeyPush==false (no repeat by default)", !in.KeyPush(0x2C));
    in.GLFWKeyCallback(GLFW_KEY_Z, GLFW_RELEASE);
    in.Update();
    CHECK("key Z release: KeyUp==true", in.KeyUp(0x2C));
    CHECK("key Z release: KeyRelease==true", in.KeyRelease(0x2C));
    in.Update();
    CHECK("key Z idle: KeyUp==false", !in.KeyUp(0x2C));

    // ---- Auto-repeat ON (wait=2, interval=1) -----------------------------
    // NOTE: first-frame push resets the count to 0 (DXRuby parity,
    // Input::KeyPush), so the repeat phase starts from there:
    // pushes on frames 1, 3, 4, 5, ... (never on frame 2).
    in.SetRepeatAll(2, 1);
    in.GLFWKeyCallback(GLFW_KEY_X, GLFW_PRESS);
    in.Update(); // count=1 -> first push
    CHECK("repeat: first push==true", in.KeyPush(0x2D));
    in.Update(); // count=1 < wait=2 -> false
    CHECK("repeat: no push before wait elapses", !in.KeyPush(0x2D));
    in.Update(); // count=2 -> (2-2)%1==0 -> true
    CHECK("repeat: push at wait frame==true", in.KeyPush(0x2D));
    in.Update(); // count=3 -> true
    CHECK("repeat: push every frame with interval=1", in.KeyPush(0x2D));
    in.GLFWKeyCallback(GLFW_KEY_X, GLFW_RELEASE);
    in.Update();
    in.SetRepeatAll(0, 0);

    // ---- set_config mapping: pad B0 <-> key A ---------------------------
    in.SetConfig(0, 4 /*P_BUTTON0*/, 0x1E /*K_A*/);
    in.GLFWKeyCallback(GLFW_KEY_A, GLFW_PRESS);
    in.Update();
    CHECK("config: PadPress(0,B0)==true via key A", in.PadPress(0, 4));
    CHECK("config: PadPush(0,B0)==true via key A", in.PadPush(0, 4));
    in.GLFWKeyCallback(GLFW_KEY_A, GLFW_RELEASE);
    in.Update();
    CHECK("config: PadRelease(0,B0)==true via key A", in.PadRelease(0, 4));

    glfwTerminate();
    printf("----------------------------------------\n");
    printf("%d passed, %d failed\n", checks - failures, failures);
    return failures ? 1 : 0;
}
