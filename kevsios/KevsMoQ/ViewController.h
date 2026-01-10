//
//  ViewController.h
//  KevsMoQ
//
//  Copyright (c) Pyrmont Brewery 2025. All rights reserved.
//  Author: Kevin Staunton-Lambert
//
//  WKWebView browser with URL bar and video processing controls
//

#import "Platform/PlatformTypes.h"

@class VideoPlayerController;

@interface ViewController : PlatformViewController <WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler>

@property (nonatomic, strong) WKWebView *webView;
@property (nonatomic, strong) PlatformTextField *urlTextField;
@property (nonatomic, strong) VideoPlayerController *videoController;

- (void)loadURL:(NSString *)urlString;
- (void)loadVideoHarness;

@end
