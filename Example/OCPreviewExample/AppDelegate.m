//
//  AppDelegate.m
//  OCPreviewExample

#import "AppDelegate.h"

#ifdef DEBUG
#import "OCPreviewManager.h"
#import "OCPreviewConfig.h"
#endif

@implementation AppDelegate

- (BOOL)application:(UIApplication *)application
    didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {

    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [[UIViewController alloc] init];
    self.window.rootViewController.view.backgroundColor = UIColor.systemBackgroundColor;
    [self.window makeKeyAndVisible];

#ifdef DEBUG
    [self startOCPreview];
#endif

    return YES;
}

#ifdef DEBUG
- (void)startOCPreview {
    OCPreviewConfig *config = [OCPreviewConfig sharedConfig];
    config.position        = OCPreviewPositionRight;
    config.previewSize     = CGSizeMake(390, 720);
    config.maxPreviewCount = 3;

    // SOURCE_ROOT is injected by the build system via GCC_PREPROCESSOR_DEFINITIONS.
    // It points to the root of the source tree so OCPreviewManager can scan for
    // @Preview annotations and InjectionIII can watch the right directory.
#ifdef SOURCE_ROOT
    NSString *sourceRoot = @SOURCE_ROOT;
#else
    // Fallback: derive from the bundle path (works for most simulator builds)
    NSString *sourceRoot = [[NSBundle mainBundle].resourcePath
                            stringByDeletingLastPathComponent];
#endif

    NSLog(@"[OCPreviewExample] Starting OCPreview with sourceRoot: %@", sourceRoot);
    [[OCPreviewManager sharedManager] startWithSourceDirectory:sourceRoot];
}
#endif

@end
