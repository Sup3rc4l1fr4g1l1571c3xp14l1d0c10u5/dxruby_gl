#ifndef DXRUBY_GL_INPUT_H_
#define DXRUBY_GL_INPUT_H_

#include "common.h"

namespace dxruby {

// Key constants (DXRuby compatible DIK_* values, from Windows SDK dinput.h)
// We map GLFW keys to these constants internally; unmapped keys never trigger
// but constants must exist for API compatibility.
enum KeyConstant {
    KEY_ESCAPE      = 0x01,
    KEY_1           = 0x02,
    KEY_2           = 0x03,
    KEY_3           = 0x04,
    KEY_4           = 0x05,
    KEY_5           = 0x06,
    KEY_6           = 0x07,
    KEY_7           = 0x08,
    KEY_8           = 0x09,
    KEY_9           = 0x0A,
    KEY_0           = 0x0B,
    KEY_MINUS       = 0x0C,
    KEY_EQUALS      = 0x0D,
    KEY_BACK        = 0x0E,
    KEY_TAB         = 0x0F,
    KEY_Q           = 0x10,
    KEY_W           = 0x11,
    KEY_E           = 0x12,
    KEY_R           = 0x13,
    KEY_T           = 0x14,
    KEY_Y           = 0x15,
    KEY_U           = 0x16,
    KEY_I           = 0x17,
    KEY_O           = 0x18,
    KEY_P           = 0x19,
    KEY_LBRACKET    = 0x1A,
    KEY_RBRACKET    = 0x1B,
    KEY_RETURN      = 0x1C,
    KEY_LCONTROL    = 0x1D,
    KEY_A           = 0x1E,
    KEY_S           = 0x1F,
    KEY_D           = 0x20,
    KEY_F           = 0x21,
    KEY_G           = 0x22,
    KEY_H           = 0x23,
    KEY_J           = 0x24,
    KEY_K           = 0x25,
    KEY_L           = 0x26,
    KEY_SEMICOLON   = 0x27,
    KEY_APOSTROPHE  = 0x28,
    KEY_GRAVE       = 0x29,
    KEY_LSHIFT      = 0x2A,
    KEY_BACKSLASH   = 0x2B,
    KEY_Z           = 0x2C,
    KEY_X           = 0x2D,
    KEY_C           = 0x2E,
    KEY_V           = 0x2F,
    KEY_B           = 0x30,
    KEY_N           = 0x31,
    KEY_M           = 0x32,
    KEY_COMMA       = 0x33,
    KEY_PERIOD      = 0x34,
    KEY_SLASH       = 0x35,
    KEY_RSHIFT      = 0x36,
    KEY_MULTIPLY    = 0x37,
    KEY_LMENU       = 0x38,
    KEY_SPACE       = 0x39,
    KEY_CAPITAL     = 0x3A,
    KEY_F1          = 0x3B,
    KEY_F2          = 0x3C,
    KEY_F3          = 0x3D,
    KEY_F4          = 0x3E,
    KEY_F5          = 0x3F,
    KEY_F6          = 0x40,
    KEY_F7          = 0x41,
    KEY_F8          = 0x42,
    KEY_F9          = 0x43,
    KEY_F10         = 0x44,
    KEY_NUMLOCK     = 0x45,
    KEY_SCROLL      = 0x46,
    KEY_NUMPAD7     = 0x47,
    KEY_NUMPAD8     = 0x48,
    KEY_NUMPAD9     = 0x49,
    KEY_SUBTRACT    = 0x4A,
    KEY_NUMPAD4     = 0x4B,
    KEY_NUMPAD5     = 0x4C,
    KEY_NUMPAD6     = 0x4D,
    KEY_ADD         = 0x4E,
    KEY_NUMPAD1     = 0x4F,
    KEY_NUMPAD2     = 0x50,
    KEY_NUMPAD3     = 0x51,
    KEY_NUMPAD0     = 0x52,
    KEY_DECIMAL     = 0x53,
    KEY_OEM_102     = 0x56,
    KEY_F11         = 0x57,
    KEY_F12         = 0x58,
    KEY_F13         = 0x64,
    KEY_F14         = 0x65,
    KEY_F15         = 0x66,
    KEY_KANA        = 0x70,
    KEY_ABNT_C1     = 0x73,
    KEY_CONVERT     = 0x79,
    KEY_NOCONVERT   = 0x7B,
    KEY_YEN         = 0x7D,
    KEY_ABNT_C2     = 0x7E,
    KEY_NUMPADEQUALS = 0x8D,
    KEY_PREVTRACK   = 0x90,
    KEY_AT          = 0x91,
    KEY_COLON       = 0x92,
    KEY_UNDERLINE   = 0x93,
    KEY_KANJI       = 0x94,
    KEY_STOP        = 0x95,
    KEY_AX          = 0x96,
    KEY_UNLABELED   = 0x97,
    KEY_NEXTTRACK   = 0x99,
    KEY_NUMPADENTER = 0x9C,
    KEY_RCONTROL    = 0x9D,
    KEY_MUTE        = 0xA0,
    KEY_CALCULATOR  = 0xA1,
    KEY_PLAYPAUSE   = 0xA2,
    KEY_MEDIASTOP   = 0xA4,
    KEY_VOLUMEDOWN  = 0xAE,
    KEY_VOLUMEUP    = 0xB0,
    KEY_WEBHOME     = 0xB2,
    KEY_NUMPADCOMMA = 0xB3,
    KEY_DIVIDE      = 0xB5,
    KEY_SYSRQ       = 0xB7,
    KEY_RMENU       = 0xB8,
    KEY_PAUSE       = 0xC5,
    KEY_HOME        = 0xC7,
    KEY_UP          = 0xC8,
    KEY_PRIOR       = 0xC9,
    KEY_LEFT        = 0xCB,
    KEY_RIGHT       = 0xCD,
    KEY_END         = 0xCF,
    KEY_DOWN        = 0xD0,
    KEY_NEXT        = 0xD1,
    KEY_INSERT      = 0xD2,
    KEY_DELETE      = 0xD3,
    KEY_LWIN        = 0xDB,
    KEY_RWIN        = 0xDC,
    KEY_APPS        = 0xDD,
    KEY_POWER       = 0xDE,
    KEY_SLEEP       = 0xDF,
    KEY_WAKE        = 0xE3,
    KEY_WEBSEARCH   = 0xE5,
    KEY_WEBFAVORITES = 0xE6,
    KEY_WEBREFRESH  = 0xE7,
    KEY_WEBSTOP     = 0xE8,
    KEY_WEBFORWARD  = 0xE9,
    KEY_WEBBACK     = 0xEA,
    KEY_MYCOMPUTER  = 0xEB,
    KEY_MAIL        = 0xEC,
    KEY_MEDIASELECT = 0xED,
    KEY_MAX         = 256,
};

// Mouse button constants
enum MouseButton {
    M_LBUTTON = 0,
    M_RBUTTON = 1,
    M_MBUTTON = 2,
};

// Pad button constants (DXRuby compatible, from dxruby input.c)
enum PadButton {
    P_LEFT     = 0,
    P_RIGHT    = 1,
    P_UP       = 2,
    P_DOWN     = 3,
    P_BUTTON0  = 4,
    P_BUTTON1  = 5,
    P_BUTTON2  = 6,
    P_BUTTON3  = 7,
    P_BUTTON4  = 8,
    P_BUTTON5  = 9,
    P_BUTTON6  = 10,
    P_BUTTON7  = 11,
    P_BUTTON8  = 12,
    P_BUTTON9  = 13,
    P_BUTTON10 = 14,
    P_BUTTON11 = 15,
    P_BUTTON12 = 16,
    P_BUTTON13 = 17,
    P_BUTTON14 = 18,
    P_BUTTON15 = 19,
    // Digital POV (hat) buttons
    P_D_LEFT   = 20,
    P_D_RIGHT  = 21,
    P_D_UP     = 22,
    P_D_DOWN   = 23,
    // Right analog stick digital emulation
    P_R_LEFT   = 24,
    P_R_RIGHT  = 25,
    P_R_UP     = 26,
    P_R_DOWN   = 27,
    PADBUTTON_MAX = 28,
};
// Left-stick aliases (same indices as P_LEFT/RIGHT/UP/DOWN in dxruby)
enum PadLeftAlias {
    P_L_LEFT  = 0,
    P_L_RIGHT = 1,
    P_L_UP    = 2,
    P_L_DOWN  = 3,
};

// Cursor constants (Windows IDC_* values, for Input.set_cursor)
enum CursorConstant {
    IDC_ARROW       = 32512,
    IDC_IBEAM       = 32513,
    IDC_WAIT        = 32514,
    IDC_CROSS       = 32515,
    IDC_UPARROW     = 32516,
    IDC_SIZE        = 32640,
    IDC_ICON        = 32641,
    IDC_SIZENWSE    = 32642,
    IDC_SIZENESW    = 32643,
    IDC_SIZEWE      = 32644,
    IDC_SIZENS      = 32645,
    IDC_SIZEALL     = 32646,
    IDC_NO          = 32648,
    IDC_HAND        = 32649,
    IDC_APPSTARTING = 32650,
    IDC_HELP        = 32651,
};

#define PADMAX 2

// Input management class
class Input {
public:
    static Input& Instance();

    void Init();
    void Update();  // Called each frame

    // Keyboard (raw trigger / held / released)
    bool KeyDown(int key) const;      // Pressed this frame (raw, no repeat)
    bool KeyUp(int key) const;        // Released this frame
    bool KeyPress(int key) const;     // Currently held (includes pad mapping)
    int  KeyCount(int key) const;     // Press duration count
    // Repeat-aware push (DXRuby key_push? semantics: first frame + wait/interval)
    bool KeyPush(int key) const;
    // Mapping-aware release (DXRuby key_release? semantics)
    bool KeyRelease(int key) const;
    // Raw held without pad mapping (for keys/pads enumeration)
    bool KeyPressRaw(int key) const;

    // Mouse
    bool MouseDown(int button) const;
    bool MouseUp(int button) const;
    bool MousePress(int button) const;
    int  MousePosX() const;
    int  MousePosY() const;
    int  MouseWheelPos() const;
    void SetWheelPos(int pos);
    void SetMouseEnabled(bool enabled);
    bool GetMouseEnabled() const;

    // Pad
    bool PadDown(int pad, int button) const;   // raw trigger
    bool PadUp(int pad, int button) const;
    bool PadPress(int pad, int button) const;  // held (includes key mapping)
    bool PadPressRaw(int pad, int button) const;
    int  PadCount(int pad, int button) const;
    // Repeat-aware push (DXRuby pad_push? semantics)
    bool PadPush(int pad, int button) const;
    // Mapping-aware release (DXRuby pad_release? semantics)
    bool PadRelease(int pad, int button) const;
    // Analog axes 0..1 (x, y, z, rx, ry, rz) DXRuby compatible
    void GetPadAxis(int pad, float out[6]) const;
    float GetPadAxisComp(int pad, int index) const;
    int  GetPadPov(int pad) const;  // -1 neutral, else 0..35999
    int  GetPadCount() const;

    // Directional digital input (DXRuby compatible, with pad_number + config)
    int GetInputX(int pad) const;
    int GetInputY(int pad) const;
    int GetPadLX(int pad) const;  // left stick digital -1/0/1
    int GetPadLY(int pad) const;
    int GetPadRX(int pad) const;  // right stick digital
    int GetPadRY(int pad) const;
    int GetPadDX(int pad) const;  // POV digital (pad_pov_x)
    int GetPadDY(int pad) const;  // POV digital (pad_pov_y)

    // Auto-repeat settings
    void SetKeyWait(int key, int wait);
    void SetKeyInterval(int key, int interval);
    void SetRepeatAll(int wait, int interval);
    void SetKeyRepeat(int key, int wait, int interval);
    void SetPadRepeat(int pad, int button, int wait, int interval);

    // Pad/key mapping (DXRuby set_config)
    void SetConfig(int pad, int button, int key);

    // Mouse position setter (DXRuby compatible Input.set_mouse_pos)
    void SetMousePos(int x, int y);
    // Cursor shape (DXRuby set_cursor, IDC_*; GLFW best-effort)
    void SetCursor(int cursor_type);
    // Legacy raw -1..1 access (for backward-compat float/int getters)
    float GetPadRaw(int pad, int index) const;

private:
    Input();
    ~Input();
    Input(const Input&) = delete;
    Input& operator=(const Input&) = delete;

    void UpdateKeyboard();
    void UpdateMouse();
    void UpdatePad();

    // Keyboard state
    uint8_t key_state_[KEY_MAX];      // current frame state (from GLFW callbacks)
    uint8_t key_state_old_[KEY_MAX];  // previous frame state
    bool    key_down_[KEY_MAX];       // just-pressed trigger (saved in Update)
    bool    key_up_[KEY_MAX];         // just-released trigger (saved in Update)
    mutable int key_count_[KEY_MAX];  // frames elapsed (DXRuby: incremented every frame, reset to 0 on first push query)
    int     key_wait_[KEY_MAX];
    int     key_interval_[KEY_MAX];
    int     key_config_[KEY_MAX];     // -1 or pad*PADBUTTON_MAX+button

    // Mouse state
    bool mouse_press_[3];
    bool mouse_press_old_[3];
    bool mouse_down_[3];
    bool mouse_up_[3];
    int mouse_x_;
    int mouse_y_;
    int mouse_wheel_pos_;
    bool mouse_enabled_;

    // Pad state
    int pad_count_;
    bool pad_press_[PADMAX][PADBUTTON_MAX];
    bool pad_press_old_[PADMAX][PADBUTTON_MAX];
    bool pad_down_[PADMAX][PADBUTTON_MAX];
    bool pad_up_[PADMAX][PADBUTTON_MAX];
    mutable int pad_count_val_[PADMAX][PADBUTTON_MAX];
    int  pad_wait_[PADMAX][PADBUTTON_MAX];
    int  pad_interval_[PADMAX][PADBUTTON_MAX];
    int  pad_config_[PADMAX][PADBUTTON_MAX];  // -1 or key code
    float pad_axis_[PADMAX][6];  // x, y, z, rx, ry, rz (0.0..1.0, missing=0.0)
    bool  pad_axis_present_[PADMAX][6];
    int   pad_pov_[PADMAX];      // -1 neutral, else 0..35999

    // Helpers (config-aware raw checks)
    bool KeyHeldWithPad(int key) const;
    bool PadHeldWithKey(int pad, int button) const;

public:
    // GLFW callbacks (called from Window)
    void GLFWKeyCallback(int key, int action);
    void GLFWMouseButtonCallback(int button, int action);
    void GLFWCursorPosCallback(int x, int y);
    void GLFWScrollCallback(int yoffset);
};

} // namespace dxruby

#endif // DXRUBY_GL_INPUT_H_
