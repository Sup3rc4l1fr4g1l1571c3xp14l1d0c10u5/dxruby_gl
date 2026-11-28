/* test_sound.c - Sound/SoundEffect test for DXRuby-GL DLL
 * Tests: Audio init, Sound (BGM), SoundEffect (SFX), wav/mp3/ogg playback
 * Build (from repo root, after rake compile so dxruby_gl.dll exists;
 * MinGW-gcc from RubyInstaller MSYS2; links the DLL directly):
 *   gcc test/native/test_sound.c ext/dxruby_gl/dxruby_gl.dll -o test_sound.exe
 * Run from a dir where dxruby_gl.dll is discoverable (needs audio device).
 *
 * Audio files (not in the repository; see test/README.md) are read from
 * resources/ relative to the current directory, so run it from the repo root:
 *   - resources/maou_se_system49.wav
 *   - resources/maou_game_battle21.mp3
 *   - resources/maou_game_battle21.ogg
 */

#include <stdio.h>
#include <stdint.h>
#include <string.h>

/* FFI exports from dxruby_gl.dll */
#define DXRUBY_EXPORT __declspec(dllimport)

/* Window */
DXRUBY_EXPORT int dxruby_window_init(void);
DXRUBY_EXPORT int dxruby_window_create(int width, int height, int windowed);
DXRUBY_EXPORT void dxruby_window_close(void);
DXRUBY_EXPORT int dxruby_window_loop_tick(void);
DXRUBY_EXPORT void dxruby_window_update(void);
DXRUBY_EXPORT void dxruby_window_set_caption(const char* title);
DXRUBY_EXPORT void dxruby_window_set_fps(int fps);
DXRUBY_EXPORT void dxruby_window_set_bgcolor(uint8_t r, uint8_t g, uint8_t b);

/* Draw */
DXRUBY_EXPORT void dxruby_draw_box_fill(int x1, int y1, int x2, int y2, uint32_t color, float z);
DXRUBY_EXPORT void dxruby_draw_line(int x1, int y1, int x2, int y2, uint32_t color, float z);

/* Font */
typedef struct dxruby_Font dxruby_Font;
DXRUBY_EXPORT dxruby_Font* dxruby_font_new(void);
DXRUBY_EXPORT int dxruby_font_load(dxruby_Font* font, const char* fontname, int size, int italic, int weight);
DXRUBY_EXPORT void dxruby_font_dispose(dxruby_Font* font);
DXRUBY_EXPORT void dxruby_draw_font(int x, int y, dxruby_Font* font, const char* text, uint32_t color, float z);

/* Input */
DXRUBY_EXPORT int dxruby_key_press(int key);
DXRUBY_EXPORT int dxruby_key_down(int key);

/* Audio */
DXRUBY_EXPORT int dxruby_audio_init(void);
DXRUBY_EXPORT void dxruby_audio_shutdown(void);

/* Sound (BGM - streamed) */
typedef struct dxruby_Sound dxruby_Sound;
DXRUBY_EXPORT dxruby_Sound* dxruby_sound_new(void);
DXRUBY_EXPORT int dxruby_sound_load(dxruby_Sound* sound, const char* filename);
DXRUBY_EXPORT void dxruby_sound_dispose(dxruby_Sound* sound);
DXRUBY_EXPORT void dxruby_sound_play(dxruby_Sound* sound);
DXRUBY_EXPORT void dxruby_sound_stop(dxruby_Sound* sound);
DXRUBY_EXPORT void dxruby_sound_set_loop_count(dxruby_Sound* sound, int count);
DXRUBY_EXPORT void dxruby_sound_set_volume(dxruby_Sound* sound, int volume, int time_ms);
DXRUBY_EXPORT void dxruby_sound_set_pan(dxruby_Sound* sound, int pan);
DXRUBY_EXPORT void dxruby_sound_set_frequency(dxruby_Sound* sound, int freq);

/* SoundEffect (SFX - loaded into memory) */
typedef struct dxruby_SoundEffect dxruby_SoundEffect;
DXRUBY_EXPORT dxruby_SoundEffect* dxruby_soundeffect_new(void);
DXRUBY_EXPORT int dxruby_soundeffect_load(dxruby_SoundEffect* sfx, const char* filename);
DXRUBY_EXPORT void dxruby_soundeffect_dispose(dxruby_SoundEffect* sfx);
DXRUBY_EXPORT void dxruby_soundeffect_play(dxruby_SoundEffect* sfx, int loop);
DXRUBY_EXPORT void dxruby_soundeffect_stop(dxruby_SoundEffect* sfx);
DXRUBY_EXPORT void dxruby_soundeffect_set_volume(dxruby_SoundEffect* sfx, float volume);

/* Key constants */
#define K_ESCAPE  0x01
#define K_1       0x02
#define K_2       0x03
#define K_3       0x04
#define K_4       0x05
#define K_5       0x06
#define K_Q       0x10
#define K_W       0x11
#define K_E       0x12
#define K_R       0x13
#define K_A       0x1E
#define K_S       0x1F
#define K_D       0x20
#define K_K       0x25
#define K_L       0x26
#define K_Z       0x2C
#define K_X       0x2D
#define K_C       0x2E
#define K_SPACE   0x39
#define K_UP      0xC8
#define K_DOWN    0xD0
#define K_LEFT    0xCB
#define K_RIGHT   0xCD

/* Audio file paths (relative to the repository root) */
#define WAV_FILE  "resources/maou_se_system49.wav"
#define MP3_FILE  "resources/maou_game_battle21.mp3"
#define OGG_FILE  "resources/maou_game_battle21.ogg"

/* Colors (0xAARRGGBB) */
#define COL_BG      0xFF101020
#define COL_TITLE   0xFF202040
#define COL_WHITE   0xFFFFFFFF
#define COL_YELLOW  0xFFFFFF00
#define COL_GREEN   0xFF00FF00
#define COL_RED     0xFFFF4444
#define COL_CYAN    0xFF00FFFF
#define COL_GRAY    0xFF888888
#define COL_DARK    0xFF404060

int main(void) {
    printf("DXRuby-GL Sound Test\n");
    printf("====================\n\n");

    /* Initialize audio engine first */
    printf("Initializing audio engine... ");
    if (!dxruby_audio_init()) {
        printf("FAILED!\n");
        printf("Audio will not work. Continuing with visual test only.\n\n");
    } else {
        printf("OK\n\n");
    }

    /* Initialize window */
    if (!dxruby_window_init()) {
        printf("Failed to init window\n");
        return 1;
    }

    if (!dxruby_window_create(800, 600, 1)) {
        printf("Failed to create window\n");
        return 1;
    }

    dxruby_window_set_caption("DXRuby-GL Sound Test");
    dxruby_window_set_fps(60);
    dxruby_window_set_bgcolor(16, 16, 32);

    /* Load font */
    dxruby_Font* font = dxruby_font_new();
    int font_ok = dxruby_font_load(font, "consolas", 20, 0, 0);
    if (!font_ok) {
        font_ok = dxruby_font_load(font, "arial", 20, 0, 0);
    }
    dxruby_Font* font_big = dxruby_font_new();
    dxruby_font_load(font_big, "consolas", 28, 0, 0);
    if (!dxruby_font_load(font_big, "consolas", 28, 0, 0)) {
        dxruby_font_load(font_big, "arial", 28, 0, 0);
    }

    /* ---- Load Sound (BGM) files ---- */
    printf("Loading BGM files...\n");

    dxruby_Sound* bgm_mp3 = dxruby_sound_new();
    int mp3_ok = dxruby_sound_load(bgm_mp3, MP3_FILE);
    printf("  MP3 (BGM): %s\n", mp3_ok ? "OK" : "FAILED");

    dxruby_Sound* bgm_ogg = dxruby_sound_new();
    int ogg_ok = dxruby_sound_load(bgm_ogg, OGG_FILE);
    printf("  OGG (BGM): %s\n", ogg_ok ? "OK" : "FAILED");

    /* ---- Load SoundEffect (SFX) files ---- */
    printf("Loading SFX files...\n");

    dxruby_SoundEffect* sfx_wav = dxruby_soundeffect_new();
    int wav_ok = dxruby_soundeffect_load(sfx_wav, WAV_FILE);
    printf("  WAV (SFX): %s\n", wav_ok ? "OK" : "FAILED");

    dxruby_SoundEffect* sfx_ogg = dxruby_soundeffect_new();
    int sfx_ogg_ok = dxruby_soundeffect_load(sfx_ogg, OGG_FILE);
    printf("  OGG (SFX): %s\n", sfx_ogg_ok ? "OK" : "FAILED");

    dxruby_SoundEffect* sfx_mp3 = dxruby_soundeffect_new();
    int sfx_mp3_ok = dxruby_soundeffect_load(sfx_mp3, MP3_FILE);
    printf("  MP3 (SFX): %s\n", sfx_mp3_ok ? "OK" : "FAILED");

    printf("\n");

    /* State tracking */
    int bgm_playing = 0;       /* 0=none, 1=mp3, 2=ogg */
    int bgm_volume = 128;      /* 0-255 (doc/Sound.md) */
    float sfx_volume = 0.8f;
    int sfx_count = 0;
    int frame = 0;

    /* Set initial volumes */
    if (mp3_ok) dxruby_sound_set_volume(bgm_mp3, bgm_volume, 0);
    if (ogg_ok) dxruby_sound_set_volume(bgm_ogg, bgm_volume, 0);
    if (wav_ok) dxruby_soundeffect_set_volume(sfx_wav, sfx_volume);
    if (sfx_ogg_ok) dxruby_soundeffect_set_volume(sfx_ogg, sfx_volume);
    if (sfx_mp3_ok) dxruby_soundeffect_set_volume(sfx_mp3, sfx_volume);

    /* Main loop */
    while (dxruby_window_loop_tick()) {
        frame++;

        /* ---- Input handling ---- */

        /* BGM controls */
        if (dxruby_key_press(K_1) && mp3_ok) {
            /* Play MP3 BGM */
            if (bgm_playing == 2) { dxruby_sound_stop(bgm_ogg); }
            dxruby_sound_play(bgm_mp3);
            bgm_playing = 1;
            printf("Playing MP3 BGM\n");
        }
        if (dxruby_key_press(K_2) && ogg_ok) {
            /* Play OGG BGM */
            if (bgm_playing == 1) { dxruby_sound_stop(bgm_mp3); }
            dxruby_sound_play(bgm_ogg);
            bgm_playing = 2;
            printf("Playing OGG BGM\n");
        }
        if (dxruby_key_press(K_3)) {
            /* Stop BGM */
            if (bgm_playing == 1) { dxruby_sound_stop(bgm_mp3); }
            if (bgm_playing == 2) { dxruby_sound_stop(bgm_ogg); }
            bgm_playing = 0;
            printf("BGM stopped\n");
        }

        /* BGM loop toggle */
        if (dxruby_key_press(K_L)) {
            if (bgm_playing == 1) dxruby_sound_set_loop_count(bgm_mp3, -1);
            if (bgm_playing == 2) dxruby_sound_set_loop_count(bgm_ogg, -1);
            printf("BGM loop ON\n");
        }
        if (dxruby_key_press(K_K)) {
            if (bgm_playing == 1) dxruby_sound_set_loop_count(bgm_mp3, 1);
            if (bgm_playing == 2) dxruby_sound_set_loop_count(bgm_ogg, 1);
            printf("BGM loop OFF\n");
        }

        /* BGM volume */
        if (dxruby_key_down(K_UP)) {
            bgm_volume += 2;
            if (bgm_volume > 255) bgm_volume = 255;
            if (bgm_playing == 1) dxruby_sound_set_volume(bgm_mp3, bgm_volume, 0);
            if (bgm_playing == 2) dxruby_sound_set_volume(bgm_ogg, bgm_volume, 0);
        }
        if (dxruby_key_down(K_DOWN)) {
            bgm_volume -= 2;
            if (bgm_volume < 0) bgm_volume = 0;
            if (bgm_playing == 1) dxruby_sound_set_volume(bgm_mp3, bgm_volume, 0);
            if (bgm_playing == 2) dxruby_sound_set_volume(bgm_ogg, bgm_volume, 0);
        }

        /* SFX controls */
        if (dxruby_key_press(K_Q) && wav_ok) {
            dxruby_soundeffect_play(sfx_wav, 0);
            sfx_count++;
            printf("SFX: WAV\n");
        }
        if (dxruby_key_press(K_W) && sfx_ogg_ok) {
            dxruby_soundeffect_play(sfx_ogg, 0);
            sfx_count++;
            printf("SFX: OGG\n");
        }
        if (dxruby_key_press(K_E) && sfx_mp3_ok) {
            dxruby_soundeffect_play(sfx_mp3, 0);
            sfx_count++;
            printf("SFX: MP3\n");
        }

        /* SFX volume */
        if (dxruby_key_down(K_RIGHT)) {
            sfx_volume += 0.005f;
            if (sfx_volume > 1.0f) sfx_volume = 1.0f;
            if (wav_ok) dxruby_soundeffect_set_volume(sfx_wav, sfx_volume);
            if (sfx_ogg_ok) dxruby_soundeffect_set_volume(sfx_ogg, sfx_volume);
            if (sfx_mp3_ok) dxruby_soundeffect_set_volume(sfx_mp3, sfx_volume);
        }
        if (dxruby_key_down(K_LEFT)) {
            sfx_volume -= 0.005f;
            if (sfx_volume < 0.0f) sfx_volume = 0.0f;
            if (wav_ok) dxruby_soundeffect_set_volume(sfx_wav, sfx_volume);
            if (sfx_ogg_ok) dxruby_soundeffect_set_volume(sfx_ogg, sfx_volume);
            if (sfx_mp3_ok) dxruby_soundeffect_set_volume(sfx_mp3, sfx_volume);
        }

        /* ESC to exit */
        if (dxruby_key_press(K_ESCAPE)) {
            break;
        }

        /* ---- Render ---- */
        dxruby_draw_box_fill(0, 0, 800, 600, COL_BG, 0.0f);

        /* Title bar */
        dxruby_draw_box_fill(0, 0, 800, 36, COL_TITLE, 0.0f);
        if (font_big) {
            dxruby_draw_font(10, 4, font_big, "Sound Test", COL_WHITE, 0.0f);
        }

        /* BGM section */
        dxruby_draw_line(10, 50, 790, 50, COL_DARK, 0.0f);
        if (font) {
            dxruby_draw_font(10, 55, font, "BGM (Sound - streamed)", COL_YELLOW, 0.0f);

            /* BGM status */
            const char* bgm_status = "None";
            uint32_t bgm_col = COL_GRAY;
            if (bgm_playing == 1) { bgm_status = "MP3 Playing"; bgm_col = COL_GREEN; }
            if (bgm_playing == 2) { bgm_status = "OGG Playing"; bgm_col = COL_GREEN; }

            char buf[128];
            snprintf(buf, sizeof(buf), "Status: %s", bgm_status);
            dxruby_draw_font(10, 80, font, buf, bgm_col, 0.0f);

            snprintf(buf, sizeof(buf), "Volume: %d (0-255)", bgm_volume);
            dxruby_draw_font(10, 105, font, buf, COL_WHITE, 0.0f);

            /* Volume bar */
            dxruby_draw_box_fill(200, 108, 500, 120, 0xFF303030, 0.0f);
            dxruby_draw_box_fill(200, 108, 200 + (int)(300 * bgm_volume / 255.0f), 120, COL_CYAN, 0.0f);

            /* Controls */
            dxruby_draw_font(10, 130, font, "[1] MP3 BGM  [2] OGG BGM  [3] Stop", COL_GRAY, 0.0f);
            dxruby_draw_font(10, 155, font, "[K] Loop OFF  [L] Loop ON  [Up/Down] Volume", COL_GRAY, 0.0f);

            /* File load status */
            snprintf(buf, sizeof(buf), "MP3:%s  OGG:%s",
                     mp3_ok ? "OK" : "FAIL", ogg_ok ? "OK" : "FAIL");
            dxruby_draw_font(500, 55, font, buf, COL_GRAY, 0.0f);
        }

        /* SFX section */
        dxruby_draw_line(10, 185, 790, 185, COL_DARK, 0.0f);
        if (font) {
            dxruby_draw_font(10, 190, font, "SFX (SoundEffect - in-memory)", COL_YELLOW, 0.0f);

            char buf[128];
            snprintf(buf, sizeof(buf), "Volume: %.0f%%   Played: %d times", sfx_volume * 100.0f, sfx_count);
            dxruby_draw_font(10, 215, font, buf, COL_WHITE, 0.0f);

            /* Volume bar */
            dxruby_draw_box_fill(300, 218, 600, 230, 0xFF303030, 0.0f);
            dxruby_draw_box_fill(300, 218, 300 + (int)(300 * sfx_volume), 230, COL_GREEN, 0.0f);

            /* Controls */
            dxruby_draw_font(10, 240, font, "[Q] WAV SFX  [W] OGG SFX  [E] MP3 SFX", COL_GRAY, 0.0f);
            dxruby_draw_font(10, 265, font, "[Left/Right] SFX Volume", COL_GRAY, 0.0f);

            /* File load status */
            snprintf(buf, sizeof(buf), "WAV:%s  OGG:%s  MP3:%s",
                     wav_ok ? "OK" : "FAIL", sfx_ogg_ok ? "OK" : "FAIL", sfx_mp3_ok ? "OK" : "FAIL");
            dxruby_draw_font(500, 190, font, buf, COL_GRAY, 0.0f);
        }

        /* Info section */
        dxruby_draw_line(10, 300, 790, 300, COL_DARK, 0.0f);
        if (font) {
            dxruby_draw_font(10, 310, font, "Sound = BGM (streamed, loopable)", COL_GRAY, 0.0f);
            dxruby_draw_font(10, 335, font, "SoundEffect = SFX (in-memory, low latency)", COL_GRAY, 0.0f);
            dxruby_draw_font(10, 360, font, "Backend: miniaudio", COL_GRAY, 0.0f);

            char buf[128];
            snprintf(buf, sizeof(buf), "Frame: %d", frame);
            dxruby_draw_font(650, 570, font, buf, COL_GRAY, 0.0f);
        }

        /* Visual feedback for SFX play */
        if (sfx_count > 0 && (frame % 30) < 15) {
            dxruby_draw_box_fill(700, 310, 780, 340, COL_RED, 0.0f);
            if (font) {
                dxruby_draw_font(710, 313, font, "SFX!", COL_WHITE, 0.0f);
            }
        }

        dxruby_window_update();
    }

    /* Cleanup - stop all sounds before disposing */
    if (bgm_playing == 1) dxruby_sound_stop(bgm_mp3);
    if (bgm_playing == 2) dxruby_sound_stop(bgm_ogg);

    dxruby_sound_dispose(bgm_mp3);
    dxruby_sound_dispose(bgm_ogg);
    dxruby_soundeffect_dispose(sfx_wav);
    dxruby_soundeffect_dispose(sfx_ogg);
    dxruby_soundeffect_dispose(sfx_mp3);

    dxruby_font_dispose(font);
    dxruby_font_dispose(font_big);

    dxruby_audio_shutdown();
    dxruby_window_close();

    printf("\nSound test completed! Frames: %d, SFX played: %d\n", frame, sfx_count);
    return 0;
}
