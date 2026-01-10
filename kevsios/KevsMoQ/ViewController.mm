//
//  ViewController.mm
//  KevsMoQ
//
//  Copyright (c) Pyrmont Brewery 2025. All rights reserved.
//  Author: Kevin Staunton-Lambert
//
//  WKWebView browser with URL bar, navigation controls, and video processing
//

#import "ViewController.h"
#import "Bridge/WebKitBridge.h"

@interface ViewController ()

#if TARGET_OS_IPHONE
@property (nonatomic, strong) UIStackView *navigationBar;
@property (nonatomic, strong) UIButton *backButton;
@property (nonatomic, strong) UIButton *forwardButton;
@property (nonatomic, strong) UIButton *refreshButton;
@property (nonatomic, strong) UIButton *goButton;
@property (nonatomic, strong) UIButton *videoButton;
@property (nonatomic, strong) UIActivityIndicatorView *loadingIndicator;
#else
@property (nonatomic, strong) NSStackView *navigationBar;
@property (nonatomic, strong) NSButton *backButton;
@property (nonatomic, strong) NSButton *forwardButton;
@property (nonatomic, strong) NSButton *refreshButton;
@property (nonatomic, strong) NSButton *goButton;
@property (nonatomic, strong) NSButton *videoButton;
@property (nonatomic, strong) NSProgressIndicator *loadingIndicator;
#endif

@property (nonatomic, strong) WebKitBridge *bridge;

@end

@implementation ViewController

- (void)viewDidLoad {
    [super viewDidLoad];

    [self setupNavigationBar];
    [self setupWebView];
    [self setupBridge];

    // Load default URL or show welcome message
    [self showWelcomeMessage];
}

#pragma mark - Setup Methods

- (void)setupNavigationBar {
#if TARGET_OS_IPHONE
    // iOS Navigation Bar
    self.navigationBar = [[UIStackView alloc] init];
    self.navigationBar.axis = UILayoutConstraintAxisHorizontal;
    self.navigationBar.spacing = 8;
    self.navigationBar.alignment = UIStackViewAlignmentCenter;
    self.navigationBar.distribution = UIStackViewDistributionFill;
    self.navigationBar.translatesAutoresizingMaskIntoConstraints = NO;
    self.navigationBar.backgroundColor = [UIColor systemBackgroundColor];

    // Back button
    self.backButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.backButton setImage:[UIImage systemImageNamed:@"chevron.left"] forState:UIControlStateNormal];
    [self.backButton addTarget:self action:@selector(goBack) forControlEvents:UIControlEventTouchUpInside];
    self.backButton.enabled = NO;

    // Forward button
    self.forwardButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.forwardButton setImage:[UIImage systemImageNamed:@"chevron.right"] forState:UIControlStateNormal];
    [self.forwardButton addTarget:self action:@selector(goForward) forControlEvents:UIControlEventTouchUpInside];
    self.forwardButton.enabled = NO;

    // Refresh button
    self.refreshButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.refreshButton setImage:[UIImage systemImageNamed:@"arrow.clockwise"] forState:UIControlStateNormal];
    [self.refreshButton addTarget:self action:@selector(refresh) forControlEvents:UIControlEventTouchUpInside];

    // URL text field
    self.urlTextField = [[UITextField alloc] init];
    self.urlTextField.borderStyle = UITextBorderStyleRoundedRect;
    self.urlTextField.placeholder = @"Enter URL";
    self.urlTextField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.urlTextField.autocorrectionType = UITextAutocorrectionTypeNo;
    self.urlTextField.keyboardType = UIKeyboardTypeURL;
    self.urlTextField.returnKeyType = UIReturnKeyGo;
    self.urlTextField.clearButtonMode = UITextFieldViewModeWhileEditing;
    self.urlTextField.delegate = (id<UITextFieldDelegate>)self;
    [self.urlTextField setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    // Go button
    self.goButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.goButton setTitle:@"Go" forState:UIControlStateNormal];
    [self.goButton addTarget:self action:@selector(goToURL) forControlEvents:UIControlEventTouchUpInside];

    // Video button - loads the test harness
    self.videoButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.videoButton setTitle:@"🎬 Test" forState:UIControlStateNormal];
    self.videoButton.accessibilityLabel = @"Load Video Test Harness";
    [self.videoButton addTarget:self action:@selector(loadVideoHarness) forControlEvents:UIControlEventTouchUpInside];

    // Loading indicator
    self.loadingIndicator = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    self.loadingIndicator.hidesWhenStopped = YES;

    // Add to stack
    [self.navigationBar addArrangedSubview:self.backButton];
    [self.navigationBar addArrangedSubview:self.forwardButton];
    [self.navigationBar addArrangedSubview:self.refreshButton];
    [self.navigationBar addArrangedSubview:self.urlTextField];
    [self.navigationBar addArrangedSubview:self.goButton];
    [self.navigationBar addArrangedSubview:self.videoButton];
    [self.navigationBar addArrangedSubview:self.loadingIndicator];

    [self.view addSubview:self.navigationBar];

    // Constraints
    [NSLayoutConstraint activateConstraints:@[
        [self.navigationBar.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:8],
        [self.navigationBar.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor constant:8],
        [self.navigationBar.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor constant:-8],
        [self.navigationBar.heightAnchor constraintEqualToConstant:44]
    ]];

#else
    // macOS Navigation Bar
    self.navigationBar = [[NSStackView alloc] init];
    self.navigationBar.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    self.navigationBar.spacing = 8;
    self.navigationBar.alignment = NSLayoutAttributeCenterY;
    self.navigationBar.distribution = NSStackViewDistributionFill;
    self.navigationBar.translatesAutoresizingMaskIntoConstraints = NO;

    // Back button
    self.backButton = [NSButton buttonWithImage:[NSImage imageWithSystemSymbolName:@"chevron.left" accessibilityDescription:@"Back"]
                                         target:self
                                         action:@selector(goBack)];
    self.backButton.bezelStyle = NSBezelStyleTexturedRounded;
    self.backButton.enabled = NO;

    // Forward button
    self.forwardButton = [NSButton buttonWithImage:[NSImage imageWithSystemSymbolName:@"chevron.right" accessibilityDescription:@"Forward"]
                                            target:self
                                            action:@selector(goForward)];
    self.forwardButton.bezelStyle = NSBezelStyleTexturedRounded;
    self.forwardButton.enabled = NO;

    // Refresh button
    self.refreshButton = [NSButton buttonWithImage:[NSImage imageWithSystemSymbolName:@"arrow.clockwise" accessibilityDescription:@"Refresh"]
                                            target:self
                                            action:@selector(refresh)];
    self.refreshButton.bezelStyle = NSBezelStyleTexturedRounded;

    // URL text field
    self.urlTextField = [[NSTextField alloc] init];
    self.urlTextField.placeholderString = @"Enter URL";
    self.urlTextField.bezelStyle = NSTextFieldRoundedBezel;
    self.urlTextField.target = self;
    self.urlTextField.action = @selector(goToURL);
    [self.urlTextField setContentHuggingPriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationHorizontal];

    // Go button
    self.goButton = [NSButton buttonWithTitle:@"Go" target:self action:@selector(goToURL)];
    self.goButton.bezelStyle = NSBezelStyleTexturedRounded;

    // Video button - loads the test harness
    self.videoButton = [NSButton buttonWithTitle:@"🎬 Test Harness" target:self action:@selector(loadVideoHarness)];
    self.videoButton.bezelStyle = NSBezelStyleTexturedRounded;
    self.videoButton.toolTip = @"Load Video Test Harness";

    // Loading indicator
    self.loadingIndicator = [[NSProgressIndicator alloc] init];
    self.loadingIndicator.style = NSProgressIndicatorStyleSpinning;
    self.loadingIndicator.displayedWhenStopped = NO;
    [self.loadingIndicator setControlSize:NSControlSizeSmall];

    // Add to stack
    [self.navigationBar addArrangedSubview:self.backButton];
    [self.navigationBar addArrangedSubview:self.forwardButton];
    [self.navigationBar addArrangedSubview:self.refreshButton];
    [self.navigationBar addArrangedSubview:self.urlTextField];
    [self.navigationBar addArrangedSubview:self.goButton];
    [self.navigationBar addArrangedSubview:self.videoButton];
    [self.navigationBar addArrangedSubview:self.loadingIndicator];

    [self.view addSubview:self.navigationBar];

    // Constraints
    [NSLayoutConstraint activateConstraints:@[
        [self.navigationBar.topAnchor constraintEqualToAnchor:self.view.topAnchor constant:8],
        [self.navigationBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:8],
        [self.navigationBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-8],
        [self.navigationBar.heightAnchor constraintEqualToConstant:32]
    ]];
#endif
}

- (void)setupWebView {
    // Configure WKWebView
    WKWebViewConfiguration *config = [[WKWebViewConfiguration alloc] init];
    config.allowsInlineMediaPlayback = YES;

#if TARGET_OS_IPHONE
    config.mediaTypesRequiringUserActionForPlayback = WKAudiovisualMediaTypeNone;
#endif

    // Add script message handler for video bridge
    WKUserContentController *contentController = [[WKUserContentController alloc] init];
    [contentController addScriptMessageHandler:self name:@"video"];
    config.userContentController = contentController;

    self.webView = [[WKWebView alloc] initWithFrame:CGRectZero configuration:config];
    self.webView.navigationDelegate = self;
    self.webView.UIDelegate = self;
    self.webView.translatesAutoresizingMaskIntoConstraints = NO;
    self.webView.allowsBackForwardNavigationGestures = YES;

    // Add KVO observers for navigation state
    [self.webView addObserver:self forKeyPath:@"canGoBack" options:NSKeyValueObservingOptionNew context:nil];
    [self.webView addObserver:self forKeyPath:@"canGoForward" options:NSKeyValueObservingOptionNew context:nil];
    [self.webView addObserver:self forKeyPath:@"URL" options:NSKeyValueObservingOptionNew context:nil];
    [self.webView addObserver:self forKeyPath:@"loading" options:NSKeyValueObservingOptionNew context:nil];

    [self.view addSubview:self.webView];

    // Constraints
#if TARGET_OS_IPHONE
    [NSLayoutConstraint activateConstraints:@[
        [self.webView.topAnchor constraintEqualToAnchor:self.navigationBar.bottomAnchor constant:8],
        [self.webView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.webView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.webView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];
#else
    [NSLayoutConstraint activateConstraints:@[
        [self.webView.topAnchor constraintEqualToAnchor:self.navigationBar.bottomAnchor constant:8],
        [self.webView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.webView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.webView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];
#endif
}

- (void)setupBridge {
    self.bridge = [[WebKitBridge alloc] initWithWebView:self.webView];
    self.bridge.presentingViewController = self;
}

#pragma mark - Navigation Actions

- (void)goBack {
    if (self.webView.canGoBack) {
        [self.webView goBack];
    }
}

- (void)goForward {
    if (self.webView.canGoForward) {
        [self.webView goForward];
    }
}

- (void)refresh {
    [self.webView reload];
}

- (void)goToURL {
#if TARGET_OS_IPHONE
    NSString *urlString = self.urlTextField.text;
    [self.urlTextField resignFirstResponder];
#else
    NSString *urlString = self.urlTextField.stringValue;
#endif
    [self loadURL:urlString];
}

- (void)loadURL:(NSString *)urlString {
    if (!urlString || urlString.length == 0) return;

    // Add https:// if no scheme present
    if (![urlString hasPrefix:@"http://"] && ![urlString hasPrefix:@"https://"] && ![urlString hasPrefix:@"file://"]) {
        // Check if it's localhost
        if ([urlString hasPrefix:@"localhost"] || [urlString hasPrefix:@"127.0.0.1"]) {
            urlString = [@"http://" stringByAppendingString:urlString];
        } else {
            urlString = [@"https://" stringByAppendingString:urlString];
        }
    }

    NSURL *url = [NSURL URLWithString:urlString];
    if (url) {
        NSURLRequest *request = [NSURLRequest requestWithURL:url];
        [self.webView loadRequest:request];
    }
}

- (void)showWelcomeMessage {
    NSString *html = @"<!DOCTYPE html>"
    "<html><head><meta name='viewport' content='width=device-width, initial-scale=1.0'><style>"
    "body { font-family: -apple-system; background: #1a1a2e; color: #eaeaea; display: flex; "
    "align-items: center; justify-content: center; height: 100vh; margin: 0; text-align: center; }"
    ".container { max-width: 500px; padding: 40px; }"
    "h1 { color: #e94560; margin-bottom: 20px; }"
    "p { line-height: 1.6; margin: 15px 0; }"
    ".button { display: inline-block; background: #e94560; color: white; padding: 12px 24px; "
    "border-radius: 8px; text-decoration: none; margin: 20px 10px; font-weight: 600; }"
    ".icon { font-size: 48px; margin-bottom: 20px; }"
    "</style></head><body>"
    "<div class='container'>"
    "<div class='icon'>🎬</div>"
    "<h1>KevsMoQ Video Browser</h1>"
    "<p>Welcome! This app combines a web browser with native video processing.</p>"
    "<p><strong>Quick Start:</strong></p>"
    "<p>• Tap <strong>🎬 Test</strong> to load the video test harness</p>"
    "<p>• Or browse to <strong>pyrmontbrewery.com</strong></p>"
    "<p>• Or enter any URL above (including localhost)</p>"
    "</div></body></html>";

    [self.webView loadHTMLString:html baseURL:nil];
}

- (void)loadVideoHarness {
    // Try to load from bundle first
    NSURL *harnessURL = [[NSBundle mainBundle] URLForResource:@"video_harness" withExtension:@"html"];

    if (!harnessURL) {
        // Try with subdirectory
        harnessURL = [[NSBundle mainBundle] URLForResource:@"video_harness" withExtension:@"html" subdirectory:@"Resources"];
    }

    if (harnessURL) {
        NSLog(@"Loading video harness from: %@", harnessURL);
        [self.webView loadFileURL:harnessURL allowingReadAccessToURL:harnessURL.URLByDeletingLastPathComponent];
    } else {
        NSLog(@"Video harness HTML not found in bundle - loading inline version");

        // Fallback: Load inline HTML from file system (for testing)
        NSString *filePath = @"/Users/klambert/workspace/github_pyrmontbrewery/kevsiosmoq/KevsMoQ/KevsMoQ/Resources/video_harness.html";
        NSError *error = nil;
        NSString *htmlContent = [NSString stringWithContentsOfFile:filePath encoding:NSUTF8StringEncoding error:&error];

        if (htmlContent) {
            NSLog(@"Loaded HTML from file system");
            NSURL *baseURL = [NSURL fileURLWithPath:[filePath stringByDeletingLastPathComponent]];
            [self.webView loadHTMLString:htmlContent baseURL:baseURL];
        } else {
            // Show error message
            NSString *errorHTML = @"<!DOCTYPE html><html><head><style>"
            "body { font-family: -apple-system; background: #1a1a2e; color: #eaeaea; "
            "display: flex; align-items: center; justify-content: center; height: 100vh; margin: 0; text-align: center; }"
            ".error { background: #f87171; color: white; padding: 20px; border-radius: 8px; max-width: 400px; }"
            "code { background: rgba(0,0,0,0.3); padding: 2px 6px; border-radius: 4px; }"
            "</style></head><body><div class='error'>"
            "<h2>⚠️ Error</h2>"
            "<p>Video harness HTML not found in bundle.</p>"
            "<p><strong>To fix:</strong></p>"
            "<ol style='text-align: left;'>"
            "<li>In Xcode, right-click on KevsMoQ folder</li>"
            "<li>Select 'Add Files to KevsMoQ...'</li>"
            "<li>Add <code>Resources/video_harness.html</code></li>"
            "<li>Make sure 'KevsMoQ' target is checked</li>"
            "<li>Rebuild and run</li>"
            "</ol>"
            "</div></body></html>";
            [self.webView loadHTMLString:errorHTML baseURL:nil];
        }
    }
}

#pragma mark - KVO

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary<NSKeyValueChangeKey,id> *)change context:(void *)context {
    if (object == self.webView) {
        if ([keyPath isEqualToString:@"canGoBack"]) {
            self.backButton.enabled = self.webView.canGoBack;
        } else if ([keyPath isEqualToString:@"canGoForward"]) {
            self.forwardButton.enabled = self.webView.canGoForward;
        } else if ([keyPath isEqualToString:@"URL"]) {
            NSString *urlString = self.webView.URL.absoluteString ?: @"";
#if TARGET_OS_IPHONE
            self.urlTextField.text = urlString;
#else
            self.urlTextField.stringValue = urlString;
#endif
        } else if ([keyPath isEqualToString:@"loading"]) {
            if (self.webView.isLoading) {
                [self.loadingIndicator startAnimating];
            } else {
                [self.loadingIndicator stopAnimating];
            }
        }
    }
}

- (void)dealloc {
    [self.webView removeObserver:self forKeyPath:@"canGoBack"];
    [self.webView removeObserver:self forKeyPath:@"canGoForward"];
    [self.webView removeObserver:self forKeyPath:@"URL"];
    [self.webView removeObserver:self forKeyPath:@"loading"];
}

#pragma mark - WKNavigationDelegate

- (void)webView:(WKWebView *)webView didStartProvisionalNavigation:(WKNavigation *)navigation {
    [self.loadingIndicator startAnimating];
}

- (void)webView:(WKWebView *)webView didFinishNavigation:(WKNavigation *)navigation {
    [self.loadingIndicator stopAnimating];
}

- (void)webView:(WKWebView *)webView didFailNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    [self.loadingIndicator stopAnimating];
    NSLog(@"Navigation failed: %@", error.localizedDescription);
}

- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    [self.loadingIndicator stopAnimating];
    NSLog(@"Provisional navigation failed: %@", error.localizedDescription);
}

#pragma mark - WKUIDelegate

- (WKWebView *)webView:(WKWebView *)webView createWebViewWithConfiguration:(WKWebViewConfiguration *)configuration forNavigationAction:(WKNavigationAction *)navigationAction windowFeatures:(WKWindowFeatures *)windowFeatures {
    // Handle target="_blank" links by loading in current webview
    if (!navigationAction.targetFrame.isMainFrame) {
        [webView loadRequest:navigationAction.request];
    }
    return nil;
}

#pragma mark - WKScriptMessageHandler

- (void)userContentController:(WKUserContentController *)userContentController didReceiveScriptMessage:(WKScriptMessage *)message {
    if ([message.name isEqualToString:@"video"]) {
        [self.bridge handleMessage:message.body];
    }
}

#pragma mark - UITextFieldDelegate (iOS)

#if TARGET_OS_IPHONE
- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [self goToURL];
    return YES;
}
#endif

@end
