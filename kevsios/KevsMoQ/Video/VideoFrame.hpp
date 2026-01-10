//
//  VideoFrame.hpp
//  KevsMoQ
//
//  Copyright (c) Pyrmont Brewery 2025. All rights reserved.
//  Author: Kevin Staunton-Lambert
//
//  C++20 video frame data structures
//

#pragma once

#include <cstdint>
#include <span>
#include <vector>
#include <chrono>
#include <string>

namespace kevsmoq {

// Video pixel format
enum class PixelFormat {
    RGBA,
    BGRA,
    RGB,
    YUV420P
};

// Video frame metadata
struct FrameMetadata {
    int64_t pts;                    // Presentation timestamp (in timebase units)
    int64_t dts;                    // Decode timestamp
    int64_t frameNumber;            // Sequential frame number from start
    double timecodeSecs;            // Time in seconds from video start
    double fps;                     // Frames per second

    // Timecode components (for SMPTE timecode display)
    [[nodiscard]] constexpr auto hours() const noexcept -> int {
        return static_cast<int>(timecodeSecs / 3600.0);
    }

    [[nodiscard]] constexpr auto minutes() const noexcept -> int {
        return static_cast<int>(std::fmod(timecodeSecs, 3600.0) / 60.0);
    }

    [[nodiscard]] constexpr auto seconds() const noexcept -> int {
        return static_cast<int>(std::fmod(timecodeSecs, 60.0));
    }

    [[nodiscard]] constexpr auto frames() const noexcept -> int {
        double fractionalSeconds = std::fmod(timecodeSecs, 1.0);
        return static_cast<int>(fractionalSeconds * fps);
    }

    // Format as SMPTE timecode string: HH:MM:SS:FF
    [[nodiscard]] auto timecodeString() const -> std::string {
        char buffer[16];
        std::snprintf(buffer, sizeof(buffer), "%02d:%02d:%02d:%02d",
                     hours(), minutes(), seconds(), frames());
        return std::string(buffer);
    }

    // Format PTS as milliseconds string
    [[nodiscard]] auto ptsString() const -> std::string {
        return "PTS: " + std::to_string(static_cast<int64_t>(timecodeSecs * 1000.0)) + "ms";
    }

    // Format frame number string
    [[nodiscard]] auto frameNumberString() const -> std::string {
        return "Frame: " + std::to_string(frameNumber);
    }
};

// Video frame with pixel data
struct VideoFrame {
    std::vector<uint8_t> pixelData;     // Owned pixel data
    uint32_t width = 0;
    uint32_t height = 0;
    uint32_t bytesPerRow = 0;
    PixelFormat format = PixelFormat::RGBA;
    FrameMetadata metadata{};

    // Non-owning view into pixel data
    [[nodiscard]] auto pixels() const noexcept -> std::span<const uint8_t> {
        return std::span<const uint8_t>(pixelData);
    }

    [[nodiscard]] auto pixels() noexcept -> std::span<uint8_t> {
        return std::span<uint8_t>(pixelData);
    }

    // Calculate expected size
    [[nodiscard]] constexpr auto expectedSize() const noexcept -> size_t {
        return static_cast<size_t>(bytesPerRow) * height;
    }

    // Check if frame is valid
    [[nodiscard]] auto isValid() const noexcept -> bool {
        return width > 0 && height > 0 && !pixelData.empty() &&
               pixelData.size() >= expectedSize();
    }

    // Create empty frame
    static auto empty() -> VideoFrame {
        return VideoFrame{};
    }

    // Create frame with allocated buffer
    static auto allocate(uint32_t w, uint32_t h, PixelFormat fmt = PixelFormat::RGBA) -> VideoFrame {
        VideoFrame frame;
        frame.width = w;
        frame.height = h;
        frame.format = fmt;

        uint32_t bytesPerPixel = (fmt == PixelFormat::RGB) ? 3 : 4;
        frame.bytesPerRow = w * bytesPerPixel;
        frame.pixelData.resize(frame.bytesPerRow * h);

        return frame;
    }
};

// Processed frame ready for display (after shader + text overlay)
struct ProcessedFrame {
    std::vector<uint8_t> pixelData;
    uint32_t width = 0;
    uint32_t height = 0;
    FrameMetadata metadata{};

    // Whether text overlay has been applied
    bool hasOverlay = false;

    // Shader type applied
    std::string appliedShader;

    [[nodiscard]] auto pixels() const noexcept -> std::span<const uint8_t> {
        return std::span<const uint8_t>(pixelData);
    }

    [[nodiscard]] auto isValid() const noexcept -> bool {
        return width > 0 && height > 0 && !pixelData.empty();
    }
};

// Video metadata (from container)
struct VideoMetadata {
    uint32_t width = 0;
    uint32_t height = 0;
    double fps = 0.0;
    double duration = 0.0;          // Duration in seconds
    int64_t frameCount = 0;
    std::string codecName;

    [[nodiscard]] auto isValid() const noexcept -> bool {
        return width > 0 && height > 0 && fps > 0;
    }
};

} // namespace kevsmoq
