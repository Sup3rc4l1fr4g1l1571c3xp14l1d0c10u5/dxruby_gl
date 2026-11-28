// system_font_mac.mm - macOS system-font detection (CoreText).
// Part of the dxruby_gl native library; compiled only on Apple platforms.

#import <Foundation/Foundation.h>
#import <CoreText/CoreText.h>

#include "system_font.h"

#include <limits.h>
#include <string>

namespace dxruby {

bool GetSystemDefaultFontPath(std::string& out_path_utf8) {
    @autoreleasepool {
        NSLocale *currentLocale = [NSLocale currentLocale];
        NSString *languageCode = nil;
        if (@available(macOS 13.0, *)) {
            languageCode = currentLocale.languageCode;
        } else {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
            languageCode = [currentLocale objectForKey:NSLocaleLanguageCode];
#pragma clang diagnostic pop
        }
        if (!languageCode) {
            languageCode = @"en";
        }

        NSDictionary *attributes = @{
            (__bridge id)kCTFontSizeAttribute : @12.0,
            (__bridge id)kCTFontLanguagesAttribute : @[ languageCode ]
        };
        CTFontDescriptorRef descriptor =
            CTFontDescriptorCreateWithAttributes((CFDictionaryRef)attributes);
        if (!descriptor) {
            return false;
        }
        CFArrayRef matchingDescriptors =
            CTFontDescriptorCreateMatchingFontDescriptors(descriptor, NULL);
        CFRelease(descriptor);
        if (!matchingDescriptors) {
            return false;
        }

        bool ok = false;
        if (CFArrayGetCount(matchingDescriptors) > 0) {
            CTFontDescriptorRef matched =
                (CTFontDescriptorRef)CFArrayGetValueAtIndex(matchingDescriptors, 0);
            CFURLRef url =
                (CFURLRef)CTFontDescriptorCopyAttribute(matched, kCTFontURLAttribute);
            if (url) {
                char path[PATH_MAX];
                if (CFURLGetFileSystemRepresentation(url, true, (UInt8 *)path, sizeof(path))) {
                    out_path_utf8 = path;
                    ok = true;
                }
                CFRelease(url);
            }
        }
        CFRelease(matchingDescriptors);
        return ok;
    }
}

bool GetSystemDefaultFont(SystemFontResult& out) {
    // CoreText hands back a file URL only; the face index within a .ttc
    // (e.g. Helvetica.ttc) is not resolved here (face 0, historical
    // behavior).
    std::string path;
    if (!GetSystemDefaultFontPath(path)) return false;
    out.path_utf8 = path;
    out.face_index = 0;
    return true;
}

} // namespace dxruby
