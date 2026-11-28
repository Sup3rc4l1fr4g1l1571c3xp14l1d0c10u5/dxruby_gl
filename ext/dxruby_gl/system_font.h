#ifndef DXRUBY_GL_SYSTEM_FONT_H_
#define DXRUBY_GL_SYSTEM_FONT_H_

#include <string>

namespace dxruby {

// Locale-aware OS standard font (UTF-8 encoded).
//
//   Windows: OS message font (SystemParametersInfo, follows the UI language)
//            resolved to a file via HKLM\...\Fonts.
//   macOS:   CoreText match for the current locale's language.
//   Linux:   fontconfig "sans-serif" match for $LANG (runtime-loaded,
//            no build-time dependency).
//
// The system font may live inside a TrueType Collection (.ttc), so the
// result carries the face index within the file, not just the path.
// (e.g. "Yu Gothic UI" Regular is face 1 of YuGothM.ttc, while face 0 is
// "Yu Gothic Medium".)
struct SystemFontResult {
    std::string path_utf8;       // font file path (UTF-8)
    int face_index = 0;          // face within the file (0 for plain .ttf)
    std::string face_name_utf8;  // OS face name (e.g. "Yu Gothic UI")
    int weight = 400;            // OS requested weight (100..900 scale)
    bool italic = false;
};

// Full result (path + TTC face index). Preferred entry point.
bool GetSystemDefaultFont(SystemFontResult& out);

// Path-only shorthand (face index discarded). Kept for compatibility;
// callers that load TTC files should use GetSystemDefaultFont instead.
bool GetSystemDefaultFontPath(std::string& out_path_utf8);

#ifdef _WIN32
// Resolve an installed family name (e.g. "Yu Gothic UI Bold") to its font
// file via HKLM\...\Fonts. Exact registry-face match first, substring
// fallback second. Returns false when no entry matches. The caller selects
// the TTC face by name (see font_tables.h).
bool ResolveFontFamilyFile(const std::string& family_utf8,
                           std::string& out_path_utf8);
#endif

} // namespace dxruby

#endif // DXRUBY_GL_SYSTEM_FONT_H_
