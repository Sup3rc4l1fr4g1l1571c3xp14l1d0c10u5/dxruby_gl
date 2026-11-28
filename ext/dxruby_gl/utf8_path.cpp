// utf8_path.cpp - UTF-8 file path helpers (see utf8_path.h)

#include "utf8_path.h"

#include <cstdarg>

#ifdef _WIN32
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#endif

namespace dxruby {

#if DXRUBY_WIDE_PATHS && defined(_WIN32)
std::wstring Utf8ToWide(const char* utf8) {
    if (!utf8) return std::wstring();
    int n = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, utf8, -1, nullptr, 0);
    if (n <= 0) return std::wstring();
    std::wstring w((size_t)n, L'\0');
    MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, utf8, -1, &w[0], n);
    w.resize((size_t)n - 1);  // drop the terminator counted by -1
    return w;
}
#elif DXRUBY_WIDE_PATHS
// Compile-check build on non-Windows (DXRUBY_WIDE_PATHS=1): ASCII only.
std::wstring Utf8ToWide(const char* utf8) {
    std::wstring w;
    for (const char* p = utf8; p && *p; ++p) w.push_back((wchar_t)(unsigned char)*p);
    return w;
}
#endif

FILE* FopenUtf8(const char* path, const char* mode) {
    if (!path || !mode) return nullptr;
#ifdef _WIN32
    std::wstring wpath = Utf8ToWide(path);
    std::wstring wmode = Utf8ToWide(mode);
    if (wpath.empty() || wmode.empty()) return nullptr;
    return _wfopen(wpath.c_str(), wmode.c_str());
#else
    return fopen(path, mode);
#endif
}

bool ReadFileUtf8(const char* path, std::vector<uint8_t>& out, size_t max_bytes) {
    out.clear();
    FILE* fp = FopenUtf8(path, "rb");
    if (!fp) return false;
    bool ok = false;
    if (fseek(fp, 0, SEEK_END) == 0) {
        long sz = ftell(fp);
        if (sz > 0 && (size_t)sz <= max_bytes && fseek(fp, 0, SEEK_SET) == 0) {
            out.resize((size_t)sz);
            ok = fread(out.data(), 1, (size_t)sz, fp) == (size_t)sz;
        }
    }
    fclose(fp);
    if (!ok) out.clear();
    return ok;
}

void EprintfUtf8(const char* fmt, ...) {
    if (!fmt) return;
    char buf[2048];
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(buf, sizeof(buf), fmt, ap);
    va_end(ap);
#ifdef _WIN32
    HANDLE h = GetStdHandle(STD_ERROR_HANDLE);
    DWORD mode = 0;
    if (h && h != INVALID_HANDLE_VALUE && GetConsoleMode(h, &mode)) {
        std::wstring w = Utf8ToWide(buf);
        if (!w.empty()) {
            fflush(stderr);
            DWORD written = 0;
            WriteConsoleW(h, w.c_str(), (DWORD)w.size(), &written, nullptr);
            return;
        }
    }
#endif
    fputs(buf, stderr);
}

} // namespace dxruby
