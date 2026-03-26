//
//  OCPreviewScanner.h
//  OCPreview
//
//  Scans .m source files for @Preview annotations and extracts
//  the class names of ViewControllers to be previewed.
//
//  Usage in source:
//    // @Preview
//    @implementation MyViewController
//    ...
//
//  The scanner searches for lines containing "// @Preview" immediately
//  before an @implementation declaration and extracts the class name.

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Result of scanning a single file
@interface OCPreviewScanResult : NSObject

/// Absolute path of the scanned .m file
@property (nonatomic, copy) NSString *filePath;

/// Class names annotated with @Preview in this file
@property (nonatomic, copy) NSArray<NSString *> *previewClassNames;

@end

@interface OCPreviewScanner : NSObject

/// Scan a single .m file and return preview class names.
/// Returns nil if file cannot be read or has no @Preview annotations.
+ (nullable OCPreviewScanResult *)scanFile:(NSString *)filePath;

/// Scan all .m files under a directory tree and return combined results.
+ (NSArray<OCPreviewScanResult *> *)scanDirectory:(NSString *)directoryPath;

/// Extract class name from an @implementation line.
/// e.g. "@implementation MyViewController" → "MyViewController"
+ (nullable NSString *)classNameFromImplementationLine:(NSString *)line;

@end

NS_ASSUME_NONNULL_END
