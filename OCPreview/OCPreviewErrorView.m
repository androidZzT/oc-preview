//
//  OCPreviewErrorView.m
//  OCPreview

#import "OCPreviewErrorView.h"

@interface OCPreviewErrorView ()
@property (nonatomic, strong) UILabel *iconLabel;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UITextView *errorTextView;
@end

@implementation OCPreviewErrorView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        [self setupUI];
        self.hidden = YES;
    }
    return self;
}

- (void)showError:(NSString *)errorMessage {
    self.errorTextView.text = errorMessage ?: @"Unknown compilation error.";
    self.hidden = NO;
}

- (void)clearError {
    self.errorTextView.text = nil;
    self.hidden = YES;
}

#pragma mark - UI Setup

- (void)setupUI {
    self.backgroundColor = [UIColor colorWithRed:0.18 green:0.05 blue:0.05 alpha:0.97];
    self.layer.cornerRadius = 8;
    self.layer.borderColor = [UIColor colorWithRed:0.8 green:0.2 blue:0.2 alpha:0.7].CGColor;
    self.layer.borderWidth = 1.5;

    self.iconLabel = [self makeLabelWithText:@"⚠️"
                                       font:[UIFont systemFontOfSize:24]
                                      color:[UIColor whiteColor]
                                  alignment:NSTextAlignmentCenter];

    self.titleLabel = [self makeLabelWithText:@"Compilation Error"
                                         font:[UIFont boldSystemFontOfSize:14]
                                        color:[UIColor colorWithRed:1.0 green:0.45 blue:0.45 alpha:1.0]
                                    alignment:NSTextAlignmentLeft];

    self.errorTextView = [[UITextView alloc] init];
    self.errorTextView.translatesAutoresizingMaskIntoConstraints = NO;
    self.errorTextView.backgroundColor = [UIColor clearColor];
    self.errorTextView.textColor = [UIColor colorWithRed:0.95 green:0.85 blue:0.85 alpha:1.0];
    self.errorTextView.font = [UIFont fontWithName:@"Menlo-Regular" size:11]
                              ?: [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightRegular];
    self.errorTextView.editable = NO;
    self.errorTextView.scrollEnabled = YES;

    [self addSubview:self.iconLabel];
    [self addSubview:self.titleLabel];
    [self addSubview:self.errorTextView];

    [NSLayoutConstraint activateConstraints:@[
        [self.iconLabel.topAnchor constraintEqualToAnchor:self.topAnchor constant:12],
        [self.iconLabel.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:12],
        [self.iconLabel.widthAnchor constraintEqualToConstant:30],

        [self.titleLabel.centerYAnchor constraintEqualToAnchor:self.iconLabel.centerYAnchor],
        [self.titleLabel.leadingAnchor constraintEqualToAnchor:self.iconLabel.trailingAnchor constant:8],
        [self.titleLabel.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-12],

        [self.errorTextView.topAnchor constraintEqualToAnchor:self.iconLabel.bottomAnchor constant:8],
        [self.errorTextView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:8],
        [self.errorTextView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-8],
        [self.errorTextView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-8],
    ]];
}

- (UILabel *)makeLabelWithText:(NSString *)text
                          font:(UIFont *)font
                         color:(UIColor *)color
                     alignment:(NSTextAlignment)alignment {
    UILabel *label = [[UILabel alloc] init];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.text = text;
    label.font = font;
    label.textColor = color;
    label.textAlignment = alignment;
    return label;
}

@end
