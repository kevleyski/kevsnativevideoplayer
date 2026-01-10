//
//  VideoDemuxer.hpp
//  KevsMoQ
//
//  Copyright (c) Pyrmont Brewery 2025. All rights reserved.
//  Author: Kevin Staunton-Lambert
//
//  C++20 video demuxer using AVFoundation
//

#pragma once

#include "VideoFrame.hpp"
#include <string>
#include <string_view>
#include <optional>
#include <memory>
#include <functional>
#include <chrono>

namespace kevsmoq {

// Error codes for video operations
enum class VideoError {
    None,
    FileNotFound,
    InvalidFormat,
    DecoderError,
    EndOfFile,
    NotInitialized,
    SeekFailed
};

// Forward declaration of implementation
class VideoDemuxerImpl;

// C++20 Video Demuxer wrapping AVFoundation
class VideoDemuxer {
public:
    VideoDemuxer();
    ~VideoDemuxer();

    // Non-copyable, movable
    VideoDemuxer(const VideoDemuxer&) = delete;
    VideoDemuxer& operator=(const VideoDemuxer&) = delete;
    VideoDemuxer(VideoDemuxer&&) noexcept;
    VideoDemuxer& operator=(VideoDemuxer&&) noexcept;

    // Open a video file
    [[nodiscard]] auto openFile(std::string_view path) -> VideoError;

    // Close current file
    auto close() -> void;

    // Check if file is open
    [[nodiscard]] auto isOpen() const noexcept -> bool;

    // Get next decoded frame
    [[nodiscard]] auto nextFrame() -> std::optional<VideoFrame>;

    // Seek to specific time
    auto seek(std::chrono::milliseconds time) -> VideoError;

    // Seek to specific frame number
    auto seekToFrame(int64_t frameNumber) -> VideoError;

    // Get video metadata
    [[nodiscard]] auto getMetadata() const -> VideoMetadata;

    // Get current position
    [[nodiscard]] auto currentTime() const -> std::chrono::milliseconds;
    [[nodiscard]] auto currentFrameNumber() const -> int64_t;

    // Playback control
    auto play() -> void;
    auto pause() -> void;
    [[nodiscard]] auto isPlaying() const noexcept -> bool;

    // Frame callback for async playback
    using FrameCallback = std::function<void(VideoFrame&&)>;
    auto setFrameCallback(FrameCallback callback) -> void;

private:
    std::unique_ptr<VideoDemuxerImpl> impl_;
};

} // namespace kevsmoq
