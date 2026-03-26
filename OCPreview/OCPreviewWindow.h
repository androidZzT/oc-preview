//
//  OCPreviewWindow.h
//  OCPreview
//
//  A floating, draggable, resizable preview window that hosts a single ViewController.
//
//  Features:
//  - Drag via title bar to reposition anywhere on screen
//  - Drag resize handle (bottom-right corner) to resize
//  - Reload button (↺) in title bar for manual hot-reload
//  - Error overlay when injection fails
//  - Clamps to screen bounds during drag/resize

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@class OCPreviewWindow;

@protocol OCPreviewWindowDelegate <NSObject>
@optional
- (void)previewWindowDidClose:(OCPreviewWindow *)window;
- (void)previewWindowDidRequestReload:(OCPreviewWindow *)window;
@end

@interface OCPreviewWindow : UIWindow

@property (nonatomic, copy, readonly) NSString *previewClassName;
@property (nonatomic, weak) id<OCPreviewWindowDelegate> delegate;

- (instancetype)initWithClassName:(NSString *)className
                            frame:(CGRect)frame NS_DESIGNATED_INITIALIZER;

- (instancetype)init NS_UNAVAILABLE;
- (instancetype)initWithFrame:(CGRect)frame NS_UNAVAILABLE;
- (instancetype)initWithWindowScene:(UIWindowScene *)windowScene NS_UNAVAILABLE;

/// Re-instantiate the VC after successful injection
- (void)reloadViewController;

/// Display a compilation error in place of the VC
- (void)showCompilationError:(NSString *)errorMessage;

/// Clear error overlay and restore VC view
- (void)clearError;

/// Hide the window (called by -stop)
- (void)hide;

@end

NS_ASSUME_NONNULL_END
