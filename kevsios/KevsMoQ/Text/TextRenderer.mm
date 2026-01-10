//
//  TextRenderer.mm
//  KevsMoQ
//
//  Copyright (c) Pyrmont Brewery 2025. All rights reserved.
//  Author: Kevin Staunton-Lambert
//
//  C++20 text renderer implementation using CoreText
//

#import <CoreText/CoreText.h>
#import <CoreGraphics/CoreGraphics.h>
#import <Metal/Metal.h>

#if TARGET_OS_IPHONE
#import <UIKit/UIKit.h>
#else
#import <AppKit/AppKit.h>
#endif

#include "TextRenderer.hpp"
#include <cmath>

namespace kevsmoq {

// Implementation class
class TextRendererImpl {
public:
    id<MTLDevice> device = nil;
    OverlayConfig overlayConfig{};
    bool initialized = false;

    ~TextRendererImpl() {
        cleanup();
    }

    void cleanup() {
        device = nil;
        initialized = false;
    }

    bool initialize(void* metalDevice) {
        if (metalDevice) {
            device = (__bridge id<MTLDevice>)metalDevice;
        } else {
            device = MTLCreateSystemDefaultDevice();
        }

        if (!device) {
            return false;
        }

        initialized = true;
        return true;
    }

    void renderOverlay(ProcessedFrame& frame) {
        if (!initialized || frame.pixelData.empty()) {
            return;
        }

        // Get overlay text lines
        std::vector<std::string> lines;
        if (overlayConfig.showTimecode) {
            lines.push_back(frame.metadata.timecodeString());
        }
        if (overlayConfig.showFrameNumber) {
            lines.push_back(frame.metadata.frameNumberString());
        }
        if (overlayConfig.showPTS) {
            lines.push_back(frame.metadata.ptsString());
        }

        if (lines.empty()) {
            return;
        }

        // Create bitmap context for text rendering
        size_t width = frame.width;
        size_t height = frame.height;
        size_t bytesPerRow = width * 4;

        CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
        CGBitmapInfo bitmapInfo = (CGBitmapInfo)(kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
        CGContextRef context = CGBitmapContextCreate(
            frame.pixelData.data(),
            width,
            height,
            8,
            bytesPerRow,
            colorSpace,
            bitmapInfo
        );

        if (!context) {
            CGColorSpaceRelease(colorSpace);
            return;
        }

        // Flip coordinate system to match our top-left origin pixel buffer
        // CoreGraphics uses bottom-left origin by default
        CGContextTranslateCTM(context, 0, height);
        CGContextScaleCTM(context, 1.0, -1.0);

        // Set text matrix to flip text right-side up (CoreText draws upside down in flipped context)
        CGContextSetTextMatrix(context, CGAffineTransformMake(1.0, 0.0, 0.0, -1.0, 0.0, 0.0));

        // Calculate text dimensions
        NSString* fontName = [NSString stringWithUTF8String:overlayConfig.fontName.c_str()];
        CTFontRef font = CTFontCreateWithName((__bridge CFStringRef)fontName,
                                               overlayConfig.fontSize,
                                               NULL);

        // Calculate total text height
        CGFloat lineHeight = CTFontGetAscent(font) + CTFontGetDescent(font) + CTFontGetLeading(font);
        CGFloat totalHeight = lines.size() * lineHeight + (lines.size() - 1) * overlayConfig.lineSpacing;
        CGFloat maxWidth = 0;

        // Calculate max width
        for (const auto& line : lines) {
            NSString* nsLine = [NSString stringWithUTF8String:line.c_str()];
            NSDictionary* attrs = @{
                (NSString*)kCTFontAttributeName: (__bridge id)font
            };
            CGSize textSize = [nsLine sizeWithAttributes:attrs];
            maxWidth = std::max(maxWidth, textSize.width);
        }

        // Calculate position
        CGFloat x = overlayConfig.padding;
        CGFloat y = overlayConfig.padding;

        switch (overlayConfig.position) {
            case TextPosition::TopLeft:
                x = overlayConfig.padding;
                y = overlayConfig.padding;
                break;
            case TextPosition::TopCenter:
                x = (width - maxWidth) / 2;
                y = overlayConfig.padding;
                break;
            case TextPosition::TopRight:
                x = width - maxWidth - overlayConfig.padding;
                y = overlayConfig.padding;
                break;
            case TextPosition::BottomLeft:
                x = overlayConfig.padding;
                y = height - totalHeight - overlayConfig.padding;
                break;
            case TextPosition::BottomCenter:
                x = (width - maxWidth) / 2;
                y = height - totalHeight - overlayConfig.padding;
                break;
            case TextPosition::BottomRight:
                x = width - maxWidth - overlayConfig.padding;
                y = height - totalHeight - overlayConfig.padding;
                break;
        }

        // Draw background box
        if (overlayConfig.drawBackground) {
            CGRect bgRect = CGRectMake(x - 5, y - 60,
                                       maxWidth + 10,
                                       totalHeight);

            CGContextSetRGBFillColor(context,
                                     overlayConfig.backgroundColor[0],
                                     overlayConfig.backgroundColor[1],
                                     overlayConfig.backgroundColor[2],
                                     overlayConfig.backgroundColor[3]);
            CGContextFillRect(context, bgRect);
        }

        // Draw each line of text
        CGFloat currentY = y;
        for (const auto& line : lines) {
            NSString* nsLine = [NSString stringWithUTF8String:line.c_str()];

            // Create text color using CGColor
            CGFloat textColorComponents[] = {
                overlayConfig.textColor[0],
                overlayConfig.textColor[1],
                overlayConfig.textColor[2],
                overlayConfig.textColor[3]
            };
            CGColorRef textColor = CGColorCreate(colorSpace, textColorComponents);

            // Create attributed string
            NSDictionary* attrs = @{
                (NSString*)kCTFontAttributeName: (__bridge id)font,
                (NSString*)kCTForegroundColorAttributeName: (__bridge id)textColor
            };

            CFAttributedStringRef attrString = CFAttributedStringCreate(
                kCFAllocatorDefault,
                (__bridge CFStringRef)nsLine,
                (__bridge CFDictionaryRef)attrs
            );

            CTLineRef ctLine = CTLineCreateWithAttributedString(attrString);
            CGColorRelease(textColor);

            // Draw shadow
            if (overlayConfig.drawShadow) {
                CGContextSetRGBFillColor(context,
                                         overlayConfig.shadowColor[0],
                                         overlayConfig.shadowColor[1],
                                         overlayConfig.shadowColor[2],
                                         overlayConfig.shadowColor[3]);
                CGContextSetTextPosition(context, x + 2, currentY + 2);
                CTLineDraw(ctLine, context);
            }

            // Draw text
            CGContextSetRGBFillColor(context,
                                     overlayConfig.textColor[0],
                                     overlayConfig.textColor[1],
                                     overlayConfig.textColor[2],
                                     overlayConfig.textColor[3]);
            CGContextSetTextPosition(context, x, currentY);
            CTLineDraw(ctLine, context);

            CFRelease(ctLine);
            CFRelease(attrString);

            currentY += lineHeight + overlayConfig.lineSpacing;
        }

        CFRelease(font);
        CGContextRelease(context);
        CGColorSpaceRelease(colorSpace);

        frame.hasOverlay = true;
    }
};

// TextRenderer implementation

TextRenderer::TextRenderer() : impl_(std::make_unique<TextRendererImpl>()) {}

TextRenderer::~TextRenderer() = default;

TextRenderer::TextRenderer(TextRenderer&&) noexcept = default;
TextRenderer& TextRenderer::operator=(TextRenderer&&) noexcept = default;

auto TextRenderer::initialize(void* metalDevice) -> bool {
    return impl_->initialize(metalDevice);
}

auto TextRenderer::isInitialized() const noexcept -> bool {
    return impl_->initialized;
}

auto TextRenderer::setConfig(const OverlayConfig& config) -> void {
    impl_->overlayConfig = config;
}

auto TextRenderer::config() const noexcept -> const OverlayConfig& {
    return impl_->overlayConfig;
}

auto TextRenderer::renderOverlay(ProcessedFrame& frame) -> void {
    impl_->renderOverlay(frame);
}

auto TextRenderer::renderOverlayCopy(const ProcessedFrame& frame) -> ProcessedFrame {
    ProcessedFrame copy = frame;
    impl_->renderOverlay(copy);
    return copy;
}

auto TextRenderer::formatTimecode(const FrameMetadata& metadata) -> std::string {
    return metadata.timecodeString();
}

auto TextRenderer::formatFrameNumber(const FrameMetadata& metadata) -> std::string {
    return metadata.frameNumberString();
}

auto TextRenderer::formatPTS(const FrameMetadata& metadata) -> std::string {
    return metadata.ptsString();
}

auto TextRenderer::getOverlayLines(const FrameMetadata& metadata) const -> std::vector<std::string> {
    std::vector<std::string> lines;

    if (impl_->overlayConfig.showTimecode) {
        lines.push_back(metadata.timecodeString());
    }
    if (impl_->overlayConfig.showFrameNumber) {
        lines.push_back(metadata.frameNumberString());
    }
    if (impl_->overlayConfig.showPTS) {
        lines.push_back(metadata.ptsString());
    }

    return lines;
}

} // namespace kevsmoq
