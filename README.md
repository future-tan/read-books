# Flutter 小说阅读器

一款基于 Flutter 开发的跨平台小说阅读应用，同时支持 Android 和 iOS。

应用支持从手机本地导入 TXT 小说，并在应用内完成编码识别、章节解析、书籍管理和阅读。

## 项目功能

* 支持 Android 和 iOS 平台
* 支持导入手机本地文件
* 支持 TXT 小说解析
* 支持本地书架管理
* 支持阅读进度保存
* 支持章节目录浏览
* 支持 UTF-8、UTF-16、GBK、GB2312、Big5 文本
* 支持按章节加载与相邻三章缓存
* 支持字体大小调整
* 支持行间距和页面边距设置
* 支持日间模式和夜间模式
* 支持阅读背景切换
* 支持书籍搜索
* 支持最近阅读记录
* 支持离线阅读

## 第二阶段实现说明

第二阶段已在第一阶段代码基础上完成以下升级：

* 使用 Drift + SQLite 保存书籍、章节索引和阅读进度。
* 首次启动时将 `books_v1` 中的旧书籍及阅读百分比迁移到数据库。
* 阅读字号和日夜主题继续保存在 SharedPreferences。
* 在 Isolate 中完成文件读取、编码识别、解码、章节匹配和 UTF-16 随机读取缓存生成。
* 阅读页按章节加载，并以懒加载文本块渲染；内存中最多缓存三个章节。
* 保存章节 ID、章节索引、可见字符位置、章节/全书进度和旧版滚动位置。
* 字号变化后先按字符位置恢复，再根据目标文本块校准滚动位置。

数据库包含以下三张表：

| 表 | 主要字段 |
| --- | --- |
| `books` | `id`、`name`、`filePath`、`fileSize`、`encoding`、`totalCharacters`、`totalChapters`、`parseStatus`、时间字段 |
| `chapters` | `id`、`bookId`、`chapterIndex`、`title`、`startOffset`、`endOffset` |
| `reading_progress` | `bookId`、`chapterId`、`chapterIndex`、`characterOffset`、章节/全书进度、`scrollOffset`、`updatedAt` |

关键实现位于：

* `lib/database/app_database.dart`
* `lib/repositories/book_repository.dart`
* `lib/services/text_encoding_service.dart`
* `lib/services/chapter_parser.dart`
* `lib/services/book_parsing_service.dart`
* `lib/pages/reader_page.dart`

第二阶段验收命令：

```bash
flutter analyze
flutter test
flutter build apk --debug
```

测试包含旧数据迁移、各类文本编码、章节规则、无章节回退、随机章节读取、懒加载分块，以及真实 50MB TXT 的后台解析验证。

## 第三阶段任务一实现说明

本阶段将数据库从 v1 升级到 v2，并建立统一阅读器边界：

* `books` 新增文件类型和书籍元数据字段，旧书自动使用 `txt`。
* `chapters` 与 `reading_progress` 预留 EPUB 定位字段，TXT 偏移数据保持不变。
* 新增 `ReaderChapter`、`ReaderLocation`、`BookSearchResult` 等统一模型。
* 新增 `ReaderEngine`、`TxtReaderEngine` 和由 Riverpod 注入的 `ReaderEngineFactory`。
* `ReaderPage` 只通过 `ReaderEngine` 加载章节内容、跳转、保存和恢复位置。
* 普通章节一次性渲染；超过 40,000 字的章节自动使用分块虚拟列表。
* EPUB 仅保留类型与工厂分支，当前明确抛出未实现异常。

数据库升级使用 Drift `addColumn` 原地迁移，不删除或重建旧表。迁移和 TXT 引擎行为分别由 `test/database/app_database_migration_test.dart` 与 `test/reader/txt_reader_engine_test.dart` 覆盖。

## 运行条件

运行本项目需要提前安装以下开发环境和相关依赖。

### 基础环境

* Flutter SDK
* Dart SDK
* Android Studio 或 Visual Studio Code
* Git
* Android SDK
* Java JDK

### Android 开发环境

* Android Studio
* Android SDK
* Android 模拟器或 Android 真机
* 已配置 `ANDROID_HOME` 等相关环境变量

### iOS 开发环境

iOS 项目只能在 macOS 系统中编译和运行。

* macOS
* Xcode
* CocoaPods
* iOS 模拟器或 iPhone 真机
* Apple Developer 开发者账号，真机调试和发布时需要

### 检查开发环境

安装 Flutter 后，可以执行以下命令检查当前开发环境：

```bash
flutter doctor
```

根据命令输出，完成 Android SDK、Xcode、CocoaPods 等环境配置。

## 获取项目

使用 Git 克隆项目：

```bash
git clone <你的项目仓库地址>
```

进入项目目录：

```bash
cd <项目目录名称>
```

安装项目依赖：

```bash
flutter pub get
```

安装提交规范工具并启用 Husky（需要 Node.js 22.12 或更高版本）：

```bash
npm install
```

提交信息使用 `类型(可选范围): 描述` 格式。允许的类型如下：

| 类型 | 用途 |
| --- | --- |
| `feat` | 新增功能 |
| `fix` | 修复问题 |
| `docs` | 修改文档 |
| `style` | 调整代码格式，不改变代码逻辑 |
| `refactor` | 重构代码，不新增功能或修复问题 |
| `perf` | 性能优化 |
| `test` | 新增或修改测试 |
| `build` | 修改构建系统或外部依赖 |
| `ci` | 修改持续集成配置 |
| `chore` | 其他维护工作 |
| `revert` | 回滚之前的提交 |

例如：`feat(reader): 增加章节搜索`。

## 运行说明

原生启动页由 `flutter_native_splash` 生成，配置位于 `pubspec.yaml`。修改启动背景或图标后执行：

```bash
dart run flutter_native_splash:create
```

### 查看可运行设备

```bash
flutter devices
```

### 运行项目

```bash
flutter run
```

如果连接了多个设备，可以指定设备运行：

```bash
flutter run -d <设备ID>
```

### 运行 Android 项目

启动 Android 模拟器或连接 Android 真机后执行：

```bash
flutter run
```

也可以通过 Android Studio 打开项目，选择 Android 设备后运行。

### 运行 iOS 项目

首次运行 iOS 项目前，进入 iOS 目录安装依赖：

```bash
cd ios
pod install
cd ..
```

启动 iOS 模拟器：

```bash
open -a Simulator
```

运行项目：

```bash
flutter run
```

也可以使用 Xcode 打开以下文件：

```text
ios/Runner.xcworkspace
```

配置签名证书和开发团队后运行。

## 项目构建

### 构建 Android APK

```bash
flutter build apk --release
```

构建完成后，APK 文件通常位于：

```text
build/app/outputs/flutter-apk/app-release.apk
```

### 构建 Android App Bundle

用于发布到 Google Play：

```bash
flutter build appbundle --release
```

构建完成后，AAB 文件通常位于：

```text
build/app/outputs/bundle/release/app-release.aab
```

### 构建 iOS

iOS 构建需要在 macOS 环境中执行：

```bash
flutter build ios --release
```

如需发布到 App Store，可以使用 Xcode 打开：

```text
ios/Runner.xcworkspace
```

然后通过 Xcode Archive 完成打包和上传。

## 使用说明

### 导入小说

1. 打开应用并进入书架页面。
2. 点击“导入书籍”按钮。
3. 从手机文件管理器中选择 TXT 文件。
4. 等待应用完成文件解析。
5. 解析成功后，书籍会自动添加到本地书架。

### 阅读小说

1. 在书架中点击需要阅读的书籍。
2. 进入阅读页面后，可以通过点击或滑动进行翻页。
3. 点击页面中央可以打开阅读菜单。
4. 阅读菜单中可以调整字体、主题、亮度和阅读进度。
5. 退出阅读页面时，应用会自动保存当前阅读进度。

### 管理书籍

在书架页面可以对书籍执行以下操作：

* 打开阅读
* 查看书籍信息
* 修改书籍名称
* 查看阅读进度
* 删除本地书籍
* 重新解析书籍

删除书籍前，请确认是否同时删除手机中的原始文件。

## 项目目录

```text
lib/
├── app/
│   ├── app.dart
│   ├── router/
│   └── theme/
├── core/
│   ├── constants/
│   ├── database/
│   ├── errors/
│   ├── extensions/
│   ├── services/
│   └── utils/
├── features/
│   ├── bookshelf/
│   ├── reader/
│   ├── book_import/
│   ├── book_detail/
│   ├── search/
│   └── settings/
├── models/
├── shared/
│   ├── widgets/
│   └── components/
└── main.dart
```

各模块说明：

* `app`：应用入口、路由和全局主题
* `core`：数据库、工具类、公共服务和异常处理
* `features`：按照业务功能划分的页面和逻辑
* `models`：书籍、章节、阅读记录等数据模型
* `shared`：全局公共组件和通用 Widget

## 技术架构

项目采用 Flutter 跨平台开发方案，使用一套 Dart 代码同时构建 Android 和 iOS 应用。

### 核心技术

* Flutter
* Dart
* Material Design
* Cupertino Widgets
* Android SDK
* iOS SDK

### 推荐依赖

```yaml
dependencies:
  flutter:
    sdk: flutter

  # 状态管理
  flutter_riverpod: ^latest

  # 路由管理
  go_router: ^latest

  # 本地数据库
  drift: ^latest
  sqlite3_flutter_libs: ^latest

  # 文件选择
  file_picker: ^latest

  # 文件路径
  path_provider: ^latest
  path: ^latest

  # 权限管理
  permission_handler: ^latest

  # EPUB 解析
  epubx: ^latest

  # 字符编码处理
  charset_converter: ^latest

  # 本地配置保存
  shared_preferences: ^latest

  # 数据类和序列化
  freezed_annotation: ^latest
  json_annotation: ^latest
```

具体依赖版本请以项目中的 `pubspec.yaml` 文件为准。

### 系统架构

```text
┌──────────────────────────────────────┐
│              Flutter UI              │
│  书架 / 阅读器 / 目录 / 设置 / 搜索  │
└──────────────────┬───────────────────┘
                   │
┌──────────────────▼───────────────────┐
│             状态管理层               │
│     Riverpod / Provider / Bloc       │
└──────────────────┬───────────────────┘
                   │
┌──────────────────▼───────────────────┐
│              业务服务层              │
│ 文件导入 / TXT解析 / EPUB解析 / 搜索 │
└──────────────────┬───────────────────┘
                   │
┌──────────────────▼───────────────────┐
│              数据存储层              │
│ SQLite / 本地文件 / SharedPreferences│
└──────────────────┬───────────────────┘
                   │
┌──────────────────▼───────────────────┐
│           Android / iOS 系统         │
│ 文件系统 / 权限 / 存储 / 系统分享    │
└──────────────────────────────────────┘
```

## 数据设计

项目中的主要数据包括：

### 书籍信息

* 书籍 ID
* 书籍名称
* 作者
* 封面
* 文件路径
* 文件类型
* 文件大小
* 导入时间
* 最近阅读时间

### 章节信息

* 章节 ID
* 书籍 ID
* 章节名称
* 章节序号
* 章节内容位置
* 章节正文

### 阅读记录

* 当前章节
* 当前阅读位置
* 阅读进度
* 阅读时长
* 最后阅读时间
* 字体大小
* 阅读主题

## 权限说明

应用可能需要申请以下系统权限：

### Android

* 文件读取权限
* 媒体文件访问权限
* 通知权限
* 存储权限，部分旧版本 Android 需要

### iOS

* 文件选择权限
* 本地文件访问权限

项目应根据 Android 和 iOS 的系统版本动态申请权限，避免申请与功能无关的权限。

## 测试说明

项目测试主要分为单元测试、Widget 测试和集成测试。

### 运行全部测试

```bash
flutter test
```

### 运行指定测试文件

```bash
flutter test test/<测试文件名称>.dart
```

### 推荐测试内容

* TXT 文件解析测试
* EPUB 文件解析测试
* 小说章节识别测试
* 不同字符编码解析测试
* 阅读进度保存测试
* 书籍导入和删除测试
* 数据库增删改查测试
* 阅读页面 Widget 测试
* Android 文件权限测试
* iOS 文件导入测试

### 测试文件结构

```text
test/
├── unit/
│   ├── txt_parser_test.dart
│   ├── epub_parser_test.dart
│   └── book_repository_test.dart
├── widget/
│   ├── bookshelf_page_test.dart
│   └── reader_page_test.dart
└── integration/
    └── book_import_test.dart
```

## 平台适配说明

项目同时支持 Android 和 iOS，需要注意以下平台差异：

* Android 和 iOS 的文件选择方式不同
* Android 不同系统版本的存储权限不同
* iOS 文件访问受到沙盒机制限制
* 两个平台的返回手势存在差异
* 状态栏和底部安全区域需要分别适配
* Android 使用 Material Design
* iOS 可使用 Cupertino 风格组件
* 字体渲染和页面尺寸需要进行真机测试

页面开发时应使用：

```dart
SafeArea(
  child: YourPage(),
)
```

并避免使用固定宽度和固定高度，优先通过响应式布局适配不同屏幕尺寸。

## 开发计划

* [x] Flutter 项目初始化
* [x] 完成基础书架页面
* [x] 实现本地文件选择
* [x] 实现 TXT 文件解析
* [ ] 实现 EPUB 文件解析
* [x] 实现章节目录
* [x] 实现阅读页面
* [x] 实现阅读进度保存
* [x] 实现字体和主题设置
* [x] 实现书籍搜索
* [ ] 完成 Android 适配
* [ ] 完成 iOS 适配
* [x] 完成应用图标和启动页
* [x] 完成单元测试
* [ ] 发布 Android 测试版本
* [ ] 发布 iOS TestFlight 版本

## 已知问题

* 部分 TXT 文件可能存在编码识别错误
* 大型小说文件首次解析可能需要较长时间
* 不同 Android 系统版本的文件权限行为可能存在差异
* iOS 只能访问用户主动选择并授权的文件

## 协作者

感谢所有参与项目开发、测试和维护的协作者。

| 姓名    | 职责               | 联系方式 |
| ----- | ---------------- | ---- |
| 项目负责人 | 产品设计、Flutter 开发  | 待补充  |
| UI 设计 | 页面设计、交互设计        | 待补充  |
| 测试人员  | Android、iOS 功能测试 | 待补充  |

欢迎通过 Issue 或 Pull Request 参与项目开发。

## 贡献说明

1. Fork 本项目。
2. 创建功能分支。

```bash
git checkout -b feature/功能名称
```

3. 提交代码。

```bash
git commit -m "feat: 添加某项功能"
```

4. 推送分支。

```bash
git push origin feature/功能名称
```

5. 创建 Pull Request。

## Git 提交规范

推荐使用以下提交类型：

```text
feat: 新增功能
fix: 修复问题
docs: 修改文档
style: 调整代码格式
refactor: 代码重构
perf: 性能优化
test: 添加或修改测试
chore: 修改构建或工具配置
```

## 开源协议

本项目使用 `<请填写开源协议，例如 MIT>` 开源协议。

如项目暂不开源，可以修改为：

```text
本项目仅用于个人学习和内部开发，未经授权不得用于商业用途。
```

## 联系方式

如有问题或建议，可以通过以下方式联系：

* 项目 Issue：`<项目 Issue 地址>`
* 邮箱：`<联系邮箱>`
* 项目主页：`<项目主页地址>`
