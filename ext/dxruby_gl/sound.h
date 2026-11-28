#ifndef DXRUBY_GL_SOUND_H_
#define DXRUBY_GL_SOUND_H_

#include "common.h"

#include <unordered_set>

struct ma_engine;
struct ma_sound;
struct ma_decoder;
// TinySoundFont / TinyMidiLoader (implemented in sound.cpp).
struct tsf;
struct tml_message;
// NOTE: ma_audio_buffer is a typedef of an anonymous struct in miniaudio
// and cannot be forward-declared; the member below is heap-allocated in
// sound.cpp and cast there.

namespace dxruby {

// Per-voice MIDI streaming cursor (defined in sound.cpp).
struct StreamTap;

// Sound type constants (DXRuby compatible)
enum SoundType {
    SOUND_TYPE_MIDI = 0,
    SOUND_TYPE_WAV  = 1,
};

// Sound - BGM playback (doc/Sound.md compatible)
//
// Backend: miniaudio. MIDI (.mid) is synthesized in real time with the
// vendored TinySoundFont + TinyMidiLoader through the shared GeneralUser-GS
// SoundFont (see Sound::SetSoundFontPath): each Play() spawns a voice that
// pulls rendered blocks on demand (streaming). Loop sections and repeat
// counts resolve inside the per-voice data source. start/loop positions use
// the dxruby_gl millisecond approximation (see doc/limitation.md section 6).
// Polyphony: each Play() spawns a new voice (ma_sound) so overlapping
// playback is possible. Stop() stops all voices.
class Sound {
public:
    // MIDI synthesis uses 44.1kHz stereo 16-bit PCM (matches the
    // SoundEffect pipeline and the miniaudio engine mix rate).
    static const int kMidiSampleRate = 44100;
    // Default synth gain in dB (MS1 finding: 0dB clips loud songs).
    static const float kMidiGainDb;

    // Shared SoundFont bank for MIDI synthesis. The Ruby layer points this
    // at the bundled GeneralUser-GS.sf2 (overridable via Sound.soundfont_path).
    // Returns false when the file cannot be loaded. Thread-safe.
    static bool SetSoundFontPath(const char* path);

    Sound();
    ~Sound();

    bool Load(const char* filename);
    bool LoadMemory(const void* data, size_t len, int type);
    void Dispose();
    bool IsDisposed() const { return disposed_; }

    void Play();
    void Stop();
    bool IsPlaying();

    // volume: 0-255 (255 = 0dB max, 0 = -96dB), time: fade ms
    void SetVolume(int volume, int timeMs);
    int GetVolume() const { return volume_; }

    // pan: -10000 (left) .. +10000 (right)
    void SetPan(int pan);
    int GetPan() const { return pan_; }

    // frequency: Hz (file sample rate by default)
    void SetFrequency(int freq);
    int GetFrequency() const { return frequency_; }

    int GetStart() const { return start_; }
    void SetStart(int start) { start_ = start; }
    int GetLoopStart() const { return loopstart_; }
    void SetLoopStart(int start) { loopstart_ = start; }
    int GetLoopEnd() const { return loopend_; }
    void SetLoopEnd(int end) { loopend_ = end; }
    int GetLoopCount() const { return loopcount_; }
    void SetLoopCount(int count);

    bool IsMidi() const { return isMidi_; }

    // Uninitialize every voice while the engine still exists (called by
    // AudioEngine::Shutdown). The loaded source stays, so Play() works again
    // after a later re-init.
    void ReleaseVoices() { ClearVoices(); }

private:
    struct Voice {
        ma_sound* sound;
        ma_decoder* decoder;  // non-null only for memory-source voices
        StreamTap* tap;       // non-null only for MIDI voices
    };

    void ClearVoices();
    void PruneVoices();
    float VolumeToGain() const;
    float PanToFloat() const;
    float FrequencyToPitch() const;
    void ApplySettingsToVoice(ma_sound* voice);
    void ClearMidi();
    // Spawn one MIDI voice over the loaded song (polyphonic).
    void PlayMidi();
    static bool HasMidiExtension(const char* filename);

    std::string filename_;
    std::vector<unsigned char> memData_;
    bool hasFile_;
    bool hasMemory_;
    bool isMidi_;
    bool disposed_;
    // MIDI song state (valid only when isMidi_).
    tml_message* midi_;
    double songEndMs_;      // last message time + tail (finite length)
    int volume_;      // 0-255, default 230
    int pan_;         // -10000..+10000, default 0
    int frequency_;   // Hz, default = baseRate_
    int baseRate_;    // Hz of the source file (44100 fallback)
    int start_;
    int loopstart_;
    int loopend_;
    int loopcount_;   // 1 = once, -1 = infinite, >1 = infinite (approx)
    std::vector<Voice> voices_;
};

// SoundEffect - generated SFX playback (doc/SoundEffect.md compatible)
//
// Backend: 44100Hz 16-bit mono PCM buffer (DXRuby parity) synthesized by
// Generate()/Mix() from per-step [frequency, volume, duty] tables, played
// via ma_audio_buffer + ma_sound. File loading (dxruby_gl extension) decodes
// the file into the same PCM buffer, so add()/save() work uniformly.
class SoundEffect {
public:
    static const int kSampleRate = 44100;

    SoundEffect();
    ~SoundEffect();

    bool Load(const char* filename);
    // steps: array of nsteps * 3 doubles [freqHz, vol0-255, duty0-1].
    bool Generate(int timeMs, int waveType, int resolution, const double* steps, int nsteps);
    bool Mix(int waveType, int resolution, const double* steps, int nsteps);
    bool Save(const char* filename) const;
    void Dispose();
    bool IsDisposed() const { return disposed_; }

    int GetSampleCount() const { return (int)pcm_.size(); }
    // out must hold at least maxCount doubles. Returns samples written.
    // Values are -1.0..1.0 (DXRuby to_a parity: negative /32768, else /32767).
    int GetSamples(double* out, int maxCount) const;

    void Play(bool loop);
    void Stop();
    void SetVolume(float volume);
    float GetVolume() const { return volume_; }
    bool IsPlaying() const;

    void SetPan(float pan);  // -1.0 (left) to 1.0 (right)
    float GetPan() const { return pan_; }
    void SetFrequency(float freq);  // Hz, 0 = default
    float GetFrequency() const { return frequency_; }

    // See Sound::ReleaseVoices. The PCM buffer stays; Play() rebuilds the voice.
    void ReleaseVoices() { FreeVoice(); }

private:
    static short CalcWave(int type, double vol, double count, double p, double duty);
    void Render(int waveType, int resolution, const double* steps, int nsteps, bool mix);
    void FreeVoice();
    bool EnsureVoice();

    std::vector<short> pcm_;
    void* audioBuf_;
    bool audioBufInit_;
    ma_sound* sound_;
    bool soundInit_;
    bool disposed_;
    bool dirty_;
    float volume_;
    float pan_;
    float frequency_;
};

// Audio engine (singleton)
class AudioEngine {
public:
    static AudioEngine& Instance();

    bool Init();
    // Uninitializes the voices of every live Sound / SoundEffect first: a
    // voice (ma_sound) is a node of this engine, so touching it after
    // ma_engine_uninit (stop / dispose / playing? on an object that outlives
    // the shutdown) is a use-after-free.
    void Shutdown();
    ma_engine* GetEngine() { return engine_; }

    // Live-object registry for Shutdown (main thread only).
    void Register(Sound* s) { sounds_.insert(s); }
    void Unregister(Sound* s) { sounds_.erase(s); }
    void Register(SoundEffect* s) { effects_.insert(s); }
    void Unregister(SoundEffect* s) { effects_.erase(s); }

private:
    AudioEngine();
    ~AudioEngine();
    AudioEngine(const AudioEngine&) = delete;
    AudioEngine& operator=(const AudioEngine&) = delete;

    ma_engine* engine_;
    bool initialized_;
    std::unordered_set<Sound*> sounds_;
    std::unordered_set<SoundEffect*> effects_;
};

} // namespace dxruby

#endif // DXRUBY_GL_SOUND_H_
