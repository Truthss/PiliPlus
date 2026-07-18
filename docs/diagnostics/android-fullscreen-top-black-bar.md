# Android 后台恢复后全屏顶部黑边故障摘要与分析

## 1. 文档目的

本文记录 PiliPlus Android 端在应用后台恢复后，视频从竖屏切换到横屏全屏时出现顶部黑边的问题，并整理已经确认的真机证据、直接根因、相关代码和修复约束，供后续 Agent 编写修复计划。

本文不包含代码修改，也不规定最终实现细节。

## 2. 故障状态

- 状态：已在真机故障现场确认直接根因
- 已实机确认范围：普通视频播放页
- 高风险同类范围：直播播放页使用了相同的安全区和全屏 AppBar 处理方式，但本次未单独采集直播故障现场
- 排除项：视频源比例、`media_kit` 解码、Android letterbox、系统窗口裁剪、状态栏未隐藏

## 3. 用户可见现象

首次进入播放页后，从竖屏切换到横屏全屏，视频通常可以正常铺满上下边界。

将 PiliPlus 切换到后台一段时间，再回到应用并重新从竖屏进入横屏全屏，有概率出现以下现象：

- 视频顶部出现黑边
- 黑边高度接近已隐藏的 Android 状态栏高度
- 视频其余区域播放正常
- 问题同时被报告可能发生在普通视频和直播中

## 4. 真机环境

| 项目 | 现场值 |
| --- | --- |
| 设备厂商 | Xiaomi |
| 设备型号 | 2311DRK48C / duchamp |
| Android 版本 | Android 16 |
| API Level | 36 |
| 物理分辨率 | `1220 x 2712` |
| 横屏逻辑窗口 | `2712 x 1220` |
| 屏幕密度 | `480 dpi`，density `3.0` |
| 安装包版本 | PiliPlus `2.0.7`，versionCode `1` |
| 安装包 targetSdk | 36 |
| 2.0.7 声明的 Flutter 版本 | Flutter `3.41.9` |

仓库当前 `main` 为 PiliPlus `2.1.0`，但相关布局逻辑仍然存在。因此该问题不能仅通过升级到当前 `main` 判断为已修复。

## 5. 故障现场证据

### 5.1 截图像素测量

通过 `adb exec-out screencap -p` 获取故障截图，原始尺寸为 `2712 x 1220`。

像素扫描结果：

```text
first_nonblack_row = 120
last_nonblack_row  = 1219
row 0..119         = 全部纯黑
row 120            = 开始出现视频内容
```

黑边高度为：

```text
120 physical px / 3.0 density = 40 dp
```

该高度与系统提供的状态栏 inset 完全一致。

### 5.2 Android WindowManager 状态

故障发生时，当前窗口为：

```text
com.example.piliplus/com.example.piliplus.MainActivity
```

关键状态：

```text
window frame = [0,0][2712,1220]
app bounds   = [0,0][2712,1220]
mTopIsFullscreen = true
statusBars visible = false
letterBoxed = false
```

窗口标志包含：

```text
FULLSCREEN
IMMERSIVE_STICKY
LAYOUT_FULLSCREEN
LAYOUT_HIDE_NAVIGATION
EDGE_TO_EDGE_ENFORCED
```

结论：Android 已经正确隐藏状态栏，应用窗口没有被系统缩小，也不存在系统级顶部保留区域。

### 5.3 Insets 状态

系统 InsetsState 同时报告：

```text
statusBars frame = [0,0][2712,120]
statusBars visible = false
InsetsHint.top = 120
```

这意味着状态栏虽然不可见，但其稳定尺寸仍为 `120 px`。Flutter 的 `MediaQuery.viewPadding` 可以继续反映这种不依赖当前可见性的安全区尺寸。

### 5.4 SurfaceFlinger 状态

Flutter `SurfaceView` 与 Activity Surface 均覆盖完整窗口：

```text
bounds = [0,0][2712,1220]
visibleRegion = [0,0][2712,1220]
```

结论：顶部黑边位于 PiliPlus 自己的 Flutter Surface 内，是应用布局绘制出来的黑色区域，不是 Android 系统栏或 Surface 裁剪。

## 6. 直接根因

故障由以下三个条件共同构成。

### 6.1 播放页读取稳定安全区

`lib/pages/video/view.dart` 的 `didChangeDependencies()` 在未启用“播放页移除安全边距”时读取：

```dart
padding = MediaQuery.viewPaddingOf(context);
```

`viewPadding` 适合表达设备和系统 UI 的稳定安全区，但不适合直接决定沉浸式全屏视频画布的尺寸。应用从后台恢复后，MediaQuery/Insets 重新分发，顶部稳定安全区可能恢复为状态栏的 `40 dp`，即使状态栏当前已经隐藏。

### 6.2 普通手机全屏时仍保留 AppBar

`lib/pages/video/view.dart` 当前判断为：

```dart
bool removeAppBar(bool isFullScreen) =>
    videoDetailController.removeSafeArea ||
    (isWindowMode && isFullScreen && !isPortrait);
```

真机处于完整的普通全屏窗口，因此 `isWindowMode == false`。在默认未移除安全边距的情况下，即使 `isFullScreen == true`，`removeAppBar()` 仍返回 `false`。

随后横屏页面创建：

```dart
AppBar(
  backgroundColor: Colors.black,
  toolbarHeight: 0,
)
```

`toolbarHeight: 0` 只移除了工具栏主体。AppBar 默认 `primary: true`，仍可能消费顶部 MediaQuery inset，并以黑色背景绘制该区域。

### 6.3 全屏播放器高度再次扣除顶部安全区

横屏全屏播放器使用：

```dart
final videoHeight = isFullScreen
    ? maxHeight - (isWindowMode && !isPortrait ? 0 : padding.top)
    : height;
```

在当前真机上：

```text
isWindowMode = false
isPortrait   = false
padding.top  = 40 dp / 120 px
```

最终布局等价于：

```text
Flutter 窗口高度：1220 px
顶部黑色 AppBar/inset：120 px
播放器可用高度：1100 px
```

这与故障截图的逐像素测量完全一致。

## 7. 后台切换为何会触发问题

后台切换不是黑边的绘制者，而是 Insets/MediaQuery 状态重新分发的触发条件。

可能的事件顺序如下：

1. 首次进入全屏时，布局暂时沿用了顶部为零的沉浸式 MediaQuery 状态，因此显示正常。
2. 应用进入后台，Android 更新窗口焦点、系统栏控制权和 InsetsState。
3. 应用恢复前台，Flutter 重新接收 MediaQuery/Insets；`viewPadding.top` 反映稳定状态栏高度 `40 dp`。
4. 用户再次进入横屏全屏。
5. 系统栏成功隐藏，但页面仍保留 AppBar，并从视频高度扣除 `padding.top`。
6. 顶部出现精确的 `120 px` 黑边。

因此，该问题具有生命周期和时序相关性，但现场证据表明最终错误发生在 Flutter 布局层。

## 8. 次要风险：系统栏状态管理

以下问题不是本次故障现场的直接原因，因为真机已经处于正确的 `IMMERSIVE_STICKY` 状态，但修复计划应评估是否一并加固。

### 8.1 系统栏状态使用进程内布尔缓存

`lib/plugin/pl_player/utils/fullscreen.dart` 使用 `_showSystemBar` 作为状态缓存。若缓存认为系统栏已经隐藏，`hideSystemBar()` 会直接返回。

Android 可以在后台切换、窗口焦点变化或系统交互过程中改变实际系统栏状态，Dart 缓存不一定代表真实状态。

### 8.2 缓存先于平台调用更新

`hideSystemBar()` 在平台调用成功前就设置 `_showSystemBar = false`。如果平台调用失败，缓存会与实际状态永久分叉，直到其他路径主动改写。

### 8.3 进入全屏未等待隐藏操作

`lib/plugin/pl_player/controller.dart` 的 `triggerFullScreen()` 当前调用：

```dart
hideSystemBar();
await changeOrientation(...);
```

隐藏系统栏的 Future 未被等待，系统栏/Insets 更新与横屏旋转可能发生竞态。

### 8.4 resumed 生命周期没有恢复系统 UI

视频页和直播页的 `didChangeAppLifecycleState()` 只处理播放、弹幕和计时器，没有根据当前全屏状态重新同步系统 UI。

这些问题可能产生其他全屏异常，但不能替代本次布局根因的修复。

## 9. 相关 Git 历史

### 9.1 旧修复

提交 `10ed5f2ea`：

```text
fix: resolve fullscreen UI offset issue on some Android tablets (#873)
```

该提交曾将全屏 AppBar 判断改为：

```dart
appBar: (removeSafeArea || isFullScreen) ? null : ...
```

即全屏时无条件移除 AppBar，并避免全屏布局继续应用顶部安全区。

### 9.2 回归来源

提交 `7b51b6900`：

```text
improve handling android window mode
Closes #1908
```

该提交将逻辑改成仅在 Android 窗口模式中移除全屏 AppBar：

```dart
removeSafeArea || (isWindowMode && isFullScreen && !isPortrait)
```

这解决或调整了窗口模式行为，但使普通手机完整全屏重新依赖顶部 inset 必须为零，从而重新暴露全屏偏移问题。

### 9.3 Flutter 上游问题不是直接根因

仓库历史曾关联 Flutter `#186723` / PR `#187207`。该上游问题处理的是从 `immersiveSticky` 切换回 `edgeToEdge` 时系统栏标志未清除。

本次现场方向相反：系统已经成功进入 immersive/fullscreen，黑边仍由应用布局绘制。因此不能把升级 Flutter 或重复调用 immersive 作为唯一修复。

## 10. 直播页风险

`lib/pages/live_room/view.dart` 具有同型逻辑：

- 使用 `MediaQuery.viewPaddingOf(context)` 保存安全区
- 普通手机全屏时仍可能保留 `AppBar(toolbarHeight: 0)`
- 多处全屏视频高度扣除 `padding.top`
- `resumed` 时不重新同步系统 UI

因此修复计划需要同时审查普通视频与直播，避免只修复一个页面后另一个页面继续复现。

注意：本次真机像素和 WindowManager 取证针对普通视频页面；直播页结论来自共享模式和代码审查。

## 11. 修复目标与边界

后续修复方案至少应满足以下行为目标：

1. 真正全屏时，视频画布不因状态栏 `viewPadding.top` 缩小。
2. 真正全屏时，不保留只用于非全屏状态栏背景的 AppBar。
3. 刘海、圆角、手势区等安全距离只影响控制按钮、字幕等覆盖层，不缩小视频画布。
4. 非全屏竖屏页面继续正确避让状态栏。
5. Android 自由窗口、分屏和桌面模式不能因普通全屏修复而回归。
6. 普通视频和直播采用一致的全屏安全区语义。
7. 系统栏状态管理若一并调整，应与布局修复分层，便于验证直接根因和附加加固各自的效果。

## 12. 不建议的修复方式

- 不要硬编码 `40 dp` 或某个状态栏高度。
- 不要通过修改视频宽高比掩盖黑边。
- 不要只增加延时后重复隐藏状态栏；现场状态栏已经隐藏。
- 不要只把 `viewPadding` 全局替换为零；非全屏页面和控制层仍需要安全区。
- 不要只升级 Flutter 后宣称修复；当前直接根因位于应用布局。
- 不要只修改视频页而忽略直播页的同型实现。

## 13. 建议验收场景

### 13.1 核心复现链

```text
打开普通视频
-> 竖屏进入横屏全屏
-> 退出全屏
-> 切换到其他应用并停留
-> 返回 PiliPlus
-> 再次进入横屏全屏
```

验收要求：视频画布顶部不存在状态栏高度的应用内黑条。

### 13.2 页面矩阵

- 普通视频
- PGC/番剧视频
- 直播
- 本地视频（如果复用同一播放器页面）
- 横向视频
- 竖向视频

### 13.3 设置矩阵

- “播放页移除安全边距”关闭
- “播放页移除安全边距”开启
- 自动旋转开启/关闭
- 不同全屏方向设置

### 13.4 Android 窗口矩阵

- 普通手机完整全屏
- 手势导航与三键导航
- 刘海/挖孔屏
- Android 自由窗口
- 分屏
- 画中画进入与退出

### 13.5 系统版本建议

- API 29 或项目支持的较低版本
- API 32
- API 35
- API 36，必须覆盖本次 Xiaomi Android 16 设备

### 13.6 自动化断言建议

使用稳定的测试色视频表面，断言：

- 全屏视频容器顶部坐标为 `0`
- 全屏视频容器高度等于全屏布局高度
- 全屏页面不存在状态栏用途的 AppBar
- 控制层仍避让 display cutout 和必要的手势区
- 后台恢复后重复进入全屏，顶部像素不出现固定状态栏高度的纯黑区域

## 14. 修复计划需要回答的问题

1. 全屏 AppBar 应恢复为 `removeSafeArea || isFullScreen`，还是通过单独的全屏 Scaffold 结构彻底消除该条件分支？
2. 普通视频和直播是否应抽取共享的全屏画布/安全区策略，避免两份高度公式再次漂移？
3. `MediaQuery.viewPadding` 在非全屏与控制层中的语义应如何保留，哪些地方应改用 `padding`、`viewPadding` 或 display cutout 信息？
4. 系统栏缓存、await 顺序和 resumed 恢复应与布局修复放在同一变更，还是拆成独立加固任务？
5. 如何验证 Android 自由窗口和分屏逻辑，确保修复不回退提交 `7b51b6900` 的原始目标？

## 15. 诊断产物与工作区状态

诊断过程中执行了只读 ADB 命令，包括：

- `adb devices -l`
- `adb shell dumpsys activity activities`
- `adb shell dumpsys window windows`
- `adb shell dumpsys window displays`
- `adb shell dumpsys SurfaceFlinger`
- `adb exec-out screencap -p`

截图和 WindowManager 原始输出保存在本机临时目录，没有加入仓库。

除本文档外，本次未修改应用代码、设备设置或 Git 历史。
