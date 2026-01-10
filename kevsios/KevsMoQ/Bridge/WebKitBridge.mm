//
//  WebKitBridge.mm
//  KevsMoQ
//
//  Copyright (c) Pyrmont Brewery 2025. All rights reserved.
//  Author: Kevin Staunton-Lambert
//
//  WebKit bridge implementation for native video processing
//

#import "WebKitBridge.h"
#import <UIKit/UIKit.h>
#import <MobileCoreServices/MobileCoreServices.h>
#import "../Video/VideoDemuxer.hpp"
#import "../Video/SharedFrameBuffer.hpp"
#import "../Shaders/ShaderProcessor.hpp"
#import "../Text/TextRenderer.hpp"

#include <dispatch/dispatch.h>

@interface WebKitBridge () <UIDocumentPickerDelegate>

@property (nonatomic, weak) WKWebView *webView;
@property (nonatomic, assign) BOOL overlayEnabled;

@end

@implementation WebKitBridge {
    std::unique_ptr<kevsmoq::VideoDemuxer> _demuxer;
    std::unique_ptr<kevsmoq::ShaderProcessor> _shaderProcessor;
    std::unique_ptr<kevsmoq::TextRenderer> _textRenderer;
    kevsmoq::SharedFrameBufferPtr _frameBuffer;

    dispatch_queue_t _processingQueue;
    dispatch_source_t _frameTimer;

    NSString *_currentVideoPath;
    NSString *_currentShader;
    float _currentIntensity;
}

- (instancetype)initWithWebView:(WKWebView *)webView {
    self = [super init];
    if (self) {
        _webView = webView;
        _overlayEnabled = YES;
        _currentShader = @"passthrough";
        _currentIntensity = 1.0f;

        // Initialize C++ components
        _demuxer = std::make_unique<kevsmoq::VideoDemuxer>();
        _shaderProcessor = std::make_unique<kevsmoq::ShaderProcessor>();
        _textRenderer = std::make_unique<kevsmoq::TextRenderer>();
        _frameBuffer = kevsmoq::makeSharedFrameBuffer();

        // Initialize shader processor
        if (!_shaderProcessor->initialize()) {
            NSLog(@"Failed to initialize shader processor");
        }

        // Initialize text renderer
        if (!_textRenderer->initialize()) {
            NSLog(@"Failed to initialize text renderer");
        }

        // Create processing queue
        _processingQueue = dispatch_queue_create("com.kevsmoq.processing", DISPATCH_QUEUE_SERIAL);
    }
    return self;
}

- (void)dealloc {
    [self stopFrameTimer];
}

#pragma mark - Message Handling

- (void)handleMessage:(id)message {
    if (![message isKindOfClass:[NSDictionary class]]) {
        return;
    }

    NSDictionary *dict = (NSDictionary *)message;
    NSString *cmd = dict[@"cmd"];

    if ([cmd isEqualToString:@"load"]) {
        NSString *path = dict[@"path"];
        if (path) {
            [self loadVideo:path];
        }
    } else if ([cmd isEqualToString:@"play"]) {
        [self play];
    } else if ([cmd isEqualToString:@"pause"]) {
        [self pause];
    } else if ([cmd isEqualToString:@"seek"]) {
        NSNumber *time = dict[@"time"];
        if (time) {
            [self seekTo:time.integerValue];
        }
    } else if ([cmd isEqualToString:@"shader"]) {
        NSString *type = dict[@"type"];
        if (type) {
            [self setShader:type];
        }
    } else if ([cmd isEqualToString:@"intensity"]) {
        NSNumber *value = dict[@"value"];
        if (value) {
            [self setIntensity:value.floatValue];
        }
    } else if ([cmd isEqualToString:@"overlay"]) {
        NSNumber *show = dict[@"show"];
        if (show) {
            [self setOverlayEnabled:show.boolValue];
        }
    } else if ([cmd isEqualToString:@"getShaders"]) {
        [self sendAvailableShaders];
    } else if ([cmd isEqualToString:@"getMetadata"]) {
        [self sendVideoMetadata];
    } else if ([cmd isEqualToString:@"selectFile"]) {
        [self showFilePicker];
    }
}

#pragma mark - Video Control

- (void)loadVideo:(NSString *)path {
    dispatch_async(_processingQueue, ^{
        NSString *resolvedPath = path;

        // If path is not absolute, look for it in the bundle
        if (![path hasPrefix:@"/"]) {
            NSString *filename = path;
            NSString *bundlePath = [[NSBundle mainBundle] pathForResource:[filename stringByDeletingPathExtension]
                                                                   ofType:[filename pathExtension]];
            if (bundlePath) {
                resolvedPath = bundlePath;
                NSLog(@"Loading video from bundle: %@", resolvedPath);
            } else {
                [self sendErrorToJS:[NSString stringWithFormat:@"Video not found in bundle: %@", filename]];
                return;
            }
        }

        self->_currentVideoPath = resolvedPath;

        auto error = self->_demuxer->openFile([resolvedPath UTF8String]);
        if (error != kevsmoq::VideoError::None) {
            [self sendErrorToJS:[NSString stringWithFormat:@"Failed to open video: %@", resolvedPath]];
            return;
        }

        // Send metadata to JS
        [self sendVideoMetadata];

        // Notify JS that video is loaded
        [self callJS:@"NativeVideo.onLoaded" withArgs:@[resolvedPath]];
    });
}

- (void)play {
    if (!_demuxer->isOpen()) {
        return;
    }

    _isPlaying = YES;
    [self startFrameTimer];

    [self callJS:@"NativeVideo.onStateChange" withArgs:@[@"playing"]];
}

- (void)pause {
    _isPlaying = NO;
    [self stopFrameTimer];

    [self callJS:@"NativeVideo.onStateChange" withArgs:@[@"paused"]];
}

- (void)seekTo:(NSInteger)milliseconds {
    dispatch_async(_processingQueue, ^{
        auto error = self->_demuxer->seek(std::chrono::milliseconds(milliseconds));
        if (error == kevsmoq::VideoError::None) {
            // Send a frame immediately after seeking
            [self processAndSendFrame];
        }
    });
}

#pragma mark - Shader Control

- (void)setShader:(NSString *)shaderName {
    _currentShader = shaderName;

    auto shaderType = kevsmoq::parseShaderType([shaderName UTF8String]);
    if (shaderType) {
        _shaderProcessor->setShader(*shaderType);
    }

    [self callJS:@"NativeVideo.onShaderChange" withArgs:@[shaderName]];
}

- (void)setIntensity:(float)intensity {
    _currentIntensity = intensity;

    kevsmoq::ShaderParams params = _shaderProcessor->params();
    params.intensity = intensity;
    _shaderProcessor->setParams(params);
}

- (void)setOverlayEnabled:(BOOL)enabled {
    _overlayEnabled = enabled;

    kevsmoq::OverlayConfig config = _textRenderer->config();
    config.showTimecode = enabled;
    config.showFrameNumber = enabled;
    config.showPTS = enabled;
    _textRenderer->setConfig(config);
}

- (NSArray<NSString *> *)availableShaders {
    auto shaders = _shaderProcessor->availableShaders();
    NSMutableArray *result = [NSMutableArray arrayWithCapacity:shaders.size()];
    for (const auto& shader : shaders) {
        [result addObject:[NSString stringWithUTF8String:shader.c_str()]];
    }
    return result;
}

#pragma mark - File Selection

- (void)showFilePicker {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!self.presentingViewController) {
            NSLog(@"No presenting view controller set for file picker");
            return;
        }

        // Create document picker for video files using legacy API
        // Use CFBridgingRelease to convert CFString constants to NSString
        NSArray *videoTypes = @[
            (__bridge NSString *)kUTTypeMovie,           // public.movie
            (__bridge NSString *)kUTTypeVideo,           // public.video
            (__bridge NSString *)kUTTypeMPEG4,           // public.mpeg-4
            @"public.mpeg-4",
            @"com.apple.quicktime-movie",
            @"public.avi"
        ];

        UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc]
                                                  initWithDocumentTypes:videoTypes
                                                  inMode:UIDocumentPickerModeOpen];
        picker.delegate = self;
        picker.allowsMultipleSelection = NO;

        if (@available(iOS 11.0, *)) {
            picker.shouldShowFileExtensions = YES;
        }

        [self.presentingViewController presentViewController:picker animated:YES completion:nil];
    });
}

#pragma mark - UIDocumentPickerDelegate

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    if (urls.count > 0) {
        NSURL *url = urls[0];

        // Start accessing security-scoped resource
        BOOL success = [url startAccessingSecurityScopedResource];

        NSString *path = url.path;
        NSLog(@"Selected video file: %@", path);

        // Load the video
        [self loadVideo:path];

        // Stop accessing after loading (the demuxer will have opened the file)
        if (success) {
            [url stopAccessingSecurityScopedResource];
        }
    }
}

- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller {
    NSLog(@"File picker cancelled");
}

#pragma mark - Frame Processing

- (void)startFrameTimer {
    [self stopFrameTimer];

    auto metadata = _demuxer->getMetadata();
    if (metadata.fps <= 0) {
        metadata.fps = 30.0; // Default
    }

    uint64_t intervalNs = static_cast<uint64_t>((1.0 / metadata.fps) * NSEC_PER_SEC);

    _frameTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, _processingQueue);
    dispatch_source_set_timer(_frameTimer,
                              dispatch_time(DISPATCH_TIME_NOW, 0),
                              intervalNs,
                              intervalNs / 10);

    __weak WebKitBridge *weakSelf = self;
    dispatch_source_set_event_handler(_frameTimer, ^{
        __strong WebKitBridge *strongSelf = weakSelf;
        if (strongSelf) {
            [strongSelf processAndSendFrame];
        }
    });

    dispatch_resume(_frameTimer);
}

- (void)stopFrameTimer {
    if (_frameTimer) {
        dispatch_source_cancel(_frameTimer);
        _frameTimer = nil;
    }
}

- (void)processAndSendFrame {
    if (!_demuxer->isOpen()) {
        return;
    }

    // Get next frame
    auto frameOpt = _demuxer->nextFrame();
    if (!frameOpt) {
        // End of video
        dispatch_async(dispatch_get_main_queue(), ^{
            self->_isPlaying = NO;
            [self stopFrameTimer];
            [self callJS:@"NativeVideo.onStateChange" withArgs:@[@"ended"]];
        });
        return;
    }

    kevsmoq::VideoFrame& frame = *frameOpt;

    // Process with shader
    kevsmoq::ProcessedFrame processed = _shaderProcessor->processFrame(frame);

    // Add text overlay if enabled
    if (_overlayEnabled) {
        _textRenderer->renderOverlay(processed);
    }

    // Send to JavaScript
    [self sendFrameToJS:processed];
}

- (void)sendFrameToJS:(const kevsmoq::ProcessedFrame&)frame {
    if (!frame.isValid()) {
        return;
    }

    // Convert frame data to base64 for transfer
    // Note: For production, you'd want to use a more efficient method
    // like shared memory or Metal texture sharing
    NSData *pixelData = [NSData dataWithBytes:frame.pixelData.data()
                                       length:frame.pixelData.size()];

    // Create metadata dictionary
    NSDictionary *metadata = @{
        @"width": @(frame.width),
        @"height": @(frame.height),
        @"frameNumber": @(frame.metadata.frameNumber),
        @"timecode": [NSString stringWithUTF8String:frame.metadata.timecodeString().c_str()],
        @"pts": @(static_cast<int64_t>(frame.metadata.timecodeSecs * 1000)),
        @"shader": [NSString stringWithUTF8String:frame.appliedShader.c_str()],
        @"hasOverlay": @(frame.hasOverlay)
    };

    // Send to main thread for JS execution
    dispatch_async(dispatch_get_main_queue(), ^{
        // Convert to ArrayBuffer via evaluateJavaScript
        NSString *base64 = [pixelData base64EncodedStringWithOptions:0];

        NSError *error = nil;
        NSData *metadataJSON = [NSJSONSerialization dataWithJSONObject:metadata options:0 error:&error];
        NSString *metadataStr = [[NSString alloc] initWithData:metadataJSON encoding:NSUTF8StringEncoding];

        NSString *js = [NSString stringWithFormat:
            @"(function() {"
            @"  var base64 = '%@';"
            @"  var binary = atob(base64);"
            @"  var len = binary.length;"
            @"  var bytes = new Uint8Array(len);"
            @"  for (var i = 0; i < len; i++) {"
            @"    bytes[i] = binary.charCodeAt(i);"
            @"  }"
            @"  var metadata = %@;"
            @"  if (window.NativeVideo && window.NativeVideo.onFrame) {"
            @"    window.NativeVideo.onFrame(bytes.buffer, metadata.width, metadata.height, metadata);"
            @"  }"
            @"})();",
            base64,
            metadataStr
        ];

        [self->_webView evaluateJavaScript:js completionHandler:nil];
    });
}

#pragma mark - JavaScript Communication

- (void)callJS:(NSString *)functionName withArgs:(NSArray *)args {
    dispatch_async(dispatch_get_main_queue(), ^{
        NSError *error = nil;
        NSData *argsData = [NSJSONSerialization dataWithJSONObject:args options:0 error:&error];
        NSString *argsStr = [[NSString alloc] initWithData:argsData encoding:NSUTF8StringEncoding];

        // Remove outer brackets and call function
        NSString *argsContent = [argsStr substringWithRange:NSMakeRange(1, argsStr.length - 2)];
        NSString *js = [NSString stringWithFormat:@"if (%@) { %@(%@); }", functionName, functionName, argsContent];

        [self->_webView evaluateJavaScript:js completionHandler:nil];
    });
}

- (void)sendErrorToJS:(NSString *)errorMessage {
    [self callJS:@"NativeVideo.onError" withArgs:@[errorMessage]];
}

- (void)sendVideoMetadata {
    auto metadata = _demuxer->getMetadata();

    NSDictionary *dict = @{
        @"width": @(metadata.width),
        @"height": @(metadata.height),
        @"fps": @(metadata.fps),
        @"duration": @(metadata.duration),
        @"frameCount": @(metadata.frameCount),
        @"codec": [NSString stringWithUTF8String:metadata.codecName.c_str()]
    };

    [self callJS:@"NativeVideo.onMetadata" withArgs:@[dict]];
}

- (void)sendAvailableShaders {
    NSArray *shaders = [self availableShaders];
    [self callJS:@"NativeVideo.onShaderList" withArgs:@[shaders]];
}

#pragma mark - Properties

- (NSString *)currentVideoPath {
    return _currentVideoPath;
}

- (NSString *)currentShader {
    return _currentShader;
}

@end
