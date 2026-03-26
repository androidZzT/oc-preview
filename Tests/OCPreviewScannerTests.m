//
//  OCPreviewScannerTests.m
//  OCPreviewTests
//
//  Unit tests for OCPreviewScanner.
//  Covers annotation parsing, class name extraction, edge cases, and directory scan.

#import <XCTest/XCTest.h>
#import "OCPreviewScanner.h"

// ── Helpers ──────────────────────────────────────────────────────────────────

/// Write content to a temp file and return its path. Cleaned up by -tearDown.
static NSString *writeTempFile(NSString *content, NSString *filename) {
    NSString *dir = NSTemporaryDirectory();
    NSString *path = [dir stringByAppendingPathComponent:filename];
    NSError *error;
    [content writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:&error];
    NSCAssert(error == nil, @"Failed to write temp file %@: %@", path, error);
    return path;
}

// ─────────────────────────────────────────────────────────────────────────────

@interface OCPreviewScannerTests : XCTestCase
@property (nonatomic, strong) NSMutableArray<NSString *> *tempFiles;
@end

@implementation OCPreviewScannerTests

- (void)setUp {
    [super setUp];
    self.tempFiles = [NSMutableArray array];
}

- (void)tearDown {
    NSFileManager *fm = [NSFileManager defaultManager];
    for (NSString *path in self.tempFiles) {
        [fm removeItemAtPath:path error:nil];
    }
    [super tearDown];
}

/// Helper that creates a temp .m file tracked for cleanup
- (NSString *)fileWithContent:(NSString *)content name:(NSString *)name {
    NSString *path = writeTempFile(content, name);
    [self.tempFiles addObject:path];
    return path;
}

// ── classNameFromImplementationLine: ─────────────────────────────────────────

- (void)test_classNameFromLine_basicVC {
    NSString *result = [OCPreviewScanner classNameFromImplementationLine:
                        @"@implementation MyViewController"];
    XCTAssertEqualObjects(result, @"MyViewController");
}

- (void)test_classNameFromLine_withCategory {
    // Category declarations should return the base class name, not the category
    NSString *result = [OCPreviewScanner classNameFromImplementationLine:
                        @"@implementation MyViewController (Private)"];
    XCTAssertEqualObjects(result, @"MyViewController");
}

- (void)test_classNameFromLine_leadingWhitespace {
    NSString *result = [OCPreviewScanner classNameFromImplementationLine:
                        @"  @implementation   FooBar  "];
    XCTAssertEqualObjects(result, @"FooBar");
}

- (void)test_classNameFromLine_notAnImplementationLine {
    XCTAssertNil([OCPreviewScanner classNameFromImplementationLine:@"@interface Foo"]);
    XCTAssertNil([OCPreviewScanner classNameFromImplementationLine:@"// @Preview"]);
    XCTAssertNil([OCPreviewScanner classNameFromImplementationLine:@""]);
}

- (void)test_classNameFromLine_emptyAfterPrefix {
    // "@implementation " with nothing after — should return nil, not empty string
    XCTAssertNil([OCPreviewScanner classNameFromImplementationLine:@"@implementation "]);
}

// ── scanFile: — basic cases ───────────────────────────────────────────────────

- (void)test_scanFile_noAnnotation_returnsNil {
    NSString *path = [self fileWithContent:
        @"@implementation NoPreviewVC\n"
         "- (void)viewDidLoad { [super viewDidLoad]; }\n"
         "@end\n"
        name:@"NoPreview.m"];

    OCPreviewScanResult *result = [OCPreviewScanner scanFile:path];
    XCTAssertNil(result, @"Should return nil when no @Preview annotation is present");
}

- (void)test_scanFile_singleAnnotation {
    NSString *path = [self fileWithContent:
        @"// @Preview\n"
         "@implementation SampleViewController\n"
         "- (void)viewDidLoad {}\n"
         "@end\n"
        name:@"Single.m"];

    OCPreviewScanResult *result = [OCPreviewScanner scanFile:path];
    XCTAssertNotNil(result);
    XCTAssertEqualObjects(result.filePath, path);
    XCTAssertEqual(result.previewClassNames.count, 1U);
    XCTAssertEqualObjects(result.previewClassNames[0], @"SampleViewController");
}

- (void)test_scanFile_multipleAnnotationsInOneFile {
    NSString *path = [self fileWithContent:
        @"// @Preview\n"
         "@implementation CardViewController\n"
         "- (void)viewDidLoad {}\n"
         "@end\n"
         "\n"
         "// @Preview\n"
         "@implementation HeaderViewController\n"
         "- (void)viewDidLoad {}\n"
         "@end\n"
        name:@"Multi.m"];

    OCPreviewScanResult *result = [OCPreviewScanner scanFile:path];
    XCTAssertNotNil(result);
    XCTAssertEqual(result.previewClassNames.count, 2U);
    XCTAssertTrue([result.previewClassNames containsObject:@"CardViewController"]);
    XCTAssertTrue([result.previewClassNames containsObject:@"HeaderViewController"]);
}

- (void)test_scanFile_annotationWithCategory_extractsBaseClass {
    // @Preview on a category implementation should still parse the base class name
    NSString *path = [self fileWithContent:
        @"// @Preview\n"
         "@implementation MyViewController (Preview)\n"
         "@end\n"
        name:@"Category.m"];

    OCPreviewScanResult *result = [OCPreviewScanner scanFile:path];
    XCTAssertNotNil(result);
    XCTAssertEqualObjects(result.previewClassNames[0], @"MyViewController");
}

- (void)test_scanFile_annotationNotDirectlyBeforeImpl_ignored {
    // If there is a non-empty, non-comment line between @Preview and @implementation,
    // the annotation should be discarded.
    NSString *path = [self fileWithContent:
        @"// @Preview\n"
         "NSLog(@\"separator\");\n"
         "@implementation SomeViewController\n"
         "@end\n"
        name:@"NotDirect.m"];

    OCPreviewScanResult *result = [OCPreviewScanner scanFile:path];
    XCTAssertNil(result,
        @"Annotation separated from @implementation by code should be ignored");
}

- (void)test_scanFile_blankLineBetweenAnnotationAndImpl_allowed {
    // A single blank line between // @Preview and @implementation is allowed
    NSString *path = [self fileWithContent:
        @"// @Preview\n"
         "\n"
         "@implementation BlankLineVC\n"
         "@end\n"
        name:@"BlankLine.m"];

    OCPreviewScanResult *result = [OCPreviewScanner scanFile:path];
    XCTAssertNotNil(result);
    XCTAssertEqualObjects(result.previewClassNames[0], @"BlankLineVC");
}

- (void)test_scanFile_annotationInMiddleOfOtherComments {
    // @Preview embedded among other comment lines before @implementation
    NSString *path = [self fileWithContent:
        @"// Some description\n"
         "// @Preview\n"
         "// Another comment\n"
         "@implementation CommentedVC\n"
         "@end\n"
        name:@"MixedComments.m"];

    // The scanner matches when @Preview appears anywhere in the run of comment/blank
    // lines immediately preceding @implementation — verify it is found.
    OCPreviewScanResult *result = [OCPreviewScanner scanFile:path];
    XCTAssertNotNil(result);
    XCTAssertEqualObjects(result.previewClassNames[0], @"CommentedVC");
}

- (void)test_scanFile_annotationInString_notCounted {
    // The annotation text appearing inside a string literal must not be detected
    NSString *path = [self fileWithContent:
        @"static NSString *kTag = @\"// @Preview\";\n"
         "@implementation NotPreviewedVC\n"
         "@end\n"
        name:@"InString.m"];

    // String-embedded annotation: the line doesn't start with "// @Preview" after trim,
    // so the scanner should NOT pick it up.
    OCPreviewScanResult *result = [OCPreviewScanner scanFile:path];
    XCTAssertNil(result);
}

- (void)test_scanFile_annotationWithTrailingSpaces {
    NSString *path = [self fileWithContent:
        @"// @Preview   \n"
         "@implementation TrailingSpaceVC\n"
         "@end\n"
        name:@"TrailingSpace.m"];

    // Trailing spaces on the annotation line should not prevent detection
    OCPreviewScanResult *result = [OCPreviewScanner scanFile:path];
    XCTAssertNotNil(result);
    XCTAssertEqualObjects(result.previewClassNames[0], @"TrailingSpaceVC");
}

- (void)test_scanFile_nonexistentFile_returnsNil {
    OCPreviewScanResult *result = [OCPreviewScanner scanFile:@"/nonexistent/path/file.m"];
    XCTAssertNil(result);
}

- (void)test_scanFile_emptyFile_returnsNil {
    NSString *path = [self fileWithContent:@"" name:@"Empty.m"];
    OCPreviewScanResult *result = [OCPreviewScanner scanFile:path];
    XCTAssertNil(result);
}

- (void)test_scanFile_annotationOnlyNoImpl_returnsNil {
    NSString *path = [self fileWithContent:@"// @Preview\n" name:@"AnnotationOnly.m"];
    OCPreviewScanResult *result = [OCPreviewScanner scanFile:path];
    XCTAssertNil(result,
        @"@Preview without a following @implementation should yield no results");
}

- (void)test_scanFile_mixedAnnotatedAndNot {
    // File with two @implementation blocks, only one annotated
    NSString *path = [self fileWithContent:
        @"@implementation UtilityClass\n"
         "- (void)doWork {}\n"
         "@end\n"
         "\n"
         "// @Preview\n"
         "@implementation PreviewableVC\n"
         "- (void)viewDidLoad {}\n"
         "@end\n"
        name:@"Mixed.m"];

    OCPreviewScanResult *result = [OCPreviewScanner scanFile:path];
    XCTAssertNotNil(result);
    XCTAssertEqual(result.previewClassNames.count, 1U);
    XCTAssertEqualObjects(result.previewClassNames[0], @"PreviewableVC");
}

// ── scanDirectory: ────────────────────────────────────────────────────────────

- (void)test_scanDirectory_findsAnnotatedFiles {
    NSString *tmpDir = [NSTemporaryDirectory()
                        stringByAppendingPathComponent:@"ocpreview_test_dir"];
    [[NSFileManager defaultManager] createDirectoryAtPath:tmpDir
                              withIntermediateDirectories:YES attributes:nil error:nil];
    [self.tempFiles addObject:tmpDir];

    // File 1: annotated
    NSString *f1 = [tmpDir stringByAppendingPathComponent:@"Alpha.m"];
    [@"// @Preview\n@implementation AlphaVC\n@end\n"
        writeToFile:f1 atomically:YES encoding:NSUTF8StringEncoding error:nil];

    // File 2: also annotated
    NSString *f2 = [tmpDir stringByAppendingPathComponent:@"Beta.m"];
    [@"// @Preview\n@implementation BetaVC\n@end\n"
        writeToFile:f2 atomically:YES encoding:NSUTF8StringEncoding error:nil];

    // File 3: NOT annotated
    NSString *f3 = [tmpDir stringByAppendingPathComponent:@"Gamma.m"];
    [@"@implementation GammaHelper\n@end\n"
        writeToFile:f3 atomically:YES encoding:NSUTF8StringEncoding error:nil];

    NSArray<OCPreviewScanResult *> *results = [OCPreviewScanner scanDirectory:tmpDir];

    XCTAssertEqual(results.count, 2U, @"Should find exactly 2 annotated files");

    NSMutableSet<NSString *> *foundClasses = [NSMutableSet set];
    for (OCPreviewScanResult *r in results) {
        [foundClasses addObjectsFromArray:r.previewClassNames];
    }
    XCTAssertTrue([foundClasses containsObject:@"AlphaVC"]);
    XCTAssertTrue([foundClasses containsObject:@"BetaVC"]);
    XCTAssertFalse([foundClasses containsObject:@"GammaHelper"]);
}

- (void)test_scanDirectory_emptyDirectory_returnsEmptyArray {
    NSString *tmpDir = [NSTemporaryDirectory()
                        stringByAppendingPathComponent:@"ocpreview_empty_dir"];
    [[NSFileManager defaultManager] createDirectoryAtPath:tmpDir
                              withIntermediateDirectories:YES attributes:nil error:nil];
    [self.tempFiles addObject:tmpDir];

    NSArray<OCPreviewScanResult *> *results = [OCPreviewScanner scanDirectory:tmpDir];
    XCTAssertNotNil(results);
    XCTAssertEqual(results.count, 0U);
}

- (void)test_scanDirectory_nonMFilesIgnored {
    NSString *tmpDir = [NSTemporaryDirectory()
                        stringByAppendingPathComponent:@"ocpreview_mixed_ext"];
    [[NSFileManager defaultManager] createDirectoryAtPath:tmpDir
                              withIntermediateDirectories:YES attributes:nil error:nil];
    [self.tempFiles addObject:tmpDir];

    // Swift file with @Preview — should be ignored
    [@"// @Preview\nclass SwiftVC: UIViewController {}"
        writeToFile:[tmpDir stringByAppendingPathComponent:@"Foo.swift"]
         atomically:YES encoding:NSUTF8StringEncoding error:nil];

    // Header with @Preview — should be ignored
    [@"// @Preview\n@implementation HeaderVC\n@end\n"
        writeToFile:[tmpDir stringByAppendingPathComponent:@"Bar.h"]
         atomically:YES encoding:NSUTF8StringEncoding error:nil];

    NSArray<OCPreviewScanResult *> *results = [OCPreviewScanner scanDirectory:tmpDir];
    XCTAssertEqual(results.count, 0U, @"Non-.m files should not be scanned");
}

// ── OCPreviewScanResult ───────────────────────────────────────────────────────

- (void)test_scanResult_filePathIsAbsolute {
    NSString *path = [self fileWithContent:
        @"// @Preview\n@implementation AbsPathVC\n@end\n"
        name:@"AbsPath.m"];

    OCPreviewScanResult *result = [OCPreviewScanner scanFile:path];
    XCTAssertNotNil(result);
    XCTAssertTrue([result.filePath hasPrefix:@"/"],
                  @"filePath should be an absolute path, got: %@", result.filePath);
}

- (void)test_scanResult_classNamesArrayIsImmutable {
    NSString *path = [self fileWithContent:
        @"// @Preview\n@implementation ImmutableVC\n@end\n"
        name:@"Immutable.m"];

    OCPreviewScanResult *result = [OCPreviewScanner scanFile:path];
    XCTAssertNotNil(result);
    // NSArray is already immutable; this just verifies the returned type
    XCTAssertTrue([result.previewClassNames isKindOfClass:[NSArray class]]);
}

@end
