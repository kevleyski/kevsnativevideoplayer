//
//  TextRenderer.hpp
//  KevsMoQ
//
//  Copyright (c) Pyrmont Brewery 2025. All rights reserved.
//  Author: Kevin Staunton-Lambert
//
//  C++20 text renderer for burnt-in video overlays
//

#pragma once

#include "../Video/VideoFrame.hpp"
#include <string>
#include <string_view>
#include <memory>

namespace kevsmoq {

// Text position on frame
enum class TextPosition {
    TopLeft,
    TopCenter,
    TopRight,
    BottomLeft,
    BottomCenter,
    BottomRight
};

// Text alignment
enum class TextAlignment {
    Left,
    Center,
    Right
};

// Text overlay configuration
struct OverlayConfig {
    bool showTimecode = true;       // HH:MM:SS:FF
    bool showFrameNumber = true;    // Frame: 12345
    bool showPTS = true;            // PTS: 1234567ms

    TextPosition position = TextPosition::BottomLeft;
    TextAlignment alignment = TextAlignment::Left;

    float fontSize = 72.0f;         // 3x bigger than original 24.0f
    float padding = 30.0f;          // Padding from edges (3x bigger)
    float lineSpacing = 12.0f;      // Space between lines (3x bigger)

    // Colors (RGBA 0-1) - More transparent so video shows through
    float textColor[4] = {1.0f, 1.0f, 1.0f, 0.75f};      // White, 75% opacity
    float backgroundColor[4] = {0.0f, 0.0f, 0.0f, 0.35f}; // Semi-transparent black, 35% opacity
    float shadowColor[4] = {0.0f, 0.0f, 0.0f, 0.5f};     // Black shadow, 50% opacity

    bool drawBackground = true;     // Draw background box
    bool drawShadow = true;         // Draw text shadow

    std::string fontName = "Menlo"; // Monospace font for timecode
};

// Forward declaration
class TextRendererImpl;

// C++20 Text Renderer using CoreText and Metal
class TextRenderer {
public:
    TextRenderer();
    ~TextRenderer();

    // Non-copyable, movable
    TextRenderer(const TextRenderer&) = delete;
    TextRenderer& operator=(const TextRenderer&) = delete;
    TextRenderer(TextRenderer&&) noexcept;
    TextRenderer& operator=(TextRenderer&&) noexcept;

    // Initialize with Metal device (optional, will create default if nullptr)
    [[nodiscard]] auto initialize(void* metalDevice = nullptr) -> bool;

    // Check if initialized
    [[nodiscard]] auto isInitialized() const noexcept -> bool;

    // Set overlay configuration
    auto setConfig(const OverlayConfig& config) -> void;

    // Get current configuration
    [[nodiscard]] auto config() const noexcept -> const OverlayConfig&;

    // Render overlay onto a processed frame (modifies frame in place)
    auto renderOverlay(ProcessedFrame& frame) -> void;

    // Render overlay onto a processed frame, returning new frame
    [[nodiscard]] auto renderOverlayCopy(const ProcessedFrame& frame) -> ProcessedFrame;

    // Format timecode from frame metadata
    [[nodiscard]] static auto formatTimecode(const FrameMetadata& metadata) -> std::string;

    // Format frame number
    [[nodiscard]] static auto formatFrameNumber(const FrameMetadata& metadata) -> std::string;

    // Format PTS
    [[nodiscard]] static auto formatPTS(const FrameMetadata& metadata) -> std::string;

    // Get all overlay text lines based on config
    [[nodiscard]] auto getOverlayLines(const FrameMetadata& metadata) const -> std::vector<std::string>;

private:
    std::unique_ptr<TextRendererImpl> impl_;
};

// C++20 constexpr timecode formatting helpers
namespace timecode {

    // Format hours:minutes:seconds:frames
    [[nodiscard]] constexpr auto formatSMPTE(int hours, int minutes, int seconds, int frames) {
        // This would need std::format in full C++20, using snprintf in implementation
        return std::string{}; // Placeholder - actual implementation in .mm
    }

    // Calculate frames from seconds and fps
    [[nodiscard]] constexpr auto framesFromSeconds(double seconds, double fps) -> int64_t {
        return static_cast<int64_t>(seconds * fps);
    }

    // Calculate seconds from frames and fps
    [[nodiscard]] constexpr auto secondsFromFrames(int64_t frames, double fps) -> double {
        return static_cast<double>(frames) / fps;
    }

} // namespace timecode

} // namespace kevsmoq
