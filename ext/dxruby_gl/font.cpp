#define STB_TRUETYPE_IMPLEMENTATION
#include "font.h"
#include "system_font.h"
#include "font_tables.h"
#include "render_target.h"
#include "utf8_path.h"
#include <stb_truetype.h>
#include <cstdio>
#include <cstring>
#include <cstdlib>
#include <cctype>
#include <vector>

namespace dxruby {

static std::vector<std::string> s_installed_fonts;

// ---------- helpers ----------
static std::string basename_of(const std::string& path) {
    size_t p = path.find_last_of("/\\");
    std::string b = (p == std::string::npos) ? path : path.substr(p + 1);
    return b;
}

static std::string stem_of(const std::string& path) {
    std::string b = basename_of(path);
    size_t d = b.find_last_of('.');
    if (d != std::string::npos) b = b.substr(0, d);
    return b;
}

static bool streq_ci(const std::string& a, const std::string& b) {
    if (a.size() != b.size()) return false;
    for (size_t i = 0; i < a.size(); i++) {
        if (tolower((unsigned char)a[i]) != tolower((unsigned char)b[i])) return false;
    }
    return true;
}

static bool file_exists(const char* path) {
    FILE* fp = FopenUtf8(path, "rb");
    if (!fp) return false;
    fclose(fp);
    return true;
}

// Load a whole font file (up to 64MB). Empty vector on failure.
static std::vector<uint8_t> LoadFileBytes(const char* path) {
    std::vector<uint8_t> out;
    ReadFileUtf8(path, out, (size_t)64 * 1024 * 1024);  // clears on failure
    return out;
}
// Minimal TTF/OTC name-table parser: extract family name (nameID 1, Windows Unicode).
// Returns "" on failure.
static std::string TryGetFamilyName(const uint8_t* data, size_t size) {
    if (!data || size < 12) return "";
    auto u16 = [&](size_t off) -> unsigned {
        if (off + 1 >= size) return 0;
        return ((unsigned)data[off] << 8) | (unsigned)data[off + 1];
    };
    auto u32 = [&](size_t off) -> unsigned {
        if (off + 3 >= size) return 0;
        return ((unsigned)data[off] << 24) | ((unsigned)data[off+1] << 16) |
               ((unsigned)data[off+2] << 8) | (unsigned)data[off+3];
    };
    unsigned numTables = u16(4);
    size_t dir_off = 12;
    size_t name_off = 0, name_len = 0;
    for (unsigned i = 0; i < numTables; i++) {
        size_t e = dir_off + i * 16;
        if (e + 16 > size) break;
        if (data[e] == 'n' && data[e+1] == 'a' && data[e+2] == 'm' && data[e+3] == 'e') {
            name_off = u32(e + 8);
            name_len = u32(e + 12);
            break;
        }
    }
    // TTC: 'name' is inside font data at offset; GetFontOffsetForIndex handling:
    // if this is a TTC, the sfnt header is at font offset, but our data starts at 0.
    // Try to detect TTC and adjust by first font offset.
    if (name_off == 0 && size > 4 && data[0] == 't' && data[1] == 't' && data[2] == 'c' && data[3] == 'f') {
        int fo = stbtt_GetFontOffsetForIndex(const_cast<unsigned char*>(data), 0);
        if (fo > 0 && (size_t)fo + 12 < size) {
            size_t base = (size_t)fo;
            unsigned nt2 = ((unsigned)data[base+4] << 8) | data[base+5];
            for (unsigned i = 0; i < nt2; i++) {
                size_t e = base + 12 + i * 16;
                if (e + 16 > size) break;
                if (data[e]=='n'&&data[e+1]=='a'&&data[e+2]=='m'&&data[e+3]=='e') {
                    unsigned o = ((unsigned)data[e+8]<<24)|((unsigned)data[e+9]<<16)|((unsigned)data[e+10]<<8)|data[e+11];
                    unsigned l = ((unsigned)data[e+12]<<24)|((unsigned)data[e+13]<<16)|((unsigned)data[e+14]<<8)|data[e+15];
                    name_off = base + o;
                    name_len = l;
                    break;
                }
            }
        }
    }
    if (name_off == 0 || name_off + 6 > size) return "";
    unsigned count = u16(name_off + 2);
    unsigned storage_off = u16(name_off + 4);
    std::string best;
    for (unsigned i = 0; i < count; i++) {
        size_t r = name_off + 6 + i * 12;
        if (r + 12 > size) break;
        unsigned platform = u16(r), encoding = u16(r+2), lang = u16(r+4);
        unsigned nameID = u16(r+6), length = u16(r+8), offset = u16(r+10);
        if (nameID != 1 && nameID != 4) continue;
        size_t so = name_off + storage_off + offset;
        if (so + length > size) continue;
        bool win_unicode = (platform == 3 && (encoding == 1 || encoding == 0));
        bool mac_roman = (platform == 1 && encoding == 0);
        if (!win_unicode && !mac_roman) continue;
        // Prefer Windows + English (0x409) + nameID 1
        std::string s;
        if (win_unicode) {
            // UTF-16BE -> UTF-8 (BMP only)
            char tmp[512]; size_t tp = 0;
            for (unsigned k = 0; k + 1 < length && tp + 4 < sizeof(tmp); k += 2) {
                unsigned ch = ((unsigned)data[so+k] << 8) | data[so+k+1];
                if (ch < 0x80) tmp[tp++] = (char)ch;
                else if (ch < 0x800) { tmp[tp++]=(char)(0xC0|(ch>>6)); tmp[tp++]=(char)(0x80|(ch&0x3F)); }
                else { tmp[tp++]=(char)(0xE0|(ch>>12)); tmp[tp++]=(char)(0x80|((ch>>6)&0x3F)); tmp[tp++]=(char)(0x80|(ch&0x3F)); }
            }
            tmp[tp] = 0;
            s = tmp;
        } else {
            s.assign((const char*)(data + so), length);
        }
        if (s.empty()) continue;
        if (platform == 3 && lang == 0x409 && nameID == 1) return s;
        if (best.empty()) best = s;
    }
    return best;
}

Font::Font()
    : size_(0)
    , italic_(false)
    , weight_(400)
    , auto_fitting_(false)
    , disposed_(false)
    , font_data_(nullptr)
    , stb_fontinfo_(nullptr)
{
}

Font::~Font()
{
    Dispose();
}

bool Font::InstallFont(const char* path)
{
    if (!path || !path[0]) return false;
    if (!file_exists(path)) return false;
    // Validate as a loadable font. TTC collections are accepted when at
    // least one face initializes (each face is tried in order).
    std::vector<uint8_t> buf = LoadFileBytes(path);
    if (buf.empty()) return false;
    int nfaces = fonttbl::FaceCount(buf.data(), buf.size());
    if (nfaces <= 0) return false;
    bool any_ok = false;
    for (int fi = 0; fi < nfaces; fi++) {
        int fo = fonttbl::FaceOffset(buf.data(), buf.size(), fi);
        if (fo < 0) continue;
        stbtt_fontinfo info;
        if (stbtt_InitFont(&info, buf.data(), fo)) { any_ok = true; break; }
    }
    if (!any_ok) return false;
    // Register (avoid duplicates)
    for (auto& s : s_installed_fonts) {
        if (s == path) return true;  // already registered
    }
    s_installed_fonts.push_back(path);
    return true;
}

// A load candidate: font file + optional TTC face pre-selection.
// face_index < 0 means "select the face by request name at load time".
struct FontCandidate {
    std::string path;
    int face_index = -1;
};
static const int kNoFaceHint = -1;

// Candidate-list buffer limit (was inline 32 x 512 in Load).
static const int kMaxFontCandidates = 32;
static const int kMaxCandidatePath = 512;

// Push with path-only dedupe (first occurrence wins).
static void PushCandidate(std::vector<FontCandidate>& out, const char* path,
                          int face_index) {
    if (!path || !path[0]) return;
    char buf[kMaxCandidatePath];
    snprintf(buf, sizeof(buf), "%s", path);
    for (const auto& c : out) {
        if (c.path == buf) return;
    }
    if ((int)out.size() >= kMaxFontCandidates) return;
    out.push_back(FontCandidate{buf, face_index});
}

void Font::ResetLoadState(const char* fontname, int size, bool italic,
                          int weight, bool auto_fitting)
{
    // Clear previous font
    if (stb_fontinfo_) {
        delete static_cast<stbtt_fontinfo*>(stb_fontinfo_);
        stb_fontinfo_ = nullptr;
    }
    ttf_buffer_.clear();
    GlyphCache_PurgeFont(this);  // reload: cached textures belong to the old face
    glyph_cache_aa_.clear();
    glyph_cache_naa_.clear();
    font_data_ = nullptr;
    win_cell_ = 0;
    win_ascent_ = 0;

    fontname_ = (fontname ? fontname : "");
    size_ = size;
    italic_ = italic;
    // Normalize weight: clamp 0..1000, treat <=0 as 400
    if (weight <= 0) weight = 400;
    if (weight > 1000) weight = 1000;
    weight_ = weight;
    auto_fitting_ = auto_fitting;
}

// Japanese common-name aliases (UTF-8 source). Shared by the named and
// default candidate builders. |face| preselects the TTC face index
// (kNoFaceHint = select by request name at load time).
struct FontAlias { const char* name; const char* file; int face; };
static const FontAlias kFontAliases[] = {
    {"\xEF\xBC\xAD\xEF\xBC\xB3 \xE6\x98\x8E\xE6\x9C\x9D", "C:/Windows/Fonts/msmincho.ttc", kNoFaceHint}, // ＭＳ 明朝
    {"\xEF\xBC\xAD\xEF\xBC\xB3 \xEF\xBC\xB0\xE6\x98\x8E\xE6\x9C\x9D", "C:/Windows/Fonts/msmincho.ttc", kNoFaceHint}, // ＭＳ Ｐ明朝
    {"\xEF\xBC\xAD\xEF\xBC\xB3 \xE3\x82\xB4\xE3\x82\xB7\xE3\x83\x83\xE3\x82\xAF", "C:/Windows/Fonts/msgothic.ttc", kNoFaceHint}, // ＭＳ ゴシック
    {"\xEF\xBC\xAD\xEF\xBC\xB3 \xEF\xBC\xB0\xE3\x82\xB4\xE3\x82\xB7\xE3\x83\x83\xE3\x82\xAF", "C:/Windows/Fonts/msgothic.ttc", kNoFaceHint}, // ＭＳ Ｐゴシック
    {"MS \xE6\x98\x8E\xE6\x9C\x9D", "C:/Windows/Fonts/msmincho.ttc", 0},
    {"MS P\xE6\x98\x8E\xE6\x9C\x9D", "C:/Windows/Fonts/msmincho.ttc", 1},
    {"MS \xE3\x82\xB4\xE3\x82\xB7\xE3\x83\x83\xE3\x82\xAF", "C:/Windows/Fonts/msgothic.ttc", 0},
    {"MS P\xE3\x82\xB4\xE3\x82\xB7\xE3\x83\x83\xE3\x82\xAF", "C:/Windows/Fonts/msgothic.ttc", 2},
    {"MS Gothic", "C:/Windows/Fonts/msgothic.ttc", 0},
    {"MS UI Gothic", "C:/Windows/Fonts/msgothic.ttc", 1},
    {"MS PGothic", "C:/Windows/Fonts/msgothic.ttc", 2},
    {"MS Mincho", "C:/Windows/Fonts/msmincho.ttc", 0},
    {"MS PMincho", "C:/Windows/Fonts/msmincho.ttc", 1},
    {"\xE3\x83\xA1\xE3\x82\xA4\xE3\x83\xAA\xE3\x82\xAA", "C:/Windows/Fonts/meiryo.ttc", 0}, // メイリオ
    {"Meiryo", "C:/Windows/Fonts/meiryo.ttc", 0},
    {"Meiryo Italic", "C:/Windows/Fonts/meiryo.ttc", 1},
    {"Meiryo UI", "C:/Windows/Fonts/meiryo.ttc", 2},
    {"Meiryo UI Italic", "C:/Windows/Fonts/meiryo.ttc", 3},
    {"Meiryo UI Bold", "C:/Windows/Fonts/meiryob.ttc", 2},
    {"Meiryo UI Bold Italic", "C:/Windows/Fonts/meiryob.ttc", 3},
    {"Yu Gothic", "C:/Windows/Fonts/YuGothM.ttc", 0},
    {"\xE6\xB8\xB8\xE3\x82\xB4\xE3\x82\xB7\xE3\x83\x83\xE3\x82\xAF", "C:/Windows/Fonts/YuGothM.ttc", 0}, // 游ゴシック
    {"Yu Gothic Medium", "C:/Windows/Fonts/YuGothM.ttc", 0},
    {"Yu Gothic Regular", "C:/Windows/Fonts/YuGothR.ttc", 0},
    {"Yu Gothic Bold", "C:/Windows/Fonts/YuGothB.ttc", 0},
    {"Yu Gothic Light", "C:/Windows/Fonts/YuGothL.ttc", 0},
    {"Yu Gothic UI", "C:/Windows/Fonts/YuGothM.ttc", 1},
    {"Yu Gothic UI Regular", "C:/Windows/Fonts/YuGothM.ttc", 1},
    {"Yu Gothic UI Bold", "C:/Windows/Fonts/YuGothB.ttc", 1},
    {"Yu Gothic UI Semibold", "C:/Windows/Fonts/YuGothB.ttc", 2},
    {"Yu Gothic UI Semilight", "C:/Windows/Fonts/YuGothR.ttc", 1},
    {"Yu Gothic UI Light", "C:/Windows/Fonts/YuGothL.ttc", 1},
    {"Arial", "C:/Windows/Fonts/arial.ttf", kNoFaceHint},
    {"Times New Roman", "C:/Windows/Fonts/times.ttf", kNoFaceHint},
    {"Courier New", "C:/Windows/Fonts/cour.ttf", kNoFaceHint},
    {"Consolas", "C:/Windows/Fonts/consola.ttf", kNoFaceHint},
    {"Segoe UI", "C:/Windows/Fonts/segoeui.ttf", kNoFaceHint},
    {nullptr, nullptr, kNoFaceHint},
};

// Build only the name-resolved candidates for an explicit family request:
// installed-font matches (basename/stem/path plus internal TTC family
// names), direct paths, <name>.<ext> in the system font dir, alias-table
// hits, and a Windows Fonts-registry lookup. System fallbacks are
// intentionally excluded: when none of these load, Load() retries via the
// default list and reports FALLBACK.
static void CollectNameCandidates(const std::string& fn, int weight, bool italic,
                                  std::vector<FontCandidate>& out) {
    auto push_fmt = [&](const char* fmt, const char* arg) {
        if ((int)out.size() >= kMaxFontCandidates) return;
        char buf[kMaxCandidatePath];
        snprintf(buf, sizeof(buf), fmt, arg);
        PushCandidate(out, buf, kNoFaceHint);
    };

    // 1. Installed fonts (Font.install) resolved by name match
    bool looks_like_path = (fn.find('/') != std::string::npos ||
                            fn.find('\\') != std::string::npos ||
                            fn.find('.') != std::string::npos);
    if (looks_like_path && file_exists(fn.c_str())) {
        PushCandidate(out, fn.c_str(), kNoFaceHint);
    }
    // Match installed list by basename/stem/path, or by the family name
    // stored inside the file (covers TTC collections whose stem differs
    // from the family, e.g. YuGothB.ttc holding "Yu Gothic UI Bold").
    for (auto& ip : s_installed_fonts) {
        std::string b = basename_of(ip);
        std::string st = stem_of(ip);
        if (streq_ci(fn, b) || streq_ci(fn, st) || fn == ip) {
            PushCandidate(out, ip.c_str(), kNoFaceHint);
            continue;
        }
        std::vector<uint8_t> data = LoadFileBytes(ip.c_str());
        if (data.empty()) continue;
        int idx = fonttbl::FindBestFaceIndex(data.data(), data.size(), fn,
                                             weight, italic);
        if (idx >= 0) PushCandidate(out, ip.c_str(), idx);
    }

#ifdef _WIN32
    // Exact name with extensions
    push_fmt("C:/Windows/Fonts/%s.ttf", fn.c_str());
    push_fmt("C:/Windows/Fonts/%s.TTF", fn.c_str());
    push_fmt("C:/Windows/Fonts/%s.ttc", fn.c_str());
    push_fmt("C:/Windows/Fonts/%s.TTC", fn.c_str());
    push_fmt("C:/Windows/Fonts/%s.otf", fn.c_str());
    push_fmt("C:/Windows/Fonts/%s.OTF", fn.c_str());
    // Truncated alias (consolas -> consola)
    {
        char basename[256];
        strncpy(basename, fn.c_str(), sizeof(basename) - 1);
        basename[sizeof(basename) - 1] = '\0';
        int len = (int)strlen(basename);
        if (len > 3 && basename[len - 1] == 's') {
            basename[len - 1] = '\0';
            push_fmt("C:/Windows/Fonts/%s.ttf", basename);
            push_fmt("C:/Windows/Fonts/%s.ttc", basename);
        }
    }
    for (int i = 0; kFontAliases[i].name; i++) {
        if (fn == kFontAliases[i].name) {
            PushCandidate(out, kFontAliases[i].file, kFontAliases[i].face);
        }
    }
    // Windows Fonts-registry lookup for any other installed family
    // (e.g. "Segoe UI Semibold" without a hardcoded alias).
    {
        std::string reg_path;
        if (ResolveFontFamilyFile(fn, reg_path)) {
            PushCandidate(out, reg_path.c_str(), kNoFaceHint);
        }
    }
    // Direct path fallback
    PushCandidate(out, fn.c_str(), kNoFaceHint);
#else
    PushCandidate(out, fn.c_str(), kNoFaceHint);
#endif
}

// Locale-aware OS standard font, detected once per process (empty path when
// unavailable; the hardcoded lists below still apply).
static const SystemFontResult& SystemFontInfo() {
    static const SystemFontResult info = [] {
        SystemFontResult r;
        GetSystemDefaultFont(r);
        return r;
    }();
    return info;
}

// Build the ordered list of font file paths to try (installed fonts,
// OS-specific defaults/aliases, fallbacks).
// NOTE: an explicit family request resolves name-matched candidates only
// (CollectNameCandidates); system fallbacks are NOT appended here. When none
// of them load, Load() retries with the default list and reports FALLBACK.
static void CollectCandidates(const std::string& fn, bool use_default,
                              int weight, bool italic,
                              std::vector<FontCandidate>& out) {
    if (!use_default) {
        CollectNameCandidates(fn, weight, italic, out);
        return;
    }

    // Default: DXRuby parity — an installed font only adds a name-selectable
    // family (via CollectNameCandidates); it must NOT hijack the default
    // font or the unknown-name fallback. So installed fonts are intentionally
    // excluded here: Font.new(size) stays MS Pゴシック (Windows) even after
    // Font.install, exactly like GDI/D3DX resolving the hardcoded
    // "ＭＳ Ｐゴシック" despite privately installed fonts.
#ifdef _WIN32
    // DXRuby default face is "ＭＳ Ｐゴシック" (see font.c Font_initialize).
    // Prefer msgothic.ttc so the P-variant face is selected by name below.
    // The locale-aware OS font goes last: it is only a safety net when the
    // hardcoded files are missing, preserving the MS Pゴシック default.
    // Its TTC face index is preselected at detection time (e.g. YuGothM.ttc
    // face 1 for "Yu Gothic UI"), so the right face loads even though the
    // default match name is "MS PGothic".
    PushCandidate(out, "C:/Windows/Fonts/msgothic.ttc", kNoFaceHint);
    PushCandidate(out, "C:/Windows/Fonts/YuGothM.ttc", kNoFaceHint);
    PushCandidate(out, "C:/Windows/Fonts/meiryo.ttc", kNoFaceHint);
    PushCandidate(out, "C:/Windows/Fonts/segoeui.ttf", kNoFaceHint);
    PushCandidate(out, "C:/Windows/Fonts/arial.ttf", kNoFaceHint);
    PushCandidate(out, "C:/Windows/Fonts/times.ttf", kNoFaceHint);
    PushCandidate(out, "C:/Windows/Fonts/cour.ttf", kNoFaceHint);
    if (!SystemFontInfo().path_utf8.empty()) {
        PushCandidate(out, SystemFontInfo().path_utf8.c_str(),
                      SystemFontInfo().face_index);
    }
#else
    // No single hardcoded default exists here, so the locale-aware OS font
    // (CoreText/fontconfig match for the current language) goes first:
    // on JP systems this avoids tofu from Latin-only fonts like Helvetica.
    if (!SystemFontInfo().path_utf8.empty()) {
        PushCandidate(out, SystemFontInfo().path_utf8.c_str(),
                      SystemFontInfo().face_index);
    }
    PushCandidate(out, "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", kNoFaceHint);
    PushCandidate(out, "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf", kNoFaceHint);
    PushCandidate(out, "/System/Library/Fonts/Helvetica.ttc", kNoFaceHint);
    PushCandidate(out, "/Library/Fonts/Arial.ttf", kNoFaceHint);
#endif
}

int Font::Load(const char* fontname, int size, bool italic, int weight, bool auto_fitting)
{
    if (disposed_) return LOAD_FAILED;
    if (size <= 0 || size > 512) return LOAD_FAILED;

    ResetLoadState(fontname, size, italic, weight, auto_fitting);

    bool use_default = (fontname == nullptr || fontname[0] == '\0');
    std::string fn = fontname ? fontname : "";

    // Build list of candidate paths to try
    std::vector<FontCandidate> candidates;
    CollectCandidates(fn, use_default, weight_, italic_, candidates);

    // Try loading each candidate
    std::string used_path;
    int used_offset = 0;
    for (auto& c : candidates) {
        if (TryLoadCandidate(c.path.c_str(), fn, use_default, c.face_index,
                             &used_offset)) {
            used_path = c.path;
            break;
        }
    }

    if (!used_path.empty()) {
        InitFromLoadedData(used_path, used_offset);
        return LOAD_OK;
    }

    if (use_default) return LOAD_FAILED;

    // Requested family not found anywhere by name: fall back to the default
    // font (DirectWrite parity), i.e. the same resolution as an empty name.
    // The caller (Ruby layer) warns about the substitution.
    ResetLoadState(fontname, size, italic, weight, auto_fitting);
    std::vector<FontCandidate> def_candidates;
    CollectCandidates(fn, true, weight_, italic_, def_candidates);
    for (auto& c : def_candidates) {
        if (TryLoadCandidate(c.path.c_str(), fn, true, c.face_index,
                             &used_offset)) {
            used_path = c.path;
            break;
        }
    }

    if (used_path.empty()) return LOAD_FAILED;

    InitFromLoadedData(used_path, used_offset);
    return LOAD_FALLBACK;
}

// Try a single candidate path: read the file, select the TTC face matching
// the request, and init stb_truetype. True on success (buffer kept).
bool Font::TryLoadCandidate(const char* path, const std::string& request,
                            bool use_default, int face_hint, int* out_offset) {
    std::vector<uint8_t> data = LoadFileBytes(path);
    if (data.empty()) { ttf_buffer_.clear(); return false; }
    ttf_buffer_.swap(data);
    int nfaces = fonttbl::FaceCount(ttf_buffer_.data(), ttf_buffer_.size());
    if (nfaces <= 0) { ttf_buffer_.clear(); return false; }

    // A direct file-path request names the file, not a family, so name
    // matching is bypassed (face 0 unless a hint was given).
    bool is_path_request = (request == path);

    // Select face: for TTC collections, match the requested family name
    // (e.g. "MS Pゴシック" -> "MS PGothic" face instead of index 0).
    // The DXRuby default (empty name) is "ＭＳ Ｐゴシック", so match the
    // P-variant face for it as well.
    int font_offset = -1;
    if (face_hint >= 0 && face_hint < nfaces) {
        font_offset = fonttbl::FaceOffset(ttf_buffer_.data(),
                                          ttf_buffer_.size(), face_hint);
    }
    if (font_offset < 0) {
        if (is_path_request) {
            font_offset = fonttbl::FaceOffset(ttf_buffer_.data(),
                                              ttf_buffer_.size(), 0);
            if (font_offset < 0) { ttf_buffer_.clear(); return false; }
        } else {
            std::string match_name = use_default ? "MS PGothic" : request;
            int idx = fonttbl::FindBestFaceIndex(ttf_buffer_.data(),
                                                 ttf_buffer_.size(),
                                                 match_name, weight_, italic_);
            if (idx < 0) {
                // No face matches the request: for the default list keep the
                // historical index-0 fallback; for an explicit family the
                // candidate is rejected so the next one is tried (Load()
                // eventually falls back to the default font with a warning).
                if (!use_default) { ttf_buffer_.clear(); return false; }
                font_offset = fonttbl::FaceOffset(ttf_buffer_.data(),
                                                  ttf_buffer_.size(), 0);
                if (font_offset < 0) { ttf_buffer_.clear(); return false; }
            } else {
                font_offset = fonttbl::FaceOffset(ttf_buffer_.data(),
                                                  ttf_buffer_.size(), idx);
                if (font_offset < 0) { ttf_buffer_.clear(); return false; }
            }
        }
    }
    stbtt_fontinfo* info = new stbtt_fontinfo();
    if (!stbtt_InitFont(info, ttf_buffer_.data(), font_offset)) {
        // Index-0 retry only for default loads (which must load something);
        // explicit requests move on to the next candidate.
        if (use_default && font_offset != 0) {
            int off0 = fonttbl::FaceOffset(ttf_buffer_.data(),
                                           ttf_buffer_.size(), 0);
            if (off0 >= 0 && stbtt_InitFont(info, ttf_buffer_.data(), off0)) {
                font_offset = off0;
            } else { delete info; ttf_buffer_.clear(); return false; }
        } else { delete info; ttf_buffer_.clear(); return false; }
    }
    stb_fontinfo_ = info;
    font_data_ = ttf_buffer_.data();
    *out_offset = font_offset;
    return true;
}

void Font::InitFromLoadedData(const std::string& used_path, int used_offset) {
    loaded_path_ = used_path;
    // Actual name: prefer TTF family name of the selected face, fallback to file stem
    std::string fam = fonttbl::FaceFamilyName(ttf_buffer_.data(), ttf_buffer_.size(), used_offset);
    if (fam.empty()) fam = TryGetFamilyName(ttf_buffer_.data(), ttf_buffer_.size());
    if (!fam.empty()) actual_name_ = fam;
    else actual_name_ = stem_of(used_path);
    // OS/2 usWin metrics of the selected face (GDI cell-height reference)
    win_cell_ = 0;
    win_ascent_ = 0;
    {
        const uint8_t* data = ttf_buffer_.data();
        size_t size = ttf_buffer_.size();
        auto u16 = [&](size_t off) -> unsigned {
            if (off + 1 >= size) return 0;
            return ((unsigned)data[off] << 8) | (unsigned)data[off + 1];
        };
        auto u32 = [&](size_t off) -> unsigned {
            if (off + 3 >= size) return 0;
            return ((unsigned)data[off] << 24) | ((unsigned)data[off+1] << 16) |
                   ((unsigned)data[off+2] << 8) | (unsigned)data[off+3];
        };
        if (used_offset >= 0 && (size_t)used_offset + 12 <= size) {
            unsigned numTables = u16((size_t)used_offset + 4);
            for (unsigned ti = 0; ti < numTables && ti < 64; ti++) {
                size_t e = (size_t)used_offset + 12 + ti * 16;
                if (e + 16 > size) break;
                if (data[e]=='O' && data[e+1]=='S' && data[e+2]=='/' && data[e+3]=='2') {
                    size_t to = u32(e + 8);
                    unsigned tlen = u32(e + 12);
                    if (to + 78 <= size && tlen >= 78) {
                        int wa = (int)u16(to + 74);
                        int wd = (int)u16(to + 76);
                        if (wa > 0 && wd >= 0 && wa + wd > 0) {
                            win_cell_ = wa + wd;
                            win_ascent_ = wa;
                        }
                    }
                    break;
                }
            }
        }
    }
}

float Font::GetScale() const {
    if (!stb_fontinfo_ || disposed_) return 0.0f;
    stbtt_fontinfo* info = static_cast<stbtt_fontinfo*>(stb_fontinfo_);
    if (auto_fitting_) {
        return stbtt_ScaleForPixelHeight(info, (float)size_);
    } else {
        // DXRuby (GDI/D3DX) creates fonts with positive lfHeight (= cell height,
        // i.e. TEXTMETRIC tmHeight which excludes the external leading).
        // GDI derives this cell from OS/2 usWinAscent+usWinDescent; use it
        // when available, otherwise hhea ascent-descent (no external leading).
        int ascent = 0, descent = 0, line_gap = 0;
        stbtt_GetFontVMetrics(info, &ascent, &descent, &line_gap);
        int cell = (win_cell_ > 0) ? win_cell_ : (ascent - descent);
        if (cell <= 0) return stbtt_ScaleForPixelHeight(info, (float)size_);
        return (float)size_ / (float)cell;
    }
}

// Get the scaled ascender for this font (pixels above baseline)
int Font::GetAscender() const {
    if (!stb_fontinfo_ || disposed_) return 0;
    stbtt_fontinfo* info = static_cast<stbtt_fontinfo*>(stb_fontinfo_);
    int ascent = 0, descent = 0, line_gap = 0;
    stbtt_GetFontVMetrics(info, &ascent, &descent, &line_gap);
    // GDI derives tmAscent from OS/2 usWinAscent; prefer it when available.
    int asc_top = (win_ascent_ > 0) ? win_ascent_ : ascent;
    float scale = GetScale();
    return (int)(asc_top * scale + 0.5f);
}

int Font::GetDescent() const {
    if (!stb_fontinfo_ || disposed_) return 0;
    stbtt_fontinfo* info = static_cast<stbtt_fontinfo*>(stb_fontinfo_);
    int ascent = 0, descent = 0, line_gap = 0;
    stbtt_GetFontVMetrics(info, &ascent, &descent, &line_gap);
    float scale = GetScale();
    return (int)(-descent * scale + 0.5f);
}

int Font::GetLineGap() const {
    if (!stb_fontinfo_ || disposed_) return 0;
    stbtt_fontinfo* info = static_cast<stbtt_fontinfo*>(stb_fontinfo_);
    int ascent = 0, descent = 0, line_gap = 0;
    stbtt_GetFontVMetrics(info, &ascent, &descent, &line_gap);
    float scale = GetScale();
    return (int)(line_gap * scale + 0.5f);
}

void Font::Dispose()
{
    if (disposed_) return;
    // The renderer's glyph texture cache is keyed by this pointer.
    GlyphCache_PurgeFont(this);
    glyph_cache_aa_.clear();
    glyph_cache_naa_.clear();
    if (stb_fontinfo_) {
        delete static_cast<stbtt_fontinfo*>(stb_fontinfo_);
        stb_fontinfo_ = nullptr;
    }
    ttf_buffer_.clear();
    font_data_ = nullptr;
    disposed_ = true;
}

// Helper: decode one UTF-8 codepoint, return number of bytes consumed
static int utf8_decode(const char* text, uint32_t* out_codepoint)
{
    const uint8_t* p = reinterpret_cast<const uint8_t*>(text);
    uint32_t cp = 0;
    int bytes = 0;
    if (p[0] == 0) { *out_codepoint = 0; return 0; }
    if ((p[0] & 0x80) == 0x00) { cp = p[0]; bytes = 1; }
    else if ((p[0] & 0xE0) == 0xC0) { cp = (p[0] & 0x1F) << 6; cp |= (p[1] & 0x3F); bytes = 2; }
    else if ((p[0] & 0xF0) == 0xE0) { cp = (p[0] & 0x0F) << 12; cp |= (p[1] & 0x3F) << 6; cp |= (p[2] & 0x3F); bytes = 3; }
    else if ((p[0] & 0xF8) == 0xF0) { cp = (p[0] & 0x07) << 18; cp |= (p[1] & 0x3F) << 12; cp |= (p[2] & 0x3F) << 6; cp |= (p[3] & 0x3F); bytes = 4; }
    else { cp = p[0]; bytes = 1; }
    *out_codepoint = cp;
    return bytes;
}

bool Font::GetInfoForFirstChar(const char* text_utf8, int out_vals[7]) const {
    if (disposed_ || !stb_fontinfo_ || !text_utf8 || !text_utf8[0]) return false;
    const char* p = text_utf8;
    uint32_t cp = 0;
    int b0 = utf8_decode(p, &cp);
    if (b0 == 0 || cp == 0) return false;
    // Skip leading newlines (DXRuby get_width ignores them; info uses first glyph)
    while (cp == '\r' || cp == '\n') {
        p += b0;
        b0 = utf8_decode(p, &cp);
        if (b0 == 0 || cp == 0) return false;
    }
    stbtt_fontinfo* info = static_cast<stbtt_fontinfo*>(stb_fontinfo_);
    float scale = GetScale();
    int advance = 0, lsb = 0;
    stbtt_GetCodepointHMetrics(info, (int)cp, &advance, &lsb);
    int x0 = 0, y0 = 0, x1 = 0, y1 = 0;
    stbtt_GetCodepointBitmapBox(info, (int)cp, scale, scale, &x0, &y0, &x1, &y1);
    int ascent = 0, descent = 0, line_gap = 0;
    stbtt_GetFontVMetrics(info, &ascent, &descent, &line_gap);
    out_vals[0] = x1 - x0;                    // gm_blackbox_x
    out_vals[1] = y1 - y0;                    // gm_blackbox_y
    out_vals[2] = (int)(advance * scale);     // gm_cellinc_x
    out_vals[3] = x0;                         // gmpt_glyphorigin_x
    out_vals[4] = -y0;                        // gmpt_glyphorigin_y (baseline -> top)
    int asc_top = (win_ascent_ > 0) ? win_ascent_ : ascent;
    out_vals[5] = (int)(asc_top * scale + 0.5f);  // tm_ascent
    out_vals[6] = (int)(-descent * scale + 0.5f); // tm_descent
    return true;
}

const Font::GlyphInfo* Font::GetGlyph(uint32_t codepoint, bool aa)
{
    if (disposed_ || !stb_fontinfo_) return nullptr;
    auto& cache = aa ? glyph_cache_aa_ : glyph_cache_naa_;
    auto it = cache.find(codepoint);
    if (it != cache.end()) return &it->second;

    stbtt_fontinfo* info = static_cast<stbtt_fontinfo*>(stb_fontinfo_);
    float scale = GetScale();

    GlyphInfo glyph;
    if (aa) {
        int x0, y0, x1, y1;
        stbtt_GetCodepointBitmapBox(info, (int)codepoint, scale, scale, &x0, &y0, &x1, &y1);
        glyph.width = x1 - x0;
        glyph.height = y1 - y0;
        glyph.offset_x = x0;
        glyph.offset_y = y0;
        if (glyph.width > 0 && glyph.height > 0) {
            glyph.bitmap.resize((size_t)glyph.width * glyph.height, 0);
            stbtt_MakeCodepointBitmap(info, glyph.bitmap.data(),
                                      glyph.width, glyph.height, glyph.width,
                                      scale, scale, (int)codepoint);
        }
    } else {
        int x0, y0, x1, y1;
        stbtt_GetCodepointBitmapBox(info, (int)codepoint, scale, scale, &x0, &y0, &x1, &y1);
        glyph.width = x1 - x0;
        glyph.height = y1 - y0;
        glyph.offset_x = x0;
        glyph.offset_y = y0;
        if (glyph.width > 0 && glyph.height > 0) {
            glyph.bitmap.resize((size_t)glyph.width * glyph.height, 0);
            std::vector<uint8_t> aa_bitmap((size_t)glyph.width * glyph.height, 0);
            stbtt_MakeCodepointBitmap(info, aa_bitmap.data(),
                                      glyph.width, glyph.height, glyph.width,
                                      scale, scale, (int)codepoint);
            for (int i = 0; i < glyph.width * glyph.height; i++)
                glyph.bitmap[(size_t)i] = aa_bitmap[(size_t)i] >= 128 ? 255 : 0;
        }
    }

    // Fake bold: dilate by 1px when weight >= 700
    if (weight_ >= 700 && glyph.width > 0 && glyph.height > 0) {
        int w = glyph.width, h = glyph.height;
        std::vector<uint8_t> src = glyph.bitmap;
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                uint8_t m = src[(size_t)y * w + x];
                if (x + 1 < w) { uint8_t n = src[(size_t)y * w + x + 1]; if (n > m) m = n; }
                if (m > glyph.bitmap[(size_t)y * w + x]) glyph.bitmap[(size_t)y * w + x] = m;
            }
        }
    }

    // Fake italic: shear bitmap (slant 0.2)
    if (italic_ && glyph.width > 0 && glyph.height > 0) {
        const float slant = 0.2f;
        int w = glyph.width, h = glyph.height;
        int extra = (int)(h * slant + 0.5f);
        int nw = w + extra;
        std::vector<uint8_t> sheared((size_t)nw * h, 0);
        for (int y = 0; y < h; y++) {
            int shift = (int)((h - 1 - y) * slant + 0.5f);
            for (int x = 0; x < w; x++) {
                uint8_t v = glyph.bitmap[(size_t)y * w + x];
                if (v) {
                    int dx = x + shift;
                    uint8_t& d = sheared[(size_t)y * nw + dx];
                    if (v > d) d = v;
                }
            }
        }
        glyph.bitmap.swap(sheared);
        glyph.width = nw;
        // offset stays (top row unshifted at right side); advance unchanged
    }

    int advance, lsb;
    stbtt_GetCodepointHMetrics(info, (int)codepoint, &advance, &lsb);
    glyph.advance_x = (int)(advance * scale);
    if (weight_ >= 700) glyph.advance_x += 1;

    auto result = cache.emplace(codepoint, std::move(glyph));
    return &result.first->second;
}

int Font::GetWidth(const char* text) const
{
    if (disposed_ || !stb_fontinfo_ || !text) return 0;
    stbtt_fontinfo* info = static_cast<stbtt_fontinfo*>(stb_fontinfo_);
    float scale = GetScale();
    int total_width = 0;
    uint32_t prev_codepoint = 0;
    int extra_bold = (weight_ >= 700) ? 1 : 0;
    for (const char* p = text; *p != '\0'; p++) {
        uint32_t codepoint = (uint8_t)*p;
        if (codepoint == '\r' || codepoint == '\n') continue;
        int advance, lsb;
        stbtt_GetCodepointHMetrics(info, (int)codepoint, &advance, &lsb);
        total_width += (int)(advance * scale) + extra_bold;
        if (prev_codepoint != 0) {
            int kern = stbtt_GetCodepointKernAdvance(info, (int)prev_codepoint, (int)codepoint);
            total_width += (int)(kern * scale);
        }
        prev_codepoint = codepoint;
    }
    return total_width;
}

int Font::GetWidthUTF8(const char* text) const
{
    if (disposed_ || !stb_fontinfo_ || !text) return 0;
    stbtt_fontinfo* info = static_cast<stbtt_fontinfo*>(stb_fontinfo_);
    float scale = GetScale();
    int total_width = 0;
    uint32_t prev_codepoint = 0;
    int extra_bold = (weight_ >= 700) ? 1 : 0;
    const char* p = text;
    while (*p != '\0') {
        uint32_t codepoint;
        int bytes = utf8_decode(p, &codepoint);
        if (bytes == 0) break;
        p += bytes;
        if (codepoint == '\r' || codepoint == '\n') continue;
        int advance, lsb;
        stbtt_GetCodepointHMetrics(info, (int)codepoint, &advance, &lsb);
        total_width += (int)(advance * scale) + extra_bold;
        if (prev_codepoint != 0) {
            int kern = stbtt_GetCodepointKernAdvance(info, (int)prev_codepoint, (int)codepoint);
            total_width += (int)(kern * scale);
        }
        prev_codepoint = codepoint;
    }
    return total_width;
}

} // namespace dxruby
