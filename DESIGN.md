# 元夕（wick）设计规范手册（DESIGN.md）

> **设计体系基准**：Material 3 Expressive（M3E）  
> **适用平台**：Android / iOS / macOS / Linux / Windows（含 Android 电子墨水屏模式）  
> **文档定位**：本文件是「元夕」全项目的**唯一视觉与交互设计真理源（Single Source of Truth）**。所有新功能开发、旧页面改造与代码评审均须遵守本规范；工程落地与未来官方迁移步骤见 [MATERIAL_3_EXPRESSIVE_PLAN.md](./MATERIAL_3_EXPRESSIVE_PLAN.md)。

---

## 1. 设计哲学与品牌调性

> **「凤箫声动，玉壶光转，一夜鱼龙舞。」**

元夕是一款专注长篇沉浸阅读的多平台工具型阅读器。本设计系统在 **Material 3 Expressive** 的情感表达力与阅读工具所需的专注克制之间，确立了 **「静默画布，灵动外壳（Quiet Canvas, Expressive Chrome）」** 的核心哲学：

1. **双画布严格隔离**
   - **App 外壳（Chrome）**：书架、发现、搜索、书籍详情、阅读器呼出浮层、设置与书源管理等界面，**100% 遵循 Material 3 Expressive**——通过鲜活色彩、强调排版、圆润几何、弹簧物理动效让高频浏览与操作轻快愉悦。
   - **阅读正文画布（Reading Canvas）**：由 `AppThemeViewModel` 独立管理（背景色、纸张纹理、字号、行距、页边距与 Shader 翻页），**不受 App M3E 主题干扰**，确保阅读过程绝对沉浸与护眼。
2. **内容即主角**
   - 书籍封面、书名与阅读进度是视觉焦点；UI 容器仅用柔和的 Surface 色阶与大圆角自然分组，绝不用厚重阴影或高饱和边框抢夺封面注意力。
3. **物理可感，但绝不喧宾夺主**
   - 所有界面位移与按压回弹均基于 **Spring 物理模型**（可随时打断、无生硬起止）；同时为偏好沉静的用户提供 `Standard` 动效方案，为墨水屏设备提供**零动画高对比度降级**。
4. **原生优先，五端一致**
   - 遵循 M3 Window Size Classes，一套设计语言自然适配手机单手操作、平板双栏阅读与桌面端键鼠交互。

---

## 2. 色彩系统（Color System）

### 2.1 品牌默认色与内置调色盘

默认种子色延续元夕经典青蓝色（**元夕青 `#63BBD0`**），默认采用 `DynamicSchemeVariant.expressive` 生成完整色板；在 Android 12+ 设备上默认优先跟随系统壁纸动态取色（`dynamic_color`），用户可随时在「外观与主题」中切换为以下 8 套阅读向预设色盘或自定义色：

| 色盘名称 | Seed Hex | 情感意象 | 推荐搭配 `DynamicSchemeVariant` |
| :--- | :--- | :--- | :--- |
| **元夕青（默认）** | `#63BBD0` | 玉壶清光、通透轻盈 | `expressive` |
| **竹影绿** | `#4A8B6F` | 护眼清雅、自然书卷 | `expressive` |
| **松烟墨** | `#54606E` | 沉稳理智、极简专注 | `tonalSpot` |
| **琥珀茶** | `#B87333` | 温润纸页、暖灯夜读 | `expressive` |
| **丹砂红** | `#C85A48` | 热烈明快、朱印点睛 | `vibrant` |
| **藕荷紫** | `#8E6FA8` | 优雅舒缓、夜色微光 | `expressive` |
| **霁青蓝** | `#3B6EA5` | 深邃清朗、经典耐看 | `tonalSpot` |
| **杏仁金** | `#A68A3E` | 古籍泛黄、温厚典雅 | `expressive` |

### 2.2 局部封面动态取色（Cover-Driven Dynamic Color）

- **适用页面**：书籍详情页（`InformationPage` / `CloudReaderBookInfoPage`）。
- **规则**：从书籍封面提取主色生成局部 `ColorScheme`（保持当前明暗模式与 `expressive` 风格），包裹详情页局部 `Theme`，让每一本书拥有独特的沉浸氛围；封面加载失败或处于墨水屏模式时自动回退全局主题色。

### 2.3 Surface 5 级层级映射（严禁使用 `surfaceTint` 叠色与手写阴影）

Material 3 Expressive 通过 **纯色明度阶梯** 区分层级，而非阴影叠加：

| ColorScheme 角色 | 层级语义 | 元夕具体应用场景 |
| :--- | :--- | :--- |
| `surface` | 基准画布 | 普通页面底色、顶部 AppBar 初始态 |
| `surfaceContainerLowest` | 最低凹陷面 | 桌面端侧边内容区底色、分组列表所在页面的对比底色（深色模式下为最深背景） |
| `surfaceContainerLow` | 轻度抬升面 | **Segmented List 分组项默认底色**、发现页榜单大卡片、常规内容卡片 |
| `surfaceContainer` | 标准容器面 | `NavigationBar` / `NavigationRail`、滚动后 AppBar、下拉菜单（`MenuAnchor`）、标准 `FloatingToolbar` |
| `surfaceContainerHigh` | 强调浮层面 | `SearchBar` 输入底色、书籍操作 `ModalBottomSheet`、确认弹窗（`AlertDialog`）、二级卡片 |
| `surfaceContainerHighest` | 最高交互面 | `Filled TextField` 底色、进度条未激活轨道、Switch 轨道、封面占位底色 |

### 2.4 内容与语义色彩映射（严禁 `.withValues(alpha: ...)` 造副标题灰）

| 场景 | 必须使用的 ColorScheme 角色 | 禁止写法 |
| :--- | :--- | :--- |
| 主标题、正文、核心图标 | `onSurface` | `Colors.black` / `Colors.white` |
| 副标题、作者名、更新时间、未缓存章节 | `onSurfaceVariant` | `onSurface.withValues(alpha: 0.5)` |
| 极弱辅助信息、占位提示 | `outline` | `onSurface.withValues(alpha: 0.25)` |
| 细分隔线、封面微描边、按钮描边 | `outlineVariant` | `Colors.grey` |
| 主行动点（立即阅读、确认保存、主 FAB） | `primary` / `onPrimary` | 硬编码主色 |
| 次级强调（加入书架、筛选选中、导航胶囊、当前章节高亮） | `secondaryContainer` / `onSecondaryContainer` | `primary.withValues(alpha: 0.1)` |
| 创意/情感点缀（发现页特色徽章、Vibrant 浮动工具栏） | `tertiaryContainer` / `onTertiaryContainer` | 随意自定义彩色 |
| 危险与破坏性操作（移出书架、清空缓存、删除书源） | `error` / `errorContainer` / `onErrorContainer` | `Colors.red` |

### 2.5 对比度底线

- 常规正文与标签（`< 18sp`）：前景与背景对比度 **≥ 4.5 : 1**（WCAG AA）。
- 大字标题（`≥ 18sp` 粗体或 `≥ 24sp`）与关键图标：对比度 **≥ 3.0 : 1**。
- 封面图上叠加白色文字时，必须叠加渐变暗幕（Scrim：`Colors.black` `0% → 65%`）保证文字可读性。

---

## 3. 排版系统（Typography System）

采用 M3 Expressive **30 级排版体系（15 Baseline + 15 Emphasized）**。中文环境下重点通过**字重对比（w400 / w500 / w600 / w700）**与**舒适行高（1.35 ~ 1.55）**建立清晰阅读节奏，**严禁在业务页面手写裸 `TextStyle(fontSize: ...)`**。

### 3.1 核心排版标尺与元夕映射表

| 角色（Baseline / Emphasized） | 字号 | 行高 | Baseline 字重 | Emphasized 字重 | 元夕典型场景 |
| :--- | :---: | :---: | :---: | :---: | :--- |
| `displaySmall` / `Emphasized` | 36 | 44 (1.22) | w400 | **w700** | 数据统计大数字（如分析书架总阅读字数/册数） |
| `headlineLarge` / `Emphasized` | 32 | 40 (1.25) | w400 | **w700** | 预留：页面内超大内容标题（不使用 Medium / Large AppBar） |
| `headlineMedium` / `Emphasized` | 28 | 36 (1.28) | w400 | **w700** | 预留：页面内大型内容展示标题（非 AppBar） |
| `headlineSmall` / `Emphasized` | 24 | 32 (1.33) | w400 | **w700** | 书籍详情页大书名、关于页品牌卡片标题、弹窗主标题、空状态主标题 |
| `titleLarge` / `Emphasized` | 22 | 28 (1.27) | w400 | **w600** | 底部弹窗标题、阅读器菜单分组标题（AppBar 标题见 §3.2 组件 token） |
| `titleMedium` / `Emphasized` | 16 | 24 (1.50) | w500 | **w600** | 书架列表书名、Segmented List 列表项标题、卡片标题、发现页 / 云书海榜单分区标题 |
| `titleSmall` / `Emphasized` | 14 | 20 (1.43) | w500 | **w600** | 书架网格书名（最多 2 行）、弹窗副标题、小节眉标 |
| `bodyLarge` / `Emphasized` | 16 | 24 (1.50) | w400 | **w500** | 书籍简介正文、弹窗说明文案、输入框内容 |
| `bodyMedium` / `Emphasized` | 14 | 20 (1.43) | w400 | **w500** | 发现页简介摘要、目录章节名、设置项副标题 |
| `bodySmall` / `Emphasized` | 12 | 16 (1.33) | w400 | **w500** | 作者/分类/字数元信息、更新时间、未读章数 |
| `labelLarge` / `Emphasized` | 14 | 20 (1.43) | w500 | **w600** | 按钮文案、分组眉标（Section Header）、Chip 文案 |
| `labelMedium` / `Emphasized` | 12 | 16 (1.33) | w500 | **w600** | 导航栏标签、底部弹窗动作名、状态胶囊 |
| `labelSmall` / `Emphasized` | 11 | 16 (1.45) | w500 | **w600** | 角标数字（Badge）、版本号、极简标签 |

### 3.2 排版使用约定

- **AppBar 标题组件 token**：所有 `AppBar` / `SliverAppBar` 标题统一使用主题 `appBarTheme.titleTextStyle`（`titleLargeEmphasized` 收紧为 **20sp / 行高 28 / w600**，`onSurface`）。中文方块字字面率高于拉丁字母，22sp 基线在中文界面下偏大；统一收紧到 20sp 后，层级关系为 **AppBar 标题（20 / w600）> 页内分区标题（`titleMediumEmphasized` 16 / w600）**，内容 Hero 大标题（`headlineSmallEmphasized` 24 / w700）仅用于不与顶栏标题重复的场景。
- **数字对齐**：章节数、缓存进度、字数、版本号等动态数字统一启用 `fontFeatures: [FontFeature.tabularFigures()]`，防止数字跳动抖动布局。
- **省略与截断**：列表书名限 1 行，网格书名限 2 行，简介摘要限 2~3 行，一律配 `TextOverflow.ellipsis`；使用 `StrutStyle` 仅限等高网格严格对齐场景。

---

## 4. 形状与形变系统（Shape & Morphing System）

### 4.1 8 级圆角标尺（Shape Scale）

| Token | 圆角值 | 元夕标准应用场景 |
| :--- | :---: | :--- |
| `none` | `0dp` | 全屏阅读器画布、全宽分隔条 |
| `extraSmall` | `4dp` | **Segmented List 组内相邻贴合边圆角**、小标签 |
| `small` | `8dp` | 小号书籍封面（宽 ≤ 48dp）、Chip、轻量工具提示 |
| `medium` | `12dp` | **标准书籍封面**（书架/发现/详情）、中等按钮按压形变态、输入框基础圆角 |
| `large` | `16dp` | 弹出菜单（Menu）、SnackBar、阅读主题卡片、中号 FAB、Segmented List 选中形变态 |
| `largeIncreased` | `20dp` | **Segmented List 分组外轮廓圆角（首项顶/末项底/单项四角）**、标准内容卡片 |
| `extraLarge` | `28dp` | **ModalBottomSheet 顶圆角**、AlertDialog、发现页大榜单容器、Hero Carousel 卡片 |
| `full` | `9999dp`（药丸/正圆） | 默认按钮、SearchBar、Floating Toolbar、导航胶囊指示器、开关、胶囊标签 |

### 4.2 交互态圆角形变规则（Shape Morphing）

形变是 Material 3 Expressive 区别于经典 M3 最直观的触感特征：

| 组件 | 静息态形状 | 按压态（Pressed） | 选中态（Selected / Checked） | 动效 Token |
| :--- | :--- | :--- | :--- | :--- |
| **主/次按钮（Filled / Tonal）** | `full`（药丸） | `medium (12dp)` | — | `fastSpatial` |
| **可切换按钮（Toggle Button）** | `full`（药丸） | `small (8dp)` | `medium (12dp)`（圆角矩形） | `fastSpatial` |
| **Connected Button Group 子项** | 外侧 `full`，内侧 `small (8dp)` | 对应项收窄至 `extraSmall (4dp)` | 选中项变为 `full`（药丸） | `fastSpatial` |
| **Segmented List 列表项** | 首项上 20/下 4，中项 4，末项上 4/下 20 | 四角微收或状态层扩散 | 选中项四角平滑变为 `large (16dp)` + `secondaryContainer` | `defaultSpatial` |
| **FAB Menu 主按钮** | `large (16dp)` 圆角方形 | `medium (12dp)` | 展开时形变为 `full` 正圆 + 图标旋转为关闭叉号 | `defaultSpatial` |

### 4.3 35 种表达性形状（Expressive Shapes）克制使用指南

通过 `material_new_shapes` 提供的 35 种 M3E 几何/有机形状（如 `Cookie7Sided`、`SoftBurst`、`Clover4Leaf`、`Sunny`、`Scallop`、`Gem`、`Pill` 等），**仅允许在以下 4 个情感触点使用**，保持整体克制：

- **允许使用（Do）**：
  1. **加载变形指示器（`M3ELoadingIndicator`）**：在 6~7 种柔和多边形间连续循环形变与旋转。
  2. **书源头像（`M3EShapeAvatar`）**：启用状态用 `SoftBurst` / `Cookie7Sided` + `primaryContainer`；禁用状态用 `Square` / `Rounded` + `surfaceContainerHighest`。
  3. **空状态与关于页徽标容器**：空书架/空搜索结果图标底托使用柔和有机形状（如 `Clover4Leaf` / `Sunny`）+ `secondaryContainer`。
  4. **选中徽章**：外观色盘选中、阅读器主题选中角标使用 `Cookie` / `Scallop` 形状。
- **严禁使用（Don't）**：书籍封面、文字阅读卡片、常规按钮、表单输入框、导航栏（上述区域一律采用标准圆角矩形/药丸，保证信息规整可读）。

---

## 5. 空间、栅格与五端响应式布局

### 5.1 基准间距标尺（4dp Grid）

| Token | 数值 | 用途 |
| :--- | :---: | :--- |
| `space2` | `2dp` | Segmented List 组内相邻列表项间隙、Connected Button Group 按钮间隙 |
| `space4` | `4dp` | 图标与紧凑文字间距、标签内部垂直间隙 |
| `space8` | `8dp` | 同组内关联元素间距（封面与标题、标题与副标题）、紧凑操作栏按钮间距 |
| `space12` | `12dp` | 卡片内部元素间隙、网格横向/纵向标准间距 |
| `space16` | `16dp` | **手机端页面左右安全边距**、常规卡片内边距、分组区块间距 |
| `space20` | `20dp` | 大卡片内边距、弹窗内边距 |
| `space24` | `24dp` | 平板/桌面端页面左右安全边距、大区块垂直间距 |
| `space32` | `32dp` | 空状态插图与文案间距、页底呼吸留白 |

### 5.2 M3 Window Size Classes 五端自适应规范

| 窗口断点 | 宽度范围 | 典型设备 | 顶层导航形式 | 页面左右边距 | 书架网格列数 | 内容最大宽度 |
| :--- | :---: | :--- | :--- | :---: | :---: | :---: |
| **Compact** | `< 600dp` | 手机竖屏 | 底部 `NavigationBar`（带标签） | `16dp` | `3` 列 | `100%` |
| **Medium** | `600dp ~ 839dp` | 折叠屏展开 / 小平板 / 手机横屏 | 左侧折叠态 `NavigationRail` | `24dp` | `5` 列 | 列表/表单居中限宽 `720dp` |
| **Expanded** | `≥ 840dp` | 平板横屏 / macOS / Windows / Linux | 左侧展开态 `NavigationRail`（带图标+标签） | `24dp` | `6 ~ 8` 列（自适应每列约 `116dp`） | 列表/设置居中限宽 `840dp` |

> **桌面端交互补充**：macOS / Windows / Linux 端所有可点击控件必须有清晰的 `hoverColor` 状态层与键盘 `FocusRing`（2dp `secondary` 外框），禁止仅有触摸长按才能触发的功能（长按菜单在桌面端同时支持右键菜单或悬停显示更多图标）。

---

## 6. 动效与物理系统（Motion & Spring Physics）

### 6.1 弹簧物理参数表

全面摒弃生硬的固定时长 + `Curves.linear`，所有核心交互均使用 M3E Spring 参数（由 `lib/design/foundation/m3e_motion.dart` 统一提供）：

| Token | Expressive（默认） | Standard（稳重） | E-Ink 模式 | 典型场景 |
| :--- | :--- | :--- | :---: | :--- |
| `fastSpatial` | `damping: 0.60, stiffness: 800` | `damping: 0.90, stiffness: 1400` | 瞬时无动画 | 按钮按压形变、Toggle 切换、图标旋转、Chip 选中 |
| `defaultSpatial` | `damping: 0.80, stiffness: 380` | `damping: 0.90, stiffness: 700` | 瞬时无动画 | Floating Toolbar 进出场、FAB Menu 展开、导航胶囊移动、简介展开 |
| `slowSpatial` | `damping: 0.80, stiffness: 200` | `damping: 0.90, stiffness: 300` | 瞬时无动画 | ModalBottomSheet 弹入、大型面板展开 |
| `fastEffects` | `damping: 1.00, stiffness: 3800` | `damping: 1.00, stiffness: 3800` | 瞬时无动画 | Hover/Pressed 状态层透明度、颜色切换 |
| `defaultEffects` | `damping: 1.00, stiffness: 1600` | `damping: 1.00, stiffness: 1600` | 瞬时无动画 | 浮层遮罩（Scrim）淡入淡出、内容交叉渐隐 |
| `slowEffects` | `damping: 1.00, stiffness: 800` | `damping: 1.00, stiffness: 800` | 瞬时无动画 | 封面动态主题色过渡、明暗模式切换 |

### 6.2 状态层透明度（State Layers）

| 交互状态 | 状态层叠加透明度 |
| :--- | :---: |
| Hover（悬停） | `8%` |
| Focus（聚焦） | `10%` |
| Pressed（按压） | `10%` |
| Dragged（拖拽） | `16%` |

### 6.3 触觉反馈分级（Haptics — 移动端）

| 操作级别 | 触觉调用 | 适用场景 |
| :--- | :--- | :--- |
| 轻度确认 | `HapticFeedback.selectionClick()` | 导航切换、Button Group 切换、Switch 开关、调节 Slider 刻度 |
| 中度触发 | `HapticFeedback.lightImpact()` | 展开 FAB Menu、加入/移出书架切换、收藏 |
| 重度强调 | `HapticFeedback.mediumImpact()` | 书籍长按呼出操作 Sheet、进入开发者模式彩蛋、确认危险删除 |

---

## 7. 核心组件设计规范（Component Specifications）

### 7.1 顶层导航（`NavigationBar` / `NavigationRail`）
- **标签必须可见**：禁止 `alwaysHide`，底部导航高度 `68dp`（Compact），采用药丸指示器（宽 `64dp` × 高 `32dp`，`secondaryContainer`）。
- **选中态强化**：选中时图标与标签切为 `onSecondaryContainer` + `labelMediumEmphasized`，未选中为 `onSurfaceVariant` + `labelMedium`。
- **3 大核心目的地**：书架、发现、我的（图标在选中态尽量使用实心/强调样式或微放大弹簧动效 `1.0 → 1.08 → 1.0`）。

### 7.2 顶栏与搜索（`AppBar` / `SearchBar`）
- **一级页面（书架、发现、我的）**：采用固定标准 `AppBar` 左对齐标题，不使用随滚动折叠的大标题头。
- **二级页面（设置、书源、目录、换源等）**：标准 `AppBar`，`scrolledUnderElevation: 0`，滚动后底色平滑过渡至 `surfaceContainer`。
- **标题字号层级**：所有页面 `AppBar` 标题统一由主题 `appBarTitle` token 控制（20sp / w600，见 §3.2），不因页面级别变化；页内分区标题（如发现页 / 云书海榜单分区）使用 `titleMediumEmphasized`（16sp / w600），**不得**复用 AppBar 标题字号。书籍详情页等带 Hero 大标题的页面，Hero 书名（`headlineSmallEmphasized`）与顶栏书名互斥出现：Hero 书名滚出视口后顶栏才渐显书名，避免同屏重复。
- **搜索页**：采用标准胶囊 `SearchBar`（高 `56dp`，`surfaceContainerHigh`，`full` 圆角）；搜索进行中紧贴搜索栏底部展示 `M3EWavyProgressIndicator`（波浪进度线）。

### 7.3 分组圆角列表（`M3ESegmentedList`）
全项目设置页、我的页、书源页、详情页功能区、弹窗单选列表的**统一容器范式**：
- **解剖结构**：
  - 可选眉标：`Padding(left: 16, bottom: 8)` + `labelLargeEmphasized` + `colorScheme.primary`
  - 项间缝隙：`2dp` 透明间距（**禁用 `Divider`**）
  - 单项高度：单行 `≥ 56dp`，双行 `≥ 72dp`，内边距 `horizontal: 16, vertical: 12`
  - 圆角规则：首项 `top: 20, bottom: 4`；中项 `all: 4`；末项 `top: 4, bottom: 20`；唯一项 `all: 20`
  - 交互反馈：内置 `M3EInkWell` 前景状态层（pressed 10% / focus 10% / hover 8%，圆角随形变同步），水波纹默认关闭、仅强调场景按需开启。

### 7.4 按钮体系、按钮组与 FAB Menu
- **层级分配（同一视觉区域最多 1 个 `FilledButton` 主按钮）**：
  - 高强调主操作：`FilledButton`（如「立即阅读」「保存书源」「确认」）
  - 中强调常用操作：`FilledButton.tonal`（如「加入书架」「重试」「更多」）
  - 次要辅助操作：`OutlinedButton`（如「导出」「取消修改」）
  - 低强调文字操作：`TextButton`（如弹窗「取消」）
- **Connected Button Group（`M3EButtonGroup`）**：用于互斥视图切换（如书架「列表 / 网格」、外观「跟随系统 / 浅色 / 深色」、缓存章数「50 / 100 / 全部」），选中项圆角弹性形变为 `full`。
- **Split Button（`M3ESplitButton`）**：用于“默认高频动作 + 下拉展开变体动作”场景（如发现页排序/筛选、阅读器快捷缓存）。
- **FAB Menu（`M3EFabMenu`）**：专用于书源管理等包含 **2 ~ 6 个同级创建/导入动作** 的页面。展开时显示半透明 Scrim 遮罩，动作项以 `secondaryContainer` 药丸按钮逐项错峰弹簧弹出；主 FAB 形变为正圆关闭按钮。**禁止同时与 Floating Toolbar 或底部操作栏并存**。

### 7.5 阅读器浮动工具栏（`M3EFloatingToolbar`）
元夕最具代表性的 M3E 组件，替代旧式 `BottomAppBar + endContained FAB`：
- **布局结构**：
  - 距底部安全区上浮 `16dp`，水平居中（或搭配右侧独立 FAB 整体居中，两者间距 `8dp`）。
  - 工具栏容器：胶囊形状（`full` 圆角），高度 `64dp`，内边距 `horizontal: 8`，容纳 `slot2 ~ slot5` 共 4 个 `48×48dp` 触控区图标按钮。
  - 独立 FAB（`slot6`）：`56×56dp`，`large (16dp)` 圆角，使用 `primaryContainer / onPrimaryContainer`（或 Vibrant 方案下 `tertiaryContainer`）。
- **配色方案**：
  - **Standard（默认）**：工具栏底色 `surfaceContainerHigh`，图标 `onSurfaceVariant`（激活态如夜间模式开启时切为 `secondaryContainer` 圆形胶囊）。
  - **Vibrant（高表现力可选）**：工具栏底色 `primaryContainer`，图标 `onPrimaryContainer`。
- **进出场动画**：呼出浮层时，顶栏从上方、Floating Toolbar 与 FAB 从下方沿 Y 轴带微弹跳（`defaultSpatial`）滑入，背景淡入轻遮罩；关闭时快速回弹退出。
- **顶部使用标准 Small App Bar（`AppBar`）**：按 M3 Expressive 组件规范，`App Bar` 与 `Toolbar` 是两类独立组件，没有所谓 Floating App Bar。阅读器浮层顶部使用 `toolbarHeight: 64`、`scrolledUnderElevation: 0` 的标准 `AppBar`：书名使用统一 `appBarTitle` 样式（20sp / w600，见 §3.2）左对齐单行省略，`slot0 ~ slot1` 作为 `48×48dp` 图标按钮放在 `actions` 中；**禁止**把标题与顶部操作拆成独立胶囊。
- **编辑页镜像一致**：`ReaderLayoutPage`（功能布局编辑页）必须渲染完全相同的 `AppBar + M3EFloatingToolbar + 独立 FAB` 结构，做到所见即所得。

### 7.6 书籍展示形态（Cover / List / Grid / Carousel）
- **封面组件（`BookCover`）**：
  - 标准宽高比：`3 : 4`
  - 圆角：小尺寸（宽 ≤ 48dp）用 `small (8dp)`，常规尺寸用 `medium (12dp)`
- **发现页轮播（Hero Carousel）**：使用原生 `CarouselView.weighted`，主卡片占宽约 `75%`、相邻预露卡片占宽约 `25%`，圆角 `extraLarge (28dp)`，底部轻暗幕展示书名与分类。

### 7.7 加载与进度反馈
- **不确定等待加载（`M3ELoadingIndicator`）**：使用 M3E 多边形连续形变动画（`primary` 色图形 + 可选 `secondaryContainer` 圆形底座），尺寸 `36dp`（内联）/ `48dp`（页面级）。
- **任务进度条（`M3EWavyProgressIndicator`）**：用于书籍搜索中、云书架同步中、章节批量缓存、书源批量校验；采用 M3E 波浪激活轨道 + 圆头止点，静止或完成时平滑拉直。

### 7.8 弹窗、底部表单与轻提示
- **ModalBottomSheet**：默认开启顶部 `DragHandle`（`32×4dp`，`onSurfaceVariant` 40%），顶部圆角 `28dp`，背景 `surfaceContainerLow`，遵循底部安全区留白。
- **AlertDialog**：圆角 `28dp`，背景 `surfaceContainerHigh`，可选顶部居中语义图标，标题用 `headlineSmallEmphasized`，正文用 `bodyMedium`，按钮组严格区分主次（主按钮用 `FilledButton` / 危险操作用 `error` 色 `FilledButton`，取消用 `TextButton`）。
- **SnackBar**：一律 `SnackBarBehavior.floating`，圆角 `16dp`，底部自动避让 `NavigationBar` 与 `FloatingToolbar`，采用 `inverseSurface / onInverseSurface`。

### 7.9 空状态与错误态（`M3EEmptyState`）
严禁再使用光秃秃的一行 `Center(child: Text('空空如也'))`。统一结构：
1. `72×72dp` 表达性形状底托（`secondaryContainer`）+ `32dp` 语义图标（`onSecondaryContainer`）
2. `16dp` 间距 + 主文案（`titleMediumEmphasized`，如「书架空空如也」）
3. `4dp` 间距 + 引导副文案（`bodyMedium` + `onSurfaceVariant`，如「去发现页逛逛，或搜索喜欢的作品」）
4. `20dp` 间距 + 可选行动按钮（`FilledButton.tonal`，如「去搜索」/「重新加载」）

---

## 8. 电子墨水屏（E-Ink）专属降级规范

当 `isEInkMode == true` 时，设计系统自动进入**墨水屏无残影模式**，任何页面无需写零散的 `if (isEInk)` 样式分支：

| 维度 | 标准 M3E 表现 | E-Ink 自动降级表现 |
| :--- | :--- | :--- |
| **色彩方案** | `expressive` 动态色板 | `DynamicSchemeVariant.monochrome` + `contrastLevel: 1.0`（纯黑白高对比） |
| **动效与翻页** | Spatial / Effects 弹簧物理动画 | 全局 `duration = Duration.zero`，禁用所有页面过渡、形变、旋转与波浪动画 |
| **点击反馈** | InkRipple / 状态层渐变 | `NoSplash.splashFactory`，无灰阶水波纹残留 |
| **容器区分** | 浅灰 `surfaceContainerLow` 色差 | 改用 `surface` 底色 + `1dp outline` 清晰实线边框区分卡片与分组边界 |
| **加载与进度** | 多边形形变加载器 + 波浪进度条 | 自动回退静态文案（`加载中...`）与实线矩形进度条 |

---

## 9. 图标规范（Iconography）

- **主图标库**：继续统一使用项目既有的 `HugeIcons`（圆角线性风格与 M3E 柔和几何高度契合）。
- **标准尺寸阶梯**：
  - 常规导航/操作栏/列表图标：`24dp`
  - 紧凑按钮/Chip/表单前缀图标：`18 ~ 20dp`
  - 辅助箭头/元信息小图标：`14 ~ 16dp`
  - 空状态/弹窗头图图标：`28 ~ 32dp`
- **选中态识别**：当 `HugeIcons` 某图标无对应实心版本时，统一通过**容器填充色切换（如 `secondaryContainer` 药丸/圆形背景）+ 图标色切换（`onSurfaceVariant → onSecondaryContainer`）**提供明确视觉区分。

---

## 10. 无障碍与设计走查红线（Do's & Don'ts）

### 10.1 无障碍硬性指标
- **触控热区**：所有独立可点击图标、按钮与滑块热区 **≥ `48×48dp`**（避免使用 `tapTargetSize: shrinkWrap` 压缩高频按钮至小于 `44dp`）。
- **字体缩放**：支持系统文字缩放至 `1.5x ~ 2.0x` 不发生 `RenderFlex overflow`；按钮和列表项避免写死固定 `height` / `itemExtent` 导致大字号截断（除目录万级列表保留自适应合理行高）。
- **语义标注**：纯图标按钮（搜索、更多、返回、阅读器槽位图标）必须提供 `tooltip` 或 `Semantics(label: ...)`。

### 10.2 代码评审速查红线（Do's & Don'ts）

| 类别 | ✅ 必须这样做（Do） | ❌ 严禁这样做（Don't） |
| :--- | :--- | :--- |
| **依赖隔离** | 业务页只 `import 'package:wick/design/design.dart'` | 在 `lib/page/` 或 `lib/component/` 直接 import `material_new_shapes` 或 `motor` |
| **容器表面色** | 使用 `colorScheme.surfaceContainerLow / High` | 使用 `surfaceTint.withValues(alpha: 0.05)` 或手写 `BoxShadow` |
| **副标题字色** | 使用 `colorScheme.onSurfaceVariant` / `outline` | 使用 `onSurface.withValues(alpha: 0.5)` 或 `Colors.grey` |
| **文本样式** | 使用 `context.textTheme.*` / `context.m3eText.*` | 写死 `const TextStyle(fontSize: 14, height: 1.2)` |
| **交互点击** | 使用 `InkWell` / `M3ESegmentedListTile` / 原生按钮（有状态层） | 给列表项、卡片、操作块套裸 `GestureDetector` |
| **分组列表** | 使用 `M3ESegmentedListSection`（`2dp` 间隙 + 20/4dp 圆角） | 使用裸 `ListView` + `Divider()` 堆叠设置项 |
| **工具栏** | 阅读器浮层使用 `M3EFloatingToolbar` | 继续新增旧式 `BottomAppBar + endContained FAB` |
| **加载态** | 使用 `LoadingIndicator`（底层为 `M3ELoadingIndicator`）与 `M3EWavyProgressIndicator` | 业务页直接写裸 `CircularProgressIndicator()` |
| **空状态** | 使用 `M3EEmptyState`（形状图标 + 引导文案 + 行动项） | 写 `Center(child: Text('空空如也'))` |
| **动效与墨水屏** | 通过 `context.m3eMotion` 驱动动画，自动响应 E-Ink 降级 | 写死 `Curves.easeInOut` 或忽略 `isEInkMode` |
