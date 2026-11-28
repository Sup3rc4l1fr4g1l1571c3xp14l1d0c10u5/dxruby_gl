#ifndef DXRUBY_GL_FONT_H_
#define DXRUBY_GL_FONT_H_

#include "common.h"
#include <unordered_map>

namespace dxruby {

// Font object
class Font : public LiveCounted<kLiveFont> {
public:
    Font();
    ~Font();

    // Load result (DirectWrite parity: unknown families fall back with notice).
    //   LOAD_FAILED   (0): no usable font found
    //   LOAD_OK       (1): loaded as requested (or default request)
    //   LOAD_FALLBACK (2): requested family not found; fell back to the
    //                      default font (same resolution as an empty name)
    enum LoadResult {
        LOAD_FAILED = 0,
        LOAD_OK = 1,
        LOAD_FALLBACK = 2,
    };
    int Load(const char* fontname, int size, bool italic = false, int weight = 400, bool auto_fitting = false);
    void Dispose();
    bool IsDisposed() const { return disposed_; }

    int GetSize() const { return size_; }
    const char* GetFontName() const { return fontname_.c_str(); }
    const char* GetActualName() const { return actual_name_.c_str(); }
    bool GetItalic() const { return italic_; }
    int GetWeight() const { return weight_; }
    bool GetAutoFitting() const { return auto_fitting_; }
    float GetScale() const;
    int GetDescent() const;
    int GetLineGap() const;
    // Fill out[7] with {blackbox_x, blackbox_y, cellinc_x,
    // origin_x, origin_y, ascent, descent} for first char of UTF-8 text.
    bool GetInfoForFirstChar(const char* text_utf8, int out_vals[7]) const;
    static bool InstallFont(const char* path);
    int GetWidth(const char* text) const;
    int GetWidthUTF8(const char* text) const;

    // Internal: render a glyph to a bitmap and return metrics
    struct GlyphInfo {
        int width, height;
        int offset_x, offset_y;
        int advance_x;
        std::vector<uint8_t> bitmap;  // Alpha-only bitmap
    };

    const GlyphInfo* GetGlyph(uint32_t codepoint, bool aa = true);

    // Font metrics
    int GetAscender() const;  // pixels above baseline (positive = above)

private:
    std::string fontname_;
    std::string actual_name_;
    std::string loaded_path_;
    int size_;
    bool italic_;
    int weight_;
    bool auto_fitting_;
    bool disposed_;

    // Font data (stb_truetype handle)
    void* font_data_;        // stb_fontinfo or TTF file data
    void* stb_fontinfo_;
    std::vector<uint8_t> ttf_buffer_;

    // Glyph cache
    std::unordered_map<uint32_t, GlyphInfo> glyph_cache_naa_;
    std::unordered_map<uint32_t, GlyphInfo> glyph_cache_aa_;

    // OS/2 usWinAscent + usWinDescent of the selected face (0 = unknown).
    // GDI maps positive lfHeight to this cell height; preferred over hhea.
    int win_cell_ = 0;
    // OS/2 usWinAscent of the selected face (0 = unknown).
    // GDI derives tmAscent from this; preferred over hhea ascent.
    int win_ascent_ = 0;

    // Load phases (behavior-preserving split of the former monolithic Load).
    void ResetLoadState(const char* fontname, int size, bool italic,
                        int weight, bool auto_fitting);
    // face_hint: preselected TTC face index (< 0 = select by request name).
    bool TryLoadCandidate(const char* path, const std::string& request,
                          bool use_default, int face_hint, int* out_offset);
    void InitFromLoadedData(const std::string& used_path, int used_offset);
};

} // namespace dxruby

#endif // DXRUBY_GL_FONT_H_
