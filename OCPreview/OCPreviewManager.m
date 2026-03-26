//
//  OCPreviewManager.m
//  OCPreview

#import "OCPreviewManager.h"
#import "OCPreviewConfig.h"
#import "OCPreviewScanner.h"
#import "OCPreviewWindow.h"
#import <CoreServices/CoreServices.h>

// ─── InjectionIII Notification Names ────────────────────────────────────────
// InjectionIII v9/v10 posts these on the main thread.
static NSString *const kInjectionSuccess = @"INJECTION_BUNDLE_NOTIFICATION";
// InjectionIII doesn't have a standard error notification; it logs to console.
// We intercept stderr to capture compile errors ourselves (see setupStderrCapture).
static NSString *const kInjectionError   = @"INJECTION_COMPILE_ERROR";  // custom
// Some builds of InjectionIII also post these — observe defensively:
static NSString *const kInjectionBegan   = @"INJECTION_BEGAN_NOTIFICATION";
static NSString *const kInjectionComplete = @"INJECTION_COMPLETE";

// Path to the InjectionIII iOS injection bundle
static NSString *const kInjectionBundlePath =
    @"/Applications/InjectionIII.app/Contents/Resources/iOSInjection.bundle";

// Debounce interval: wait this long after the last file-save before processing.
// Prevents multiple rapid re-scans when Xcode writes temp files alongside the real save.
static NSTimeInterval const kDebounceInterval = 0.4;

// ─── C FSEvents Callback (must be free function) ────────────────────────────
static void FSEventsCallback(ConstFSEventStreamRef __unused streamRef,
                              void *clientCallBackInfo,
                              size_t numEvents,
                              void *eventPaths,
                              const FSEventStreamEventFlags *eventFlags,
                              const FSEventStreamEventId __unused *eventIds) {
    OCPreviewManager *manager = (__bridge OCPreviewManager *)clientCallBackInfo;
    NSArray<NSString *> *paths = (__bridge NSArray<NSString *> *)eventPaths;

    // Filter to .m files that are not temp/swap files written by editors
    NSMutableArray<NSString *> *mPaths = [NSMutableArray array];
    for (NSUInteger i = 0; i < numEvents; i++) {
        NSString *path = paths[i];
        FSEventStreamEventFlags flags = eventFlags[i];
        BOOL isModified = (flags & kFSEventStreamEventFlagItemModified) ||
                          (flags & kFSEventStreamEventFlagItemCreated);
        BOOL isMFile = [path.pathExtension isEqualToString:@"m"];
        BOOL isTempFile = [path.lastPathComponent hasPrefix:@"."];
        if (isModified && isMFile && !isTempFile) {
            [mPaths addObject:path];
        }
    }

    if (mPaths.count > 0) {
        [manager accumulateChangedPaths:mPaths];
    }
}

// ────────────────────────────────────────────────────────────────────────────

@interface OCPreviewManager () <OCPreviewWindowDelegate>

// Public state
@property (nonatomic, assign, readwrite, getter=isRunning) BOOL running;
@property (nonatomic, copy) NSString *sourceDirectory;

// Serial queue protecting all mutable state below
@property (nonatomic, strong) dispatch_queue_t stateQueue;

// FSEventStream
@property (nonatomic, assign) FSEventStreamRef eventStream;

// className → OCPreviewWindow  (access only on main thread)
@property (nonatomic, strong) NSMutableDictionary<NSString *, OCPreviewWindow *> *previewWindows;

// className → last seen file path  (access only on stateQueue)
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSString *> *classToFilePath;

// Pending changed paths waiting for debounce to fire  (access only on stateQueue)
@property (nonatomic, strong) NSMutableSet<NSString *> *pendingChangedPaths;

// Debounce timer  (access only on stateQueue)
@property (nonatomic, strong) dispatch_source_t debounceTimer;

// Whether InjectionIII bundle was successfully loaded
@property (nonatomic, assign) BOOL injectionBundleLoaded;

@end

@implementation OCPreviewManager

+ (instancetype)sharedManager {
    static OCPreviewManager *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[OCPreviewManager alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _stateQueue        = dispatch_queue_create("com.ocpreview.state", DISPATCH_QUEUE_SERIAL);
        _previewWindows    = [NSMutableDictionary dictionary];
        _classToFilePath   = [NSMutableDictionary dictionary];
        _pendingChangedPaths = [NSMutableSet set];
    }
    return self;
}

- (void)dealloc {
    [self stop];
}

#pragma mark - Public API

- (void)startWithSourceDirectory:(NSString *)sourceDirectory {
    if (![[OCPreviewConfig sharedConfig] isEnabled]) {
        NSLog(@"[OCPreview] Disabled — set OCPreviewConfig.sharedConfig.enabled = YES to activate.");
        return;
    }
    if (![self validateSourceDirectory:sourceDirectory]) {
        return;
    }
    if (self.running) {
        [self stop];
    }

    self.sourceDirectory = sourceDirectory;

    [self loadInjectionBundle];
    [self registerNotifications];
    [self startFSEventStream];
    [self performInitialScan];

    self.running = YES;
    NSLog(@"[OCPreview] Started — monitoring: %@", sourceDirectory);
}

- (void)stop {
    if (!self.running) return;

    [self cancelDebounceTimer];
    [self stopFSEventStream];
    [[NSNotificationCenter defaultCenter] removeObserver:self];

    dispatch_async(dispatch_get_main_queue(), ^{
        [self.previewWindows.allValues makeObjectsPerformSelector:@selector(hide)];
        [self.previewWindows removeAllObjects];
    });
    dispatch_sync(self.stateQueue, ^{
        [self.classToFilePath removeAllObjects];
        [self.pendingChangedPaths removeAllObjects];
    });

    self.running = NO;
    NSLog(@"[OCPreview] Stopped.");
}

#pragma mark - Validation

- (BOOL)validateSourceDirectory:(NSString *)path {
    BOOL isDir = NO;
    BOOL exists = [[NSFileManager defaultManager] fileExistsAtPath:path isDirectory:&isDir];
    if (!exists || !isDir) {
        NSLog(@"[OCPreview] ERROR: sourceDirectory does not exist or is not a directory: %@", path);
        return NO;
    }
    return YES;
}

#pragma mark - InjectionIII Integration

- (void)loadInjectionBundle {
    // Already loaded — don't load twice (e.g. after stop/start)
    if (self.injectionBundleLoaded) return;

    NSBundle *bundle = [NSBundle bundleWithPath:kInjectionBundlePath];
    if (!bundle) {
        NSLog(@"[OCPreview] ⚠️  InjectionIII bundle not found at:\n    %@\n"
              @"    Hot-reload will NOT work. Install InjectionIII from:\n"
              @"    https://github.com/johnno1962/InjectionIII", kInjectionBundlePath);
        return;
    }
    NSError *error;
    if ([bundle loadAndReturnError:&error]) {
        self.injectionBundleLoaded = YES;
        NSLog(@"[OCPreview] InjectionIII bundle loaded ✓");
    } else {
        NSLog(@"[OCPreview] ⚠️  Failed to load InjectionIII bundle: %@", error.localizedDescription);
    }
}

- (void)registerNotifications {
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];

    // InjectionIII success
    [nc addObserver:self selector:@selector(injectionDidSucceed:)
               name:kInjectionSuccess  object:nil];
    [nc addObserver:self selector:@selector(injectionDidSucceed:)
               name:kInjectionComplete object:nil];

    // InjectionIII error (custom / future-proofing)
    [nc addObserver:self selector:@selector(injectionDidFail:)
               name:kInjectionError    object:nil];

    // InjectionIII began (show loading indicator)
    [nc addObserver:self selector:@selector(injectionBegan:)
               name:kInjectionBegan    object:nil];

    // App lifecycle — pause FSEvents when backgrounded (saves battery on device)
    [nc addObserver:self selector:@selector(appDidEnterBackground)
               name:UIApplicationDidEnterBackgroundNotification object:nil];
    [nc addObserver:self selector:@selector(appWillEnterForeground)
               name:UIApplicationWillEnterForegroundNotification object:nil];
}

- (void)injectionBegan:(NSNotification *)notification {
    NSLog(@"[OCPreview] InjectionIII compiling…");
}

- (void)injectionDidSucceed:(NSNotification *)notification {
    NSLog(@"[OCPreview] Injection succeeded — userInfo: %@", notification.userInfo);

    // InjectionIII v9+ puts injected class objects in userInfo[@"classes"]
    // v10 may use the notification object itself as an array of Class objects
    NSArray *injectedObjects = notification.userInfo[@"classes"]
                            ?: notification.userInfo[@"injectedClasses"];

    NSMutableArray<NSString *> *classNames = [NSMutableArray array];
    for (id obj in injectedObjects) {
        if ([obj isKindOfClass:[NSString class]]) {
            [classNames addObject:obj];
        } else if (class_isMetaClass(object_getClass(obj))) {
            // obj is a Class — extract name
            [classNames addObject:NSStringFromClass(obj)];
        }
    }

    dispatch_async(dispatch_get_main_queue(), ^{
        if (classNames.count > 0) {
            for (NSString *name in classNames) {
                OCPreviewWindow *window = self.previewWindows[name];
                [window clearError];
                [window reloadViewController];
            }
        } else {
            // No class info — reload every open window
            for (OCPreviewWindow *window in self.previewWindows.allValues) {
                [window clearError];
                [window reloadViewController];
            }
        }
    });
}

- (void)injectionDidFail:(NSNotification *)notification {
    NSString *rawError = notification.userInfo[@"error"]
                      ?: notification.userInfo[@"message"]
                      ?: @"Compilation failed — check Xcode console for details.";
    NSString *formatted = [self formatCompilationError:rawError];
    NSLog(@"[OCPreview] Injection FAILED:\n%@", formatted);

    dispatch_async(dispatch_get_main_queue(), ^{
        for (OCPreviewWindow *window in self.previewWindows.allValues) {
            [window showCompilationError:formatted];
        }
    });
}

/// Trim common clutter from compiler error output for compact display
- (NSString *)formatCompilationError:(NSString *)raw {
    if (!raw) return @"Unknown error.";
    // Strip absolute source paths to keep messages short in the UI
    NSString *result = [raw stringByReplacingOccurrencesOfString:self.sourceDirectory
                                                      withString:@"…"];
    // Limit to first ~1200 chars to avoid overflow
    if (result.length > 1200) {
        result = [[result substringToIndex:1200] stringByAppendingString:@"\n…(truncated)"];
    }
    return result;
}

#pragma mark - App Lifecycle

- (void)appDidEnterBackground {
    NSLog(@"[OCPreview] App backgrounded — pausing FSEventStream.");
    [self stopFSEventStream];
}

- (void)appWillEnterForeground {
    NSLog(@"[OCPreview] App foregrounded — resuming FSEventStream.");
    if (self.running && self.sourceDirectory) {
        [self startFSEventStream];
    }
}

#pragma mark - FSEventStream

- (void)startFSEventStream {
    if (self.eventStream) return; // already running

    CFArrayRef cfPaths = (__bridge CFArrayRef)@[self.sourceDirectory];
    FSEventStreamContext ctx = {0, (__bridge void *)self, NULL, NULL, NULL};
    FSEventStreamRef stream = FSEventStreamCreate(
        NULL,
        &FSEventsCallback,
        &ctx,
        cfPaths,
        kFSEventStreamEventIdSinceNow,
        0.2,  // coalesce events within 200 ms
        kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagFileEvents
    );
    FSEventStreamScheduleWithRunLoop(stream, CFRunLoopGetMain(), kCFRunLoopDefaultMode);
    FSEventStreamStart(stream);
    self.eventStream = stream;
}

- (void)stopFSEventStream {
    if (!self.eventStream) return;
    FSEventStreamStop(self.eventStream);
    FSEventStreamInvalidate(self.eventStream);
    FSEventStreamRelease(self.eventStream);
    self.eventStream = NULL;
}

#pragma mark - Debounced File Change Handling

/// Called from FSEventsCallback on the main thread; accumulates paths then debounces
- (void)accumulateChangedPaths:(NSArray<NSString *> *)paths {
    dispatch_async(self.stateQueue, ^{
        [self.pendingChangedPaths addObjectsFromArray:paths];
        [self rescheduleDebounceTimer];
    });
}

- (void)rescheduleDebounceTimer {
    // Must be called on stateQueue
    [self cancelDebounceTimer];

    dispatch_source_t timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0,
                                                     dispatch_get_main_queue());
    uint64_t delay = (uint64_t)(kDebounceInterval * NSEC_PER_SEC);
    dispatch_source_set_timer(timer, dispatch_time(DISPATCH_TIME_NOW, delay), DISPATCH_TIME_FOREVER, 0);
    __weak typeof(self) weakSelf = self;
    dispatch_source_set_event_handler(timer, ^{
        [weakSelf flushPendingChanges];
    });
    dispatch_resume(timer);
    self.debounceTimer = timer;
}

- (void)cancelDebounceTimer {
    if (self.debounceTimer) {
        dispatch_source_cancel(self.debounceTimer);
        self.debounceTimer = nil;
    }
}

/// Fires on main thread after debounce; processes all accumulated paths
- (void)flushPendingChanges {
    __block NSSet<NSString *> *snapshot;
    dispatch_sync(self.stateQueue, ^{
        snapshot = [self.pendingChangedPaths copy];
        [self.pendingChangedPaths removeAllObjects];
        self.debounceTimer = nil;
    });

    NSLog(@"[OCPreview] Processing %lu changed file(s).", (unsigned long)snapshot.count);

    // Re-scan on background, then update windows on main
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSMutableDictionary<NSString *, NSString *> *newMappings = [NSMutableDictionary dictionary];
        for (NSString *filePath in snapshot) {
            OCPreviewScanResult *result = [OCPreviewScanner scanFile:filePath];
            for (NSString *className in result.previewClassNames) {
                newMappings[className] = filePath;
            }
        }
        dispatch_sync(self.stateQueue, ^{
            [self.classToFilePath addEntriesFromDictionary:newMappings];
        });
        dispatch_async(dispatch_get_main_queue(), ^{
            for (NSString *className in newMappings.allKeys) {
                [self ensurePreviewWindowForClass:className];
            }
        });
    });
}

#pragma mark - Initial Scan

- (void)performInitialScan {
    NSString *dir = self.sourceDirectory;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSArray<OCPreviewScanResult *> *results = [OCPreviewScanner scanDirectory:dir];
        NSLog(@"[OCPreview] Initial scan: %lu file(s) with @Preview.", (unsigned long)results.count);

        NSMutableDictionary<NSString *, NSString *> *mappings = [NSMutableDictionary dictionary];
        for (OCPreviewScanResult *r in results) {
            for (NSString *className in r.previewClassNames) {
                mappings[className] = r.filePath;
            }
        }
        dispatch_sync(self.stateQueue, ^{
            [self.classToFilePath addEntriesFromDictionary:mappings];
        });
        dispatch_async(dispatch_get_main_queue(), ^{
            [self layoutInitialWindows:mappings.allKeys];
        });
    });
}

#pragma mark - Window Management  (main thread only)

- (void)ensurePreviewWindowForClass:(NSString *)className {
    NSAssert(NSThread.isMainThread, @"Must be called on main thread");
    if (self.previewWindows[className]) return;

    OCPreviewConfig *config = [OCPreviewConfig sharedConfig];
    if ((NSInteger)self.previewWindows.count >= config.maxPreviewCount) {
        NSLog(@"[OCPreview] maxPreviewCount (%ld) reached — not opening window for %@.",
              (long)config.maxPreviewCount, className);
        return;
    }
    CGRect frame = [self frameForWindowAtIndex:self.previewWindows.count];
    OCPreviewWindow *window = [[OCPreviewWindow alloc] initWithClassName:className frame:frame];
    window.delegate = self;
    self.previewWindows[className] = window;
    NSLog(@"[OCPreview] Opened preview window for %@", className);
}

- (void)layoutInitialWindows:(NSArray<NSString *> *)classNames {
    NSAssert(NSThread.isMainThread, @"Must be called on main thread");
    OCPreviewConfig *config = [OCPreviewConfig sharedConfig];
    NSInteger limit = MIN((NSInteger)classNames.count, config.maxPreviewCount);
    for (NSInteger i = 0; i < limit; i++) {
        [self ensurePreviewWindowForClass:classNames[i]];
    }
}

- (CGRect)frameForWindowAtIndex:(NSUInteger)index {
    OCPreviewConfig *config = [OCPreviewConfig sharedConfig];
    CGSize size = config.previewSize;
    CGRect screen = UIScreen.mainScreen.bounds;
    CGFloat titleH = 40.0;
    CGFloat totalH = size.height + titleH;
    CGFloat gap = 8.0;

    switch (config.position) {
        case OCPreviewPositionRight: {
            CGFloat x = screen.size.width - size.width - gap;
            CGFloat y = 60.0 + (CGFloat)index * (totalH + gap);
            // Clamp vertically if multiple windows overflow
            y = MIN(y, screen.size.height - totalH - 34.0);
            return CGRectMake(x, y, size.width, totalH);
        }
        case OCPreviewPositionBottom: {
            CGFloat x = gap + (CGFloat)index * (size.width + gap);
            CGFloat y = screen.size.height - totalH - 34.0;
            return CGRectMake(x, y, size.width, totalH);
        }
        case OCPreviewPositionCenter: {
            CGFloat x = (screen.size.width  - size.width)  / 2.0;
            CGFloat y = (screen.size.height - totalH)      / 2.0 + (CGFloat)index * 24.0;
            return CGRectMake(x, y, size.width, totalH);
        }
    }
    return CGRectMake(gap, 60.0, size.width, totalH);
}

#pragma mark - OCPreviewWindowDelegate

- (void)previewWindowDidClose:(OCPreviewWindow *)window {
    [self.previewWindows removeObjectForKey:window.previewClassName];
    NSLog(@"[OCPreview] Preview closed for %@", window.previewClassName);
}

@end
