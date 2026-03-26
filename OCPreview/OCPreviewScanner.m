//
//  OCPreviewScanner.m
//  OCPreview

#import "OCPreviewScanner.h"

static NSString *const kPreviewAnnotation = @"// @Preview";

@implementation OCPreviewScanResult
@end

@implementation OCPreviewScanner

+ (nullable OCPreviewScanResult *)scanFile:(NSString *)filePath {
    NSError *error;
    NSString *content = [NSString stringWithContentsOfFile:filePath
                                                  encoding:NSUTF8StringEncoding
                                                     error:&error];
    if (!content) {
        NSLog(@"[OCPreview] Cannot read file %@: %@", filePath, error.localizedDescription);
        return nil;
    }

    NSArray<NSString *> *classNames = [self extractPreviewClassNamesFromContent:content];
    if (classNames.count == 0) {
        return nil;
    }

    OCPreviewScanResult *result = [[OCPreviewScanResult alloc] init];
    result.filePath = filePath;
    result.previewClassNames = classNames;
    return result;
}

+ (NSArray<OCPreviewScanResult *> *)scanDirectory:(NSString *)directoryPath {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSMutableArray<OCPreviewScanResult *> *results = [NSMutableArray array];

    NSDirectoryEnumerator *enumerator = [fm enumeratorAtPath:directoryPath];
    NSString *relativePath;
    while ((relativePath = [enumerator nextObject])) {
        if (![relativePath.pathExtension isEqualToString:@"m"]) {
            continue;
        }
        NSString *fullPath = [directoryPath stringByAppendingPathComponent:relativePath];
        OCPreviewScanResult *result = [self scanFile:fullPath];
        if (result) {
            [results addObject:result];
        }
    }
    return [results copy];
}

+ (nullable NSString *)classNameFromImplementationLine:(NSString *)line {
    NSString *trimmed = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    if (![trimmed hasPrefix:@"@implementation"]) {
        return nil;
    }
    // Strip "@implementation " prefix and any trailing content like "(Category)"
    NSString *rest = [trimmed substringFromIndex:@"@implementation ".length];
    // Take only the class name part (before space or parenthesis)
    NSCharacterSet *stopChars = [NSCharacterSet characterSetWithCharactersInString:@" ("];
    NSRange stopRange = [rest rangeOfCharacterFromSet:stopChars];
    NSString *className = (stopRange.location != NSNotFound)
        ? [rest substringToIndex:stopRange.location]
        : rest;
    className = [className stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    return className.length > 0 ? className : nil;
}

#pragma mark - Private

+ (NSArray<NSString *> *)extractPreviewClassNamesFromContent:(NSString *)content {
    NSArray<NSString *> *lines = [content componentsSeparatedByString:@"\n"];
    NSMutableArray<NSString *> *classNames = [NSMutableArray array];
    BOOL nextImplementationIsPreview = NO;

    for (NSString *line in lines) {
        NSString *trimmed = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];

        if ([trimmed isEqualToString:kPreviewAnnotation]) {
            nextImplementationIsPreview = YES;
            continue;
        }

        if (nextImplementationIsPreview && [trimmed hasPrefix:@"@implementation"]) {
            NSString *className = [self classNameFromImplementationLine:trimmed];
            if (className) {
                [classNames addObject:className];
            }
            nextImplementationIsPreview = NO;
            continue;
        }

        // Reset flag if we encounter a non-empty, non-annotation line
        if (trimmed.length > 0 && ![trimmed hasPrefix:@"//"]) {
            nextImplementationIsPreview = NO;
        }
    }

    return [classNames copy];
}

@end
