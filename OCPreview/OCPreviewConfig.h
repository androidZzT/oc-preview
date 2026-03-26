//
//  OCPreviewConfig.h
//  OCPreview
//
//  Configuration for OCPreview library.

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// Preview window position on screen
typedef NS_ENUM(NSInteger, OCPreviewPosition) {
    OCPreviewPositionRight,   ///< Float on the right side
    OCPreviewPositionBottom,  ///< Float at the bottom
    OCPreviewPositionCenter,  ///< Centered overlay
};

@interface OCPreviewConfig : NSObject

/// Singleton instance
+ (instancetype)sharedConfig;

/// Preview window position. Default: OCPreviewPositionRight
@property (nonatomic, assign) OCPreviewPosition position;

/// Preview window size (per VC). Default: CGSizeMake(375, 667)
@property (nonatomic, assign) CGSize previewSize;

/// Max number of simultaneous preview windows. Default: 3
@property (nonatomic, assign) NSInteger maxPreviewCount;

/// Whether to auto-reload on save. Default: YES
@property (nonatomic, assign) BOOL autoReload;

/// Background color of preview container. Default: dark gray
@property (nonatomic, strong) UIColor *containerBackgroundColor;

/// Whether OCPreview is enabled. Set to NO in production builds.
@property (nonatomic, assign, getter=isEnabled) BOOL enabled;

@end

NS_ASSUME_NONNULL_END
