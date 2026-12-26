# PiliPlus 接入新版 Liquid Glass 底部导航实施计划

## 摘要

将 sdegenaar/liquid_glass_widgets 的新版 GlassTabBar.bottom 接入 PiliPlus，仅替换现有 floatingNavBar 分支。

现有 Material 3 NavigationBar、传统 BottomNavigationBar、侧栏导航、页面切换、动态红点、底栏隐藏动画和重选刷新逻辑全部保留。

新增液体玻璃质量设置，默认使用 standard，用户可以选择 standard、premium 或 minimal。液体玻璃仍只在“悬浮底栏”设置开启时生效。

## 依赖与启动初始化

### 依赖

在 pubspec.yaml 增加 Git 依赖：

liquid_glass_widgets:
  git:
    url: https://github.com/sdegenaar/liquid_glass_widgets.git
    ref: main

原因：

使用新版 GlassTabBar.bottom
使用新版 GlassTab
避免继续依赖已经移除的 GlassBottomBar
接受上游 main 分支更新带来的非固定风险

执行 flutter pub get 后提交更新后的 pubspec.lock。

### 启动初始化

在 lib/main.dart：

增加 liquid_glass_widgets 导入。
在 main() 的 Flutter binding 初始化后调用：

await LiquidGlassWidgets.initialize();

两条应用启动路径都包裹：

LiquidGlassWidgets.wrap(child: const MyApp())

需要覆盖：

启用日志时的 Catcher2(...)
未启用日志时的 runApp(...)

建议结构：

final app = LiquidGlassWidgets.wrap(child: const MyApp());

if (Pref.enableLog) {
  Catcher2(
    handlers,
    app,
    ...
  );
} else {
  runApp(app);
}

initialize() 负责 shader 预热，wrap() 负责新版库的无障碍、主题和质量基础设施。

## 导航组件替换

修改 /E:/Git/PiliPlus/lib/pages/main/view.dart 的 _bottomNav。

仅替换当前：

if (_mainController.floatingNavBar) {
  FloatingNavigationBar(...)
}

改为：

if (_mainController.floatingNavBar) {
  GlassTabBar.bottom(...)
}

推荐映射：

GlassTabBar.bottom(
  tabs: _mainController.navigationBars
      .map(
        (e) => GlassTab(
          label: e.label,
          semanticLabel: e.label,
          icon: _buildIcon(type: e),
          activeIcon: _buildIcon(type: e, selected: true),
        ),
      )
      .toList(),
  selectedIndex: _mainController.selectedIndex.value,
  onTabSelected: _mainController.setIndex,
  horizontalPadding: 16,
  verticalPadding: 8,
  barHeight: 64,
  barBorderRadius: 32,
  quality: _mainController.glassNavigationQuality,
  backgroundQuality: _mainController.glassNavigationQuality,
  maskingQuality: MaskingQuality.high,
)

### 图标和红点

新版 GlassTab.icon 与 activeIcon 接受 Widget，可以直接复用现有 _buildIcon()：

icon: _buildIcon(type: e),
activeIcon: _buildIcon(type: e, selected: true),

这样可以保留：

首页、动态、我的图标
选中和未选中图标
动态未读数字 Badge
DynamicBadgeMode.hidden
DynamicBadgeMode.dot
DynamicBadgeMode.number

不修改 _buildIcon() (/E:/Git/PiliPlus/lib/pages/main/view.dart:545) 的业务逻辑。

### 安全区和布局

在 MainApp 中保留现有 MainLayout，不迁移到 GlassScaffold。

将液体玻璃底栏包在：

SafeArea(
  top: false,
  left: false,
  right: false,
  child: GlassTabBar.bottom(...),
)

原因：

PiliPlus 使用 edge-to-edge
MainLayout 负责底栏覆盖 body
直接迁移 GlassScaffold 会同时改变 body inset、侧栏、底栏隐藏和绘制层级

现有隐藏逻辑继续包裹在底栏外层：

FractionalTranslation
AnimatedSlide
barOffset
showBottomBar

## 质量设置

### 设置模型

新增本地枚举，例如：

enum GlassNavigationQuality {
  standard,
  premium,
  minimal,
}

建议位置：

lib/models/common/glass_navigation_quality.dart

不直接把第三方 GlassQuality 作为 PiliPlus 持久化协议，避免未来上游枚举顺序变化影响本地配置。

### 存储键

在 SettingBoxKey 增加：

static const String glassNavigationQuality = 'glassNavigationQuality';

在 Pref 增加：

static GlassNavigationQuality get glassNavigationQuality {
  final index = _setting.get(
    SettingBoxKey.glassNavigationQuality,
    defaultValue: GlassNavigationQuality.standard.index,
  );

  return GlassNavigationQuality.values.elementAtOrNull(index) ??
      GlassNavigationQuality.standard;
}

非法值必须回退到 standard，避免升级或手动损坏配置导致启动异常。

### 控制器暴露

在 MainController 初始化时读取：

late GlassNavigationQuality glassNavigationQuality;

初始化为：

glassNavigationQuality = Pref.glassNavigationQuality;

增加转换方法，将项目枚举映射到第三方枚举：

GlassQuality get glassQuality => switch (glassNavigationQuality) {
  GlassNavigationQuality.standard => GlassQuality.standard,
  GlassNavigationQuality.premium => GlassQuality.premium,
  GlassNavigationQuality.minimal => GlassQuality.minimal,
};

导航组件只依赖 MainController 的映射结果，不直接读取 Hive。

### 设置页面

在 /E:/Git/PiliPlus/lib/pages/setting/models/style_settings.dart 的底栏设置区域增加一个 PopupModel：

标题：液体玻璃底栏质量
选项：标准、高级、低耗
默认值：标准
保存到 SettingBoxKey.glassNavigationQuality
选择后提示“重启生效”，与当前底栏设置的 needReboot 行为保持一致

设置说明：

标准：跨平台默认方案
高级：Impeller 设备使用更强折射效果，桌面和 Skia 平台可能自动降级
低耗：使用 minimal，适合低端设备或出现掉帧时使用

由于 MainController 在启动时读取设置，质量变更按当前项目惯例要求重启生效。

### 与现有开关的关系

保持现有设置语义：

floatingNavBar = false：继续使用 Material 3 或传统底栏
floatingNavBar = true：使用 GlassTabBar.bottom
enableMYBar 只影响非悬浮分支
液体玻璃质量设置在非悬浮模式下不产生影响

不修改现有设置默认值：

floatingNavBar.defaultVal = false

## 视觉和交互参数

首版固定以下参数，避免实现者自行调整：

horizontalPadding: 16
verticalPadding: 8
barHeight: 64
barBorderRadius: 32
iconSize: 24
showIndicator: true
maskingQuality: MaskingQuality.high

颜色不直接写死：

selectedIconColor 留空，使用库和主题默认值
unselectedIconColor 留空，使用库和主题默认值
selectedLabelColor、unselectedLabelColor 留空
indicatorColor 留空，使用新版液体玻璃默认指示器

这样可以自动适配 PiliPlus 的明暗主题和动态取色。

## 测试计划

### 单元测试

新增设置相关测试：

未保存配置时返回 standard。
保存 premium 后能正确读取。
保存非法索引时回退到 standard。
standard/premium/minimal 映射到第三方 GlassQuality 正确。

### Widget 测试

新增底栏适配测试，覆盖：

GlassTabBar.bottom 能根据 NavigationBarType.values 创建全部 tab。
tab 标签正确显示“首页”“动态”“我的”。
selectedIndex 与 MainController.selectedIndex 一致。
点击 tab 调用 setIndex。
动态 tab 的 Badge 在未读数为 0 时隐藏。
动态 tab 的 Badge 在数字模式下显示数字。
activeIcon 使用选中图标。
SafeArea 不导致底栏布局溢出。
AnimatedSlide 和 FractionalTranslation 仍能控制底栏隐藏。

### 构建与运行验证

至少执行：

flutter pub get
flutter analyze
flutter test

如果全量测试耗时过长，至少执行：

flutter test test/pages
flutter test test/common
flutter analyze

在以下平台做人工 smoke test：

Android Impeller
Windows
至少一个 iOS 或 macOS Impeller 环境（如果可用）

重点检查：

首次启动是否白闪
玻璃背景是否能看到 body 内容
动态红点是否保留
点击和重复点击行为是否保持
隐藏底栏动画是否正常
Android 手势导航区是否遮挡底栏
Windows 是否自动降级但仍可正常显示

## 风险和回退策略

### 上游 Git main 变更

由于依赖使用 main：

实现阶段必须记录实际解析到的 commit
编译失败时首先检查 GlassTabBar API 是否发生变化
不允许实现者改回旧版 GlassBottomBar API
如果 main 在实现期间发生 breaking change，应锁定到经过验证的 commit，而不是临时修改适配逻辑

### 性能风险

默认使用 standard。

如果出现：

滚动时掉帧
选中指示器动画卡顿
Windows 或低端 Android GPU 占用过高

优先将质量设置切换为 minimal，其次将 maskingQuality 调整为 off。

### 底栏高度变化

GlassTabBar.bottom 默认上下留白比当前自定义悬浮栏更大。实现后必须使用真实设备检查：

底栏总高度
body 可见区域
系统手势区域
平板横屏布局

如高度不符合现有设计，只允许调整 horizontalPadding、verticalPadding、barHeight，不要修改 MainLayout 的渲染算法。

## 验收标准

满足以下条件才算完成：

只有 floatingNavBar 分支使用 GlassTabBar.bottom
Material 3 和传统底栏分支仍可用
默认设置行为不变
液体玻璃质量设置可持久化并能安全回退
动态 Badge、选中图标、页面切换、重选刷新全部保留
Android/iOS 安全区不遮挡底栏
flutter analyze 无新增错误
相关测试通过
至少完成 Android 或 Windows 一次人工 smoke test
未修改导航栏排序、页面控制器和重选策略等业务逻辑