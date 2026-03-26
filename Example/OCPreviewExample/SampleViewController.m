//
//  SampleViewController.m
//  OCPreviewExample
//
//  The `// @Preview` annotation on the line immediately before
//  `@implementation` tells OCPreview to open a live preview window for this VC.

#import "SampleViewController.h"

// @Preview
@implementation SampleViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor systemBackgroundColor];
    [self buildUI];
}

- (void)buildUI {
    // --- Card container ---
    UIView *card = [[UIView alloc] init];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    card.backgroundColor = [UIColor systemBlue];
    card.layer.cornerRadius = 16;

    // --- Title label ---
    UILabel *title = [[UILabel alloc] init];
    title.translatesAutoresizingMaskIntoConstraints = NO;
    title.text = @"OCPreview";
    title.font = [UIFont boldSystemFontOfSize:24];
    title.textColor = [UIColor whiteColor];
    title.textAlignment = NSTextAlignmentCenter;

    // --- Subtitle ---
    UILabel *subtitle = [[UILabel alloc] init];
    subtitle.translatesAutoresizingMaskIntoConstraints = NO;
    subtitle.text = @"Edit & save — see changes instantly";
    subtitle.font = [UIFont systemFontOfSize:14];
    subtitle.textColor = [UIColor colorWithWhite:0.9 alpha:1.0];
    subtitle.textAlignment = NSTextAlignmentCenter;
    subtitle.numberOfLines = 0;

    [card addSubview:title];
    [card addSubview:subtitle];
    [self.view addSubview:card];

    [NSLayoutConstraint activateConstraints:@[
        [card.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [card.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
        [card.widthAnchor constraintEqualToAnchor:self.view.widthAnchor multiplier:0.85],
        [card.heightAnchor constraintEqualToConstant:140],

        [title.centerXAnchor constraintEqualToAnchor:card.centerXAnchor],
        [title.topAnchor constraintEqualToAnchor:card.topAnchor constant:28],

        [subtitle.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:10],
        [subtitle.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:16],
        [subtitle.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-16],
    ]];
}

@end
