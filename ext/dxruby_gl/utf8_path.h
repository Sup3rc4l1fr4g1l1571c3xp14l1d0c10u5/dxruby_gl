// utf8_path.h - UTF-8 file path helpers
//
// FFI contract: every string crossing the FFI boundary is UTF-8 (the Ruby
// side normalizes with DXRuby._to_utf8). On Windows the C runtime's fopen
// interprets char paths in the ANSI code page, so non-ASCII UTF-8 paths
// must be converted to UTF-16 and opened with _wfopen. Elsewhere the
// filesystem API is byte/UTF-8 based and plain fopen is correct.

#ifndef DXRUBY_GL_UTF8_PATH_H_
#define DXRUBY_GL_UTF8_PATH_H_

#include <cstdio>
#include <cstdint>
#include <cstddef>
#include <string>
#include <vector>

// DXRUBY_WIDE_PATHS: 1 where char paths are not UTF-8 at the OS level and
// the wchar_t (UTF-16) file APIs must be used. Overridable for a
// compile-only check of the wide branches on other platforms.
#ifndef DXRUBY_WIDE_PATHS
#ifdef _WIN32
#define DXRUBY_WIDE_PATHS 1
#else
#define DXRUBY_WIDE_PATHS 0
#endif
#endif

namespace dxruby {

// fopen with a UTF-8 path (Windows: UTF-8 -> UTF-16 + _wfopen).
FILE* FopenUtf8(const char* path, const char* mode);

// Read a whole file (UTF-8 path). Returns false on open/read failure or
// when the size is 0 or exceeds max_bytes.
bool ReadFileUtf8(const char* path, std::vector<uint8_t>& out,
                  size_t max_bytes = (size_t)512 * 1024 * 1024);

// printf-style diagnostic to stderr for messages containing UTF-8 text
// (file paths). Windows console: written as UTF-16 (WriteConsoleW) so it
// is readable whatever the console code page is; redirected stderr and
// other platforms: the UTF-8 bytes as is.
#if defined(__GNUC__) || defined(__clang__)
__attribute__((format(printf, 1, 2)))
#endif
void EprintfUtf8(const char* fmt, ...);

#if DXRUBY_WIDE_PATHS
// UTF-8 -> wchar_t string (empty on conversion failure).
std::wstring Utf8ToWide(const char* utf8);
#endif

} // namespace dxruby

#endif // DXRUBY_GL_UTF8_PATH_H_
