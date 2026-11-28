#include "input.h"
#include "window.h"
#include <GLFW/glfw3.h>
#include <cstring>

namespace dxruby {

// Maximum GLFW key code we need to map (GLFW_KEY_MENU = 348)
static constexpr int GLFW_KEY_TABLE_SIZE = 350;

// GLFW-to-DIK lookup table, built in Init()
static int glfw_to_dik_[GLFW_KEY_TABLE_SIZE];

//----------------------------------------------------------------------------
// Singleton
//----------------------------------------------------------------------------
Input& Input::Instance() {
    static Input instance;
    return instance;
}

Input::Input() {
    memset(key_state_, 0, sizeof(key_state_));
    memset(key_state_old_, 0, sizeof(key_state_old_));
    memset(key_count_, 0, sizeof(key_count_));
    memset(key_wait_, 0, sizeof(key_wait_));
    memset(key_interval_, 0, sizeof(key_interval_));
    memset(key_down_, 0, sizeof(key_down_));
    memset(key_up_,   0, sizeof(key_up_));
    for (int i = 0; i < KEY_MAX; i++) key_config_[i] = -1;

    memset(mouse_press_, 0, sizeof(mouse_press_));
    memset(mouse_press_old_, 0, sizeof(mouse_press_old_));
    memset(mouse_down_, 0, sizeof(mouse_down_));
    memset(mouse_up_, 0, sizeof(mouse_up_));
    mouse_x_ = 0;
    mouse_y_ = 0;
    mouse_wheel_pos_ = 0;
    mouse_enabled_ = true;

    pad_count_ = 0;
    memset(pad_press_, 0, sizeof(pad_press_));
    memset(pad_press_old_, 0, sizeof(pad_press_old_));
    memset(pad_down_, 0, sizeof(pad_down_));
    memset(pad_up_, 0, sizeof(pad_up_));
    memset(pad_count_val_, 0, sizeof(pad_count_val_));
    memset(pad_wait_, 0, sizeof(pad_wait_));
    memset(pad_interval_, 0, sizeof(pad_interval_));
    for (int p = 0; p < PADMAX; p++)
        for (int b = 0; b < PADBUTTON_MAX; b++) pad_config_[p][b] = -1;
    memset(pad_axis_, 0, sizeof(pad_axis_));
    memset(pad_axis_present_, 0, sizeof(pad_axis_present_));
    for (int p = 0; p < PADMAX; p++) pad_pov_[p] = -1;
}

Input::~Input() {
}

//----------------------------------------------------------------------------
// Init - build GLFW-to-DIK mapping table
//----------------------------------------------------------------------------
static void Input_SetDefaultConfig(Input* self);

void Input::Init() {
    // Zero all state
    memset(key_state_, 0, sizeof(key_state_));
    memset(key_state_old_, 0, sizeof(key_state_old_));
    memset(key_count_, 0, sizeof(key_count_));
    memset(key_wait_, 0, sizeof(key_wait_));
    memset(key_interval_, 0, sizeof(key_interval_));
    memset(key_down_, 0, sizeof(key_down_));
    memset(key_up_,   0, sizeof(key_up_));
    for (int i = 0; i < KEY_MAX; i++) key_config_[i] = -1;

    memset(mouse_press_, 0, sizeof(mouse_press_));
    memset(mouse_press_old_, 0, sizeof(mouse_press_old_));
    memset(mouse_down_, 0, sizeof(mouse_down_));
    memset(mouse_up_, 0, sizeof(mouse_up_));
    mouse_x_ = 0;
    mouse_y_ = 0;
    mouse_wheel_pos_ = 0;
    mouse_enabled_ = true;

    pad_count_ = 0;
    memset(pad_press_, 0, sizeof(pad_press_));
    memset(pad_press_old_, 0, sizeof(pad_press_old_));
    memset(pad_down_, 0, sizeof(pad_down_));
    memset(pad_up_, 0, sizeof(pad_up_));
    memset(pad_count_val_, 0, sizeof(pad_count_val_));
    memset(pad_wait_, 0, sizeof(pad_wait_));
    memset(pad_interval_, 0, sizeof(pad_interval_));
    for (int p = 0; p < PADMAX; p++)
        for (int b = 0; b < PADBUTTON_MAX; b++) pad_config_[p][b] = -1;
    memset(pad_axis_, 0, sizeof(pad_axis_));
    memset(pad_axis_present_, 0, sizeof(pad_axis_present_));
    for (int p = 0; p < PADMAX; p++) pad_pov_[p] = -1;

    // Build GLFW-to-DIK mapping table (unmapped = 0)
    memset(glfw_to_dik_, 0, sizeof(glfw_to_dik_));

    // Number row
    glfw_to_dik_[GLFW_KEY_ESCAPE]      = KEY_ESCAPE;
    glfw_to_dik_[GLFW_KEY_1]           = KEY_1;
    glfw_to_dik_[GLFW_KEY_2]           = KEY_2;
    glfw_to_dik_[GLFW_KEY_3]           = KEY_3;
    glfw_to_dik_[GLFW_KEY_4]           = KEY_4;
    glfw_to_dik_[GLFW_KEY_5]           = KEY_5;
    glfw_to_dik_[GLFW_KEY_6]           = KEY_6;
    glfw_to_dik_[GLFW_KEY_7]           = KEY_7;
    glfw_to_dik_[GLFW_KEY_8]           = KEY_8;
    glfw_to_dik_[GLFW_KEY_9]           = KEY_9;
    glfw_to_dik_[GLFW_KEY_0]           = KEY_0;
    glfw_to_dik_[GLFW_KEY_MINUS]       = KEY_MINUS;
    glfw_to_dik_[GLFW_KEY_EQUAL]       = KEY_EQUALS;
    glfw_to_dik_[GLFW_KEY_BACKSPACE]   = KEY_BACK;
    glfw_to_dik_[GLFW_KEY_TAB]         = KEY_TAB;

    // QWERTY row
    glfw_to_dik_[GLFW_KEY_Q]           = KEY_Q;
    glfw_to_dik_[GLFW_KEY_W]           = KEY_W;
    glfw_to_dik_[GLFW_KEY_E]           = KEY_E;
    glfw_to_dik_[GLFW_KEY_R]           = KEY_R;
    glfw_to_dik_[GLFW_KEY_T]           = KEY_T;
    glfw_to_dik_[GLFW_KEY_Y]           = KEY_Y;
    glfw_to_dik_[GLFW_KEY_U]           = KEY_U;
    glfw_to_dik_[GLFW_KEY_I]           = KEY_I;
    glfw_to_dik_[GLFW_KEY_O]           = KEY_O;
    glfw_to_dik_[GLFW_KEY_P]           = KEY_P;
    glfw_to_dik_[GLFW_KEY_LEFT_BRACKET]  = KEY_LBRACKET;
    glfw_to_dik_[GLFW_KEY_RIGHT_BRACKET] = KEY_RBRACKET;
    glfw_to_dik_[GLFW_KEY_ENTER]       = KEY_RETURN;

    // Home row
    glfw_to_dik_[GLFW_KEY_LEFT_CONTROL]  = KEY_LCONTROL;
    glfw_to_dik_[GLFW_KEY_A]           = KEY_A;
    glfw_to_dik_[GLFW_KEY_S]           = KEY_S;
    glfw_to_dik_[GLFW_KEY_D]           = KEY_D;
    glfw_to_dik_[GLFW_KEY_F]           = KEY_F;
    glfw_to_dik_[GLFW_KEY_G]           = KEY_G;
    glfw_to_dik_[GLFW_KEY_H]           = KEY_H;
    glfw_to_dik_[GLFW_KEY_J]           = KEY_J;
    glfw_to_dik_[GLFW_KEY_K]           = KEY_K;
    glfw_to_dik_[GLFW_KEY_L]           = KEY_L;
    glfw_to_dik_[GLFW_KEY_SEMICOLON]   = KEY_SEMICOLON;
    glfw_to_dik_[GLFW_KEY_APOSTROPHE]  = KEY_APOSTROPHE;
    glfw_to_dik_[GLFW_KEY_GRAVE_ACCENT] = KEY_GRAVE;
    glfw_to_dik_[GLFW_KEY_LEFT_SHIFT]  = KEY_LSHIFT;
    glfw_to_dik_[GLFW_KEY_BACKSLASH]   = KEY_BACKSLASH;

    // Bottom row
    glfw_to_dik_[GLFW_KEY_Z]           = KEY_Z;
    glfw_to_dik_[GLFW_KEY_X]           = KEY_X;
    glfw_to_dik_[GLFW_KEY_C]           = KEY_C;
    glfw_to_dik_[GLFW_KEY_V]           = KEY_V;
    glfw_to_dik_[GLFW_KEY_B]           = KEY_B;
    glfw_to_dik_[GLFW_KEY_N]           = KEY_N;
    glfw_to_dik_[GLFW_KEY_M]           = KEY_M;
    glfw_to_dik_[GLFW_KEY_COMMA]       = KEY_COMMA;
    glfw_to_dik_[GLFW_KEY_PERIOD]      = KEY_PERIOD;
    glfw_to_dik_[GLFW_KEY_SLASH]       = KEY_SLASH;
    glfw_to_dik_[GLFW_KEY_RIGHT_SHIFT] = KEY_RSHIFT;

    // Modifier / special
    glfw_to_dik_[GLFW_KEY_KP_MULTIPLY] = KEY_MULTIPLY;
    glfw_to_dik_[GLFW_KEY_LEFT_ALT]    = KEY_LMENU;
    glfw_to_dik_[GLFW_KEY_SPACE]       = KEY_SPACE;
    glfw_to_dik_[GLFW_KEY_CAPS_LOCK]   = KEY_CAPITAL;

    // Function keys
    glfw_to_dik_[GLFW_KEY_F1]          = KEY_F1;
    glfw_to_dik_[GLFW_KEY_F2]          = KEY_F2;
    glfw_to_dik_[GLFW_KEY_F3]          = KEY_F3;
    glfw_to_dik_[GLFW_KEY_F4]          = KEY_F4;
    glfw_to_dik_[GLFW_KEY_F5]          = KEY_F5;
    glfw_to_dik_[GLFW_KEY_F6]          = KEY_F6;
    glfw_to_dik_[GLFW_KEY_F7]          = KEY_F7;
    glfw_to_dik_[GLFW_KEY_F8]          = KEY_F8;
    glfw_to_dik_[GLFW_KEY_F9]          = KEY_F9;
    glfw_to_dik_[GLFW_KEY_F10]         = KEY_F10;
    glfw_to_dik_[GLFW_KEY_NUM_LOCK]    = KEY_NUMLOCK;
    glfw_to_dik_[GLFW_KEY_SCROLL_LOCK] = KEY_SCROLL;

    // Numpad
    glfw_to_dik_[GLFW_KEY_KP_7]        = KEY_NUMPAD7;
    glfw_to_dik_[GLFW_KEY_KP_8]        = KEY_NUMPAD8;
    glfw_to_dik_[GLFW_KEY_KP_9]        = KEY_NUMPAD9;
    glfw_to_dik_[GLFW_KEY_KP_SUBTRACT] = KEY_SUBTRACT;
    glfw_to_dik_[GLFW_KEY_KP_4]        = KEY_NUMPAD4;
    glfw_to_dik_[GLFW_KEY_KP_5]        = KEY_NUMPAD5;
    glfw_to_dik_[GLFW_KEY_KP_6]        = KEY_NUMPAD6;
    glfw_to_dik_[GLFW_KEY_KP_ADD]      = KEY_ADD;
    glfw_to_dik_[GLFW_KEY_KP_1]        = KEY_NUMPAD1;
    glfw_to_dik_[GLFW_KEY_KP_2]        = KEY_NUMPAD2;
    glfw_to_dik_[GLFW_KEY_KP_3]        = KEY_NUMPAD3;
    glfw_to_dik_[GLFW_KEY_KP_0]        = KEY_NUMPAD0;
    glfw_to_dik_[GLFW_KEY_KP_DECIMAL]  = KEY_DECIMAL;

    // F11, F12 (+F13-F15, GLFW supports up to F25)
    glfw_to_dik_[GLFW_KEY_F11]         = KEY_F11;
    glfw_to_dik_[GLFW_KEY_F12]         = KEY_F12;
    glfw_to_dik_[GLFW_KEY_F13]         = KEY_F13;
    glfw_to_dik_[GLFW_KEY_F14]         = KEY_F14;
    glfw_to_dik_[GLFW_KEY_F15]         = KEY_F15;

    // Right modifiers / numpad enter / divide
    glfw_to_dik_[GLFW_KEY_RIGHT_CONTROL] = KEY_RCONTROL;
    glfw_to_dik_[GLFW_KEY_RIGHT_ALT]     = KEY_RMENU;
    glfw_to_dik_[GLFW_KEY_KP_ENTER]      = KEY_NUMPADENTER;
    glfw_to_dik_[GLFW_KEY_KP_DIVIDE]     = KEY_DIVIDE;
    glfw_to_dik_[GLFW_KEY_KP_EQUAL]      = KEY_NUMPADEQUALS;

    // Navigation keys
    glfw_to_dik_[GLFW_KEY_HOME]        = KEY_HOME;
    glfw_to_dik_[GLFW_KEY_END]         = KEY_END;
    glfw_to_dik_[GLFW_KEY_INSERT]      = KEY_INSERT;
    glfw_to_dik_[GLFW_KEY_DELETE]      = KEY_DELETE;
    glfw_to_dik_[GLFW_KEY_PAGE_UP]     = KEY_PRIOR;
    glfw_to_dik_[GLFW_KEY_PAGE_DOWN]   = KEY_NEXT;
    glfw_to_dik_[GLFW_KEY_PAUSE]       = KEY_PAUSE;
    glfw_to_dik_[GLFW_KEY_LEFT_SUPER]  = KEY_LWIN;
    glfw_to_dik_[GLFW_KEY_RIGHT_SUPER] = KEY_RWIN;
    glfw_to_dik_[GLFW_KEY_MENU]        = KEY_APPS;

    // Arrow keys
    glfw_to_dik_[GLFW_KEY_UP]          = KEY_UP;
    glfw_to_dik_[GLFW_KEY_DOWN]        = KEY_DOWN;
    glfw_to_dik_[GLFW_KEY_LEFT]        = KEY_LEFT;
    glfw_to_dik_[GLFW_KEY_RIGHT]       = KEY_RIGHT;

    // DXRuby default: no auto-repeat (wait=0, interval=0).
    // Already zeroed above; keep as-is.

    // Default pad/key mapping (DXRuby compatible, pad 0 only)
    Input_SetDefaultConfig(this);
}

static void Input_SetDefaultConfig(Input* self) {
    self->SetConfig(0, P_LEFT,    KEY_LEFT);
    self->SetConfig(0, P_RIGHT,   KEY_RIGHT);
    self->SetConfig(0, P_UP,      KEY_UP);
    self->SetConfig(0, P_DOWN,    KEY_DOWN);
    self->SetConfig(0, P_BUTTON0, KEY_Z);
    self->SetConfig(0, P_BUTTON1, KEY_X);
    self->SetConfig(0, P_BUTTON2, KEY_C);
}

//----------------------------------------------------------------------------
// GLFW Callbacks (called from window.cpp)
//----------------------------------------------------------------------------
void Input::GLFWKeyCallback(int key, int action) {
    if (key < 0 || key >= GLFW_KEY_TABLE_SIZE) return;
    int dik = glfw_to_dik_[key];
    if (dik == 0) return;
    if (action == GLFW_PRESS || action == GLFW_REPEAT) {
        key_state_[dik] = 1;
    } else if (action == GLFW_RELEASE) {
        key_state_[dik] = 0;
    }
}

void Input::GLFWMouseButtonCallback(int button, int action) {
    if (button < 0 || button > 2) return;

    if (action == GLFW_PRESS) {
        mouse_press_[button] = true;
    } else if (action == GLFW_RELEASE) {
        mouse_press_[button] = false;
    }
}

void Input::GLFWCursorPosCallback(int x, int y) {
    mouse_x_ = x;
    mouse_y_ = y;
}

void Input::GLFWScrollCallback(int yoffset) {
    mouse_wheel_pos_ += yoffset;
}

//----------------------------------------------------------------------------
// Update - called each frame from Window::LoopTick
//----------------------------------------------------------------------------
void Input::Update() {
    UpdateKeyboard();
    UpdateMouse();
    UpdatePad();
}

void Input::UpdateKeyboard() {

    // Compute trigger states BEFORE copying old state
    // key_down_ = pressed this frame (was not pressed last frame)
    // key_up_   = released this frame (was pressed last frame)
    for (int i = 0; i < KEY_MAX; i++) {
        bool pressed     = key_state_[i] != 0;
        bool was_pressed = key_state_old_[i] != 0;
        key_down_[i] = pressed && !was_pressed;
        key_up_[i]   = !pressed && was_pressed;
    }

    // DXRuby parity (input.c): key counts increment every frame regardless
    // of held state; first-push query resets the corresponding count to 0.
    for (int i = 0; i < KEY_MAX; i++) {
        if (key_count_[i] < 1000000000) key_count_[i]++;
    }

    // Save old state (must be AFTER computing key_down_/key_up_)
    memcpy(key_state_old_, key_state_, sizeof(key_state_));
}

void Input::UpdateMouse() {
    for (int i = 0; i < 3; i++) {
        mouse_down_[i] = mouse_press_[i] && !mouse_press_old_[i];
        mouse_up_[i] = !mouse_press_[i] && mouse_press_old_[i];
    }
    // Save old state
    memcpy(mouse_press_old_, mouse_press_, sizeof(mouse_press_));

}

void Input::UpdatePad() {
    // Detect connected joysticks (accept any joystick, not only gamepad profile,
    // for broader device support; gamepad mapping still works via axes/buttons)
    pad_count_ = 0;
    for (int p = 0; p < PADMAX; p++) {

        int jid = GLFW_JOYSTICK_1 + p;
        if (!glfwJoystickPresent(jid)) {
            // Not present: buttons released, but counts still increment
            // every frame (DXRuby parity: g_PadState count++ unconditional,
            // needed for keyboard-mapped pad_push? repeat).
            memset(pad_press_[p], 0, sizeof(pad_press_[p]));
            for (int b = 0; b < PADBUTTON_MAX; b++) {
                pad_down_[p][b] = false && !pad_press_old_[p][b];
                pad_up_[p][b] = !false && pad_press_old_[p][b];
                if (pad_count_val_[p][b] < 1000000000) pad_count_val_[p][b]++;
            }
            memcpy(pad_press_old_[p], pad_press_[p], sizeof(pad_press_[p]));
            memset(pad_axis_[p], 0, sizeof(pad_axis_[p]));
            memset(pad_axis_present_[p], 0, sizeof(pad_axis_present_[p]));
            pad_pov_[p] = -1;
            continue;
        }

        pad_count_++;

        // Read axes (raw -1..1). Map to DXRuby 0..1: (v+1)/2.
        // axes[0]=x, [1]=y, [2]=z, [3]=rz, [4]=rx, [5]=ry (if present)
        int axis_count = 0;
        const float* axes = glfwGetJoystickAxes(jid, &axis_count);
        for (int i = 0; i < 6; i++) {
            if (i < axis_count && axes) {
                pad_axis_present_[p][i] = true;
                pad_axis_[p][i] = (axes[i] + 1.0f) * 0.5f;
            } else {
                pad_axis_present_[p][i] = false;
                pad_axis_[p][i] = 0.0f;
            }
        }
        float axis_x = (axis_count >= 1) ? axes[0] : 0.0f;
        float axis_y = (axis_count >= 2) ? axes[1] : 0.0f;
        float axis_z = (axis_count >= 3) ? axes[2] : 0.0f;
        float axis_rz = (axis_count >= 4) ? axes[3] : 0.0f;

        // Deadzone for digital emulation
        const float DEADZONE = 0.5f;

        // Left stick -> P_LEFT/RIGHT/UP/DOWN
        pad_press_[p][P_LEFT]  = (axis_x < -DEADZONE);
        pad_press_[p][P_RIGHT] = (axis_x >  DEADZONE);
        pad_press_[p][P_UP]    = (axis_y < -DEADZONE);
        pad_press_[p][P_DOWN]  = (axis_y >  DEADZONE);

        // Right stick -> P_R_*
        pad_press_[p][P_R_LEFT]  = (axis_z < -DEADZONE);
        pad_press_[p][P_R_RIGHT] = (axis_z >  DEADZONE);
        pad_press_[p][P_R_UP]    = (axis_rz < -DEADZONE);
        pad_press_[p][P_R_DOWN]  = (axis_rz >  DEADZONE);

        // Read buttons -> P_BUTTON0..15
        int button_count = 0;
        const unsigned char* buttons = glfwGetJoystickButtons(jid, &button_count);

        int max_buttons = button_count;
        if (max_buttons > 16) max_buttons = 16;
        for (int b = 0; b < max_buttons; b++) {
            pad_press_[p][P_BUTTON0 + b] = (buttons[b] == GLFW_PRESS);
        }
        for (int b = max_buttons; b < 16; b++) {
            pad_press_[p][P_BUTTON0 + b] = false;
        }

        // Hats -> POV angle + P_D_* digital
        pad_press_[p][P_D_LEFT] = pad_press_[p][P_D_RIGHT] = false;
        pad_press_[p][P_D_UP] = pad_press_[p][P_D_DOWN] = false;
        pad_pov_[p] = -1;
        int hat_count = 0;
        const unsigned char* hats = glfwGetJoystickHats(jid, &hat_count);
        if (hat_count > 0 && hats) {
            unsigned char h = hats[0];
            bool up = (h & GLFW_HAT_UP) != 0;
            bool right = (h & GLFW_HAT_RIGHT) != 0;
            bool down = (h & GLFW_HAT_DOWN) != 0;
            bool left = (h & GLFW_HAT_LEFT) != 0;
            if (up || right || down || left) {
                int angle = -1;
                if (up && !right && !down && !left) angle = 0;
                else if (up && right) angle = 4500;
                else if (right && !down) angle = 9000;
                else if (right && down) angle = 13500;
                else if (down && !left) angle = 18000;
                else if (down && left) angle = 22500;
                else if (left && !up) angle = 27000;
                else if (left && up) angle = 31500;
                pad_pov_[p] = angle;
                pad_press_[p][P_D_UP] = up;
                pad_press_[p][P_D_RIGHT] = right;
                pad_press_[p][P_D_DOWN] = down;
                pad_press_[p][P_D_LEFT] = left;
            }
        }

        // Compute down/up; counts increment unconditionally (DXRuby parity)
        for (int b = 0; b < PADBUTTON_MAX; b++) {
            pad_down_[p][b] = pad_press_[p][b] && !pad_press_old_[p][b];
            pad_up_[p][b] = !pad_press_[p][b] && pad_press_old_[p][b];
            if (pad_count_val_[p][b] < 1000000000) pad_count_val_[p][b]++;
        }

        // Save old state
        memcpy(pad_press_old_[p], pad_press_[p], sizeof(pad_press_[p]));
    }
}

//----------------------------------------------------------------------------
// Keyboard query methods
//----------------------------------------------------------------------------
bool Input::KeyHeldWithPad(int key) const {
    if (key_state_[key] != 0) return true;
    int cfg = key_config_[key];
    if (cfg != -1) {
        int pad = cfg / PADBUTTON_MAX;
        int btn = cfg % PADBUTTON_MAX;
        if (pad >= 0 && pad < PADMAX && btn >= 0 && btn < PADBUTTON_MAX) {
            if (pad_press_[pad][btn]) return true;
        }
    }
    return false;
}

bool Input::KeyDown(int key) const {
    if (key < 0 || key >= KEY_MAX) return false;
    return key_down_[key];
}

bool Input::KeyUp(int key) const {
    if (key < 0 || key >= KEY_MAX) return false;
    return key_up_[key];
}

bool Input::KeyPressRaw(int key) const {
    if (key < 0 || key >= KEY_MAX) return false;
    return key_state_[key] != 0;
}

bool Input::KeyPress(int key) const {
    if (key < 0 || key >= KEY_MAX) return false;
    return KeyHeldWithPad(key);
}

int Input::KeyCount(int key) const {
    if (key < 0 || key >= KEY_MAX) return 0;
    return key_count_[key];
}

// DXRuby key_push? parity (input.c Input_keyPush):
// first frame (neither side held last frame) -> true and reset key count to 0.
// afterwards: wait <= count && interval != 0 && (count-wait)%interval==0.
// wait=0 is allowed (immediate repeat); only interval==0 disables repeat.
// Counts increment every frame in Update(); PadPush uses pad-side count,
// KeyPush uses key-side count (original semantics).
bool Input::KeyPush(int key) const {
    if (key < 0 || key >= KEY_MAX) return false;
    bool key_held = (key_state_[key] != 0);
    int cfg = key_config_[key];
    bool pad_valid = false;
    int pad = -1, btn = -1;
    if (cfg != -1) {
        pad = cfg / PADBUTTON_MAX;
        btn = cfg % PADBUTTON_MAX;
        pad_valid = (pad >= 0 && pad < PADMAX && btn >= 0 && btn < PADBUTTON_MAX);
    }
    bool pad_held = pad_valid && pad_press_[pad][btn];
    if (!key_held && !pad_held) return false;
    // NOTE: queries run AFTER Update() advanced old-state arrays,
    // so "held last frame" is re-derived from single-frame triggers.
    bool key_old = key_held && !key_down_[key];
    bool pad_old = pad_held && pad_valid && !pad_down_[pad][btn];
    if (!key_old && !pad_old) {
        key_count_[key] = 0;
        return true;
    }
    int wait = key_wait_[key];
    int interval = key_interval_[key];
    if (interval == 0) return false;
    int count = key_count_[key];
    if (count < wait) return false;
    return ((count - wait) % interval) == 0;
}

bool Input::KeyRelease(int key) const {
    if (key < 0 || key >= KEY_MAX) return false;
    if (KeyHeldWithPad(key)) return false;
    if (key_up_[key]) return true;
    int cfg = key_config_[key];
    if (cfg != -1) {
        int pad = cfg / PADBUTTON_MAX;
        int btn = cfg % PADBUTTON_MAX;
        if (pad >= 0 && pad < PADMAX && btn >= 0 && btn < PADBUTTON_MAX) {
            if (pad_up_[pad][btn]) return true;
        }
    }
    return false;
}

//----------------------------------------------------------------------------
// Mouse query methods
//----------------------------------------------------------------------------
bool Input::MouseDown(int button) const {
    if (button < 0 || button > 2) return false;
    return mouse_down_[button];
}

bool Input::MouseUp(int button) const {
    if (button < 0 || button > 2) return false;
    return mouse_up_[button];
}

bool Input::MousePress(int button) const {
    if (button < 0 || button > 2) return false;
    return mouse_press_[button];
}

int Input::MousePosX() const {
    // DXRuby parity: raw client coords even when Window.scale is active.
    return mouse_x_;
}

int Input::MousePosY() const {
    // DXRuby parity: raw client coords even when Window.scale is active.
    return mouse_y_;
}

int Input::MouseWheelPos() const {
    return mouse_wheel_pos_;
}

void Input::SetWheelPos(int pos) {
    mouse_wheel_pos_ = pos;
}

void Input::SetMouseEnabled(bool enabled) {
    mouse_enabled_ = enabled;
    GLFWwindow* win = glfwGetCurrentContext();
    if (win) {
        glfwSetInputMode(win, GLFW_CURSOR,
            enabled ? GLFW_CURSOR_NORMAL : GLFW_CURSOR_HIDDEN);
    }
}

bool Input::GetMouseEnabled() const {
    return mouse_enabled_;
}

//----------------------------------------------------------------------------
// Pad query methods
//----------------------------------------------------------------------------
bool Input::PadHeldWithKey(int pad, int button) const {
    if (pad_press_[pad][button]) return true;
    int key = pad_config_[pad][button];
    if (key != -1 && key >= 0 && key < KEY_MAX) {
        if (key_state_[key] != 0) return true;
    }
    return false;
}

bool Input::PadDown(int pad, int button) const {
    if (pad < 0 || pad >= PADMAX) return false;
    if (button < 0 || button >= PADBUTTON_MAX) return false;
    return pad_down_[pad][button];
}

bool Input::PadUp(int pad, int button) const {
    if (pad < 0 || pad >= PADMAX) return false;
    if (button < 0 || button >= PADBUTTON_MAX) return false;
    return pad_up_[pad][button];
}

bool Input::PadPressRaw(int pad, int button) const {
    if (pad < 0 || pad >= PADMAX) return false;
    if (button < 0 || button >= PADBUTTON_MAX) return false;
    return pad_press_[pad][button];
}

bool Input::PadPress(int pad, int button) const {
    if (pad < 0 || pad >= PADMAX) return false;
    if (button < 0 || button >= PADBUTTON_MAX) return false;
    return PadHeldWithKey(pad, button);
}

int Input::PadCount(int pad, int button) const {
    if (pad < 0 || pad >= PADMAX) return 0;
    if (button < 0 || button >= PADBUTTON_MAX) return 0;
    return pad_count_val_[pad][button];
}

bool Input::PadPush(int pad, int button) const {
    if (pad < 0 || pad >= PADMAX) return false;
    if (button < 0 || button >= PADBUTTON_MAX) return false;
    bool pad_held = (pad_press_[pad][button] != 0);
    int key = pad_config_[pad][button];
    bool key_valid = (key != -1 && key >= 0 && key < KEY_MAX);
    bool key_held = key_valid && (key_state_[key] != 0);
    if (!pad_held && !key_held) return false;
    bool was_pad = pad_held && !pad_down_[pad][button];
    bool was_key = key_held && key_valid && !key_down_[key];
    if (!was_pad && !was_key) {
        pad_count_val_[pad][button] = 0;
        return true;
    }
    int wait = pad_wait_[pad][button];
    int interval = pad_interval_[pad][button];
    if (interval == 0) return false;
    int count = pad_count_val_[pad][button];
    if (count < wait) return false;
    return ((count - wait) % interval) == 0;
}

bool Input::PadRelease(int pad, int button) const {
    if (pad < 0 || pad >= PADMAX) return false;
    if (button < 0 || button >= PADBUTTON_MAX) return false;
    if (PadHeldWithKey(pad, button)) return false;
    if (pad_up_[pad][button]) return true;
    int key = pad_config_[pad][button];
    if (key != -1 && key >= 0 && key < KEY_MAX) {
        if (key_up_[key]) return true;
    }
    return false;
}

void Input::GetPadAxis(int pad, float out[6]) const {
    for (int i = 0; i < 6; i++) {
        if (pad < 0 || pad >= PADMAX) out[i] = 0.0f;
        else out[i] = pad_axis_[pad][i];
    }
}

float Input::GetPadAxisComp(int pad, int index) const {
    if (pad < 0 || pad >= PADMAX) return 0.0f;
    if (index < 0 || index >= 6) return 0.0f;
    return pad_axis_[pad][index];
}

float Input::GetPadRaw(int pad, int index) const {
    if (pad < 0 || pad >= PADMAX) return 0.0f;
    if (index < 0 || index >= 6) return 0.0f;
    if (!pad_axis_present_[pad][index]) return 0.0f;
    return pad_axis_[pad][index] * 2.0f - 1.0f;
}

int Input::GetPadPov(int pad) const {
    if (pad < 0 || pad >= PADMAX) return -1;
    return pad_pov_[pad];
}

int Input::GetPadCount() const {
    return pad_count_;
}

//----------------------------------------------------------------------------
// Directional input (DXRuby compatible, config-aware)
//----------------------------------------------------------------------------
static bool Input_ButtonHeld(const Input* self, int pad, int button) {
    return self->PadPress(pad, button);
}

int Input::GetInputX(int pad) const {
    if (pad < 0 || pad >= PADMAX) return 0;
    int x = 0;
    if (Input_ButtonHeld(this, pad, P_LEFT) || Input_ButtonHeld(this, pad, P_D_LEFT)) x -= 1;
    if (Input_ButtonHeld(this, pad, P_RIGHT) || Input_ButtonHeld(this, pad, P_D_RIGHT)) x += 1;
    return x;
}

int Input::GetInputY(int pad) const {
    if (pad < 0 || pad >= PADMAX) return 0;
    int y = 0;
    if (Input_ButtonHeld(this, pad, P_UP) || Input_ButtonHeld(this, pad, P_D_UP)) y -= 1;
    if (Input_ButtonHeld(this, pad, P_DOWN) || Input_ButtonHeld(this, pad, P_D_DOWN)) y += 1;
    return y;
}

int Input::GetPadLX(int pad) const {
    if (pad < 0 || pad >= PADMAX) return 0;
    int x = 0;
    if (PadPress(pad, P_LEFT)) x -= 1;
    if (PadPress(pad, P_RIGHT)) x += 1;
    return x;
}

int Input::GetPadLY(int pad) const {
    if (pad < 0 || pad >= PADMAX) return 0;
    int y = 0;
    if (PadPress(pad, P_UP)) y -= 1;
    if (PadPress(pad, P_DOWN)) y += 1;
    return y;
}

int Input::GetPadRX(int pad) const {
    if (pad < 0 || pad >= PADMAX) return 0;
    int x = 0;
    if (PadPress(pad, P_R_LEFT)) x -= 1;
    if (PadPress(pad, P_R_RIGHT)) x += 1;
    return x;
}

int Input::GetPadRY(int pad) const {
    if (pad < 0 || pad >= PADMAX) return 0;
    int y = 0;
    if (PadPress(pad, P_R_UP)) y -= 1;
    if (PadPress(pad, P_R_DOWN)) y += 1;
    return y;
}

int Input::GetPadDX(int pad) const {
    if (pad < 0 || pad >= PADMAX) return 0;
    int x = 0;
    if (PadPress(pad, P_D_LEFT)) x -= 1;
    if (PadPress(pad, P_D_RIGHT)) x += 1;
    return x;
}

int Input::GetPadDY(int pad) const {
    if (pad < 0 || pad >= PADMAX) return 0;
    int y = 0;
    if (PadPress(pad, P_D_UP)) y -= 1;
    if (PadPress(pad, P_D_DOWN)) y += 1;
    return y;
}

//----------------------------------------------------------------------------
// Auto-repeat settings
//----------------------------------------------------------------------------
void Input::SetKeyWait(int key, int wait) {
    if (key < 0 || key >= KEY_MAX) return;
    key_wait_[key] = wait;
}

void Input::SetKeyInterval(int key, int interval) {
    if (key < 0 || key >= KEY_MAX) return;
    key_interval_[key] = interval;
}

void Input::SetRepeatAll(int wait, int interval) {
    for (int i = 0; i < KEY_MAX; i++) {
        key_wait_[i] = wait;
        key_interval_[i] = interval;
    }
    for (int p = 0; p < PADMAX; p++) {
        for (int b = 0; b < PADBUTTON_MAX; b++) {
            pad_wait_[p][b] = wait;
            pad_interval_[p][b] = interval;
        }
    }
}

void Input::SetKeyRepeat(int key, int wait, int interval) {
    if (key < 0 || key >= KEY_MAX) return;
    key_wait_[key] = wait;
    key_interval_[key] = interval;
}

void Input::SetPadRepeat(int pad, int button, int wait, int interval) {
    if (pad < 0 || pad >= PADMAX) return;
    if (button < 0 || button >= PADBUTTON_MAX) return;
    pad_wait_[pad][button] = wait;
    pad_interval_[pad][button] = interval;
}

void Input::SetConfig(int pad, int button, int key) {
    if (pad < 0 || pad >= PADMAX) return;
    // key -> pad mapping clear (button == -1)
    if (button == -1) {
        if (key < 0 || key >= KEY_MAX) return;
        key_config_[key] = -1;
        for (int p = 0; p < PADMAX; p++) {
            for (int b = 0; b < PADBUTTON_MAX; b++) {
                if (pad_config_[p][b] == key) pad_config_[p][b] = -1;
            }
        }
        return;
    }
    if (button < 0 || button >= PADBUTTON_MAX) return;
    // pad -> key mapping clear (key == -1 or 0)
    if (key == -1 || key == 0) {
        pad_config_[pad][button] = -1;
        for (int i = 0; i < KEY_MAX; i++) {
            if (key_config_[i] == pad * PADBUTTON_MAX + button) key_config_[i] = -1;
        }
        return;
    }
    if (key < 0 || key >= KEY_MAX) return;
    pad_config_[pad][button] = key;
    key_config_[key] = pad * PADBUTTON_MAX + button;
}

void Input::SetMousePos(int x, int y) {
    // DXRuby parity: raw client coords even when Window.scale is active.
    GLFWwindow* win = glfwGetCurrentContext();
    if (win) {
        glfwSetCursorPos(win, static_cast<double>(x), static_cast<double>(y));
        mouse_x_ = x;
        mouse_y_ = y;
    }
}

void Input::SetCursor(int cursor_type) {
    // Best-effort mapping of Windows IDC_* to GLFW standard cursors.
    GLFWwindow* win = glfwGetCurrentContext();
    if (!win) return;
    int shape = GLFW_ARROW_CURSOR;
    switch (cursor_type) {
        case IDC_ARROW: shape = GLFW_ARROW_CURSOR; break;
        case IDC_IBEAM: shape = GLFW_IBEAM_CURSOR; break;
        case IDC_CROSS: shape = GLFW_CROSSHAIR_CURSOR; break;
        case IDC_HAND: shape = GLFW_HAND_CURSOR; break;
        case IDC_SIZEWE: shape = GLFW_HRESIZE_CURSOR; break;
        case IDC_SIZENS: shape = GLFW_VRESIZE_CURSOR; break;
        // No direct GLFW equivalents; fall back to arrow
        case IDC_WAIT:
        case IDC_APPSTARTING:
        case IDC_UPARROW:
        case IDC_SIZE:
        case IDC_ICON:
        case IDC_SIZENWSE:
        case IDC_SIZENESW:
        case IDC_SIZEALL:
        case IDC_NO:
        case IDC_HELP:
        default: shape = GLFW_ARROW_CURSOR; break;
    }
    static GLFWcursor* cached[6] = {nullptr};
    int idx = 0;
    switch (shape) {
        case GLFW_ARROW_CURSOR: idx = 0; break;
        case GLFW_IBEAM_CURSOR: idx = 1; break;
        case GLFW_CROSSHAIR_CURSOR: idx = 2; break;
        case GLFW_HAND_CURSOR: idx = 3; break;
        case GLFW_HRESIZE_CURSOR: idx = 4; break;
        case GLFW_VRESIZE_CURSOR: idx = 5; break;
        default: idx = 0; break;
    }
    if (!cached[idx]) cached[idx] = glfwCreateStandardCursor(shape);
    if (cached[idx]) glfwSetCursor(win, cached[idx]);
}

} // namespace dxruby
