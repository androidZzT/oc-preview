//
//  OCPreviewConfig.m
//  OCPreview

#import "OCPreviewConfig.h"

@implementation OCPreviewConfig

+ (instancetype)sharedConfig {
    static OCPreviewConfig *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[OCPreviewConfig alloc] initWithDefaults];
    });
    return instance;
}

- (instancetype)initWithDefaults {
    self = [super init];
    if (self) {
        _position = OCPreviewPositionRight;
        _previewSize = CGSizeMake(375, 667);
        _maxPreviewCount = 3;
        _autoReload = YES;
        _containerBackgroundColor = [UIColor colorWithRed:0.12 green:0.12 blue:0.13 alpha:1.0];
#ifdef DEBUG
        _enabled = YES;
#else
        _enabled = NO;
#endif
    }
    return self;
}

@end
