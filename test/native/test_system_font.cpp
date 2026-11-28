// test_system_font.cpp - Windows system-font TTC resolution check.
//
// Verifies GetSystemDefaultFont() resolves the OS message font to a font
// file + TTC face index whose family matches the OS face name, and that
// ResolveFontFamilyFile() maps known TTC families to their files.
// Also exercises the shared font_tables.h face-selection scoring on the
// real Yu Gothic / MS Gothic collections.
//
// Build (from repo root; MinGW-gcc from RubyInstaller MSYS2; no DLL needed):
//   g++ -std=c++17 -I ext/dxruby_gl ext/dxruby_gl/system_font.cpp test/native/test_system_font.cpp -o test_system_font.exe -ladvapi32 -luser32 -lgdi32
// Run (window-less, exit 0 = success):
//   ./test_system_font.exe
//
// NOTE: Windows-only (uses the Win32 registry + SystemParametersInfo path).

#ifdef _WIN32

#include <cstdio>
#include <cstring>
#include <string>
#include <vector>

#include "system_font.h"
#include "font_tables.h"

static int g_fail = 0;
static int g_pass = 0;

#define CHECK(cond, msg) do { \
    if (cond) { g_pass++; printf("PASS: %s\n", msg); } \
    else { g_fail++; printf("FAIL: %s\n", msg); } \
} while (0)

static std::vector<uint8_t> LoadBytes(const std::string& path) {
    std::vector<uint8_t> out;
    FILE* fp = fopen(path.c_str(), "rb");
    if (!fp) return out;
    fseek(fp, 0, SEEK_END);
    long sz = ftell(fp);
    fseek(fp, 0, SEEK_SET);
    if (sz <= 0 || sz > 64 * 1024 * 1024) { fclose(fp); return out; }
    out.resize((size_t)sz);
    size_t rd = fread(out.data(), 1, (size_t)sz, fp);
    fclose(fp);
    if (rd != (size_t)sz) out.clear();
    return out;
}

static bool EndsWith(const std::string& s, const char* suffix) {
    size_t n = strlen(suffix);
    return s.size() >= n && s.compare(s.size() - n, n, suffix) == 0;
}

int main() {
    // 1. System default font resolves to an existing file + valid face.
    dxruby::SystemFontResult sys;
    bool got = dxruby::GetSystemDefaultFont(sys);
    CHECK(got, "GetSystemDefaultFont returns true");
    if (got) {
        printf("  system face=[%s] weight=%d italic=%d\n",
               sys.face_name_utf8.c_str(), sys.weight, (int)sys.italic);
        printf("  resolved path=[%s] index=%d\n",
               sys.path_utf8.c_str(), sys.face_index);
        std::vector<uint8_t> data = LoadBytes(sys.path_utf8);
        CHECK(!data.empty(), "resolved file is readable");
        int nfaces = dxruby::fonttbl::FaceCount(data.data(), data.size());
        CHECK(nfaces >= 1, "resolved file has >= 1 face");
        CHECK(sys.face_index >= 0 && sys.face_index < nfaces,
              "face_index is within range");
        if (!data.empty() && nfaces >= 1 &&
            sys.face_index >= 0 && sys.face_index < nfaces) {
            int off = dxruby::fonttbl::FaceOffset(data.data(), data.size(),
                                                  sys.face_index);
            std::string fam = dxruby::fonttbl::FaceFamilyName(data.data(),
                                                              data.size(), off);
            std::string full = dxruby::fonttbl::FaceFullName(data.data(),
                                                             data.size(), off);
            printf("  selected family=[%s] full=[%s]\n",
                   fam.c_str(), full.c_str());
            // Self-consistency: re-selecting by OS face name must pick the
            // same face.
            int resel = dxruby::fonttbl::FindBestFaceIndex(
                data.data(), data.size(), sys.face_name_utf8,
                sys.weight, sys.italic);
            CHECK(resel == sys.face_index, "face re-selection is stable");
            // Regression: "Yu Gothic UI" (Regular, weight 400) must resolve
            // to YuGothM.ttc face 1 ("Yu Gothic UI Regular"), not to
            // YuGothB.ttc face 0 ("Yu Gothic" Bold).
            if (sys.face_name_utf8 == "Yu Gothic UI") {
                CHECK(EndsWith(sys.path_utf8, "YuGothM.ttc"),
                      "Yu Gothic UI resolves to YuGothM.ttc");
                CHECK(sys.face_index == 1,
                      "Yu Gothic UI resolves to face 1");
                CHECK(fam == "Yu Gothic UI",
                      "selected family is Yu Gothic UI");
            }
        }
    }

    // 2. Path-only shorthand agrees with the full result.
    std::string shorthand;
    bool got_path = dxruby::GetSystemDefaultFontPath(shorthand);
    CHECK(got_path == got, "path shorthand agrees with full result");
    if (got && got_path) {
        CHECK(shorthand == sys.path_utf8, "shorthand path matches");
    }

    // 3. Registry family lookup for known TTC families.
    {
        std::string p;
        bool ok = dxruby::ResolveFontFamilyFile("MS PGothic", p);
        CHECK(ok && EndsWith(p, "msgothic.ttc"), "MS PGothic -> msgothic.ttc");
    }
    {
        std::vector<uint8_t> b = LoadBytes("C:/Windows/Fonts/YuGothB.ttc");
        if (!b.empty()) {
            std::string p;
            bool ok = dxruby::ResolveFontFamilyFile("Yu Gothic UI Bold", p);
            CHECK(ok && EndsWith(p, "YuGothB.ttc"),
                  "Yu Gothic UI Bold -> YuGothB.ttc");
            // Face selection inside YuGothB.ttc (0: Yu Gothic Bold,
            // 1: Yu Gothic UI Bold, 2: Yu Gothic UI Semibold).
            int i1 = dxruby::fonttbl::FindBestFaceIndex(
                b.data(), b.size(), "Yu Gothic UI Bold", 700, false);
            CHECK(i1 == 1, "Yu Gothic UI Bold selects face 1");
            int i2 = dxruby::fonttbl::FindBestFaceIndex(
                b.data(), b.size(), "Yu Gothic UI", 400, false);
            CHECK(i2 == 1, "Yu Gothic UI/400 selects face 1 in YuGothB.ttc");
        } else {
            printf("SKIP: YuGothB.ttc checks (file not found)\n");
        }
    }
    {
        std::vector<uint8_t> m = LoadBytes("C:/Windows/Fonts/YuGothM.ttc");
        if (!m.empty()) {
            int i = dxruby::fonttbl::FindBestFaceIndex(
                m.data(), m.size(), "Yu Gothic UI", 400, false);
            CHECK(i == 1, "Yu Gothic UI/400 selects face 1 in YuGothM.ttc");
        } else {
            printf("SKIP: YuGothM.ttc checks (file not found)\n");
        }
    }
    {
        std::string p;
        bool ok = dxruby::ResolveFontFamilyFile("__no_such_font_xyz__", p);
        CHECK(!ok, "unknown family resolves to nothing");
    }

    printf("AUTO: %d/%d passed\n", g_pass, g_pass + g_fail);
    return g_fail == 0 ? 0 : 1;
}

#else  // non-Windows: nothing to verify here

#include <cstdio>

int main() {
    printf("SKIP: test_system_font is Windows-only\n");
    return 0;
}

#endif
