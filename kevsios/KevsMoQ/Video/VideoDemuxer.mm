//
//  VideoDemuxer.mm
//  KevsMoQ
//
//  Copyright (c) Pyrmont Brewery 2025. All rights reserved.
//  Author: Kevin Staunton-Lambert
//
//  C++20 video demuxer implementation using AVFoundation
//

#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>

#include "VideoDemuxer.hpp"
#include <dispatch/dispatch.h>

// Suppress deprecation warnings for tracksWithMediaType: (iOS 18+)
// The async alternative requires significant architectural changes
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"

namespace kevsmoq {

// Implementation class (PIMPL idiom)
class VideoDemuxerImpl {
public:
    AVAsset* asset = nil;
    AVAssetReader* assetReader = nil;
    AVAssetReaderTrackOutput* videoOutput = nil;
    AVAssetTrack* cachedVideoTrack = nil;  // Cache for seek operations

    VideoMetadata metadata{};
    int64_t currentFrame = 0;
    double startTime = 0.0;
    bool playing = false;

    VideoDemuxer::FrameCallback frameCallback;
    dispatch_queue_t playbackQueue = nil;
    dispatch_source_t playbackTimer = nil;

    ~VideoDemuxerImpl() {
        stopPlayback();
        cleanup();
    }

    void cleanup() {
        if (assetReader) {
            [assetReader cancelReading];
            assetReader = nil;
        }
        videoOutput = nil;
        cachedVideoTrack = nil;
        asset = nil;
        currentFrame = 0;
    }

    void stopPlayback() {
        playing = false;
        if (playbackTimer) {
            dispatch_source_cancel(playbackTimer);
            playbackTimer = nil;
        }
    }

    VideoError openFile(std::string_view path) {
        cleanup();

        NSString* nsPath = [NSString stringWithUTF8String:path.data()];
        NSURL* url = nil;

        // Check if it's a file path or URL
        if ([nsPath hasPrefix:@"/"]) {
            url = [NSURL fileURLWithPath:nsPath];
        } else {
            url = [NSURL URLWithString:nsPath];
        }

        if (!url) {
            return VideoError::FileNotFound;
        }

        // Create asset
        asset = [AVAsset assetWithURL:url];
        if (!asset) {
            return VideoError::FileNotFound;
        }

        // Get video track (cache for later use in seek)
        NSArray<AVAssetTrack*>* videoTracks = [asset tracksWithMediaType:AVMediaTypeVideo];
        if (videoTracks.count == 0) {
            cleanup();
            return VideoError::InvalidFormat;
        }

        cachedVideoTrack = videoTracks.firstObject;
        AVAssetTrack* videoTrack = cachedVideoTrack;

        // Extract metadata
        CGSize naturalSize = videoTrack.naturalSize;
        metadata.width = static_cast<uint32_t>(naturalSize.width);
        metadata.height = static_cast<uint32_t>(naturalSize.height);
        metadata.fps = videoTrack.nominalFrameRate;
        metadata.duration = CMTimeGetSeconds(asset.duration);
        metadata.frameCount = static_cast<int64_t>(metadata.duration * metadata.fps);

        // Get codec name
        NSArray* formatDescriptions = videoTrack.formatDescriptions;
        if (formatDescriptions.count > 0) {
            CMFormatDescriptionRef formatDesc = (__bridge CMFormatDescriptionRef)formatDescriptions[0];
            FourCharCode codec = CMFormatDescriptionGetMediaSubType(formatDesc);
            char codecStr[5] = {
                static_cast<char>((codec >> 24) & 0xFF),
                static_cast<char>((codec >> 16) & 0xFF),
                static_cast<char>((codec >> 8) & 0xFF),
                static_cast<char>(codec & 0xFF),
                '\0'
            };
            metadata.codecName = codecStr;
        }

        // Create asset reader
        NSError* error = nil;
        assetReader = [[AVAssetReader alloc] initWithAsset:asset error:&error];
        if (error || !assetReader) {
            cleanup();
            return VideoError::DecoderError;
        }

        // Configure output settings for BGRA (optimal for Metal)
        NSDictionary* outputSettings = @{
            (NSString*)kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_32BGRA)
        };

        videoOutput = [[AVAssetReaderTrackOutput alloc] initWithTrack:videoTrack
                                                       outputSettings:outputSettings];
        videoOutput.alwaysCopiesSampleData = NO;

        if ([assetReader canAddOutput:videoOutput]) {
            [assetReader addOutput:videoOutput];
        } else {
            cleanup();
            return VideoError::DecoderError;
        }

        // Start reading
        if (![assetReader startReading]) {
            cleanup();
            return VideoError::DecoderError;
        }

        // Create playback queue
        playbackQueue = dispatch_queue_create("com.kevsmoq.playback", DISPATCH_QUEUE_SERIAL);

        return VideoError::None;
    }

    std::optional<VideoFrame> nextFrame() {
        if (!assetReader || assetReader.status != AVAssetReaderStatusReading) {
            return std::nullopt;
        }

        CMSampleBufferRef sampleBuffer = [videoOutput copyNextSampleBuffer];
        if (!sampleBuffer) {
            return std::nullopt;
        }

        // Extract frame
        VideoFrame frame = extractFrame(sampleBuffer);
        CFRelease(sampleBuffer);

        if (!frame.isValid()) {
            return std::nullopt;
        }

        currentFrame++;
        return frame;
    }

    VideoFrame extractFrame(CMSampleBufferRef sampleBuffer) {
        VideoFrame frame;

        CVImageBufferRef imageBuffer = CMSampleBufferGetImageBuffer(sampleBuffer);
        if (!imageBuffer) {
            return frame;
        }

        // Lock buffer for reading
        CVPixelBufferLockBaseAddress(imageBuffer, kCVPixelBufferLock_ReadOnly);

        // Get dimensions
        frame.width = static_cast<uint32_t>(CVPixelBufferGetWidth(imageBuffer));
        frame.height = static_cast<uint32_t>(CVPixelBufferGetHeight(imageBuffer));
        frame.bytesPerRow = static_cast<uint32_t>(CVPixelBufferGetBytesPerRow(imageBuffer));
        frame.format = PixelFormat::RGBA;  // We convert from BGRA to RGBA

        // Copy and swizzle pixel data from BGRA to RGBA
        uint8_t* baseAddress = static_cast<uint8_t*>(CVPixelBufferGetBaseAddress(imageBuffer));
        size_t dataSize = frame.bytesPerRow * frame.height;
        frame.pixelData.resize(dataSize);

        // Swizzle BGRA -> RGBA (swap R and B channels)
        uint8_t* src = baseAddress;
        uint8_t* dst = frame.pixelData.data();
        size_t pixelCount = dataSize / 4;

        for (size_t i = 0; i < pixelCount; ++i) {
            dst[0] = src[2];  // R = B
            dst[1] = src[1];  // G = G
            dst[2] = src[0];  // B = R
            dst[3] = src[3];  // A = A
            src += 4;
            dst += 4;
        }

        // Unlock buffer
        CVPixelBufferUnlockBaseAddress(imageBuffer, kCVPixelBufferLock_ReadOnly);

        // Extract timing info
        CMTime presentationTime = CMSampleBufferGetPresentationTimeStamp(sampleBuffer);
        frame.metadata.pts = presentationTime.value;
        frame.metadata.timecodeSecs = CMTimeGetSeconds(presentationTime);
        frame.metadata.frameNumber = currentFrame;
        frame.metadata.fps = metadata.fps;

        return frame;
    }

    VideoError seek(std::chrono::milliseconds time) {
        if (!asset) {
            return VideoError::NotInitialized;
        }

        // Need to recreate the reader for seeking
        double targetSeconds = time.count() / 1000.0;
        CMTime targetTime = CMTimeMakeWithSeconds(targetSeconds, 600);

        // Cancel current reading
        [assetReader cancelReading];

        // Create new reader
        NSError* error = nil;
        assetReader = [[AVAssetReader alloc] initWithAsset:asset error:&error];
        if (error || !assetReader) {
            return VideoError::DecoderError;
        }

        // Set time range from target to end
        CMTime duration = asset.duration;
        CMTimeRange timeRange = CMTimeRangeMake(targetTime, CMTimeSubtract(duration, targetTime));
        assetReader.timeRange = timeRange;

        // Reconfigure output using cached track
        if (!cachedVideoTrack) {
            return VideoError::NotInitialized;
        }
        NSDictionary* outputSettings = @{
            (NSString*)kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_32BGRA)
        };

        videoOutput = [[AVAssetReaderTrackOutput alloc] initWithTrack:cachedVideoTrack
                                                       outputSettings:outputSettings];
        videoOutput.alwaysCopiesSampleData = NO;

        if ([assetReader canAddOutput:videoOutput]) {
            [assetReader addOutput:videoOutput];
        } else {
            return VideoError::SeekFailed;
        }

        if (![assetReader startReading]) {
            return VideoError::SeekFailed;
        }

        // Update frame counter
        currentFrame = static_cast<int64_t>(targetSeconds * metadata.fps);

        return VideoError::None;
    }

    void startPlayback() {
        if (playing || !assetReader || metadata.fps <= 0) {
            return;
        }

        playing = true;

        // Create timer for frame delivery
        double intervalMs = 1000.0 / metadata.fps;
        uint64_t intervalNs = static_cast<uint64_t>(intervalMs * 1000000);

        playbackTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, playbackQueue);
        dispatch_source_set_timer(playbackTimer,
                                  dispatch_time(DISPATCH_TIME_NOW, 0),
                                  intervalNs,
                                  intervalNs / 10);

        __weak auto weakSelf = this;
        dispatch_source_set_event_handler(playbackTimer, ^{
            auto self = weakSelf;
            if (!self || !self->playing) return;

            auto frame = self->nextFrame();
            if (frame && self->frameCallback) {
                self->frameCallback(std::move(*frame));
            } else if (!frame) {
                self->stopPlayback();
            }
        });

        dispatch_resume(playbackTimer);
    }
};

// VideoDemuxer implementation

VideoDemuxer::VideoDemuxer() : impl_(std::make_unique<VideoDemuxerImpl>()) {}

VideoDemuxer::~VideoDemuxer() = default;

VideoDemuxer::VideoDemuxer(VideoDemuxer&&) noexcept = default;
VideoDemuxer& VideoDemuxer::operator=(VideoDemuxer&&) noexcept = default;

auto VideoDemuxer::openFile(std::string_view path) -> VideoError {
    return impl_->openFile(path);
}

auto VideoDemuxer::close() -> void {
    impl_->cleanup();
}

auto VideoDemuxer::isOpen() const noexcept -> bool {
    return impl_->assetReader != nil;
}

auto VideoDemuxer::nextFrame() -> std::optional<VideoFrame> {
    return impl_->nextFrame();
}

auto VideoDemuxer::seek(std::chrono::milliseconds time) -> VideoError {
    return impl_->seek(time);
}

auto VideoDemuxer::seekToFrame(int64_t frameNumber) -> VideoError {
    if (impl_->metadata.fps <= 0) {
        return VideoError::NotInitialized;
    }
    auto timeMs = std::chrono::milliseconds(static_cast<int64_t>(frameNumber * 1000.0 / impl_->metadata.fps));
    return seek(timeMs);
}

auto VideoDemuxer::getMetadata() const -> VideoMetadata {
    return impl_->metadata;
}

auto VideoDemuxer::currentTime() const -> std::chrono::milliseconds {
    if (impl_->metadata.fps <= 0) {
        return std::chrono::milliseconds(0);
    }
    return std::chrono::milliseconds(
        static_cast<int64_t>(impl_->currentFrame * 1000.0 / impl_->metadata.fps)
    );
}

auto VideoDemuxer::currentFrameNumber() const -> int64_t {
    return impl_->currentFrame;
}

auto VideoDemuxer::play() -> void {
    impl_->startPlayback();
}

auto VideoDemuxer::pause() -> void {
    impl_->stopPlayback();
}

auto VideoDemuxer::isPlaying() const noexcept -> bool {
    return impl_->playing;
}

auto VideoDemuxer::setFrameCallback(FrameCallback callback) -> void {
    impl_->frameCallback = std::move(callback);
}

} // namespace kevsmoq

#pragma clang diagnostic pop
