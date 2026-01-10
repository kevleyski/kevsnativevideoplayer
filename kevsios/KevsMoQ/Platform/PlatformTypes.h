//
//  PlatformTypes.h
//  KevsMoQ
//
//  Copyright (c) Pyrmont Brewery 2025. All rights reserved.
//  Author: Kevin Staunton-Lambert
//
//  Cross-platform type definitions for iOS/macOS universal app
//

#pragma once

#import <TargetConditionals.h>

#if TARGET_OS_IPHONE
    #import <UIKit/UIKit.h>

    typedef UIView PlatformView;
    typedef UIViewController PlatformViewController;
    typedef UITextField PlatformTextField;
    typedef UIButton PlatformButton;
    typedef UIColor PlatformColor;
    typedef UIImage PlatformImage;
    typedef UIFont PlatformFont;

    #define PlatformApplication UIApplication
    #define PlatformScreen UIScreen

#else // macOS
    #import <Cocoa/Cocoa.h>

    typedef NSView PlatformView;
    typedef NSViewController PlatformViewController;
    typedef NSTextField PlatformTextField;
    typedef NSButton PlatformButton;
    typedef NSColor PlatformColor;
    typedef NSImage PlatformImage;
    typedef NSFont PlatformFont;

    #define PlatformApplication NSApplication
    #define PlatformScreen NSScreen

#endif

// Common frameworks
#import <WebKit/WebKit.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>
#import <Metal/Metal.h>
#import <CoreText/CoreText.h>

// C++20 standard library includes
#ifdef __cplusplus
    #include <span>
    #include <optional>
    #include <string>
    #include <string_view>
    #include <vector>
    #include <atomic>
    #include <memory>
    #include <chrono>
    #include <array>
    #include <cstdint>
    #include <functional>
#endif
