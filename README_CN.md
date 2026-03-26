# OCPreview

[![GitHub stars](https://img.shields.io/github/stars/androidZzT/oc-preview?style=flat-square)](https://github.com/androidZzT/oc-preview/stargazers)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg?style=flat-square)](LICENSE)
[![Platform](https://img.shields.io/badge/platform-iOS%2014%2B-blue.svg?style=flat-square)](https://developer.apple.com/ios/)
[![Xcode](https://img.shields.io/badge/Xcode-14%2B-blue.svg?style=flat-square)](https://developer.apple.com/xcode/)

**[English](README.md) | 中文**

> iOS Objective-C 实时 UI 预览工具 —— 就像 Android Compose Preview，无需重新编译，保存即预览。

在任意 `UIViewController` 上加一行注释 `// @Preview`，运行模拟器后，每次保存代码，预览窗口**立即刷新**，告别漫长的编译等待。

---

## 效果演示

```
保存 .m 文件
  → FSEventStream 检测到文件变更（400ms 防抖）
  → InjectionIII 重新编译并通过 dlopen 注入新实现
  → 触发 INJECTION_BUNDLE_NOTIFICATION
  → OCPreviewManager 刷新对应的 OCPreviewWindow
  → NSClassFromString 重新实例化 VC → 实时渲染
```

---

## 核心特性

- **零编译预览** — 基于 InjectionIII 热重载，保存即生效，无需 ⌘R
- **一行注释接入** — 在 `@implementation` 上方加 `// @Preview` 即可，侵入性极低
- **多 VC 同时预览** — 同一文件多个 ViewController 独立预览，最多同时显示 3 个窗口
- **悬浮可拖拽窗口** — 预览窗口可自由拖动、调整大小，不遮挡主界面
- **编译错误内联展示** — 出错时直接在预览区显示红色错误信息，修复后自动恢复
- **仅 Debug 生效** — 通过 `#ifdef DEBUG` 保护，Release 包零影响、零体积增加
- **灵活配置** — 位置、尺寸、最大窗口数、自动刷新开关均可自定义

---

## 环境要求

| 依赖项 | 版本要求 |
|--------|---------|
| Xcode | 14+ |
| iOS Simulator | 14+ |
| [InjectionIII](https://github.com/johnno1962/InjectionIII) | 最新版（Mac App Store 或 GitHub） |
| CocoaPods | 1.12+（可选） |
| XcodeGen | 2.x（可选，用于运行示例项目） |

> OCPreview **仅在 Debug 模式下运行**，不会出现在生产包中。

---

## 快速上手（3 步）

### 第 1 步：安装 OCPreview

**CocoaPods（推荐）**

```ruby
# Podfile
pod 'OCPreview', :configurations => ['Debug']
```

```bash
pod install
```

**手动集成**

1. 将 `OCPreview/` 文件夹拖入项目
2. 仅添加到 **Debug Target**
3. 弱链接 `CoreServices.framework`

---

### 第 2 步：初始化 + 配置

在 `AppDelegate.m` 中启动 OCPreview：

```objc
// AppDelegate.m
#ifdef DEBUG
#import <OCPreview/OCPreview.h>
#endif

- (BOOL)application:(UIApplication *)application
    didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {

#ifdef DEBUG
    OCPreviewConfig *config = [OCPreviewConfig sharedConfig];
    config.position        = OCPreviewPositionRight;   // 预览窗口位置
    config.previewSize     = CGSizeMake(390, 720);     // 预览区域尺寸
    config.maxPreviewCount = 3;                         // 最多同时显示窗口数

    // SOURCE_ROOT 需在 Build Settings 中配置（见下方说明）
    [[OCPreviewManager sharedManager] startWithSourceDirectory:@SOURCE_ROOT];
#endif
    return YES;
}
```

在 **Build Settings → Debug** 中添加预处理宏：

```
GCC_PREPROCESSOR_DEFINITIONS (Debug) += SOURCE_ROOT=\"$(SRCROOT)\"
```

> 也可以直接传绝对路径：`startWithSourceDirectory:@"/Users/yourname/MyApp/Sources"`

---

### 第 3 步：标注 ViewController

在 `@implementation` 上方一行加上 `// @Preview`：

```objc
// MyViewController.m

// @Preview
@implementation MyViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemBlueColor;
    // 修改这里，按 ⌘S 保存，预览窗口立即更新 ✨
}

@end
```

启动模拟器 + InjectionIII，悬浮预览窗口会自动弹出，之后每次保存即可实时预览。

---

## 详细使用说明

### 同一文件预览多个 ViewController

每个需要预览的 VC 上方都加上 `// @Preview` 注释：

```objc
// @Preview
@implementation CardViewController
// ...

// @Preview
@implementation HeaderViewController
// ...
```

每个 VC 会独立弹出一个预览窗口，可同时调整、拖动。

---

### 预览窗口操作

| 操作 | 功能 |
|------|------|
| 拖动标题栏 | 移动窗口位置 |
| 拖动右下角 ⌟ | 调整窗口大小 |
| 点击 ↺ 按钮 | 手动刷新 VC |
| 点击 ✕ 按钮 | 关闭预览窗口 |

**编译错误处理**：出错时预览区域显示红色错误信息，修复代码并保存后自动恢复正常预览。

---

### 完整配置参数

```objc
OCPreviewConfig *config = [OCPreviewConfig sharedConfig];

// 预览窗口相对于主内容的位置
// OCPreviewPositionRight（默认）| OCPreviewPositionBottom | OCPreviewPositionCenter
config.position = OCPreviewPositionRight;

// VC 预览区域的尺寸（标题栏高度另计）
config.previewSize = CGSizeMake(390, 720);  // 默认 375×667

// 最多同时显示的预览窗口数
config.maxPreviewCount = 3;  // 默认 3

// 是否在 InjectionIII 注入后自动刷新（设为 NO 则只能手动点 ↺）
config.autoReload = YES;  // 默认开启

// 窗口边框背景色
config.containerBackgroundColor = UIColor.systemBackgroundColor;

// 总开关（DEBUG 下默认 YES，Release 默认 NO）
config.enabled = YES;
```

---

### 自定义初始化参数预览

如果 VC 需要通过自定义参数初始化，可以添加 `+previewInstance` 类方法：

```objc
// @Preview
@implementation MyViewController

+ (instancetype)previewInstance {
    // 使用 stub 数据初始化，专门用于预览
    return [[self alloc] initWithModel:[MyModel stub]];
}

@end
```

> 完整的自定义工厂支持将在后续版本中提供。

---

## 运行示例项目

```bash
# 克隆项目
git clone https://github.com/androidZzT/oc-preview.git
cd oc-preview/Example

# 生成 Xcode 工程（需要 XcodeGen）
brew install xcodegen
bash generate_project.sh

# 打开工程
open OCPreviewExample.xcodeproj
# 如果安装了 CocoaPods：
open OCPreviewExample.xcworkspace
```

运行步骤：
1. 选择 **OCPreviewExample** scheme，目标设备选 **iPhone Simulator**
2. 按 **⌘R** 构建运行
3. 启动 **InjectionIII** 并指向 `oc-preview/` 目录
4. `SampleViewController` 的预览悬浮窗自动出现
5. 编辑 `SampleViewController.m`，按 **⌘S** — 预览实时更新！

---

## 架构说明

```
OCPreviewManager（单例）
├── FSEventStream  — 监听 sourceDirectory 下 .m 文件变更
│     └── 400ms 防抖 → flushPendingChanges
│           └── OCPreviewScanner.scanFile:  → 提取 @Preview 类名
│                 └── ensurePreviewWindowForClass:  → 创建/复用预览窗口
│
├── InjectionIII 桥接
│     ├── 启动时加载 iOSInjection.bundle
│     ├── INJECTION_BUNDLE_NOTIFICATION  → reloadViewController（按注入类）
│     └── INJECTION_COMPILE_ERROR        → showCompilationError:（所有窗口）
│
└── previewWindows: { className → OCPreviewWindow }

OCPreviewWindow（UIWindow 子类）
├── 标题栏  — 拖动移位、↺ 刷新、✕ 关闭
├── _OCPreviewContainerVC  — 正确的父 VC，保证生命周期回调正确触发
│     └── previewChild  — 被 @Preview 标注的 VC
├── OCPreviewErrorView  — 编译错误红色遮罩层
└── 缩放手柄（⌟）— 拖动调整大小，有最小尺寸和屏幕边界限制
```

| 文件 | 职责 |
|------|------|
| `OCPreviewManager.h/m` | FSEventStream 监听、InjectionIII 桥接、窗口生命周期、线程安全 |
| `OCPreviewScanner.h/m` | 解析 `.m` 源文件中的 `// @Preview` 注释 |
| `OCPreviewWindow.h/m` | 悬浮窗口：拖动、缩放、VC 嵌入、错误遮罩 |
| `OCPreviewErrorView.h/m` | 红色错误提示，格式化展示编译器输出 |
| `OCPreviewConfig.h/m` | 所有可配置项，包含 DEBUG-only 保护 |

---

## 常见问题（FAQ）

**Q：保存文件后预览没有更新？**
- 确认 InjectionIII 正在运行，且已连接到项目目录
- 查看 Xcode 控制台，搜索 `[OCPreview] Injection succeeded` 或报错信息
- 点击预览窗口的 **↺** 按钮强制刷新（无需 InjectionIII）

**Q：出现"Class not found in runtime"错误？**
- 该类还未被编译进 runtime。先执行一次完整构建（⌘B），再保存文件触发注入
- 检查 `// @Preview` 注释的类名与 `@implementation` 后的类名是否完全一致

**Q：模拟器上可以预览，真机不行？**
- InjectionIII 默认依赖模拟器连接。真机热重载需要额外配置，参考 [InjectionIII 真机支持文档](https://github.com/johnno1962/InjectionIII#install)

**Q：能不能预览带导航栏 / TabBar 的页面？**
- 预览窗口嵌入的是纯 VC，不含导航栈。如需模拟，可以在 `viewDidLoad` 里手动构造导航栏，或使用 `+previewInstance` 返回包装后的容器 VC

**Q：如何确保 OCPreview 不影响 Release 包？**
- 所有代码均在 `#ifdef DEBUG` 宏保护下。只要通过 CocoaPods 的 `:configurations => ['Debug']` 安装，Release 包不会包含任何 OCPreview 代码

---

## License

[MIT License](LICENSE) © 2025 androidZzT
