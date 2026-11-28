// font_tables.h - shared TrueType / TrueType Collection name-table helpers.
//
// Used by font.cpp (candidate selection, actual-name lookup) and
// system_font.cpp (system-font file + face-index resolution) so both sides
// agree on how a TTC face is identified. Header-only, dependency-free
// (no stb_truetype needed): only the sfnt / TTC headers and the 'name' and
// 'OS/2' tables are parsed.
//
// Face selection policy (FindBestFaceIndex):
//   1. Gate: the face family must match the request (exact normalized match,
//      full-name match, or the MS Gothic/Mincho P-variant-aware base match).
//   2. Score: exact family > exact full name > base heuristic; then weight
//      proximity (OS/2 usWeightClass, name-derived fallback) and italic
//      agreement. The highest score wins; ties go to the lower face index.
// Returns -1 when no face matches.

#ifndef DXRUBY_GL_FONT_TABLES_H_
#define DXRUBY_GL_FONT_TABLES_H_

#include <cstdint>
#include <string>

namespace dxruby {
namespace fonttbl {

inline unsigned U16(const uint8_t* data, size_t size, size_t off) {
    if (off + 1 >= size) return 0;
    return ((unsigned)data[off] << 8) | (unsigned)data[off + 1];
}

inline unsigned U32(const uint8_t* data, size_t size, size_t off) {
    if (off + 3 >= size) return 0;
    return ((unsigned)data[off] << 24) | ((unsigned)data[off + 1] << 16) |
           ((unsigned)data[off + 2] << 8) | (unsigned)data[off + 3];
}

inline bool IsTtc(const uint8_t* data, size_t size) {
    return data && size >= 4 && data[0] == 't' && data[1] == 't' &&
           data[2] == 'c' && data[3] == 'f';
}

// Number of faces in the file (1 for a single sfnt, N for a TTC, 0 if
// the header is not recognized).
inline int FaceCount(const uint8_t* data, size_t size) {
    if (!data || size < 12) return 0;
    if (IsTtc(data, size)) {
        unsigned n = U32(data, size, 8);
        if (n == 0 || n > 256) return 0;
        if (12 + (size_t)n * 4 > size) return 0;
        return (int)n;
    }
    // Single-sfnt versions: 1.0, OTTO (CFF), 'true', 'typ1'.
    bool sfnt = (data[0] == 0x00 && data[1] == 0x01 && data[2] == 0x00 && data[3] == 0x00) ||
                (data[0] == 'O' && data[1] == 'T' && data[2] == 'T' && data[3] == 'O') ||
                (data[0] == 't' && data[1] == 'r' && data[2] == 'u' && data[3] == 'e') ||
                (data[0] == 't' && data[1] == 'y' && data[2] == 'p' && data[3] == '1');
    return sfnt ? 1 : 0;
}

// File offset of the sfnt header for face |index| (-1 on error).
// Table offsets inside a TTC face are absolute file offsets.
inline int FaceOffset(const uint8_t* data, size_t size, int index) {
    if (!data || index < 0) return -1;
    if (IsTtc(data, size)) {
        int n = FaceCount(data, size);
        if (index >= n) return -1;
        unsigned off = U32(data, size, 12 + (size_t)index * 4);
        if (off == 0 || (size_t)off + 12 > size) return -1;
        return (int)off;
    }
    if (index == 0 && size >= 12) return 0;
    return -1;
}

// Offset of |tag| ('name', 'OS/2', ...) within the face at |face_off|.
// Returns 0 when the table is absent (|out_len| receives the table length).
inline size_t FaceTableOffset(const uint8_t* data, size_t size, int face_off,
                              char t0, char t1, char t2, char t3, unsigned* out_len) {
    if (out_len) *out_len = 0;
    if (!data || face_off < 0 || (size_t)face_off + 12 > size) return 0;
    unsigned num_tables = U16(data, size, (size_t)face_off + 4);
    if (num_tables == 0 || num_tables > 64) return 0;
    for (unsigned i = 0; i < num_tables; i++) {
        size_t e = (size_t)face_off + 12 + i * 16;
        if (e + 16 > size) break;
        if (data[e] == (uint8_t)t0 && data[e + 1] == (uint8_t)t1 &&
            data[e + 2] == (uint8_t)t2 && data[e + 3] == (uint8_t)t3) {
            unsigned off = U32(data, size, e + 8);
            unsigned len = U32(data, size, e + 12);
            if (off == 0 || (size_t)off + len > size) return 0;
            if (out_len) *out_len = len;
            return off;
        }
    }
    return 0;
}

// Read one 'name'-table string (UTF-8). |want_id| is the preferred nameID;
// |alt_id| (<0 = none) is accepted as a fallback (first accepted record wins
// unless an exact-preference record below matches).
inline std::string FaceName(const uint8_t* data, size_t size, int face_off,
                            int want_id, int alt_id) {
    unsigned name_len = 0;
    size_t name_off = FaceTableOffset(data, size, face_off, 'n', 'a', 'm', 'e', &name_len);
    if (name_off == 0 || name_off + 6 > size) return "";
    unsigned count = U16(data, size, name_off + 2);
    unsigned storage_off = U16(data, size, name_off + 4);
    std::string best;
    for (unsigned i = 0; i < count && i < 256; i++) {
        size_t r = name_off + 6 + i * 12;
        if (r + 12 > size) break;
        unsigned platform = U16(data, size, r);
        unsigned encoding = U16(data, size, r + 2);
        unsigned lang = U16(data, size, r + 4);
        unsigned name_id = U16(data, size, r + 6);
        unsigned length = U16(data, size, r + 8);
        unsigned offset = U16(data, size, r + 10);
        if ((int)name_id != want_id && (int)name_id != alt_id) continue;
        size_t so = name_off + storage_off + offset;
        if (so + length > size) continue;
        bool win_unicode = (platform == 3 && (encoding == 1 || encoding == 0));
        bool mac_roman = (platform == 1 && encoding == 0);
        if (!win_unicode && !mac_roman) continue;
        std::string s;
        if (win_unicode) {
            // UTF-16BE -> UTF-8 (BMP only; matches historical behavior).
            char tmp[512];
            size_t tp = 0;
            for (unsigned k = 0; k + 1 < length && tp + 4 < sizeof(tmp); k += 2) {
                unsigned ch = ((unsigned)data[so + k] << 8) | data[so + k + 1];
                if (ch < 0x80) tmp[tp++] = (char)ch;
                else if (ch < 0x800) {
                    tmp[tp++] = (char)(0xC0 | (ch >> 6));
                    tmp[tp++] = (char)(0x80 | (ch & 0x3F));
                } else {
                    tmp[tp++] = (char)(0xE0 | (ch >> 12));
                    tmp[tp++] = (char)(0x80 | ((ch >> 6) & 0x3F));
                    tmp[tp++] = (char)(0x80 | (ch & 0x3F));
                }
            }
            tmp[tp] = 0;
            s = tmp;
        } else {
            s.assign((const char*)(data + so), length);
        }
        if (s.empty()) continue;
        // Prefer Windows + en-US + preferred ID (immediate return).
        if (platform == 3 && lang == 0x409 && (int)name_id == want_id) return s;
        if (best.empty()) best = s;
    }
    return best;
}

inline std::string FaceFamilyName(const uint8_t* data, size_t size, int face_off) {
    return FaceName(data, size, face_off, /*want_id=*/1, /*alt_id=*/4);
}

inline std::string FaceFullName(const uint8_t* data, size_t size, int face_off) {
    return FaceName(data, size, face_off, /*want_id=*/4, /*alt_id=*/1);
}

inline std::string FaceSubfamilyName(const uint8_t* data, size_t size, int face_off) {
    return FaceName(data, size, face_off, /*want_id=*/2, /*alt_id=*/-1);
}

// OS/2 usWeightClass (100..900), or 0 when unavailable.
inline int FaceWeightClass(const uint8_t* data, size_t size, int face_off) {
    unsigned os2_len = 0;
    size_t os2_off = FaceTableOffset(data, size, face_off, 'O', 'S', '/', '2', &os2_len);
    if (os2_off == 0 || os2_len < 6 || os2_off + 6 > size) return 0;
    int w = (int)U16(data, size, os2_off + 4);
    return (w >= 100 && w <= 900) ? w : 0;
}

inline bool ContainsCi(const std::string& haystack, const char* needle) {
    if (!needle || !needle[0]) return false;
    std::string h = haystack, n = needle;
    for (char& c : h) if (c >= 'A' && c <= 'Z') c += 32;
    for (char& c : n) if (c >= 'A' && c <= 'Z') c += 32;
    return h.find(n) != std::string::npos;
}

// Weight guess from subfamily/full/family names (100..900, 0 = unknown).
inline int WeightFromName(const std::string& sub, const std::string& full,
                          const std::string& family) {
    const char* keys[][2] = {
        {"semilight", nullptr},  // ~350, checked before "light"
        {"extralight", nullptr}, {"ultralight", nullptr},
        {"thin", nullptr},
        {"light", nullptr},
        {"medium", nullptr},
        {"semibold", nullptr}, {"demibold", nullptr},
        {"extrabold", nullptr}, {"ultrabold", nullptr},
        {"bold", nullptr},
        {"black", nullptr}, {"heavy", nullptr},
        {"regular", nullptr}, {"normal", nullptr}, {"roman", nullptr},
        {nullptr, nullptr},
    };
    const int vals[] = {350, 200, 200, 100, 300, 500, 600, 600, 800, 800, 700, 900, 900, 400, 400, 400};
    for (const std::string& s : {sub, full, family}) {
        for (int i = 0; keys[i][0]; i++) {
            if (ContainsCi(s, keys[i][0])) return vals[i];
        }
    }
    return 0;
}

// Italic detection: OS/2 fsSelection bit 0, else subfamily/full name.
inline bool FaceIsItalic(const uint8_t* data, size_t size, int face_off) {
    unsigned os2_len = 0;
    size_t os2_off = FaceTableOffset(data, size, face_off, 'O', 'S', '/', '2', &os2_len);
    if (os2_off != 0 && os2_len >= 64 && os2_off + 64 <= size) {
        if ((U16(data, size, os2_off + 62) & 0x01) != 0) return true;
    }
    std::string sub = FaceSubfamilyName(data, size, face_off);
    std::string full = FaceFullName(data, size, face_off);
    return ContainsCi(sub, "italic") || ContainsCi(sub, "oblique") ||
           ContainsCi(full, "italic") || ContainsCi(full, "oblique");
}

// Normalize a font name for comparison: full-width ASCII -> half-width,
// uppercase, remove spaces (half- and full-width).
inline std::string NormalizeFontName(const std::string& s) {
    std::string out;
    for (size_t i = 0; i < s.size();) {
        unsigned char c = (unsigned char)s[i];
        uint32_t cp = 0;
        size_t n = 1;
        if ((c & 0x80) == 0) { cp = c; n = 1; }
        else if ((c & 0xE0) == 0xC0 && i + 1 < s.size()) {
            cp = ((c & 0x1F) << 6) | (((unsigned char)s[i + 1]) & 0x3F);
            n = 2;
        } else if ((c & 0xF0) == 0xE0 && i + 2 < s.size()) {
            cp = ((c & 0x0F) << 12) | ((((unsigned char)s[i + 1]) & 0x3F) << 6) |
                 (((unsigned char)s[i + 2]) & 0x3F);
            n = 3;
        } else { i++; continue; }
        if (cp == 0x20 || cp == 0x3000) { i += n; continue; }  // spaces
        if (cp >= 0xFF01 && cp <= 0xFF5E) cp -= 0xFEE0;        // full-width ASCII
        if (cp >= 'a' && cp <= 'z') cp -= 32;
        if (cp < 0x80) out += (char)cp;
        else {
            // Keep non-ASCII (e.g. Japanese) as UTF-8.
            if (cp < 0x800) {
                out += (char)(0xC0 | (cp >> 6));
                out += (char)(0x80 | (cp & 0x3F));
            } else {
                out += (char)(0xE0 | (cp >> 12));
                out += (char)(0x80 | ((cp >> 6) & 0x3F));
                out += (char)(0x80 | (cp & 0x3F));
            }
        }
        i += n;
    }
    return out;
}

// Whether a TTC face matches the requested name. Handles the MS Gothic/Mincho
// P-variant distinction (e.g. "MS Pゴシック" matches "MS PGothic" only, not
// "MS Gothic").
inline bool FaceMatchesRequest(const std::string& family, const std::string& request) {
    std::string fn = NormalizeFontName(family);
    std::string rn = NormalizeFontName(request);
    if (fn.empty() || rn.empty()) return false;
    if (fn == rn) return true;
    auto has_p_variant = [](const std::string& s, const char* base_ascii,
                            const char* base_jp) {
        return s.find(std::string("P") + base_ascii) != std::string::npos ||
               s.find(std::string("P") + base_jp) != std::string::npos;
    };
    auto has_base = [](const std::string& s, const char* base_ascii,
                       const char* base_jp) {
        return s.find(base_ascii) != std::string::npos ||
               s.find(base_jp) != std::string::npos;
    };
    const char* bases[][2] = {{"GOTHIC", "ゴシック"}, {"MINCHO", "明朝"}, {nullptr, nullptr}};
    for (int i = 0; bases[i][0]; i++) {
        if (has_base(rn, bases[i][0], bases[i][1]) &&
            has_base(fn, bases[i][0], bases[i][1])) {
            // Same base family: P-variant-ness must agree.
            return has_p_variant(rn, bases[i][0], bases[i][1]) ==
                   has_p_variant(fn, bases[i][0], bases[i][1]);
        }
    }
    return false;
}

// Best face index for (|request|, |weight|, |italic|) in the loaded file.
// |weight| follows the Font convention (<=0 means 400). Returns the face
// index, or -1 when no face matches. |out_score| (optional) receives the
// winning score for cross-file comparison.
inline int FindBestFaceIndex(const uint8_t* data, size_t size,
                             const std::string& request, int weight, bool italic,
                             int* out_score = nullptr) {
    if (out_score) *out_score = -1;
    if (!data || request.empty()) return -1;
    int req_w = (weight <= 0) ? 400 : weight;
    if (req_w < 1) req_w = 1;
    if (req_w > 1000) req_w = 1000;
    int n = FaceCount(data, size);
    if (n <= 0) return -1;
    std::string rn = NormalizeFontName(request);
    int best = -1;
    int best_score = -1000000;
    for (int fi = 0; fi < n; fi++) {
        int off = FaceOffset(data, size, fi);
        if (off < 0) continue;
        std::string fam = FaceFamilyName(data, size, off);
        std::string full = FaceFullName(data, size, off);
        if (fam.empty() && full.empty()) continue;
        bool exact_fam = !fam.empty() && NormalizeFontName(fam) == rn;
        bool exact_full = !full.empty() && NormalizeFontName(full) == rn;
        if (!exact_fam && !exact_full) {
            if (fam.empty() || !FaceMatchesRequest(fam, request)) continue;
        }
        int score = exact_fam ? 1000 : (exact_full ? 800 : 100);
        int w = FaceWeightClass(data, size, off);
        if (w <= 0) {
            w = WeightFromName(FaceSubfamilyName(data, size, off), full, fam);
        }
        if (w <= 0) w = 400;
        int d = (w > req_w) ? (w - req_w) : (req_w - w);
        score -= d / 25;
        score += (FaceIsItalic(data, size, off) == italic) ? 50 : -100;
        if (score > best_score) {
            best_score = score;
            best = fi;
        }
    }
    if (best >= 0 && out_score) *out_score = best_score;
    return best;
}

}  // namespace fonttbl
}  // namespace dxruby

#endif  // DXRUBY_GL_FONT_TABLES_H_
