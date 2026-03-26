//
//  OCPreviewWindow.m
//  OCPreview

#import "OCPreviewWindow.h"
#import "OCPreviewErrorView.h"
#import "OCPreviewConfig.h"

static CGFloat const kTitleBarHeight  = 40.0;
static CGFloat const kResizeHandleSize = 28.0;
static CGSize  const kMinWindowSize   = {220.0, 240.0};

// ── Private container VC ─────────────────────────────────────────────────────
// Using a real UIViewController as the root means the embedded VC gets a proper
// parent, and viewDidAppear/viewWillAppear fire correctly.
@interface _OCPreviewContainerVC : UIViewController
@property (nonatomic, strong) UIViewController *previewChild;
- (void)setPreviewChild:(UIViewController *)child;
@end

@implementation _OCPreviewContainerVC

- (void)setPreviewChild:(UIViewController *)child {
    if (_previewChild) {
        [_previewChild willMoveToParentViewController:nil];
        [_previewChild.view removeFromSuperview];
        [_previewChild removeFromParentViewController];
    }
    _previewChild = child;
    if (!child) return;

    [self addChildViewController:child];
    child.view.frame = self.view.bounds;
    child.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:child.view];
    [child didMoveToParentViewController:self];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    _previewChild.view.frame = self.view.bounds;
}

@end

// ────────────────────────────────────────────────────────────────────────────

@interface OCPreviewWindow ()

@property (nonatomic, copy,   readwrite) NSString *previewClassName;

// ── Title bar ──
@property (nonatomic, strong) UIView   *titleBar;
@property (nonatomic, strong) UILabel  *titleLabel;
@property (nonatomic, strong) UIButton *reloadButton;
@property (nonatomic, strong) UIButton *closeButton;

// ── Content ──
@property (nonatomic, strong) UIView *contentContainer;
@property (nonatomic, strong) _OCPreviewContainerVC *containerVC;
@property (nonatomic, strong) OCPreviewErrorView *errorView;

// ── Resize handle ──
@property (nonatomic, strong) UIView *resizeHandle;

// ── Gesture state ──
@property (nonatomic, assign) CGPoint panStartCenter;
@property (nonatomic, assign) CGRect  resizeStartFrame;

@end

@implementation OCPreviewWindow

- (instancetype)initWithClassName:(NSString *)className frame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _previewClassName = [className copy];
        [self buildWindow];
        [self loadViewController];
    }
    return self;
}

#pragma mark - Build

- (void)buildWindow {
    self.windowLevel = UIWindowLevelAlert + 100;
    self.backgroundColor = [OCPreviewConfig sharedConfig].containerBackgroundColor;
    self.layer.cornerRadius = 12;
    self.layer.masksToBounds = YES;
    self.layer.borderColor = [UIColor colorWithWhite:0.32 alpha:0.9].CGColor;
    self.layer.borderWidth = 1.0;

    [self buildTitleBar];
    [self buildContentContainer];
    [self buildErrorView];
    [self buildResizeHandle];

    self.hidden = NO;
    [self makeKeyAndVisible];
}

- (void)buildTitleBar {
    _titleBar = [[UIView alloc] initWithFrame:CGRectMake(0, 0,
                                                          self.bounds.size.width,
                                                          kTitleBarHeight)];
    _titleBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _titleBar.backgroundColor = [UIColor colorWithRed:0.10 green:0.10 blue:0.13 alpha:1.0];

    // Preview indicator dot
    UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(10, (kTitleBarHeight - 8) / 2.0, 8, 8)];
    dot.backgroundColor = [UIColor colorWithRed:0.3 green:0.85 blue:0.5 alpha:1.0];
    dot.layer.cornerRadius = 4;
    [_titleBar addSubview:dot];

    // Title label
    _titleLabel = [[UILabel alloc] init];
    _titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _titleLabel.text = _previewClassName;
    _titleLabel.font = [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightMedium];
    _titleLabel.textColor = [UIColor colorWithWhite:0.80 alpha:1.0];

    // Reload button
    _reloadButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _reloadButton.translatesAutoresizingMaskIntoConstraints = NO;
    [_reloadButton setTitle:@"↺" forState:UIControlStateNormal];
    [_reloadButton setTitleColor:[UIColor colorWithWhite:0.55 alpha:1.0] forState:UIControlStateNormal];
    _reloadButton.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightRegular];
    [_reloadButton addTarget:self action:@selector(reloadTapped) forControlEvents:UIControlEventTouchUpInside];

    // Close button
    _closeButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _closeButton.translatesAutoresizingMaskIntoConstraints = NO;
    [_closeButton setTitle:@"✕" forState:UIControlStateNormal];
    [_closeButton setTitleColor:[UIColor colorWithWhite:0.50 alpha:1.0] forState:UIControlStateNormal];
    _closeButton.titleLabel.font = [UIFont systemFontOfSize:11];
    [_closeButton addTarget:self action:@selector(closeTapped) forControlEvents:UIControlEventTouchUpInside];

    [_titleBar addSubview:_titleLabel];
    [_titleBar addSubview:_reloadButton];
    [_titleBar addSubview:_closeButton];

    [NSLayoutConstraint activateConstraints:@[
        [_titleLabel.centerYAnchor constraintEqualToAnchor:_titleBar.centerYAnchor],
        [_titleLabel.leadingAnchor constraintEqualToAnchor:_titleBar.leadingAnchor constant:24],
        [_titleLabel.trailingAnchor constraintEqualToAnchor:_reloadButton.leadingAnchor constant:-4],

        [_reloadButton.centerYAnchor constraintEqualToAnchor:_titleBar.centerYAnchor],
        [_reloadButton.trailingAnchor constraintEqualToAnchor:_closeButton.leadingAnchor constant:-2],
        [_reloadButton.widthAnchor constraintEqualToConstant:28],
        [_reloadButton.heightAnchor constraintEqualToConstant:28],

        [_closeButton.centerYAnchor constraintEqualToAnchor:_titleBar.centerYAnchor],
        [_closeButton.trailingAnchor constraintEqualToAnchor:_titleBar.trailingAnchor constant:-8],
        [_closeButton.widthAnchor constraintEqualToConstant:24],
        [_closeButton.heightAnchor constraintEqualToConstant:24],
    ]];

    // Drag gesture on title bar
    UIPanGestureRecognizer *drag = [[UIPanGestureRecognizer alloc]
                                    initWithTarget:self action:@selector(handleDrag:)];
    [_titleBar addGestureRecognizer:drag];

    [self addSubview:_titleBar];
}

- (void)buildContentContainer {
    CGFloat y = kTitleBarHeight;
    CGFloat h = MAX(self.bounds.size.height - kTitleBarHeight, 0);
    _contentContainer = [[UIView alloc] initWithFrame:CGRectMake(0, y,
                                                                   self.bounds.size.width, h)];
    _contentContainer.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _contentContainer.clipsToBounds = YES;

    _containerVC = [[_OCPreviewContainerVC alloc] init];
    _containerVC.view.frame = _contentContainer.bounds;
    _containerVC.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [_contentContainer addSubview:_containerVC.view];

    [self addSubview:_contentContainer];
}

- (void)buildErrorView {
    _errorView = [[OCPreviewErrorView alloc] initWithFrame:_contentContainer.bounds];
    _errorView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [_contentContainer addSubview:_errorView];
}

- (void)buildResizeHandle {
    CGFloat x = self.bounds.size.width  - kResizeHandleSize;
    CGFloat y = self.bounds.size.height - kResizeHandleSize;
    _resizeHandle = [[UIView alloc] initWithFrame:CGRectMake(x, y,
                                                              kResizeHandleSize,
                                                              kResizeHandleSize)];
    _resizeHandle.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleTopMargin;

    // Draw the ⠿ grip indicator
    CAShapeLayer *grip = [CAShapeLayer layer];
    UIBezierPath *path = [UIBezierPath bezierPath];
    CGFloat s = kResizeHandleSize;
    // Three diagonal lines
    for (NSInteger i = 1; i <= 3; i++) {
        CGFloat offset = s - (CGFloat)i * 6.0;
        [path moveToPoint:CGPointMake(s - 4, offset)];
        [path addLineToPoint:CGPointMake(offset, s - 4)];
    }
    grip.path   = path.CGPath;
    grip.strokeColor = [UIColor colorWithWhite:0.45 alpha:0.9].CGColor;
    grip.lineWidth   = 1.5;
    grip.lineCap     = kCALineCapRound;
    [_resizeHandle.layer addSublayer:grip];

    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc]
                                   initWithTarget:self action:@selector(handleResize:)];
    [_resizeHandle addGestureRecognizer:pan];

    [self addSubview:_resizeHandle];
}

#pragma mark - ViewController Loading

- (void)loadViewController {
    Class vcClass = NSClassFromString(self.previewClassName);
    if (!vcClass) {
        [self showCompilationError:[NSString stringWithFormat:
            @"Class '%@' not found in runtime.\n\n"
            @"• Make sure the file is in the current build target.\n"
            @"• The class name must match @implementation exactly.\n"
            @"• Try a Clean Build (⇧⌘K) if the class was recently renamed.",
            self.previewClassName]];
        return;
    }
    if (![vcClass isSubclassOfClass:[UIViewController class]]) {
        [self showCompilationError:[NSString stringWithFormat:
            @"'%@' is not a UIViewController subclass.", self.previewClassName]];
        return;
    }

    UIViewController *vc = [[vcClass alloc] init];
    _containerVC.previewChild = vc;
}

#pragma mark - Public API

- (void)reloadViewController {
    [self clearError];
    [self loadViewController];
    NSLog(@"[OCPreview] Reloaded %@", self.previewClassName);
}

- (void)showCompilationError:(NSString *)errorMessage {
    [_errorView showError:errorMessage];
}

- (void)clearError {
    [_errorView clearError];
}

- (void)hide {
    self.hidden = YES;
}

#pragma mark - Button Actions

- (void)closeTapped {
    self.hidden = YES;
    if ([self.delegate respondsToSelector:@selector(previewWindowDidClose:)]) {
        [self.delegate previewWindowDidClose:self];
    }
}

- (void)reloadTapped {
    [self reloadViewController];
    if ([self.delegate respondsToSelector:@selector(previewWindowDidRequestReload:)]) {
        [self.delegate previewWindowDidRequestReload:self];
    }
    // Brief flash animation to confirm
    [UIView animateWithDuration:0.12 animations:^{
        self.alpha = 0.5;
    } completion:^(BOOL finished) {
        [UIView animateWithDuration:0.18 animations:^{
            self.alpha = 1.0;
        }];
    }];
}

#pragma mark - Drag (title bar pan)

- (void)handleDrag:(UIPanGestureRecognizer *)pan {
    if (pan.state == UIGestureRecognizerStateBegan) {
        self.panStartCenter = self.center;
    }
    CGPoint delta = [pan translationInView:nil]; // use nil for absolute window-space delta
    CGPoint newCenter = CGPointMake(self.panStartCenter.x + delta.x,
                                   self.panStartCenter.y + delta.y);
    newCenter = [self clampCenter:newCenter forSize:self.bounds.size];
    self.center = newCenter;
}

#pragma mark - Resize (corner pan)

- (void)handleResize:(UIPanGestureRecognizer *)pan {
    if (pan.state == UIGestureRecognizerStateBegan) {
        self.resizeStartFrame = self.frame;
    }
    CGPoint delta = [pan translationInView:nil];
    CGRect start = self.resizeStartFrame;
    CGFloat newW = MAX(kMinWindowSize.width,  start.size.width  + delta.x);
    CGFloat newH = MAX(kMinWindowSize.height, start.size.height + delta.y);

    // Clamp to screen
    CGRect screen = UIScreen.mainScreen.bounds;
    newW = MIN(newW, screen.size.width  - start.origin.x - 4);
    newH = MIN(newH, screen.size.height - start.origin.y - 4);

    self.frame = CGRectMake(start.origin.x, start.origin.y, newW, newH);
}

#pragma mark - Helpers

- (CGPoint)clampCenter:(CGPoint)center forSize:(CGSize)size {
    CGRect screen = UIScreen.mainScreen.bounds;
    CGFloat halfW = size.width  / 2.0;
    CGFloat halfH = size.height / 2.0;
    return CGPointMake(
        MAX(halfW,                       MIN(screen.size.width  - halfW, center.x)),
        MAX(halfH + kTitleBarHeight / 2, MIN(screen.size.height - halfH, center.y))
    );
}

@end
