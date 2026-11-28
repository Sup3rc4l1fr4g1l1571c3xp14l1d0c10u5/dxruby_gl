/* Include stb_vorbis header (not implementation) before miniaudio
 * so that miniaudio enables Vorbis support.
 * The implementation is compiled separately in stb_vorbis_impl.c */
#define STB_VORBIS_HEADER_ONLY
#include <stb_vorbis.c>

#define MINIAUDIO_IMPLEMENTATION
#define STB_VORBIS_INCLUDE_STB_VORBIS_H
#include <miniaudio.h>

// TinySoundFont (synth) + TinyMidiLoader (SMF parser) for MIDI playback.
// sound.cpp is the single implementation TU for both (see CMakeLists.txt).
#define TSF_IMPLEMENTATION
#include <tsf.h>
#define TML_IMPLEMENTATION
#include <tml.h>

#include "sound.h"
#include "utf8_path.h"

#include <cstdio>
#include <cctype>
#include <mutex>

namespace dxruby {

// MIDI synthesis constants.
const float Sound::kMidiGainDb = -6.0f;
static const double kMidiTailMsec = 2000.0;

// Shared SoundFont bank (one at a time; re-set closes the previous bank).
static std::string g_soundfontPath;
static tsf* g_soundfont = nullptr;
static std::mutex g_soundfontMutex;

bool Sound::SetSoundFontPath(const char* path) {
    if (!path || !path[0]) {
        return false;
    }
    std::lock_guard<std::mutex> lock(g_soundfontMutex);
    if (g_soundfont && g_soundfontPath == path) {
        return true;  // already loaded
    }
    // Read via the UTF-8 path helper (tsf_load_filename uses ANSI fopen on Windows).
    std::vector<uint8_t> sf_bytes;
    tsf* f = ReadFileUtf8(path, sf_bytes)
        ? tsf_load_memory(sf_bytes.data(), (int)sf_bytes.size()) : nullptr;
    if (!f) {
        EprintfUtf8("[Sound] Failed to load SoundFont '%s'\n", path);
        return false;
    }
    tsf_channel_set_bank_preset(f, 9, 128, 0);  // percussion on ch10
    tsf_set_output(f, TSF_STEREO_INTERLEAVED, kMidiSampleRate, kMidiGainDb);
    if (g_soundfont) {
        tsf_close(g_soundfont);
    }
    g_soundfont = f;
    g_soundfontPath = path;
    return true;
}

// ---- StreamTap: per-voice real-time MIDI synthesis cursor ----
// Each voice owns a tsf synth copy (shares the bank's samples via refcount)
// and pulls rendered blocks on demand while dispatching tml messages by its
// own playback clock (example3-style pump, miniaudio pull form).
// Loop semantics (DirectMusic-like, as before): loopCount == 1 plays
// straight through; any other value repeats the [loopStartMs, loopEndMs)
// section (or the whole song when the section is empty) until wraps are
// exhausted (-1 = infinite). After the final repetition playback continues
// past loopEnd to the end of the song.
// Threading: all tsf calls for a voice happen on the mixing thread inside
// onRead/onSeek. loopCount may be poked from the Ruby thread; the worst case
// is one stale read (benign).
struct StreamTap {
    ma_data_source_base base;
    tsf* synth;               // per-voice copy, tsf_close on free
    tml_message* song;        // shared, owned by Sound (outlives voices)
    tml_message* msg;         // next message to dispatch
    tml_message* loopMsg;     // first message at/after loopStartMs
    double clockMs;           // rendered time
    double loopStartMs;       // inclusive
    double loopEndMs;         // exclusive (<= loopStartMs = no section)
    double endMs;             // last message time + tail
    ma_uint64 rendered;       // frames produced (cursor reporting)
    int loopCount;            // 1 = once, -1 = infinite
    int wraps;
    bool finished;
};

static void streamtap_dispatch(StreamTap* t, tml_message* msg) {
    switch (msg->type) {
    case TML_PROGRAM_CHANGE:
        tsf_channel_set_presetnumber(t->synth, msg->channel, msg->program, (msg->channel == 9));
        break;
    case TML_NOTE_ON:
        tsf_channel_note_on(t->synth, msg->channel, msg->key, msg->velocity / 127.0f);
        break;
    case TML_NOTE_OFF:
        tsf_channel_note_off(t->synth, msg->channel, msg->key);
        break;
    case TML_PITCH_BEND:
        tsf_channel_set_pitchwheel(t->synth, msg->channel, msg->pitch_bend);
        break;
    case TML_CONTROL_CHANGE:
        tsf_channel_midi_control(t->synth, msg->channel, msg->control, msg->control_value);
        break;
    default:
        break;
    }
}

// Position msg at the first message with time >= targetMs, applying program
// changes before it so instruments are correct. Resets clock/wraps.
static void streamtap_seek_to(StreamTap* t, double targetMs) {
    if (targetMs < 0.0) targetMs = 0.0;
    tsf_note_off_all(t->synth);
    tml_message* msg = t->song;
    while (msg && (double)msg->time < targetMs) {
        if (msg->type == TML_PROGRAM_CHANGE) {
            tsf_channel_set_presetnumber(t->synth, msg->channel, msg->program, (msg->channel == 9));
        }
        msg = msg->next;
    }
    tml_message* loopMsg = t->song;
    if (t->loopEndMs > t->loopStartMs) {
        while (loopMsg && (double)loopMsg->time < t->loopStartMs) loopMsg = loopMsg->next;
    }
    t->loopMsg = loopMsg;
    t->msg = msg;
    t->clockMs = targetMs;
    t->wraps = 0;
    t->finished = false;
}

static ma_result streamtap_read(ma_data_source* ds, void* framesOut, ma_uint64 frameCount, ma_uint64* framesRead) {
    StreamTap* t = (StreamTap*)ds;
    short* out = (short*)framesOut;
    ma_uint64 done = 0;
    ma_bool32 section = (t->loopEndMs > t->loopStartMs) ? MA_TRUE : MA_FALSE;
    short buf[TSF_RENDER_EFFECTSAMPLEBLOCK * 2];
    while (done < frameCount) {
        if (t->finished) break;
        ma_uint64 block = frameCount - done;
        if (block > TSF_RENDER_EFFECTSAMPLEBLOCK) block = TSF_RENDER_EFFECTSAMPLEBLOCK;
        t->clockMs += (double)block * (1000.0 / (double)Sound::kMidiSampleRate);
        // Dispatch due messages (with loop wrap).
        while (t->msg && t->clockMs >= (double)t->msg->time) {
            if (section && (double)t->msg->time >= t->loopEndMs &&
                (t->loopCount < 0 || t->wraps < t->loopCount - 1)) {
                t->wraps++;
                tsf_note_off_all(t->synth);
                t->clockMs = t->loopStartMs;
                t->msg = t->loopMsg;
                continue;
            }
            streamtap_dispatch(t, t->msg);
            t->msg = t->msg->next;
        }
        if (!t->msg && t->clockMs >= t->endMs) {
            // Song over: whole-song repeat only when no section applies.
            if (!section && (t->loopCount < 0 || t->wraps < t->loopCount - 1)) {
                t->wraps++;
                tsf_note_off_all(t->synth);
                t->clockMs = 0.0;
                t->msg = t->song;
                continue;
            }
            t->finished = true;
        }
        // Render even past the end so tails decay instead of cutting.
        tsf_render_short(t->synth, buf, (int)block, 0);
        memcpy(out + done * 2, buf, (size_t)block * 2 * sizeof(short));
        done += block;
        t->rendered += block;
        if (t->finished) break;
    }
    if (framesRead) *framesRead = done;
    return MA_SUCCESS;
}

static ma_result streamtap_seek(ma_data_source* ds, ma_uint64 frameIndex) {
    StreamTap* t = (StreamTap*)ds;
    streamtap_seek_to(t, (double)frameIndex * 1000.0 / (double)Sound::kMidiSampleRate);
    t->rendered = frameIndex;
    return MA_SUCCESS;
}

static ma_result streamtap_format(ma_data_source* ds, ma_format* format, ma_uint32* channels, ma_uint32* sampleRate, ma_channel* channelMap, size_t channelMapCap) {
    (void)ds; (void)channelMap; (void)channelMapCap;
    if (format) *format = ma_format_s16;
    if (channels) *channels = 2;
    if (sampleRate) *sampleRate = (ma_uint32)Sound::kMidiSampleRate;
    return MA_SUCCESS;
}

static ma_result streamtap_length(ma_data_source* ds, ma_uint64* length) {
    StreamTap* t = (StreamTap*)ds;
    if (length) *length = (ma_uint64)(t->endMs / 1000.0 * (double)Sound::kMidiSampleRate);
    return MA_SUCCESS;
}

static ma_result streamtap_cursor(ma_data_source* ds, ma_uint64* cursor) {
    if (cursor) *cursor = ((StreamTap*)ds)->rendered;
    return MA_SUCCESS;
}

static ma_data_source_vtable g_streamtapVtable = {
    streamtap_read, streamtap_seek, streamtap_format, streamtap_cursor, streamtap_length, NULL, 0
};

// fopen with a UTF-8 path (see utf8_path.h). Returns 0 on success,
// non-zero on failure, mirroring fopen_s semantics.
static inline int portable_fopen(FILE** fp, const char* filename, const char* mode) {
    *fp = FopenUtf8(filename, mode);
    return (*fp != NULL) ? 0 : 1;
}

// miniaudio's char* file APIs use ANSI fopen on Windows: route UTF-8 paths
// through the wchar_t variants there.
static ma_result SoundInitFromFileUtf8(ma_engine* engine, const char* path, ma_uint32 flags,
                                       ma_sound* sound) {
#if DXRUBY_WIDE_PATHS
    std::wstring wpath = Utf8ToWide(path);
    if (wpath.empty()) return MA_INVALID_ARGS;
    return ma_sound_init_from_file_w(engine, wpath.c_str(), flags, NULL, NULL, sound);
#else
    return ma_sound_init_from_file(engine, path, flags, NULL, NULL, sound);
#endif
}

static ma_result DecoderInitFileUtf8(const char* path, const ma_decoder_config* config,
                                     ma_decoder* decoder) {
#if DXRUBY_WIDE_PATHS
    std::wstring wpath = Utf8ToWide(path);
    if (wpath.empty()) return MA_INVALID_ARGS;
    return ma_decoder_init_file_w(wpath.c_str(), config, decoder);
#else
    return ma_decoder_init_file(path, config, decoder);
#endif
}

// ============================================================================
// AudioEngine
// ============================================================================

AudioEngine::AudioEngine()
    : engine_(nullptr)
    , initialized_(false) {
}

AudioEngine::~AudioEngine() {
    if (initialized_) {
        Shutdown();
    }
}

// Intentionally leaked (never destroyed). A function-local static would be
// destroyed at process exit / DLL unload, and ~AudioEngine -> Shutdown ->
// ma_engine_uninit waits for the audio thread. On Windows, ExitProcess has
// already terminated that thread before DLL_PROCESS_DETACH, so the wait never
// returns and the process hangs at exit whenever audio was initialized but
// not shut down explicitly (e.g. Sound used without a Window). An explicit
// Shutdown (Window._shutdown / audio_shutdown) still releases the device;
// otherwise the OS reclaims it at exit.
AudioEngine& AudioEngine::Instance() {
    static AudioEngine* instance = new AudioEngine();
    return *instance;
}

bool AudioEngine::Init() {
    if (initialized_) {
        return true;
    }

    engine_ = new ma_engine();
    ma_result result = ma_engine_init(NULL, engine_);
    if (result != MA_SUCCESS) {
        delete engine_;
        engine_ = nullptr;
        return false;
    }

    initialized_ = true;
    return true;
}

void AudioEngine::Shutdown() {
    if (!initialized_) {
        return;
    }

    // Voices are nodes of the engine: release them while it is alive.
    for (Sound* s : sounds_) s->ReleaseVoices();
    for (SoundEffect* s : effects_) s->ReleaseVoices();

    if (engine_) {
        ma_engine_uninit(engine_);
        delete engine_;
        engine_ = nullptr;
    }

    initialized_ = false;
}

// ============================================================================
// Sound (BGM playback, doc/Sound.md compatible)
// ============================================================================

Sound::Sound()
    : hasFile_(false)
    , hasMemory_(false)
    , isMidi_(false)
    , disposed_(true)
    , midi_(nullptr)
    , songEndMs_(0.0)
    , volume_(230)
    , pan_(0)
    , frequency_(44100)
    , baseRate_(44100)
    , start_(0)
    , loopstart_(0)
    , loopend_(0)
    , loopcount_(1) {
    AudioEngine::Instance().Register(this);
}

Sound::~Sound() {
    if (!disposed_) {
        Dispose();
    }
    AudioEngine::Instance().Unregister(this);
}

bool Sound::HasMidiExtension(const char* filename) {
    if (!filename) return false;
    std::string name(filename);
    size_t dot = name.find_last_of('.');
    if (dot == std::string::npos) return false;
    std::string ext = name.substr(dot + 1);
    for (size_t i = 0; i < ext.size(); i++) {
        ext[i] = (char)tolower((unsigned char)ext[i]);
    }
    return ext == "mid" || ext == "midi";
}

float Sound::VolumeToGain() const {
    if (volume_ <= 0) return 0.0f;
    int v = volume_ > 255 ? 255 : volume_;
    // 255 = 0dB, 0 = -96dB (DXRuby spec). Convert dB to linear gain.
    float db = (float)v * 96.0f / 255.0f - 96.0f;
    return powf(10.0f, db / 20.0f);
}

float Sound::PanToFloat() const {
    float p = (float)pan_ / 10000.0f;
    if (p < -1.0f) p = -1.0f;
    if (p > 1.0f) p = 1.0f;
    return p;
}

float Sound::FrequencyToPitch() const {
    if (baseRate_ <= 0) return 1.0f;
    if (frequency_ <= 0) return 1.0f;
    return (float)frequency_ / (float)baseRate_;
}

void Sound::ApplySettingsToVoice(ma_sound* voice) {
    if (!voice) return;
    ma_sound_set_volume(voice, VolumeToGain());
    ma_sound_set_pan(voice, PanToFloat());
    ma_sound_set_pitch(voice, FrequencyToPitch());
    ma_sound_set_looping(voice, loopcount_ == 1 ? MA_FALSE : MA_TRUE);
}

void Sound::ClearVoices() {
    for (size_t i = 0; i < voices_.size(); i++) {
        if (voices_[i].sound) {
            ma_sound_uninit(voices_[i].sound);
            delete voices_[i].sound;
        }
        if (voices_[i].decoder) {
            ma_decoder_uninit(voices_[i].decoder);
            delete voices_[i].decoder;
        }
        if (voices_[i].tap) {
            ma_data_source_uninit(&voices_[i].tap->base);
            if (voices_[i].tap->synth) tsf_close(voices_[i].tap->synth);
            delete voices_[i].tap;
        }
    }
    voices_.clear();
}

void Sound::PruneVoices() {
    for (size_t i = 0; i < voices_.size(); ) {
        ma_sound* s = voices_[i].sound;
        if (s && ma_sound_is_playing(s) == MA_FALSE &&
            ma_sound_at_end(s) == MA_TRUE) {
            ma_sound_uninit(s);
            delete s;
            if (voices_[i].decoder) {
                ma_decoder_uninit(voices_[i].decoder);
                delete voices_[i].decoder;
            }
            if (voices_[i].tap) {
                ma_data_source_uninit(&voices_[i].tap->base);
                if (voices_[i].tap->synth) tsf_close(voices_[i].tap->synth);
                delete voices_[i].tap;
            }
            voices_.erase(voices_.begin() + i);
        } else {
            i++;
        }
    }
}

// Last message time of a song (0 when empty). Tail appended by callers.
static double MidiSongEndMs(tml_message* midi) {
    double end = 0.0;
    for (tml_message* m = midi; m; m = m->next) {
        if ((double)m->time > end) end = (double)m->time;
    }
    return end;
}

void Sound::ClearMidi() {
    if (midi_) {
        tml_free(midi_);
        midi_ = nullptr;
    }
    songEndMs_ = 0.0;
}

bool Sound::Load(const char* filename) {
    if (!disposed_) {
        Dispose();
    }

    if (!filename || !filename[0]) {
        return false;
    }

    ma_engine* engine = AudioEngine::Instance().GetEngine();
    if (!engine) {
        return false;
    }

    // MIDI: synthesize with TinySoundFont + bundled SoundFont bank.
    // Keep load-error parity: missing/unreadable file still fails.
    if (HasMidiExtension(filename)) {
        // Read via the UTF-8 path helper (tml_load_filename uses ANSI fopen on Windows).
        std::vector<uint8_t> midi_bytes;
        if (!ReadFileUtf8(filename, midi_bytes)) {
            EprintfUtf8("[Sound] MIDI file not found '%s'\n", filename);
            return false;
        }
        tml_message* midi = tml_load_memory(midi_bytes.data(), (int)midi_bytes.size());
        if (!midi) {
            EprintfUtf8("[Sound] Failed to parse MIDI '%s'\n", filename);
            return false;
        }
        // Bank must be present (fail = load error); synthesis itself
        // happens per voice at play time (streaming).
        {
            std::lock_guard<std::mutex> lock(g_soundfontMutex);
            if (!g_soundfont) {
                fprintf(stderr, "[Sound] No SoundFont bank loaded (call SetSoundFontPath first)\n");
                tml_free(midi);
                return false;
            }
        }
        ClearMidi();
        midi_ = midi;
        songEndMs_ = MidiSongEndMs(midi_) + kMidiTailMsec;
        start_ = 0;
        filename_ = filename;
        hasFile_ = true;
        hasMemory_ = false;
        memData_.clear();
        isMidi_ = true;
        baseRate_ = kMidiSampleRate;
        frequency_ = baseRate_;
        loopcount_ = -1;  // MIDI defaults to infinite loop (DXRuby parity)
        volume_ = 230;
        pan_ = 0;
        loopstart_ = 0;
        loopend_ = 0;
        disposed_ = false;
        return true;
    }

    // Probe: init a temp voice to validate the file and get its sample rate.
    ma_sound* probe = new ma_sound();
    ma_result result = SoundInitFromFileUtf8(engine, filename, MA_SOUND_FLAG_STREAM, probe);
    if (result != MA_SUCCESS) {
        EprintfUtf8("[Sound] Failed to load '%s': ma_result=%d\n", filename, (int)result);
        delete probe;
        return false;
    }
    ma_uint32 rate = 44100;
    ma_sound_get_data_format(probe, NULL, NULL, &rate, NULL, 0);
    ma_sound_uninit(probe);
    delete probe;

    filename_ = filename;
    hasFile_ = true;
    hasMemory_ = false;
    memData_.clear();
    ClearMidi();
    isMidi_ = false;
    baseRate_ = (rate == 0) ? 44100 : (int)rate;
    frequency_ = baseRate_;
    loopcount_ = 1;  // WAV and other audio default to single playback
    volume_ = 230;
    pan_ = 0;
    start_ = 0;
    loopstart_ = 0;
    loopend_ = 0;
    disposed_ = false;
    return true;
}

bool Sound::LoadMemory(const void* data, size_t len, int type) {
    if (!disposed_) {
        Dispose();
    }

    if (!data || len == 0) {
        return false;
    }
    if (type != SOUND_TYPE_MIDI && type != SOUND_TYPE_WAV) {
        return false;
    }

    ma_engine* engine = AudioEngine::Instance().GetEngine();
    if (!engine) {
        return false;
    }

    // MIDI memory: parse + synthesize (garbage bytes fail, DXRuby parity).
    if (type == SOUND_TYPE_MIDI) {
        tml_message* midi = tml_load_memory(data, (int)len);
        if (!midi) {
            fprintf(stderr, "[Sound] Failed to parse MIDI from memory (%u bytes)\n", (unsigned)len);
            return false;
        }
        const unsigned char* bytes = (const unsigned char*)data;
        memData_.assign(bytes, bytes + len);
        filename_.clear();
        hasFile_ = false;
        hasMemory_ = true;
        {
            std::lock_guard<std::mutex> lock(g_soundfontMutex);
            if (!g_soundfont) {
                fprintf(stderr, "[Sound] No SoundFont bank loaded (call SetSoundFontPath first)\n");
                tml_free(midi);
                return false;
            }
        }
        ClearMidi();
        midi_ = midi;
        songEndMs_ = MidiSongEndMs(midi_) + kMidiTailMsec;
        start_ = 0;
        isMidi_ = true;
        baseRate_ = kMidiSampleRate;
        frequency_ = baseRate_;
        loopcount_ = -1;
        volume_ = 230;
        pan_ = 0;
        loopstart_ = 0;
        loopend_ = 0;
        disposed_ = false;
        return true;
    }

    // Validate WAV/audio bytes via decoder probe.
    ma_decoder probe;
    ma_result result = ma_decoder_init_memory(data, len, NULL, &probe);
    if (result != MA_SUCCESS) {
        fprintf(stderr, "[Sound] Failed to load from memory: ma_result=%d\n", (int)result);
        return false;
    }
    ma_uint32 rate = probe.outputSampleRate;
    ma_decoder_uninit(&probe);

    const unsigned char* bytes = (const unsigned char*)data;
    memData_.assign(bytes, bytes + len);
    filename_.clear();
    hasFile_ = false;
    hasMemory_ = true;
    ClearMidi();
    isMidi_ = false;
    baseRate_ = (rate == 0) ? 44100 : (int)rate;
    frequency_ = baseRate_;
    loopcount_ = 1;
    volume_ = 230;
    pan_ = 0;
    start_ = 0;
    loopstart_ = 0;
    loopend_ = 0;
    disposed_ = false;
    return true;
}

void Sound::Dispose() {
    if (disposed_) {
        return;
    }

    ClearVoices();
    ClearMidi();
    filename_.clear();
    memData_.clear();
    hasFile_ = false;
    hasMemory_ = false;
    isMidi_ = false;
    disposed_ = true;
}

void Sound::Play() {
    if (disposed_) {
        return;
    }

    if (isMidi_) {
        PlayMidi();
        return;
    }

    if (!hasFile_ && !hasMemory_) {
        return;
    }

    ma_engine* engine = AudioEngine::Instance().GetEngine();
    if (!engine) {
        return;
    }

    PruneVoices();

    ma_sound* voice = new ma_sound();
    ma_decoder* decoder = NULL;
    ma_result result = MA_ERROR;

    if (hasMemory_) {
        decoder = new ma_decoder();
        result = ma_decoder_init_memory(memData_.data(), memData_.size(), NULL, decoder);
        if (result != MA_SUCCESS) {
            delete decoder;
            delete voice;
            return;
        }
        result = ma_sound_init_from_data_source(engine, decoder, 0, NULL, voice);
        if (result != MA_SUCCESS) {
            ma_decoder_uninit(decoder);
            delete decoder;
            delete voice;
            return;
        }
    } else {
        result = SoundInitFromFileUtf8(engine, filename_.c_str(), MA_SOUND_FLAG_STREAM, voice);
        if (result != MA_SUCCESS) {
            delete voice;
            return;
        }
    }

    ApplySettingsToVoice(voice);

    // Initial seek: start_ takes precedence, else loop_start_.
    // Units are MIDI ticks in DXRuby; approximated as milliseconds here.
    int seekTicks = (start_ > 0) ? start_ : (loopstart_ > 0 ? loopstart_ : 0);
    if (seekTicks > 0) {
        ma_sound_seek_to_second(voice, (float)seekTicks / 1000.0f);
    }

    if (ma_sound_start(voice) != MA_SUCCESS) {
        ma_sound_uninit(voice);
        delete voice;
        if (decoder) {
            ma_decoder_uninit(decoder);
            delete decoder;
        }
        return;
    }

    Voice v;
    v.sound = voice;
    v.decoder = decoder;
    v.tap = NULL;
    voices_.push_back(v);
}

// MIDI playback: one voice per Play() synthesizing the loaded song in
// real time, with its own StreamTap cursor (polyphonic). Loop sections and
// repeat counts resolve inside the tap (see StreamTap).
void Sound::PlayMidi() {
    if (!midi_) {
        return;
    }

    ma_engine* engine = AudioEngine::Instance().GetEngine();
    if (!engine) {
        return;
    }

    PruneVoices();

    // Per-voice synth copy (shares bank samples via refcount).
    tsf* synth = NULL;
    {
        std::lock_guard<std::mutex> lock(g_soundfontMutex);
        if (!g_soundfont) {
            fprintf(stderr, "[Sound] No SoundFont bank loaded (call SetSoundFontPath first)\n");
            return;
        }
        synth = tsf_copy(g_soundfont);
    }
    if (!synth) {
        return;
    }
    tsf_set_output(synth, TSF_STEREO_INTERLEAVED, kMidiSampleRate, kMidiGainDb);
    tsf_set_max_voices(synth, 256);  // pre-allocate: no malloc on the mix thread

    StreamTap* tap = new StreamTap();
    ma_data_source_config tapConfig = ma_data_source_config_init();
    tapConfig.vtable = &g_streamtapVtable;
    ma_data_source_init(&tapConfig, &tap->base);
    tap->synth = synth;
    tap->song = midi_;
    tap->msg = NULL;
    tap->loopMsg = NULL;
    tap->clockMs = 0.0;
    if (loopend_ > loopstart_) {
        tap->loopStartMs = (double)loopstart_;
        tap->loopEndMs = (double)loopend_;
    } else {
        tap->loopStartMs = 0.0;
        tap->loopEndMs = 0.0;
    }
    tap->endMs = songEndMs_;
    tap->rendered = 0;
    // DXRuby parity (doc/limitation.md 6.2): 1 = once, anything else repeats.
    tap->loopCount = (loopcount_ == 1) ? 1 : -1;
    tap->wraps = 0;
    tap->finished = false;
    // Start offset applies immediately (no re-render needed).
    streamtap_seek_to(tap, (double)start_);

    ma_sound* voice = new ma_sound();
    if (ma_sound_init_from_data_source(engine, tap, 0, NULL, voice) != MA_SUCCESS) {
        ma_data_source_uninit(&tap->base);
        tsf_close(synth);
        delete voice;
        delete tap;
        return;
    }

    ApplySettingsToVoice(voice);
    // Looping is owned by the tap (section aware); never restart from 0.
    ma_sound_set_looping(voice, MA_FALSE);

    if (ma_sound_start(voice) != MA_SUCCESS) {
        ma_sound_uninit(voice);
        delete voice;
        ma_data_source_uninit(&tap->base);
        tsf_close(synth);
        delete tap;
        return;
    }

    Voice v;
    v.sound = voice;
    v.decoder = NULL;
    v.tap = tap;
    voices_.push_back(v);
}

void Sound::Stop() {
    if (disposed_) {
        return;
    }
    ClearVoices();
}

bool Sound::IsPlaying() {
    if (disposed_) {
        return false;
    }
    PruneVoices();
    for (size_t i = 0; i < voices_.size(); i++) {
        if (voices_[i].sound && ma_sound_is_playing(voices_[i].sound) == MA_TRUE) {
            return true;
        }
    }
    return false;
}

void Sound::SetVolume(int volume, int timeMs) {
    if (volume < 0) volume = 0;
    if (volume > 255) volume = 255;
    if (timeMs < 0) timeMs = 0;
    float target = 0.0f;
    if (volume > 0) {
        float db = (float)volume * 96.0f / 255.0f - 96.0f;
        target = powf(10.0f, db / 20.0f);
    }
    float current = VolumeToGain();
    volume_ = volume;
    if (disposed_) {
        return;
    }
    for (size_t i = 0; i < voices_.size(); i++) {
        if (!voices_[i].sound) continue;
        if (timeMs > 0) {
            // miniaudio composes base volume x fader multiplicatively, so the
            // fader range must be relative to the NEW base volume. Setting only
            // an absolute fade would mute forever when the base is 0 and would
            // land at V0*V1 otherwise (verified in MS4).
            if (target <= 0.0f) {
                ma_sound_set_fade_in_milliseconds(voices_[i].sound, 1.0f, 0.0f, (ma_uint64)timeMs);
            } else {
                ma_sound_set_volume(voices_[i].sound, target);
                float beg = current / target;
                if (beg < 0.0f) beg = 0.0f;
                ma_sound_set_fade_in_milliseconds(voices_[i].sound, beg, 1.0f, (ma_uint64)timeMs);
            }
        } else {
            ma_sound_set_volume(voices_[i].sound, target);
        }
    }
}

void Sound::SetPan(int pan) {
    if (pan < -10000) pan = -10000;
    if (pan > 10000) pan = 10000;
    pan_ = pan;
    if (disposed_) {
        return;
    }
    float p = PanToFloat();
    for (size_t i = 0; i < voices_.size(); i++) {
        if (voices_[i].sound) ma_sound_set_pan(voices_[i].sound, p);
    }
}

void Sound::SetFrequency(int freq) {
    if (freq <= 0) {
        return;
    }
    frequency_ = freq;
    if (disposed_) {
        return;
    }
    // MIDI voices too: Play() already starts them at this pitch
    // (ApplySettingsToVoice), so a change while playing must apply as well.
    float pitch = FrequencyToPitch();
    for (size_t i = 0; i < voices_.size(); i++) {
        if (voices_[i].sound) ma_sound_set_pitch(voices_[i].sound, pitch);
    }
}

void Sound::SetLoopCount(int count) {
    loopcount_ = count;
    if (disposed_) {
        return;
    }
    // WAV voices loop via miniaudio; MIDI voices loop inside their taps.
    int tapCount = (count == 1) ? 1 : -1;
    ma_bool32 looping = (count == 1) ? MA_FALSE : MA_TRUE;
    for (size_t i = 0; i < voices_.size(); i++) {
        if (voices_[i].sound && !voices_[i].tap) ma_sound_set_looping(voices_[i].sound, looping);
        if (voices_[i].tap) voices_[i].tap->loopCount = tapCount;
    }
}

// ============================================================================
// SoundEffect (generated SFX playback, doc/SoundEffect.md compatible)
//
// Waveform synthesis is a port of the original DXRuby ext/dxruby/sound.c
// (SoundEffect_initialize / SoundEffect_add / calcwave):
// 44100Hz 16-bit mono, block called every 44100/resolution samples,
// frequency clipped to 20..22050Hz, volume to 0..255, duty to 0..1,
// additive mixing with saturation. The Ruby layer collects the block's
// [frequency, volume, duty] steps; rendering happens here in Render().
// ============================================================================

SoundEffect::SoundEffect()
    : audioBuf_(nullptr)
    , audioBufInit_(false)
    , sound_(nullptr)
    , soundInit_(false)
    , disposed_(true)
    , dirty_(false)
    , volume_(1.0f)
    , pan_(0.0f)
    , frequency_(0.0f) {
    AudioEngine::Instance().Register(this);
}

SoundEffect::~SoundEffect() {
    if (!disposed_) {
        Dispose();
    }
    AudioEngine::Instance().Unregister(this);
}

// One period of length p, wave shape wave_type, at position count.
// type: 0=RECT(default), 1=SIN, 2=SAW, 3=TRI (WAVE_* parity).
short SoundEffect::CalcWave(int type, double vol, double count, double p, double duty) {
    switch (type) {
    case 1: // sine
        return (short)(sin((3.14159265358979323846 * 2) * count / p) * vol * 128);
    case 2: // saw
        return (short)((count / p - 0.5) * vol * 256);
    case 3: { // triangle
        double q = p / 4;
        if (count < p / 4) {
            return (short)(count / q * vol * 128);
        } else if (count < p / 2) {
            return (short)((p / 2 - count) / q * vol * 128);
        } else if (count < p * 3 / 4) {
            return (short)(-(count - p / 2) / q * vol * 128);
        } else {
            return (short)(-(p - count) / q * vol * 128);
        }
    }
    case 0: // rect
    default:
        if (count < p * duty) {
            return (short)(vol * 128);
        } else {
            return (short)(-vol * 128);
        }
    }
}

void SoundEffect::Render(int waveType, int resolution, const double* steps, int nsteps, bool mix) {
    const double sampleRate = (double)kSampleRate;
    int step = kSampleRate / resolution;
    if (step < 1) step = 1;

    double count = 0.0;
    double f = 0.0;
    double vol = 0.0;
    double duty = 0.5;
    int si = -1;

    for (size_t i = 0; i < pcm_.size(); i++) {
        if (i % (size_t)step == 0) {
            si++;
            if (si < nsteps && steps) {
                f = steps[si * 3 + 0];
                vol = steps[si * 3 + 1];
                duty = steps[si * 3 + 2];
            }
        }
        count += f;
        if (count >= sampleRate) {
            count -= sampleRate;
        }
        short v = CalcWave(waveType, vol, count, sampleRate, duty);
        if (!mix) {
            pcm_[i] = v;
        } else {
            int data = (int)pcm_[i] + (int)v;
            if (data > 32767) data = 32767;
            else if (data < -32768) data = -32768;
            pcm_[i] = (short)data;
        }
    }
}

bool SoundEffect::Load(const char* filename) {
    if (!filename || !filename[0]) {
        return false;
    }
    if (!disposed_) {
        Dispose();
    }

    // Decode the file into the PCM buffer (s16/mono/44100) so that
    // add()/save()/play() share the same path as generated sounds.
    ma_decoder_config config = ma_decoder_config_init(ma_format_s16, 1, kSampleRate);
    ma_decoder decoder;
    if (DecoderInitFileUtf8(filename, &config, &decoder) != MA_SUCCESS) {
        EprintfUtf8("[SoundEffect] Failed to load '%s'\n", filename);
        return false;
    }

    std::vector<short> pcm;
    ma_uint64 length = 0;
    if (ma_decoder_get_length_in_pcm_frames(&decoder, &length) == MA_SUCCESS && length > 0) {
        pcm.reserve((size_t)length);
    }
    short tmp[4096];
    for (;;) {
        ma_uint64 got = 0;
        ma_result readResult = ma_decoder_read_pcm_frames(&decoder, tmp, 4096, &got);
        if (readResult != MA_SUCCESS || got == 0) break;
        pcm.insert(pcm.end(), tmp, tmp + got);
    }
    ma_decoder_uninit(&decoder);

    if (pcm.empty()) {
        EprintfUtf8("[SoundEffect] Failed to load '%s': no samples\n", filename);
        return false;
    }

    pcm_ = pcm;
    dirty_ = true;
    disposed_ = false;
    volume_ = 1.0f;
    pan_ = 0.0f;
    frequency_ = 0.0f;
    return true;
}

bool SoundEffect::Generate(int timeMs, int waveType, int resolution, const double* steps, int nsteps) {
    if (timeMs <= 0 || resolution <= 0 || !steps || nsteps <= 0) {
        return false;
    }
    if (!disposed_) {
        Dispose();
    }

    size_t samples = (size_t)((ma_uint64)kSampleRate * (ma_uint64)timeMs / 1000);
    if (samples == 0) {
        return false;
    }
    pcm_.assign(samples, 0);
    Render(waveType, resolution, steps, nsteps, false);

    dirty_ = true;
    disposed_ = false;
    volume_ = 1.0f;
    pan_ = 0.0f;
    frequency_ = 0.0f;
    return true;
}

bool SoundEffect::Mix(int waveType, int resolution, const double* steps, int nsteps) {
    if (disposed_ || pcm_.empty() || resolution <= 0 || !steps || nsteps <= 0) {
        return false;
    }
    Render(waveType, resolution, steps, nsteps, true);
    dirty_ = true;
    return true;
}

bool SoundEffect::Save(const char* filename) const {
    if (disposed_ || pcm_.empty() || !filename || !filename[0]) {
        return false;
    }

    FILE* fp = NULL;
    if (portable_fopen(&fp, filename, "wb") != 0 || !fp) {
        return false;
    }

    // WAV header (PCM, mono, 44100Hz, 16-bit). Little-endian writes.
    ma_uint32 dataBytes = (ma_uint32)(pcm_.size() * sizeof(short));
    ma_uint32 riffSize = dataBytes + 44 - 8;
    ma_uint32 tmp32;
    unsigned short tmp16;
    size_t wsize;

    wsize = fwrite("RIFF", 1, 4, fp);
    tmp32 = riffSize;
    wsize = fwrite(&tmp32, 1, 4, fp);
    wsize = fwrite("WAVE", 1, 4, fp);
    wsize = fwrite("fmt ", 1, 4, fp);
    tmp32 = 16;
    wsize = fwrite(&tmp32, 1, 4, fp);
    tmp16 = 1;
    wsize = fwrite(&tmp16, 1, 2, fp);
    tmp16 = 1;
    wsize = fwrite(&tmp16, 1, 2, fp);
    tmp32 = kSampleRate;
    wsize = fwrite(&tmp32, 1, 4, fp);
    tmp32 = kSampleRate * 2;
    wsize = fwrite(&tmp32, 1, 4, fp);
    tmp16 = 2;
    wsize = fwrite(&tmp16, 1, 2, fp);
    tmp16 = 16;
    wsize = fwrite(&tmp16, 1, 2, fp);
    wsize = fwrite("data", 1, 4, fp);
    tmp32 = dataBytes;
    wsize = fwrite(&tmp32, 1, 4, fp);
    wsize = fwrite(pcm_.data(), sizeof(short), pcm_.size(), fp);
    (void)wsize;

    fclose(fp);
    return true;
}

int SoundEffect::GetSamples(double* out, int maxCount) const {
    if (disposed_ || !out || maxCount <= 0) {
        return 0;
    }
    int n = (int)pcm_.size();
    if (n > maxCount) n = maxCount;
    for (int i = 0; i < n; i++) {
        short v = pcm_[i];
        out[i] = (v < 0) ? (v / 32768.0) : (v / 32767.0);
    }
    return n;
}

void SoundEffect::FreeVoice() {
    if (soundInit_ && sound_) {
        ma_sound_uninit(sound_);
        delete sound_;
        sound_ = nullptr;
        soundInit_ = false;
    }
    if (audioBufInit_ && audioBuf_) {
        ma_audio_buffer_uninit((ma_audio_buffer*)audioBuf_);
        delete (ma_audio_buffer*)audioBuf_;
        audioBuf_ = nullptr;
        audioBufInit_ = false;
    }
}

bool SoundEffect::EnsureVoice() {
    ma_engine* engine = AudioEngine::Instance().GetEngine();
    if (!engine || pcm_.empty()) {
        return false;
    }
    if (soundInit_ && !dirty_) {
        return true;
    }
    FreeVoice();

    audioBuf_ = new ma_audio_buffer();
    ma_audio_buffer_config config =
        ma_audio_buffer_config_init(ma_format_s16, 1, (ma_uint64)pcm_.size(), pcm_.data(), NULL);
    if (ma_audio_buffer_init(&config, (ma_audio_buffer*)audioBuf_) != MA_SUCCESS) {
        delete (ma_audio_buffer*)audioBuf_;
        audioBuf_ = nullptr;
        return false;
    }
    audioBufInit_ = true;

    sound_ = new ma_sound();
    if (ma_sound_init_from_data_source(engine, (ma_audio_buffer*)audioBuf_, 0, NULL, sound_) != MA_SUCCESS) {
        delete sound_;
        sound_ = nullptr;
        soundInit_ = false;
        ma_audio_buffer_uninit((ma_audio_buffer*)audioBuf_);
        delete (ma_audio_buffer*)audioBuf_;
        audioBuf_ = nullptr;
        audioBufInit_ = false;
        return false;
    }
    soundInit_ = true;

    ma_sound_set_volume(sound_, volume_);
    ma_sound_set_pan(sound_, pan_);
    ma_sound_set_pitch(sound_, (frequency_ <= 0.0f) ? 1.0f : (frequency_ / 48000.0f));
    dirty_ = false;
    return true;
}

void SoundEffect::Dispose() {
    if (disposed_) {
        return;
    }

    FreeVoice();
    pcm_.clear();
    disposed_ = true;
}

void SoundEffect::Play(bool loop) {
    if (disposed_) {
        return;
    }
    if (!EnsureVoice()) {
        return;
    }
    // One voice per object: restart from the head (DXRuby parity).
    ma_sound_stop(sound_);
    ma_sound_seek_to_pcm_frame(sound_, 0);
    ma_sound_set_looping(sound_, loop ? MA_TRUE : MA_FALSE);
    ma_sound_start(sound_);
}

void SoundEffect::Stop() {
    if (disposed_ || !soundInit_ || !sound_) {
        return;
    }
    ma_sound_stop(sound_);
}

void SoundEffect::SetVolume(float volume) {
    volume_ = volume;
    if (!disposed_ && soundInit_ && sound_) {
        ma_sound_set_volume(sound_, volume);
    }
}

bool SoundEffect::IsPlaying() const {
    if (disposed_ || !soundInit_ || !sound_) return false;
    return ma_sound_is_playing(sound_) == MA_TRUE;
}

void SoundEffect::SetPan(float pan) {
    if (disposed_) return;
    pan_ = pan;
    if (soundInit_ && sound_) ma_sound_set_pan(sound_, pan);
}

void SoundEffect::SetFrequency(float freq) {
    if (disposed_) return;
    frequency_ = freq;
    if (soundInit_ && sound_) {
        ma_sound_set_pitch(sound_, (freq <= 0.0f) ? 1.0f : (freq / 48000.0f));
    }
}

} // namespace dxruby
