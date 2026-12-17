# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## 项目概述

元夕（wick）是一个 Flutter 多平台小说阅读应用，支持通过自定义 XPath/JSONPath 规则解析网页内容。支持 Android、iOS、macOS、Linux、Windows。

## 常用命令

区分两种情况：仓库根是 Dart workspace 根（虚拟包 `_`）；Flutter 应用位于 `packages/wick`。涉及 Flutter 工具链的命令需进入 `packages/wick` 执行。

```bash
# 运行应用
(cd packages/wick && flutter run)

# 构建
(cd packages/wick && flutter build apk)          # Android APK
(cd packages/wick && flutter build appbundle)    # Android AppBundle
(cd packages/wick && flutter build ipa)          # iOS
(cd packages/wick && flutter build macos)        # macOS
(cd packages/wick && flutter build windows)      # Windows

# 代码生成（路由等）
(cd packages/wick && dart run build_runner build)
(cd packages/wick && dart run build_runner build --delete-conflicting-outputs)  # 有冲突时使用

# 静态分析
flutter analyze

# 运行测试（应用与各子包分别运行）
(cd packages/wick && flutter test)             # 应用层测试
(cd packages/wick_engine && flutter test)          # Legado 引擎测试
(cd packages/wick_source && flutter test)    # 本地服务器测试
(cd packages/wick_ai && flutter test)              # AI 包测试
(cd packages/wick_lint && dart test)        # 设计 lint 规则测试

# 设计规范静态检查（注意：flutter analyze 不会等待 analyzer plugin 结果，
# 设计规则请用 dart analyze 查看）
dart analyze

# 获取依赖
flutter pub get
```

## Workspace 拆包

项目使用 Dart pub workspace：根 `pubspec.yaml` 是虚拟包 `_`，只声明 `workspace` 成员；所有真实包（包括 Flutter 应用）都在 `packages/` 下并通过 `pubspec.yaml` 的 `resolution: workspace` 接入。

| 包 | 路径 | 职责 |
|---|---|---|
| `wick` | `packages/wick` | Flutter 应用主体（页面、组件、数据库、路由、平台工程与资源）；GitHub 仓库根仍保留 workspace 配置与文档 |
| `wick_engine` | `packages/wick_engine` | Legado（阅读3）文本书源执行引擎、规则解析、QuickJS 运行时；模型见 `lib/legado/model/`（`Source`/`Book`/`LegadoChapter`/`ExploreResult`/`DebugResultEntity`）。因 `quickjs_engine` 依赖 Flutter，包本身声明了 `flutter` 依赖，测试用 `flutter test` |
| `wick_source` | `packages/wick_source` | 基于 shelf 的本地书源 HTTP 服务与静态站点路由；通过 `SourceRepository` 接口与宿主持久化解耦，应用侧实现见 `packages/wick/lib/page/local_server_page/source_repository_impl.dart` |
| `wick_ai` | `packages/wick_ai` | OpenAI 兼容 Chat Completions 封装（`WickAi`），应用侧在 `packages/wick/lib/page/home/profile_view/profile_view_model.dart` 读取 `SharedPreferenceUtil` 配置 |
| `wick_lint` | `packages/wick_lint` | 独立于 workspace 的 analyzer plugin（依赖 `analysis_server_plugin` + `analyzer 13.x`，避免与根 `analyzer 6.x` 冲突），在根 `analysis_options.yaml` 的 `plugins:` 启用，按 `DESIGN.md §10.2` 约束 `packages/wick/lib/page|component|widget` |

应用层兼容：`lib/schema/book.dart`、`lib/schema/source.dart`、`lib/model/source_entity.dart`、`lib/model/explore.dart`、`lib/model/debug.dart` 重新导出引擎模型；应用自有适配代码保留在 `lib/legado/`（均在 `packages/wick/` 下）（`flow/legado_entity_mapper.dart`、`flow/legado_source_events.dart`、`ui/legado_ui_bridge.dart`、`webview/*`）。

设计 lint 存量处理：当前业务代码已无存量违规，禁止新增 `// ignore: wick_lint/<rule>` 标注。规则：`design_import_boundary`、`design_no_alpha_color`、`design_no_box_shadow`、`design_no_raw_divider`、`design_no_raw_gesture_detector`、`design_no_raw_progress_indicator`、`design_no_raw_text_style`、`design_no_surface_tint`、`design_no_hardcoded_color`、`design_motion_token_only`、`design_no_inline_eink_branch`、`design_no_raw_empty_state`、`design_no_legacy_bottom_bar`、`design_no_shrink_tap_target`、`design_icon_button_needs_label`、`design_nav_labels_visible`、`design_snackbar_floating`、`design_sheet_drag_handle`、`design_appbar_no_scrolled_under_elevation`、`design_radius_scale_only`、`design_spacing_scale_only`、`design_icon_source_and_size`、`design_layer_isolation`、`design_theme_factory_only`、`design_tokens_via_theme_extension`。

## 架构

### 分层结构

```
packages/wick/lib/
├── main.dart              # 入口：初始化 DI → 初始化数据库 → 运行应用
├── di.dart                # GetIt 依赖注入配置（所有 ViewModel 注册）
├── router/                # auto_route 路由（router.gr.dart 自动生成，勿手动编辑）
├── model/                 # 纯数据实体（*_entity.dart）
├── schema/                # 数据库持久化 schema
├── database/              # 数据访问层
│   ├── service.dart       # DatabaseService 单例，管理初始化和迁移
│   ├── migration/         # 增量迁移脚本
│   └── *_service.dart     # 各功能的 CRUD 服务
├── view_model/            # 全局 ViewModel（GetIt 单例）
├── page/                  # 按功能组织的页面模块
│   └── feature_name/
│       ├── feature_page.dart
│       └── feature_view_model.dart
├── component/             # 可复用 UI 组件
├── service/               # 业务服务（如 API 客户端）
└── util/                  # 工具函数（解析器、缓存、扩展等）
```

### 状态管理：GetIt + Signals

- **GetIt** 管理依赖注入，所有注册在 `lib/di.dart`
- **Signals** (`signal()`, `computed()`) 管理响应式状态
- 页面中使用 `Watch` widget 监听 signal 变化并重建 UI
- 全局 ViewModel（如 `AppBooksViewModel`、`AppThemeViewModel`）注册为 `LazySingleton`
- 页面级 ViewModel 注册为 `Factory`（每次获取新实例）或 `CachedFactory`

### 路由：auto_route

- 路由定义在 `lib/router/router.dart`，页面使用 `@RoutePage()` 注解
- `router.gr.dart` 由 build_runner 自动生成
- 新增页面后需运行 `dart run build_runner build`

### 数据库：SQLite + Laconic ORM

- `DatabaseService`（`lib/database/service.dart`）管理数据库生命周期
- 使用 `SqliteDriver` 显式初始化
- 迁移脚本在 `lib/database/migration/`，通过迁移表管理版本
- Schema 定义在 `lib/schema/`，数据操作在各 `*_service.dart`

### 核心解析引擎

- `lib/util/parser.dart` — 使用 Isolate 后台执行网页解析
- 支持 XPath（`xpath_selector`）和 JSONPath（`json_path`）
- `lib/util/html_parser_plus.dart` — HTML 解析增强
- `lib/util/cache_network.dart` — 网络请求缓存

### 页面模块约定

每个功能模块在 `lib/page/` 下有独立目录，包含：
- `*_page.dart` — UI 页面（StatefulWidget/StatelessWidget）
- `*_view_model.dart` — 页面 ViewModel（包含 signal 状态和业务逻辑）

### 关键依赖

| 库 | 用途 |
|---|---|
| signals | 响应式状态管理 |
| get_it | 依赖注入 |
| auto_route | 声明式路由 |
| laconic / laconic_sqlite | SQLite ORM |
| dio | HTTP 客户端 |
| xpath_selector / json_path | 网页内容解析 |
| cached_network_image | 图片缓存加载 |

## 注意事项

- `router.gr.dart` 是自动生成文件，不要手动修改
- 应用支持电子墨水屏模式（E-Ink），涉及禁用动画和涟漪效果的特殊处理
- 使用 Material 3 设计规范
