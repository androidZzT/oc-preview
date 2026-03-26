//
//  OCPreview.h
//  OCPreview
//
//  Umbrella header — import this single header to use the full library.
//
//  Quick Start:
//  1. Add OCPreview to your Podfile (DEBUG only):
//       pod 'OCPreview', :configurations => ['Debug']
//
//  2. In AppDelegate.m:
//       #ifdef DEBUG
//       #import <OCPreview/OCPreview.h>
//       #endif
//
//       - (BOOL)application:(UIApplication *)application
//           didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
//           #ifdef DEBUG
//           [[OCPreviewManager sharedManager] startWithSourceDirectory:SOURCE_ROOT];
//           #endif
//           return YES;
//       }
//
//  3. In any ViewController .m file, add the @Preview annotation:
//       // @Preview
//       @implementation MyViewController
//       ...
//
//  4. Run in the Simulator, make changes, save → the preview auto-updates.

#import <OCPreview/OCPreviewManager.h>
#import <OCPreview/OCPreviewConfig.h>
#import <OCPreview/OCPreviewWindow.h>
#import <OCPreview/OCPreviewScanner.h>
#import <OCPreview/OCPreviewErrorView.h>
