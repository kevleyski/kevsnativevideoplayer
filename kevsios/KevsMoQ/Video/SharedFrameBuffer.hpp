//
//  SharedFrameBuffer.hpp
//  KevsMoQ
//
//  Copyright (c) Pyrmont Brewery 2025. All rights reserved.
//  Author: Kevin Staunton-Lambert
//
//  C++20 lock-free ring buffer for video frames
//

#pragma once

#include "VideoFrame.hpp"
#include <array>
#include <atomic>
#include <optional>
#include <memory>

namespace kevsmoq {

// Lock-free ring buffer for processed video frames
// Uses C++20 atomic operations with memory ordering
template<size_t Capacity = 3>
class SharedFrameBuffer {
public:
    SharedFrameBuffer() = default;
    ~SharedFrameBuffer() = default;

    // Non-copyable, non-movable (due to atomics)
    SharedFrameBuffer(const SharedFrameBuffer&) = delete;
    SharedFrameBuffer& operator=(const SharedFrameBuffer&) = delete;
    SharedFrameBuffer(SharedFrameBuffer&&) = delete;
    SharedFrameBuffer& operator=(SharedFrameBuffer&&) = delete;

    // Push a new frame (producer side)
    // Returns false if buffer is full
    [[nodiscard]] auto push(ProcessedFrame&& frame) -> bool {
        const size_t currentWrite = writeIndex_.load(std::memory_order_relaxed);
        const size_t nextWrite = (currentWrite + 1) % Capacity;

        // Check if buffer is full
        if (nextWrite == readIndex_.load(std::memory_order_acquire)) {
            return false; // Buffer full
        }

        // Store frame
        frames_[currentWrite] = std::move(frame);

        // Update write index
        writeIndex_.store(nextWrite, std::memory_order_release);

        // Update latest index
        latestIndex_.store(currentWrite, std::memory_order_release);

        return true;
    }

    // Pop oldest frame (consumer side)
    // Returns nullopt if buffer is empty
    [[nodiscard]] auto pop() -> std::optional<ProcessedFrame> {
        const size_t currentRead = readIndex_.load(std::memory_order_relaxed);

        // Check if buffer is empty
        if (currentRead == writeIndex_.load(std::memory_order_acquire)) {
            return std::nullopt; // Buffer empty
        }

        // Get frame
        ProcessedFrame frame = std::move(frames_[currentRead]);

        // Update read index
        const size_t nextRead = (currentRead + 1) % Capacity;
        readIndex_.store(nextRead, std::memory_order_release);

        return frame;
    }

    // Get pointer to latest frame without removing it
    // Returns nullptr if no frames available
    [[nodiscard]] auto latest() const -> const ProcessedFrame* {
        const size_t latestIdx = latestIndex_.load(std::memory_order_acquire);

        // Check if any frame has been written
        if (latestIdx == Capacity) {
            return nullptr;
        }

        return &frames_[latestIdx];
    }

    // Get copy of latest frame
    [[nodiscard]] auto latestCopy() const -> std::optional<ProcessedFrame> {
        const ProcessedFrame* ptr = latest();
        if (!ptr) {
            return std::nullopt;
        }
        return *ptr;
    }

    // Check if buffer is empty
    [[nodiscard]] auto isEmpty() const noexcept -> bool {
        return readIndex_.load(std::memory_order_acquire) ==
               writeIndex_.load(std::memory_order_acquire);
    }

    // Check if buffer is full
    [[nodiscard]] auto isFull() const noexcept -> bool {
        const size_t nextWrite = (writeIndex_.load(std::memory_order_acquire) + 1) % Capacity;
        return nextWrite == readIndex_.load(std::memory_order_acquire);
    }

    // Get number of frames in buffer
    [[nodiscard]] auto size() const noexcept -> size_t {
        const size_t write = writeIndex_.load(std::memory_order_acquire);
        const size_t read = readIndex_.load(std::memory_order_acquire);

        if (write >= read) {
            return write - read;
        }
        return Capacity - read + write;
    }

    // Get capacity
    [[nodiscard]] static constexpr auto capacity() noexcept -> size_t {
        return Capacity;
    }

    // Clear all frames
    auto clear() -> void {
        readIndex_.store(0, std::memory_order_release);
        writeIndex_.store(0, std::memory_order_release);
        latestIndex_.store(Capacity, std::memory_order_release);
    }

private:
    // Frame storage
    mutable std::array<ProcessedFrame, Capacity> frames_;

    // Atomic indices
    std::atomic<size_t> readIndex_{0};
    std::atomic<size_t> writeIndex_{0};
    std::atomic<size_t> latestIndex_{Capacity}; // Capacity means no frame yet
};

// Default buffer type with 3 frames (triple buffering)
using DefaultFrameBuffer = SharedFrameBuffer<3>;

// Shared pointer to buffer for cross-component access
using SharedFrameBufferPtr = std::shared_ptr<DefaultFrameBuffer>;

// Factory function
inline auto makeSharedFrameBuffer() -> SharedFrameBufferPtr {
    return std::make_shared<DefaultFrameBuffer>();
}

} // namespace kevsmoq
