//
//  WebKitBridge.h
//  KevsMoQ
//
//  Copyright (c) Pyrmont Brewery 2025. All rights reserved.
//  Author: Kevin Staunton-Lambert
//
//  WebKit bridge for native video processing to HTML5 canvas
//

#import <Foundation/Foundation.h>
#import <WebKit/WebKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface WebKitBridge : NSObject

/// Initialize with a WKWebView for frame delivery
- (instancetype)initWithWebView:(WKWebView *)webView;

/// Set the view controller for presenting file picker
@property (nonatomic, weak) UIViewController *presentingViewController;

/// Handle incoming message from JavaScript
- (void)handleMessage:(id)message;

/// Load a video file for processing
- (void)loadVideo:(NSString *)path;

/// Start video playback
- (void)play;

/// Pause video playback
- (void)pause;

/// Seek to time in milliseconds
- (void)seekTo:(NSInteger)milliseconds;

/// Set the current shader effect
- (void)setShader:(NSString *)shaderName;

/// Set shader intensity (0-1)
- (void)setIntensity:(float)intensity;

/// Enable/disable text overlay
- (void)setOverlayEnabled:(BOOL)enabled;

/// Show file picker to select video
- (void)showFilePicker;

/// Get list of available shaders
- (NSArray<NSString *> *)availableShaders;

/// Check if video is currently playing
@property (nonatomic, readonly) BOOL isPlaying;

/// Current video file path
@property (nonatomic, readonly, nullable) NSString *currentVideoPath;

/// Current shader name
@property (nonatomic, readonly) NSString *currentShader;

@end

NS_ASSUME_NONNULL_END
