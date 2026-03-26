//
//  OCPreviewManager.h
//  OCPreview
//
//  The central coordinator for OCPreview.
//
//  Responsibilities:
//  1. FSEventStream: watch source directories for .m file changes
//  2. Scanner: detect @Preview annotations in changed files
//  3. Injection: trigger InjectionIII bundle to recompile & inject
//  4. Windows: create/update/destroy OCPreviewWindow instances
//  5. Error display: relay compile errors to affected windows

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface OCPreviewManager : NSObject

/// Shared singleton
+ (instancetype)sharedManager;

/// Start monitoring the given source directory for @Preview changes.
/// Call this once in your AppDelegate (DEBUG builds only).
/// @param sourceDirectory Absolute path to the root of your source files.
- (void)startWithSourceDirectory:(NSString *)sourceDirectory;

/// Stop monitoring and close all preview windows.
- (void)stop;

/// Whether the manager is currently active
@property (nonatomic, assign, readonly, getter=isRunning) BOOL running;

@end

NS_ASSUME_NONNULL_END
