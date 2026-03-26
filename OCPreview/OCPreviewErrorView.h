//
//  OCPreviewErrorView.h
//  OCPreview
//
//  Displays compilation errors inside a preview window when injection fails.

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface OCPreviewErrorView : UIView

/// Show a compilation error message
- (void)showError:(NSString *)errorMessage;

/// Clear error and hide
- (void)clearError;

@end

NS_ASSUME_NONNULL_END
