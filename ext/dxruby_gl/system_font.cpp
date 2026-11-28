// system_font.cpp - locale-aware OS standard font detection.
//
// Windows: SystemParametersInfo message font -> Fonts registry -> file path.
// Unix (non-Apple): fontconfig, loaded at runtime via dlopen so the library
//   keeps building/running on systems without fontconfig.
// macOS: implemented in system_font_mac.mm (CoreText needs Objective-C++).

#include "system_font.h"

#ifdef _WIN32

#include <windows.h>
#include <cstdio>
#include <string>
#include <vector>

#include "font_tables.h"

namespace dxruby {
namespace {

std::string WideToUtf8(const std::wstring& w) {
    if (w.empty()) return std::string();
    int n = WideCharToMultiByte(CP_UTF8, 0, w.c_str(), -1, nullptr, 0, nullptr, nullptr);
    if (n <= 1) return std::string();
    std::string s((size_t)(n - 1), '\0');
    WideCharToMultiByte(CP_UTF8, 0, w.c_str(), -1, &s[0], n, nullptr, nullptr);
    return s;
}

std::wstring Utf8ToWide(const std::string& s) {
    if (s.empty()) return std::wstring();
    int n = MultiByteToWideChar(CP_UTF8, 0, s.c_str(), -1, nullptr, 0);
    if (n <= 1) return std::wstring();
    std::wstring w((size_t)(n - 1), L'\0');
    MultiByteToWideChar(CP_UTF8, 0, s.c_str(), -1, &w[0], n);
    return w;
}

// Registry value names look like "Face (TrueType)" or "Face1 & Face2 (TrueType)".
bool ValueNameMatchesFace(const std::wstring& valueName, const std::wstring& face) {
    size_t paren = valueName.rfind(L" (");
    std::wstring faces = (paren == std::wstring::npos) ? valueName : valueName.substr(0, paren);
    size_t start = 0;
    for (;;) {
        size_t sep = faces.find(L" & ", start);
        std::wstring seg = faces.substr(start, sep == std::wstring::npos ? std::wstring::npos : sep - start);
        if (seg == face) return true;
        if (sep == std::wstring::npos) return false;
        start = sep + 3;
    }
}

struct RegistryFont {
    std::wstring value_name;  // e.g. L"Yu Gothic Medium & Yu Gothic UI Regular (TrueType)"
    std::wstring file;        // absolute path
};

// All REG_SZ entries under HKLM\...\Fonts; bare filenames are expanded to
// %WinDir%\Fonts\<name> (some entries are already absolute paths).
std::vector<RegistryFont> ListRegistryFonts() {
    std::vector<RegistryFont> out;
    HKEY hKey = nullptr;
    if (RegOpenKeyExW(HKEY_LOCAL_MACHINE,
            L"SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion\\Fonts",
            0, KEY_READ, &hKey) != ERROR_SUCCESS) {
        return out;
    }
    WCHAR winDir[MAX_PATH] = {};
    UINT winDirLen = GetWindowsDirectoryW(winDir, ARRAYSIZE(winDir));
    std::wstring fontsDir;
    if (winDirLen > 0 && winDirLen < ARRAYSIZE(winDir)) {
        fontsDir = std::wstring(winDir) + L"\\Fonts\\";
    }
    for (DWORD index = 0; ; index++) {
        WCHAR valueName[512] = {};
        DWORD valueNameLen = ARRAYSIZE(valueName);
        BYTE valueData[1024] = {};
        DWORD valueDataBytes = sizeof(valueData);
        DWORD type = 0;
        LONG rc = RegEnumValueW(hKey, index, valueName, &valueNameLen,
                                nullptr, &type, valueData, &valueDataBytes);
        if (rc == ERROR_NO_MORE_ITEMS) break;
        if (rc != ERROR_SUCCESS || type != REG_SZ) continue;
        std::wstring file = (wchar_t*)valueData;
        if (file.empty()) continue;
        if (file.find(L":") == std::wstring::npos &&
            !(file.size() >= 2 && file[0] == L'\\' && file[1] == L'\\')) {
            if (fontsDir.empty()) continue;
            file = fontsDir + file;
        }
        out.push_back(RegistryFont{valueName, file});
    }
    RegCloseKey(hKey);
    return out;
}

} // namespace

bool ResolveFontFamilyFile(const std::string& family_utf8,
                           std::string& out_path_utf8) {
    if (family_utf8.empty()) return false;
    std::wstring face = Utf8ToWide(family_utf8);
    if (face.empty()) return false;
    std::vector<RegistryFont> entries = ListRegistryFonts();
    // Exact registry-face match first ("Segoe UI (TrueType)").
    for (const auto& e : entries) {
        if (ValueNameMatchesFace(e.value_name, face)) {
            out_path_utf8 = WideToUtf8(e.file);
            return !out_path_utf8.empty();
        }
    }
    // Substring fallback (historical behavior).
    for (const auto& e : entries) {
        if (e.value_name.find(face) != std::wstring::npos) {
            out_path_utf8 = WideToUtf8(e.file);
            return !out_path_utf8.empty();
        }
    }
    return false;
}

bool GetSystemDefaultFont(SystemFontResult& out) {
    // OS message font (follows the user's UI language).
    NONCLIENTMETRICSW ncm = {};
    ncm.cbSize = sizeof(ncm);
    if (!SystemParametersInfoW(SPI_GETNONCLIENTMETRICS, sizeof(ncm), &ncm, 0)) return false;
    if (ncm.lfMessageFont.lfFaceName[0] == L'\0') return false;
    std::wstring face_w = ncm.lfMessageFont.lfFaceName;
    std::string face = WideToUtf8(face_w);
    if (face.empty()) return false;
    int weight = ncm.lfMessageFont.lfWeight;
    if (weight <= 0) weight = 400;
    if (weight > 1000) weight = 1000;
    bool italic = ncm.lfMessageFont.lfItalic != 0;

    std::vector<RegistryFont> entries = ListRegistryFonts();
    if (entries.empty()) return false;

    // Prefilter to entries mentioning the face: only a few TTC files are
    // parsed instead of the whole Fonts directory.
    std::vector<RegistryFont> pref;
    for (const auto& e : entries) {
        if (e.value_name.find(face_w) != std::wstring::npos) pref.push_back(e);
    }
    if (pref.empty()) return false;

    static const size_t kMaxFontBytes = 64 * 1024 * 1024;
    std::string best_path;
    int best_index = 0;
    int best_score = 0;
    bool found = false;
    std::vector<std::wstring> seen;
    for (const auto& e : pref) {
        bool dup = false;
        for (const auto& s : seen) {
            if (s == e.file) { dup = true; break; }
        }
        if (dup) continue;
        seen.push_back(e.file);

        FILE* fp = _wfopen(e.file.c_str(), L"rb");
        if (!fp) continue;
        fseek(fp, 0, SEEK_END);
        long sz = ftell(fp);
        fseek(fp, 0, SEEK_SET);
        if (sz <= 0 || (size_t)sz > kMaxFontBytes) { fclose(fp); continue; }
        std::vector<uint8_t> buf((size_t)sz);
        size_t rd = fread(buf.data(), 1, (size_t)sz, fp);
        fclose(fp);
        if (rd != (size_t)sz) continue;

        int score = 0;
        int idx = fonttbl::FindBestFaceIndex(buf.data(), buf.size(), face,
                                             weight, italic, &score);
        if (idx < 0) continue;
        // Prefer the file whose registry entry names the face exactly
        // (e.g. "MS PGothic (TrueType)") over a substring coincidence.
        if (ValueNameMatchesFace(e.value_name, face_w)) score += 500;
        if (!found || score > best_score) {
            found = true;
            best_score = score;
            best_path = WideToUtf8(e.file);
            best_index = idx;
        }
    }
    if (!found) return false;

    out.path_utf8 = best_path;
    out.face_index = best_index;
    out.face_name_utf8 = face;
    out.weight = weight;
    out.italic = italic;
    return !out.path_utf8.empty();
}

bool GetSystemDefaultFontPath(std::string& out_path_utf8) {
    SystemFontResult r;
    if (!GetSystemDefaultFont(r)) return false;
    out_path_utf8 = r.path_utf8;
    return !out_path_utf8.empty();
}

} // namespace dxruby

#elif !defined(__APPLE__)

// fontconfig without a build-time dependency: resolved via dlopen at runtime.
#include <dlfcn.h>

#include <cstdlib>

namespace dxruby {
namespace {

// Minimal fontconfig declarations (opaque handles + used entry points only).
struct FcPatternOpaque;
typedef struct FcPatternOpaque FcPattern;
typedef struct _FcConfig FcConfig;
typedef unsigned char FcChar8;
typedef int FcBool;
typedef enum {
    FcResultMatch = 0,
    FcResultNoMatch = 1,
    FcResultTypeMismatch = 2,
    FcResultNoId = 3,
    FcResultOutOfMemory = 4
} FcResult;
typedef enum {
    FcMatchPattern = 0,
    FcMatchFont = 1,
} FcMatchKind;

typedef FcBool (*FcInitFunc)();
typedef void (*FcFiniFunc)();
typedef FcPattern *(*FcPatternCreateFunc)();
typedef void (*FcPatternDestroyFunc)(FcPattern *);
typedef FcBool (*FcPatternAddStringFunc)(FcPattern *, const char *, const FcChar8 *);
typedef FcBool (*FcConfigSubstituteFunc)(FcConfig *, FcPattern *, FcMatchKind);
typedef FcBool (*FcDefaultSubstituteFunc)(FcPattern *);
typedef FcPattern *(*FcFontMatchFunc)(FcConfig *, FcPattern *, FcResult *);
typedef FcResult (*FcPatternGetStringFunc)(FcPattern *, const char *, int, FcChar8 **);

struct FcApi {
    void *handle = nullptr;
    FcInitFunc init = nullptr;
    FcFiniFunc fini = nullptr;
    FcPatternCreateFunc patternCreate = nullptr;
    FcPatternDestroyFunc patternDestroy = nullptr;
    FcPatternAddStringFunc patternAddString = nullptr;
    FcConfigSubstituteFunc configSubstitute = nullptr;
    FcDefaultSubstituteFunc defaultSubstitute = nullptr;
    FcFontMatchFunc fontMatch = nullptr;
    FcPatternGetStringFunc patternGetString = nullptr;
};

bool LoadFcApi(FcApi& api) {
    api.handle = dlopen("libfontconfig.so.1", RTLD_LAZY);
    if (!api.handle) api.handle = dlopen("libfontconfig.so", RTLD_LAZY);
    if (!api.handle) return false;
    // NOLINTNEXTLINE(cppcoreguidelines-pro-type-reinterpret-cast)
    api.init = (FcInitFunc)dlsym(api.handle, "FcInit");
    // NOLINTNEXTLINE(cppcoreguidelines-pro-type-reinterpret-cast)
    api.fini = (FcFiniFunc)dlsym(api.handle, "FcFini");
    // NOLINTNEXTLINE(cppcoreguidelines-pro-type-reinterpret-cast)
    api.patternCreate = (FcPatternCreateFunc)dlsym(api.handle, "FcPatternCreate");
    // NOLINTNEXTLINE(cppcoreguidelines-pro-type-reinterpret-cast)
    api.patternDestroy = (FcPatternDestroyFunc)dlsym(api.handle, "FcPatternDestroy");
    // NOLINTNEXTLINE(cppcoreguidelines-pro-type-reinterpret-cast)
    api.patternAddString = (FcPatternAddStringFunc)dlsym(api.handle, "FcPatternAddString");
    // NOLINTNEXTLINE(cppcoreguidelines-pro-type-reinterpret-cast)
    api.configSubstitute = (FcConfigSubstituteFunc)dlsym(api.handle, "FcConfigSubstitute");
    // NOLINTNEXTLINE(cppcoreguidelines-pro-type-reinterpret-cast)
    api.defaultSubstitute = (FcDefaultSubstituteFunc)dlsym(api.handle, "FcDefaultSubstitute");
    // NOLINTNEXTLINE(cppcoreguidelines-pro-type-reinterpret-cast)
    api.fontMatch = (FcFontMatchFunc)dlsym(api.handle, "FcFontMatch");
    // NOLINTNEXTLINE(cppcoreguidelines-pro-type-reinterpret-cast)
    api.patternGetString = (FcPatternGetStringFunc)dlsym(api.handle, "FcPatternGetString");
    if (!api.init || !api.fini || !api.patternCreate || !api.patternDestroy ||
        !api.patternAddString || !api.configSubstitute || !api.defaultSubstitute ||
        !api.fontMatch || !api.patternGetString) {
        dlclose(api.handle);
        api.handle = nullptr;
        return false;
    }
    return true;
}

// Current language tag from $LANG (e.g. "ja_JP.UTF-8" -> "ja-JP").
// Query-only: never mutates the process locale.
std::string CurrentLanguageTag() {
    const char *lang = std::getenv("LANG");
    std::string tag = (lang && lang[0]) ? lang : "en";
    size_t dot = tag.find('.');
    if (dot != std::string::npos) tag.erase(dot);
    if (tag.empty() || tag == "C" || tag == "POSIX") return "en";
    for (char& c : tag) {
        if (c == '_') c = '-';
    }
    return tag;
}

} // namespace

bool GetSystemDefaultFontPath(std::string& out_path_utf8) {
    FcApi fc;
    if (!LoadFcApi(fc)) return false;

    bool ok = false;
    if (fc.init()) {
        FcPattern *pattern = fc.patternCreate();
        if (pattern) {
            std::string tag = CurrentLanguageTag();
            fc.patternAddString(pattern, "family", (const FcChar8 *)"sans-serif");
            fc.patternAddString(pattern, "lang", (const FcChar8 *)tag.c_str());
            fc.configSubstitute(nullptr, pattern, FcMatchPattern);
            fc.defaultSubstitute(pattern);
            FcResult result = FcResultNoMatch;
            FcPattern *matched = fc.fontMatch(nullptr, pattern, &result);
            if (matched) {
                FcChar8 *file = nullptr;
                if (fc.patternGetString(matched, "file", 0, &file) == FcResultMatch && file) {
                    out_path_utf8 = reinterpret_cast<const char *>(file);
                    ok = true;
                }
                fc.patternDestroy(matched);
            }
            fc.patternDestroy(pattern);
        }
        fc.fini();
    }
    dlclose(fc.handle);
    return ok && !out_path_utf8.empty();
}

bool GetSystemDefaultFont(SystemFontResult& out) {
    // fontconfig has no face-index concept for our callers; the single
    // matched file is used as-is (face 0). TTC index handling on this
    // platform stays a future task.
    std::string path;
    if (!GetSystemDefaultFontPath(path)) return false;
    out.path_utf8 = path;
    out.face_index = 0;
    return true;
}

} // namespace dxruby

#endif // platform switch
