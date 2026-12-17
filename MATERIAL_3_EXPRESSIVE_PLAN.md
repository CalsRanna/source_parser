# 元夕（source_parser）Material 3 Expressive 全面改造与未来官方无缝迁移方案

> **适用版本基准**：Flutter `3.47.8` / Dart `3.13.7`  
> **覆盖平台**：Android、iOS、macOS、Linux、Windows（含 Android 电子墨水屏模式 `isEInkMode`）  
> **核心目标**：让项目 UI 在色彩、排版、形状、弹簧动效与核心组件上完整遵循 **Material 3 Expressive（M3E）** 设计规范，同时通过“**原生优先 + 门面隔离**”架构，确保未来 Flutter 官方完善原生 M3E 支持时，能够**业务层零改动、逐组件无痛迁移**。

---

## 目录

1. [现状审计与核心问题](#1-现状审计与核心问题)
2. [未来无缝迁移架构原则（5 条工程铁律）](#2-未来无缝迁移架构原则5-条工程铁律)
3. [依赖管理与原子包退役路径](#3-依赖管理与原子包退役路径)
4. [设计系统底座架构（`lib/design/`）](#4-设计系统底座架构libdesign)
5. [主题配置与持久化扩展方案](#5-主题配置与持久化扩展方案)
6. [电子墨水屏（E-Ink）与阅读画布隔离机制](#6-电子墨水屏e-ink与阅读画布隔离机制)
7. [全项目页面与组件改造清单](#7-全项目页面与组件改造清单)
8. [分阶段实施路线图（Phase 1 ~ Phase 5）](#8-分阶段实施路线图phase-1--phase-5)
9. [质量验收标准与静态检查清单](#9-质量验收标准与静态检查清单)
10. [官方支持上线后的迁移操作手册](#10-官方支持上线后的迁移操作手册)

---

## 1. 现状审计与核心问题

通过对当前代码库的全面扫描，项目虽然开启了 `useMaterial3: true`，但在以下方面偏离了 Material 3 Expressive 规范：

| 维度 | 现状问题（代表文件） | M3 Expressive 目标状态 |
| :--- | :--- | :--- |
| **主题与配色** | `lib/page/source_parser/source_parser_view_model.dart` 仅配置基础 `colorSchemeSeed`，无 `DynamicSchemeVariant`、无系统壁纸动态取色 | 支持 `DynamicSchemeVariant.expressive` / `vibrant` / `tonalSpot` + `dynamic_color` 动态取色 + 书籍详情页封面动态取色 |
| **Surface 层级** | `lib/component/information_list_view.dart`、`lib/page/information/information_bottom_view.dart` 使用 `surfaceTint.withValues(alpha: 0.05)`；`lib/page/home/explore_view/explore_view.dart` 手写 `BoxShadow` | 全面采用 M3 `surfaceContainerLowest ~ Highest` 语义表面色，消除过时的 `surfaceTint` 模拟和手写阴影 |
| **文字色彩与排版** | `bookshelf_list_view.dart`、`bookshelf_bottom_sheet.dart`、`catalogue_list_view.dart`、`about.dart` 等大量硬编码 `TextStyle(fontSize: ...)` 与 `onSurface.withValues(alpha: 0.5)` | 全面接入 `TextTheme` + M3E 15 级 `Emphasized` 字体扩展；副标题统一使用 `onSurfaceVariant` / `outline` |
| **形状与形变** | 圆角散落为 `0 / 4 / 8 / 16`（如详情页 0 圆角卡片、封面 4dp），无按压/选中圆角形变 | 建立统一 Shape Scale，支持交互态圆角弹性形变与 35 种 M3E 表达性形状（头像、徽章、空状态、加载器） |
| **动效体系** | 默认固定时长 + 线性/标准缓动，多处交互使用裸 `GestureDetector` 无 State Layer | 统一升级为 M3E **Spring 物理动效系统**（Spatial / Effects 两类弹簧，Expressive / Standard 两套方案） |
| **核心组件形态** | 首页 `NavigationBar` 强行隐藏标签且无宽屏适配；阅读器浮层使用旧式 `BottomAppBar + endContained FAB`；设置/我的为无分组扁平 `ListView`；加载态为旧式 `CircularProgressIndicator` | 升级为响应式导航栏/导航轨、**Floating Toolbar**、**Segmented List**、**Hero Carousel**、**FAB Menu**、**Connected Button Group**、**Shape-Morphing Loading** 与 **Wavy Progress** |

---

## 2. 未来无缝迁移架构原则（5 条工程铁律）

为避免陷入“引入重型第三方 M3E 框架 → 未来官方上线后被迫全量重写”的陷阱，整个改造必须严格遵守以下 **5 条工程铁律**：

### 铁律 1：Native-First（原生组件优先）
凡是 Flutter SDK 原生已有的组件，**一律使用 `flutter/material` 原生组件 + `ThemeData` 定制**，严禁引入第三方重写的替代品：
- 保留原生：`MaterialApp.router`、`AppBar`、`SliverAppBar`、`NavigationBar`、`NavigationRail`、`NavigationDrawer`、`SearchBar`、`SearchAnchor`、`CarouselView`、`FilledButton`、`OutlinedButton`、`TextButton`、`IconButton`、`SegmentedButton`、`Switch`、`Slider`、`Checkbox`、`Radio`、`FilterChip`、`AssistChip`、`AlertDialog`、`showModalBottomSheet`、`SnackBar`、`MenuAnchor`。
- 充分利用 Flutter 官方逐步提供的演进开关（如 `ProgressIndicatorThemeData(year2023: false)`、`SliderThemeData(year2023: false)` 等）。一旦官方在后续版本中为这些原生组件开启或升级 M3E 样式，**升级 Flutter SDK 即自动生效，零迁移成本**。

### 铁律 2：Design Facade（单向依赖门面隔离）
仅为当前 Flutter 原生**确实缺失**的 M3E 特性/组件建立门面封装，统一放在 `lib/design/`，并通过单一桶文件 `lib/design/design.dart` 对外暴露：
```text
lib/page/**  &  lib/component/**  &  lib/widget/**
                        │
                        ▼  (只允许 import package:source_parser/design/design.dart)
                  lib/design/**
                        │
        ┌───────────────┴───────────────┐
        ▼                               ▼
  flutter/material               少量底层原子包
  (原生组件与 ThemeData)          (material_new_shapes / motor / dynamic_color)
```
**强制红线**：`lib/page/`、`lib/component/`、`lib/widget/` 中**禁止**直接 `import 'package:material_new_shapes/...'` 或 `import 'package:motor/...'`。未来官方补齐任意组件时，只需替换 `lib/design/` 中对应的 1 个实现文件，全部 40+ 业务页面一行不改。

### 铁律 3：标准 `ThemeExtension` 承载增量 Token
不替换 `ThemeData`，不引入平行主题容器（如 `M3ETheme`），所有增量 Token（Emphasized 字体、Spring Motion、Shape Scale、E-Ink 标志）均通过 Flutter 原生 `ThemeExtension` 挂载在 `ThemeData.extensions` 中。
未来官方将 `motionScheme`、`emphasizedTextTheme` 等收编进 `ThemeData` 时，只需把 `context.m3eMotion`、`context.m3eText` 等 extension getter 转发到官方属性即可全项目生效。

### 铁律 4：门面 API 严格对齐 Material 3 / Jetpack Compose 官方规范
`lib/design/` 中的组件命名、枚举值和参数语义直接参考 Material 3 Expressive 官方 Spec（与 Android Jetpack Compose M3E 保持一致），例如：
- `M3EMotionScheme.expressive` / `M3EMotionScheme.standard`
- `M3EToolbarVariant.standard` / `M3EToolbarVariant.vibrant`
- `M3EButtonSize.extraSmall / small / medium / large / extraLarge`
- `M3ESplitButton(leading: ..., trailing: ...)`

这保证未来对接 Flutter 官方新 API 时，概念和参数基本是一一映射的。

### 铁律 5：设计层与业务层解耦
`lib/design/` 内部**禁止依赖** `GetIt`、`signals`、`auto_route`、`database`、`model` 或任何业务文案（除入口组装 `AppThemeFactory` 接收纯配置对象 `AppThemeConfig`）。组件纯靠构造函数传参和回调驱动，确保可独立单测、可复用于本地阅读与云阅读全套页面。

---

## 3. 依赖管理与原子包退役路径

仅在 `pubspec.yaml` 中新增 **3 个高可靠性、边界清晰的底层原子包**（不引入任何重型全套第三方 M3E UI 框架）：

| 依赖包 | 推荐版本 | 协议 / 维护方 | 在本项目中的职责 | 未来官方支持后的退役路径 |
| :--- | :--- | :--- | :--- | :--- |
| `dynamic_color` | `^2.1.0` | Apache-2.0 / `material.io` 官方 | 读取 Android 12+（及支持平台）系统壁纸动态色板，生成 `ColorScheme` | 本身即 Google 官方包，**无需退役** |
| `material_new_shapes` | `^1.0.0` | MIT | 提供 AndroidX `graphics.shapes` 移植的 35 种 M3E `RoundedPolygon` 形状与 `Morph` 路径插值 | 仅在 `lib/design/foundation/m3e_shapes.dart` 与 `m3e_loading_indicator.dart` 内引用；官方提供原生 Shape 库后，**仅替换这 2 个文件并移除依赖** |
| `motor` | `^2.0.0` | MIT | 提供多属性中断安全弹簧物理驱动（兼容 M3E Spatial / Effects Spring 参数） | 仅在 `lib/design/foundation/m3e_motion.dart` 封装统一弹簧动画原语；官方推出原生 `MotionScheme` / 弹簧组件后，**替换内部引擎并移除依赖** |

---

## 4. 设计系统底座架构（`lib/design/`）

在 `lib/` 下新增独立目录 `lib/design/`，目录规划如下：

```text
lib/design/
├── design.dart                                  # 唯一对外 barrel export
├── foundation/
│   ├── app_theme_config.dart                    # 纯配置值对象（darkMode/eInk/seed/dynamic/variant/motionScheme）
│   ├── app_theme_factory.dart                   # ThemeData 总工厂（组装 ColorScheme、TextTheme、ComponentThemes、ThemeExtensions）
│   ├── m3e_color_tokens.dart                    # 色彩策略（expressive/vibrant/tonalSpot/monochrome + 封面动态取色工具）
│   ├── m3e_typography.dart                      # ThemeExtension: 15 级 Emphasized 字体 + 中文排版优化
│   ├── m3e_shapes.dart                          # ThemeExtension: Shape Scale + 35 种 M3E 表达性形状与 Morphing 工具
│   ├── m3e_motion.dart                          # ThemeExtension: M3E Spatial/Effects 弹簧参数 + E-Ink 零动画降级
│   ├── m3e_breakpoints.dart                     # M3 Window Size Classes（Compact <600 / Medium 600~840 / Expanded >=840）
│   └── m3e_context_ext.dart                     # BuildContext 便捷扩展（context.colorScheme / m3eText / m3eMotion / m3eShapes / isEInk）
└── widgets/
    ├── m3e_segmented_list.dart                  # M3E 分组圆角列表（M3ESegmentedListSection / M3ESegmentedListTile）
    ├── m3e_floating_toolbar.dart                # M3E 水平/垂直浮动工具栏（支持 standard/vibrant + 可选配套 FAB + 弹簧进出场）
    ├── m3e_loading_indicator.dart               # M3E 多边形变形加载指示器（墨水屏自动回退静态文字）
    ├── m3e_wavy_progress_indicator.dart         # M3E 波浪线性/环形进度条（支持确定/不确定进度，墨水屏自动回退直线）
    ├── m3e_button_group.dart                    # M3E Connected / Standard 按钮组（选中项圆角弹性形变）
    ├── m3e_split_button.dart                    # M3E 分裂按钮（主动作 + 下拉菜单附按钮，展开时箭头像旋转与形变）
    ├── m3e_fab_menu.dart                        # M3E FAB Menu（主 FAB 展开 2~6 个带标签的胶囊操作项 + 遮罩层）
    ├── m3e_expressive_button.dart               # 支持按压圆角形变（full ↔ medium）的按钮包装器
    ├── m3e_shape_avatar.dart                    # 使用 35 种 M3E 形状裁剪的头像/徽章/空状态容器
    ├── m3e_empty_state.dart                     # M3E 规范空状态视图（表达性形状图标 + Emphasized 标题 + 可选操作按钮）
    ├── m3e_book_action_sheet.dart               # 统一的书籍操作 ModalBottomSheet（供本地书架与云阅读复用）
    └── m3e_adaptive_scaffold.dart               # 响应式导航外壳（Compact: NavigationBar / Medium: NavigationRail / Expanded: 展开态 Rail）
```

### 4.1 关键 Foundation 规格定义

#### (1) Color（色彩系统）
- 默认使用 `DynamicSchemeVariant.expressive`：
  ```dart
  ColorScheme.fromSeed(
    seedColor: config.seedColor,
    brightness: brightness,
    dynamicSchemeVariant: config.isEInkMode
        ? DynamicSchemeVariant.monochrome
        : config.schemeVariant,
    contrastLevel: config.isEInkMode ? 1.0 : 0.0,
  )
  ```
- 启用系统动态取色时，使用 `DynamicColorBuilder` 获取 `lightDynamic` / `darkDynamic`，并用 `.harmonized()` 调和语义色。
- 提供 `M3EColorTokens.fromCoverImage(ImageProvider provider, Brightness brightness)` 异步提取书籍封面配色，并带内存 LRU 缓存，专供书籍详情页局部覆写 `Theme`。

#### (2) Typography（30 级排版：15 Baseline + 15 Emphasized）
在 `M3ETypography extends ThemeExtension<M3ETypography>` 中定义全部 15 级 `Emphasized` 样式（以中文与数字阅读清晰度为优先）：
- `displayLargeEmphasized` ~ `displaySmallEmphasized`：字重 `FontWeight.w700`，紧凑 `letterSpacing`
- `headlineLargeEmphasized` ~ `headlineSmallEmphasized`：字重 `FontWeight.w700`（用于 Large AppBar、封面标题）
- `titleLargeEmphasized` ~ `titleSmallEmphasized`：字重 `FontWeight.w600 ~ w700`（用于分区标题、书名、弹窗标题）
- `bodyLargeEmphasized` ~ `bodySmallEmphasized`：字重 `FontWeight.w500 ~ w600`
- `labelLargeEmphasized` ~ `labelSmallEmphasized`：字重 `FontWeight.w600`（用于 CTA 按钮、导航标签、徽章数字）

#### (3) Motion（弹簧物理规格）
遵循 Material 3 Expressive 官方弹簧参数（阻尼比 `dampingRatio` 与刚度 `stiffness`）：

| Token 名称 | Expressive 方案 | Standard 方案 | E-Ink 模式 | 典型用途 |
| :--- | :--- | :--- | :--- | :--- |
| `fastSpatial` | `damping: 0.6, stiffness: 800` | `damping: 0.9, stiffness: 1400` | 无动画 | 按钮按压形变、Switch/Toggle 切换、图标切换 |
| `defaultSpatial` | `damping: 0.8, stiffness: 380` | `damping: 0.9, stiffness: 700` | 无动画 | Floating Toolbar 显隐、FAB Menu 展开、导航指示器、简介展开 |
| `slowSpatial` | `damping: 0.8, stiffness: 200` | `damping: 0.9, stiffness: 300` | 无动画 | BottomSheet 弹出、页面大容器展开 |
| `fastEffects` | `damping: 1.0, stiffness: 3800` | `damping: 1.0, stiffness: 3800` | 无动画 | 状态层透明度、颜色切换 |
| `defaultEffects` | `damping: 1.0, stiffness: 1600` | `damping: 1.0, stiffness: 1600` | 无动画 | 遮罩渐隐、常规透明度过渡 |
| `slowEffects` | `damping: 1.0, stiffness: 800` | `damping: 1.0, stiffness: 800` | 无动画 | 主题色过渡、大面积渐变切换 |

#### (4) Shape Scale 与 Segmented List 圆角规则
- **基础圆角阶梯**：`none(0)`、`extraSmall(4)`、`small(8)`、`medium(12)`、`large(16)`、`largeIncreased(20)`、`extraLarge(28)`、`full(9999)`。
- **M3E Segmented List（分组列表）规范**：
  - 组内仅 1 项：四角均为 `largeIncreased (20dp)`
  - 组内多项首项：顶部 `20dp`，底部 `4dp`
  - 组内中间项：四角均为 `4dp`
  - 组内末项：顶部 `4dp`，底部 `20dp`
  - 项与项间距：`2dp`（不使用硬线条 `Divider`）
  - 项背景色：`colorScheme.surfaceContainerLow`（选中态切换为 `secondaryContainer`，且圆角弹性形变为 `16dp`）
  - 组与组间距：`16dp`，支持可选的 `labelLargeEmphasized` 分组眉标（`colorScheme.primary`）

#### (5) 全局原生组件主题覆盖（`AppThemeFactory`）
在 `ThemeData` 中一次性统一配置原生组件的 M3E 默认外观：
- `appBarTheme`：`scrolledUnderElevation: 0`、基于 `surfaceContainer` 的滚动变色、Emphasized 标题样式
- `navigationBarTheme`：胶囊指示器（`StadiumBorder`）、统一图标选中态色彩、高度 `64~72dp`
- `cardTheme`：`elevation: 0`、`color: surfaceContainerLow`、`shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))`
- `bottomSheetTheme`：`showDragHandle: true`、`shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28)))`、`backgroundColor: surfaceContainerLow`
- `dialogTheme`：`shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28))`、`backgroundColor: surfaceContainerHigh`
- `snackBarTheme`：`behavior: SnackBarBehavior.floating`、`shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))`
- `inputDecorationTheme`：`filled: true`、`fillColor: surfaceContainerHighest`、圆角 `16dp`
- `progressIndicatorTheme`：配置 `year2023: false` 启用新版原生止点与间隙样式
- `sliderTheme`：配置 `year2023: false` 启用新版原生 M3 滑块样式与轨道间隙
- `menuTheme`：圆角 `16dp`、`surfaceContainer` 背景、合理内边距

---

## 5. 主题配置与持久化扩展方案

### 5.1 `SharedPreferenceUtil` 新增键（[lib/util/shared_preference_util.dart](lib/util/shared_preference_util.dart)）

| Key | 类型 | 默认值 | 说明 |
| :--- | :--- | :--- | :--- |
| `theme_mode` | `String` | `'system'`（兼容迁移旧 `dark_mode`） | `'system' \| 'light' \| 'dark'`，支持跟随系统深浅色 |
| `use_dynamic_color` | `bool` | `true`（Android 12+ 生效） | 是否启用系统壁纸动态取色 |
| `scheme_variant` | `String` | `'expressive'` | `'expressive' \| 'vibrant' \| 'tonalSpot' \| 'neutral'` |
| `motion_scheme` | `String` | `'expressive'` | `'expressive' \| 'standard'` |
| `color_seed` | `String` | `'#FF63BBD0'`（已有） | 自定义种子色（关闭动态取色或非 Android 平台时使用） |

> **向后兼容策略**：首次读取 `theme_mode` 为 `null` 时，自动根据已有 `dark_mode` 布尔值迁移为 `'dark'` 或 `'light'`，不破坏老用户既有偏好。

### 5.2 `SourceParserViewModel` 与入口改造
- [lib/page/source_parser/source_parser_view_model.dart](lib/page/source_parser/source_parser_view_model.dart)：
  - 将原先分散的信号整理为响应式信号组（`themeMode`、`useDynamicColor`、`schemeVariant`、`motionScheme`、`colorSeed`、`isEInkMode`），保留 `isDarkMode` 兼容计算属性以减少破坏性改动。
  - 提供 `buildLightTheme(ColorScheme? dynamicLight)` 与 `buildDarkTheme(ColorScheme? dynamicDark)`，交由 `AppThemeFactory` 统一生成 `ThemeData`。
- [lib/page/source_parser/source_parser.dart](lib/page/source_parser/source_parser.dart)：
  - 外层包裹 `DynamicColorBuilder`，向 `MaterialApp.router` 同时传入 `theme`、`darkTheme`、`themeMode`，彻底支持系统浅色/深色自动切换。

### 5.3 新增“外观与主题设置”页面
- 新增 `lib/page/setting/appearance_setting_page.dart`（路由注册到 `lib/router/router.dart` 后运行 `dart run build_runner build`）：
  - **明暗模式**：`M3EButtonGroup`（跟随系统 / 浅色 / 深色）
  - **动态取色开关**：`SwitchListTile`（跟随系统壁纸取色）
  - **精选种子色盘**：8~10 个符合东方审美/阅读氛围的预设色球（含默认元夕青 `#63BBD0`）+ 自定义取色入口，选中态展示 M3E 表达性形状裁剪（如 Scallop/Cookie 形状）
  - **色彩表现风格**：Expressive（默认）/ Vibrant / TonalSpot
  - **动效物理方案**：Expressive（弹性回弹）/ Standard（克制平滑）
  - 顶部附带一个**实时预览卡片**（展示按钮、进度条、列表项效果），切换时即时反馈。

---

## 6. 电子墨水屏（E-Ink）与阅读画布隔离机制

这是元夕的核心差异化体验，改造中必须严格守住两条边界：

1. **App 外壳 vs 阅读正文画布解耦**
   - `AppThemeViewModel`（[lib/view_model/app_theme_view_model.dart](lib/view_model/app_theme_view_model.dart)）管理的阅读器背景色、背景纹理图、正文字体/行距/页边距**完全独立**于 M3E App 主题。
   - 阅读正文区域（`ReaderContentView`、`ReaderViewport`、Shader 翻页）不做任何样式干预；M3E 仅作用于阅读器呼出的浮层控件（`ReaderOverlayView`、目录、换源、缓存弹窗、主题选择页）。
2. **E-Ink 模式全链路降级**
   - 当 `isEInkMode == true` 时，`AppThemeFactory` 自动生效：
     - `M3EMotionTheme.enabled = false` → 所有 `lib/design/widgets/` 内的弹簧动效、按压圆角形变、波浪动画、多边形变形动画均自动静止；
     - `ColorScheme` 切换为高对比黑白灰（`DynamicSchemeVariant.monochrome` + `contrastLevel: 1.0`）；
     - `PageTransitionsTheme` 全平台切为 `NoAnimationPageTransitionBuilder`（修正当前仅配了 `TargetPlatform.android` 的遗漏）；
     - `splashFactory: NoSplash.splashFactory`，卡片与分组项改为 `1px outline` 描边区分边界，替代浅色底色差（避免墨水屏灰阶糊成一片）。

---

## 7. 全项目页面与组件改造清单

按模块逐一列出全部 UI 文件的改造方案，并标注采用 **原生组件** 还是 **`lib/design/` 门面组件**。

### 模块 A：全局公共基础组件与工具

| 文件路径 | 现状问题 | M3E 改造方案 | 组件来源 |
| :--- | :--- | :--- | :--- |
| `lib/widget/loading.dart` | 裸 `CircularProgressIndicator` | 内部切换为 `M3ELoadingIndicator`（多边形弹性形变加载器），E-Ink 模式保持静态文字 | 门面 `M3ELoadingIndicator` |
| `lib/widget/book_cover.dart` | 默认 4dp 过小圆角、无边框与占位质感 | 默认圆角升级至 `medium(12dp)`（小尺寸允许传 `8dp`），增加 `outlineVariant` 0.5px 细描边与 `surfaceContainerHigh` 占位底色 | 原生 + `M3EShapes` |
| `lib/widget/source_tag.dart` | 检查并统一标签圆角与色彩角色 | 改用 `secondaryContainer / onSecondaryContainer` 与 `labelSmallEmphasized` | 原生 |
| `lib/widget/cache_view.dart` | 检查加载与缓存提示样式 | 接入 `M3EWavyProgressIndicator` 与标准语义色 | 门面 `M3EWavyProgressIndicator` |
| `lib/util/dialog_util.dart` | `confirm` 两按钮都是 `TextButton` 无主次；`loading` 裸圈居中；`openBottomSheet` 缺统一样式 | 确认弹窗主动作改 `FilledButton` / 危险动作改 `errorContainer` 按钮；`loading` 改为圆角卡片容器包裹 `M3ELoadingIndicator`；`snackBar` 与 `openBottomSheet` 统一遵循 M3E 圆角与弹簧动效 | 原生 + 门面 |

### 模块 B：首页外壳与三大主 Tab

| 文件路径 | 现状问题 | M3E 改造方案 | 组件来源 |
| :--- | :--- | :--- | :--- |
| `lib/page/home/home_page.dart` | 固定底部 `NavigationBar` + `alwaysHide` 标签；无桌面/平板宽屏布局 | 使用 `M3EAdaptiveScaffold`：Compact 显示带标签的 M3E `NavigationBar`（选中态实心图标+弹簧胶囊指示器），Medium/Expanded 自动切换 `NavigationRail`；切页动画遵循 `M3EMotionTheme` | 门面外壳 + 原生 `NavigationBar`/`NavigationRail` |
| `lib/page/home/search_button.dart` | 单纯 `IconButton` | 升级为 `IconButton.filledTonal`（或书架/发现页顶部整合原生 `SearchBar` 入口） | 原生 |
| `lib/page/home/bookshelf_view/bookshelf_view.dart` | 居中普通 `AppBar`；切换网格/列表藏在三点菜单里；`addBook` 用旧式 `MaterialBanner` | 升级为 `CustomScrollView` + 可折叠 `SliverAppBar.medium`（Emphasized 标题）；顶部直接用紧凑型 `M3EButtonGroup` 切换列表/网格（或与搜索整合）；“新增书籍”入口升级为 `M3EFabMenu` 或顶部 `FilledTonalIconButton`；下拉刷新替换 `EasyRefresh` 头部为 M3E 变形加载指示器 | 原生 `SliverAppBar` + 门面 `M3EButtonGroup` / `M3ELoadingIndicator` |
| `lib/component/bookshelf_list_view.dart` | 裸 `GestureDetector` 无水波纹；手写 `TextStyle` 与 `alpha: 0.5`；空状态仅一行“空空如也” | 列表模式升级为 `M3ESegmentedList` 卡片行（含完整 `InkWell`、状态层、12dp 封面、未读数改用 `Badge`/Tonal 胶囊）；网格模式支持按窗口宽度动态计算列数（手机 3 列 / 平板 5 列 / 桌面 6~8 列）与卡片按压反馈；空状态使用 `M3EEmptyState` | 门面 `M3ESegmentedList` / `M3EEmptyState` + 原生 |
| `lib/page/home/bookshelf_view/bookshelf_bottom_sheet.dart` | 手写 2 行 4 列无波纹 `_SheetAction`、`borderRadius: 8`、无语义色彩区分删除 | 抽离为公共 `M3EBookActionSheet`：顶部书影卡（`surfaceContainerHigh`）+ 中部 **Tonal Action Grid / Connected Button Group** + 删除操作高亮 `errorContainer`，供本地书架与云阅读共享 | 门面 `M3EBookActionSheet` |
| `lib/page/home/bookshelf_view/bookshelf_remove_book_dialog.dart` | 普通 `AlertDialog` | 统一 M3E 弹窗：Emphasized 标题 + 图标 + 危险主按钮（`error` 色 `FilledButton`） | 原生 |
| `lib/page/home/explore_view/explore_view.dart` | 手写无限循环 `_Banner`；手写 `BoxShadow` 卡片；手写 `OutlinedButton` 缩小内边距；三点/筛选菜单样式旧 | `_Banner` 替换为原生 `CarouselView.weighted`（Hero 布局）；榜单分区移除 `BoxShadow`，改用 `surfaceContainerLow` + `24dp` 圆角大卡片 + Emphasized 标题 + `FilledButton.tonal` 更多按钮；顶部增加横向可滚动书源 `FilterChip` 或 M3E Dropdown | 原生 `CarouselView` / `FilterChip` + `M3EEmptyState` |
| `lib/page/explore.dart` | 分类更多列表页 | 与发现页统一采用 `M3ESegmentedList` 与响应式网格 | 门面 `M3ESegmentedList` |
| `lib/page/home/profile_view/profile_view.dart` & `profile_setting_list_tile.dart` & `profile_dark_mode_switch.dart` | 9 个菜单项堆在扁平 `ListView` 中无视觉层次 | 顶部增加“元夕”轻量概览头卡（可选：书架统计/外观快速入口）；菜单按功能分为 3 组 `M3ESegmentedListSection`：**阅读配置**（书源管理、阅读器主题、功能布局）、**扩展与数据**（本地服务器、云阅读、分析书架）、**应用**（外观与主题、设置、开发者、关于）；暗黑切换改用带弹簧旋转动效的 `IconButton.filledTonal` | 门面 `M3ESegmentedList` + 原生 |

### 模块 C：书籍详情、目录、换源与搜索

| 文件路径 | 现状问题 | M3E 改造方案 | 组件来源 |
| :--- | :--- | :--- | :--- |
| `lib/page/information/information_page.dart` & `lib/component/information_list_view.dart` | 头图纯靠模糊+25%主色遮罩；简介卡片用 0 圆角 + `surfaceTint(0.05)`；展开箭头硬编码 | 利用 `M3EColorTokens.fromCoverImage` 为详情页生成局部动态 `Theme`；头部标签（分类、状态）改用胶囊 `Chip`；简介、目录、换源、归档整体归入 `M3ESegmentedListSection`，简介展开使用弹簧高度动画 | 原生 `SliverAppBar` + 门面 `M3ESegmentedList` |
| `lib/page/information/information_catalogue_view.dart`、`information_available_source_view.dart`、`information_archive_view.dart` | 各自包一层 0 圆角 `Card(surfaceTint.05)` + 裸 `GestureDetector` | 改造成标准 `M3ESegmentedListTile` 子项，保留加载态 `M3ELoadingIndicator` 与切换动效 | 门面 `M3ESegmentedList` |
| `lib/page/information/information_bottom_view.dart` | `surfaceTint(0.05)` 底部矩形条 + 裸 `TextButton` + `FilledButton` | 升级为 M3E **Docked / Floating Action Bar**：加入书架使用支持圆角形变的 `Tonal Toggle Button`（未加入药丸形 ↔ 已加入圆角矩形 + 勾号），立即/继续阅读使用大号（`height: 56`）`M3EExpressiveButton` | 门面 `M3EExpressiveButton` + 原生 |
| `lib/page/catalogue/catalogue_page.dart` & `lib/component/catalogue_list_view.dart` | `TextStyle` 硬编码 + `alpha: 0.5`；当前章仅字体变色；跳顶/跳底按钮样式旧 | 当前章节使用 `secondaryContainer` 胶囊高亮行 + 左侧阅读图标；未缓存章节使用 `onSurfaceVariant`；底部/右下角提供紧凑型 **M3E Floating Toolbar**（正序/倒序、跳至顶部、定位当前章、跳至底部） | 门面 `M3EFloatingToolbar` + 原生 |
| `lib/page/available_source/*` | 普通列表与弹窗 | 换源列表采用 `M3ESegmentedList`（当前源高亮 + 延迟/最新章节 `Badge`）；新增/编辑表单采用 M3E Filled TextField | 门面 `M3ESegmentedList` + 原生 |
| `lib/page/search/search_page.dart` & `search_result_view.dart` | AppBar 内手搓 `StadiumBorder` 输入框；搜索中转圈在清除按钮上叠加 | 替换为原生 `SearchBar` 风格头部（带返回、搜索图标、清除按钮）；搜索中在搜索栏下方展示 `M3EWavyProgressIndicator`（波浪线进度条）；搜索结果列表采用 `M3ESegmentedList` + 书源数量 `Badge` | 原生 `SearchBar` + 门面 `M3EWavyProgressIndicator` / `M3ESegmentedList` |

### 模块 D：阅读器浮层与布局编辑器（M3E 标志性场景）

| 文件路径 | 现状问题 | M3E 改造方案 | 组件来源 |
| :--- | :--- | :--- | :--- |
| `lib/page/reader/reader_overlay_view.dart` | 旧式 `BottomAppBar + endContained FAB`；浮层出现/消失缺乏弹性动效 | **核心亮点改造**：<br>1. 底部升级为 **M3E Floating Toolbar**（水平悬浮胶囊容器，内含 `slot2~slot5` 4 个功能键）+ 右侧独立圆角 FAB（`slot6`），支持 `vibrant` / `standard` 配色。<br>2. 浮层顶栏与底部浮动工具栏采用 `M3EMotionTheme.defaultSpatial` 弹簧上下滑入/淡出。<br>3. 顶栏与浮层颜色自动适配亮/暗/墨水屏。 | 门面 `M3EFloatingToolbar` |
| `lib/page/layout.dart` | 预览界面仍画着旧式 `BottomAppBar + endContained FAB` | 与 `reader_overlay_view.dart` **同步改造**，实时预览新的 **M3E Floating Toolbar + 独立 FAB**；槽位选择底部弹窗升级为 M3E Modal BottomSheet + `FilterChip` 网格 | 门面 `M3EFloatingToolbar` + 原生 |
| `lib/page/reader/reader_cache_indicator_view.dart`、`reader_cache_sheet_view.dart`、`reader_overlay_cache_slot.dart`、`reader_overlay_dark_mode_slot.dart` | 普通加载指示与底部列表 | 缓存进度指示改用 `M3EWavyProgressIndicator`；缓存章数选择弹窗改为 `M3EButtonGroup`（后 50 章 / 后 100 章 / 全部）+ `FilledButton` 确认 | 门面 `M3EWavyProgressIndicator` / `M3EButtonGroup` |
| `lib/page/reader_theme/*` | 主题卡片网格无间距（`crossAxisCount: 2` 无 spacing）、选中仅右下角小勾 | 增加 `12dp` 网格间距与 `20dp` 圆角，选中卡片展示 `primary` 描边 + M3E 形状徽章（如 Cookie 形状勾号）；主题编辑页参数项（字号、行距、边距）使用 M3E `Slider` + `M3ESegmentedList` | 门面 `M3EShapeAvatar` / `M3ESegmentedList` + 原生 `Slider` |
| `lib/page/reader_replacement/*` & `reader_replacement_form_page/*` | 扁平列表与普通输入框 | 净化规则列表改为 `M3ESegmentedList`（带 `Switch` 开关与状态徽章）；表单页使用分组卡片与 M3E TextField | 门面 `M3ESegmentedList` + 原生 |

### 模块 E：设置、书源管理、云阅读与其余二级页面

| 文件路径 | 现状问题 | M3E 改造方案 | 组件来源 |
| :--- | :--- | :--- | :--- |
| `lib/page/setting/setting_page.dart`、`ai_setting_page.dart` 及 4 个 `setting_*_bottom_sheet.dart`、`setting_clear_cache_dialog.dart` | 扁平 `ListView` + 单条 `Divider`；底部选择弹窗是裸 `ListView` + `ListTile` | 按“外观与阅读 / 网络与缓存 / 云服务与 AI”拆分为 3 组 `M3ESegmentedListSection`，新增“外观与主题”入口；底部选择弹窗升级为带选中高亮与单选圆角形变的 `M3ESegmentedList` | 门面 `M3ESegmentedList` + 原生 |
| `lib/page/source_page/source_page.dart` 及弹窗/底部栏 | 单一 FAB + 顶部三点菜单收纳导入/校验；书源头像为普通 `CircleAvatar` | 右下角升级为 **M3E FAB Menu**（一键展开：新建书源、本地导入、网络导入、批量校验）；书源列表改用 `M3ESegmentedList`，头像采用 `M3EShapeAvatar`（启用/禁用状态用不同形状与色彩区分）；导入/校验进度弹窗采用 `M3EWavyProgressIndicator` | 门面 `M3EFabMenu` / `M3ESegmentedList` / `M3EShapeAvatar` / `M3EWavyProgressIndicator` |
| `lib/page/source_form_page.dart/*` & `lib/page/book/form.dart` | 规则编辑字段多、分组视觉弱 | 规则分组使用 `M3ESegmentedListSection` 折叠/卡片容器 + 统一 M3E `Filled TextField`；调试页加载态用 `M3ELoadingIndicator` | 门面 `M3ESegmentedList` + 原生 |
| `lib/page/cloud_reader/*`（8 个页面） | 复制了本地书架的旧式 BottomSheet 与裸 `CircularProgressIndicator`/`LinearProgressIndicator` | 全面复用 `M3EBookActionSheet`、`M3ELoadingIndicator`、`M3EWavyProgressIndicator`、`M3ESegmentedList`、`M3EFloatingToolbar`（云阅读器浮层与本地阅读器视觉 100% 统一） | 全面复用门面与公共组件 |
| `lib/page/cover_selector/cover_selector_page.dart`、`local_server_page/local_server_page.dart`、`file_manager.dart`、`database_page/database_page.dart`、`developer_page/*`、`debug/*`、`about.dart` | 零散圆角与硬编码字色 | 统一接入 `ThemeData`、`M3ESegmentedList`、`M3EEmptyState`；`about.dart` 徽标容器用 `M3EShapeAvatar` 表达性形状裁剪并清理 `alpha: 0.5` | 门面 + 原生 |

---

## 8. 分阶段实施路线图（Phase 1 ~ Phase 5）

建议按以下 5 个可独立验证、随时可发布的阶段推进，每次完成一个阶段即跑通 `flutter analyze` 与真机/模拟器视觉走查：

### Phase 1：设计系统基座与主题设置（打牢地基）
- [ ] 在 `pubspec.yaml` 引入 `dynamic_color`、`material_new_shapes`、`motor` 并执行 `flutter pub get`。
- [ ] 建立 `lib/design/foundation/` 全套 Token 与 `AppThemeFactory`（Color / Emphasized Typography / Shape / Spring Motion / Breakpoints / E-Ink 降级）。
- [ ] 扩展 `SharedPreferenceUtil` 与 `SourceParserViewModel`，在 `SourceParser` 接入 `DynamicColorBuilder` 与 `themeMode`。
- [ ] 实现 `lib/design/widgets/` 全部核心门面组件，并为 `M3ESegmentedList`、`M3EFloatingToolbar`、`M3ELoadingIndicator`、`M3EWavyProgressIndicator`、`M3EFabMenu`、`M3EButtonGroup` 编写 Widget 单元测试。
- [ ] 升级 `lib/widget/loading.dart`、`lib/widget/book_cover.dart`、`lib/util/dialog_util.dart`。
- [ ] 新增 `AppearanceSettingPage`（外观与主题设置页）并重新生成路由。

### Phase 2：首页三大主 Tab 与自适应导航
- [ ] 改造 `HomePage` 为 `M3EAdaptiveScaffold`（支持手机 `NavigationBar` 与平板/桌面 `NavigationRail`）。
- [ ] 改造 `BookshelfView`、`BookshelfListView`、`M3EBookActionSheet`、`BookshelfRemoveBookDialog`。
- [ ] 改造 `ExploreView`（Hero Carousel + 无阴影大圆角榜单卡）与 `lib/page/explore.dart`。
- [ ] 改造 `ProfileView`（分组 `M3ESegmentedList` + 接入外观设置入口）。

### Phase 3：阅读器核心链路（体验差异化最大）
- [ ] 改造 `ReaderOverlayView` 为 **M3E Floating Toolbar + 独立 FAB**（弹簧进出场动画）。
- [ ] 同步改造 `ReaderLayoutPage`（`lib/page/layout.dart`）预览界面，确保布局编辑所见即所得。
- [ ] 改造阅读器缓存弹窗/进度条（Wavy Progress）、阅读器主题管理/编辑页、正文净化替换页。
- [ ] 改造 `InformationPage`（含封面动态取色 + 分组卡片 + M3E 底部操作栏）、`CataloguePage`（底部浮动快捷栏）、`AvailableSourcePage`、`SearchPage`（原生 SearchBar + 波浪进度条）。

### Phase 4：书源管理、设置与云阅读全面统一
- [ ] 改造 `SettingPage`、`AiSettingPage` 及所有设置项弹窗为 `M3ESegmentedList`。
- [ ] 改造 `SourcePage`（引入 `M3EFabMenu` + 表达性形状头像）及书源编辑/调试/登录表单页。
- [ ] 全面统一 `lib/page/cloud_reader/` 下 8 个页面，消除与本地书架/阅读器的重复旧 UI 代码。
- [ ] 收尾改造 `CoverSelectorPage`、`LocalServerPage`、`FileManagerPage`、`DatabasePage`、`DeveloperPage`、`AboutPage`。

### Phase 5：全局巡检、墨水屏回归与打磨
- [ ] 全局正则扫描清理残留反模式：
  - `surfaceTint.withValues` / `surfaceTint.withOpacity`
  - `onSurface.withValues`（应改为 `onSurfaceVariant`）
  - 业务页直接 `import 'package:material_new_shapes/` 或 `import 'package:motor/`（必须为 0 命中）
  - 裸 `CircularProgressIndicator` / `LinearProgressIndicator`
- [ ] 多端与多状态回归验收（见第 9 节）。

---

## 9. 质量验收标准与静态检查清单

每个阶段合入前必须通过以下检查：

1. **静态分析与测试**
   - `flutter analyze` 0 error / 0 warning。
   - `flutter test` 全部既有测试与新增设计系统 Widget 测试通过。
2. **依赖边界检查**
   - 验证 `grep -rn "package:material_new_shapes\|package:motor" lib/page lib/component lib/widget` 输出为空（100% 隔离在 `lib/design/` 内）。
3. **五态视觉验收矩阵**
   - **浅色 Expressive**（自定义种子色）
   - **深色 Expressive**（验证所有文字与容器满足 WCAG AA ≥ 4.5:1 对比度）
   - **Android 12+ 系统壁纸动态取色**（切换壁纸后整 app 主题色同步更新）
   - **Android 墨水屏模式（`isEInkMode = true`）**（零动画、零水波纹、高对比描边、无变形加载器）
   - **响应式窗口缩放**（窄屏 <600dp / 中屏 600~840dp / 桌面宽屏 ≥840dp，无溢出、NavigationBar ↔ NavigationRail 正常切换）
4. **阅读器画布零回归**
   - 确认阅读器正文排版、Shader 翻页（滑动/覆盖/仿真）、自定义背景图与字体设置未受 M3E 外壳改造影响。

---

## 10. 官方支持上线后的迁移操作手册

未来 Flutter 官方在 SDK（或解耦后的官方 `material` 包）中陆续落地 Material 3 Expressive 能力时，按以下**按需、逐个替换**的步骤即可无缝迁移，**业务页面（`lib/page/**`）无需任何改动**：

| 官方上线的新能力 | 迁移操作（仅修改 `lib/design/`） | 预计改动文件数 | 业务页面改动 |
| :--- | :--- | :--- | :--- |
| 官方推出原生 `MotionScheme` / `ThemeData.motionScheme` | 修改 `lib/design/foundation/m3e_motion.dart`，将内部弹簧驱动改为转发官方 `MotionScheme`；从 `pubspec.yaml` 移除 `motor` | 2 个文件 | **0 处** |
| 官方推出原生 35 种 Material Shapes | 修改 `lib/design/foundation/m3e_shapes.dart` 与 `m3e_loading_indicator.dart`，改用官方 Shape 类；从 `pubspec.yaml` 移除 `material_new_shapes` | 2 个文件 | **0 处** |
| 官方推出原生 `FloatingToolbar` | 修改 `lib/design/widgets/m3e_floating_toolbar.dart`，内部 `build` 直接返回官方 `FloatingToolbar` | 1 个文件 | **0 处** |
| 官方推出原生 `LoadingIndicator` / `WavyProgressIndicator` | 分别修改 `m3e_loading_indicator.dart` / `m3e_wavy_progress_indicator.dart` 内部实现（保留 `isEInkMode` 降级判断） | 1~2 个文件 | **0 处** |
| 官方推出原生 `FabMenu` / `SplitButton` / `ButtonGroup` | 修改 `lib/design/widgets/` 下对应 1 个门面文件，将参数透传给官方组件 | 各 1 个文件 | **0 处** |
| 官方原生 `ThemeData` 内置 Emphasized `TextTheme` | 修改 `lib/design/foundation/m3e_typography.dart`，将各 getter 指向官方 `textTheme` 对应字段 | 1 个文件 | **0 处** |
| 官方升级原生 `NavigationBar` / `SearchBar` / `CarouselView` / `Dialog` / `BottomSheet` | **升级 Flutter SDK 即可自动生效**，必要时微调 `AppThemeFactory` 默认参数 | 0~1 个文件 | **0 处** |
