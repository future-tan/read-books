# 项目结构说明

本文档对应当前 `read-books` Flutter 项目，用于说明仓库中各目录、各文件的职责，以及主要模块之间的调用关系。

> 说明：`.dart_tool/`、`build/`、`android/.gradle/`、`android/.kotlin/` 等目录由 Flutter、Dart、Gradle 自动生成，内部文件会随构建环境变化，因此只说明目录用途，不逐项维护缓存文件清单。业务源码、平台工程文件、资源文件、测试文件和项目内参考资料均在下文逐项列出。

## 一、整体架构

```text
页面与组件（pages / widgets）
        ↓
Riverpod 状态与依赖注入（providers）
        ↓
统一阅读器接口（reader）与业务服务（services）
        ↓
数据仓库（repositories）
        ↓
Drift / SQLite、SharedPreferences、本地文件
```

应用使用 `go_router` 管理页面：

```text
StatefulShellRoute.indexedStack
├─ /                  书架 Tab
└─ /settings          设置 Tab

/book/:bookId         书籍详情页（Shell 外）
/reader/:bookId       阅读器页（Shell 外）
```

书架和设置共用一个常驻的 `AppShell` 与底部导航栏；详情页和阅读器通过独立路由覆盖主界面。

## 二、根目录

| 文件或目录 | 作用 |
| --- | --- |
| `lib/` | Flutter 应用的全部 Dart 业务源码。 |
| `test/` | 单元测试、Widget 测试、迁移测试和视觉回归测试。 |
| `android/` | Android 原生壳工程、Gradle 配置和 SQLite 原生库构建配置。 |
| `ios/` | iOS 原生壳工程、Xcode 配置、图标和启动页资源。 |
| `assets/` | 应用封面、图标源文件和内置字体。 |
| `third_party/` | 项目直接携带的第三方原生源码。 |
| `tmp/` | 需求解析、设计验收和本地调试使用的临时资料，不属于运行时代码。 |
| `.agens/` | 项目内的代理辅助规则，目前包含中文代码风格 Skill。 |
| `.idea/` | Android Studio / IntelliJ 的项目配置。 |
| `.dart_tool/` | Dart 与 Flutter 自动生成的包解析、构建和工具缓存。 |
| `build/` | Flutter、Gradle 和测试生成的构建产物，可安全重新生成。 |
| `node_modules/` | `npm install` 生成的 Node 开发工具依赖，不提交到 Git。 |
| `.git/` | Git 仓库元数据。 |
| `.gitignore` | 规定不提交到 Git 的缓存、构建产物和本机配置。 |
| `.gitattributes` | 固定 Husky hook 使用 LF 换行，保证 Windows 和 Unix 环境都能执行。 |
| `.husky/` | Husky 管理的 Git hooks；提交时调用 commitlint 校验提交信息。 |
| `.flutter-plugins-dependencies` | Flutter 自动生成的插件及其原生平台依赖清单。 |
| `.metadata` | Flutter 工程版本、迁移记录和项目类型元数据。 |
| `analysis_options.yaml` | Dart 静态分析规则入口，当前继承 `flutter_lints`。 |
| `devtools_options.yaml` | Flutter DevTools 的项目级配置。 |
| `pubspec.yaml` | 项目名称、版本、SDK 范围、依赖、资源和字体声明。 |
| `pubspec.lock` | 锁定实际安装的 Dart/Flutter 依赖版本，保证环境可复现。 |
| `package.json` | 声明 Husky、commitlint 开发依赖及 Node 工具脚本。 |
| `package-lock.json` | 锁定 Node 开发工具的完整依赖树，保证安装结果可复现。 |
| `commitlint.config.cjs` | commitlint 配置；显式声明允许的提交类型及中文注释，并限制标题最多 100 个字符。 |
| `README.md` | 项目介绍、功能、运行方式、阶段实现和开发说明。 |
| `PROJECT_STRUCTURE.md` | 本文件，记录当前真实目录与文件职责。 |
| `novel_reader.iml` | IntelliJ 为 Flutter 根工程生成的模块配置。 |

## 三、Flutter 业务源码：`lib/`

### 3.1 应用入口与全局配置：`lib/app/`

| 文件 | 作用 |
| --- | --- |
| `lib/main.dart` | Flutter 程序入口；初始化 Flutter 绑定，并用 `ProviderScope` 启动应用。 |
| `lib/app/app.dart` | 定义根组件 `NovelReaderApp`，创建 `MaterialApp.router`，接入主题和路由。 |
| `lib/app/router.dart` | 定义全局 `GoRouter`；管理书架、设置、书籍详情和阅读器路由。 |
| `lib/app/app_shell.dart` | 书架与设置共用的常驻页面外壳；保存分支页面状态并统一承载底部导航栏。 |
| `lib/app/theme.dart` | 定义全局颜色、字体、输入框、AppBar、卡片等 Material 主题样式。 |

### 3.2 数据库：`lib/database/`

| 文件 | 作用 |
| --- | --- |
| `lib/database/app_database.dart` | 声明 Drift 数据库、`books`、`chapters`、`reading_progress` 三张表，以及数据库版本和迁移逻辑。 |
| `lib/database/app_database.g.dart` | 由 Drift 代码生成器根据数据库声明生成的表映射、Companion、查询管理器和序列化代码；不应手工修改。 |

### 3.3 数据模型：`lib/models/`

| 文件 | 作用 |
| --- | --- |
| `lib/models/book.dart` | 定义书籍模型 `Book`、文件类型 `BookFileType` 和解析状态 `BookParseStatus`，包含书籍元数据与阅读概况。 |
| `lib/models/chapter.dart` | 定义数据库/解析层使用的 `BookChapter` 与 `ParsedChapter`，保存章节标题和文本偏移范围。 |
| `lib/models/reading_progress.dart` | 定义持久化阅读进度，包括章节、字符位置、章节/全书进度和旧版滚动位置。 |
| `lib/models/reader_chapter.dart` | 定义统一阅读器对 UI 暴露的章节模型，隔离具体文件格式。 |
| `lib/models/reader_location.dart` | 定义统一阅读位置，包括 TXT 偏移和为 EPUB 预留的定位字段。 |
| `lib/models/book_search_result.dart` | 定义阅读器全文搜索结果及其书籍、章节和位置上下文。 |
| `lib/models/reader_settings.dart` | 定义字号、行高、页边距、昼夜模式和阅读背景等阅读设置。 |
| `lib/models/epub_import.dart` | 定义 EPUB 导入解析阶段使用的章节数据和整书解析结果。 |

### 3.4 页面：`lib/pages/`

| 文件 | 作用 |
| --- | --- |
| `lib/pages/bookshelf_page.dart` | 书架主页面；加载、搜索、三列展示、导入和删除书籍，并打开阅读器或详情页。 |
| `lib/pages/settings_page.dart` | 应用设置 Tab；展示应用信息并修改默认字号和夜间模式。 |
| `lib/pages/book_detail_page.dart` | 书籍详情页面；显示文件、解析和阅读信息，提供重命名、重新解析、删除及开始阅读操作。 |
| `lib/pages/reader_page.dart` | 阅读器主页面；通过 `ReaderEngine` 打开书籍、恢复/保存位置、显示目录、搜索和设置面板，并根据章节长度选择完整渲染或分块渲染。 |

### 3.5 Riverpod 状态与依赖注入：`lib/providers/`

| 文件 | 作用 |
| --- | --- |
| `lib/providers/bookshelf_provider.dart` | 创建数据库、仓库、导入和解析服务 Provider；`BookshelfController` 管理书架加载、导入、后台解析、重试和删除；同时提供章节、进度及章节内容查询。 |
| `lib/providers/reader_engine_provider.dart` | 注入 `ReaderEngineFactory`，并根据书籍创建自动释放的格式专用 `ReaderEngine`。 |
| `lib/providers/reader_settings_provider.dart` | 加载并保存阅读设置；提供设置控制器、TXT 读取服务和旧式整书内容 Provider。 |

### 3.6 统一阅读器：`lib/reader/`

| 文件 | 作用 |
| --- | --- |
| `lib/reader/reader_engine.dart` | 定义格式无关的 `ReaderEngine` 接口，包括打开、关闭、目录、跳章、位置、设置、搜索和正文加载。 |
| `lib/reader/reader_engine_factory.dart` | 根据 `BookFileType` 创建对应阅读器；当前创建 TXT 引擎，并为尚未实现的 EPUB 分支明确抛错。 |
| `lib/reader/txt_reader_engine.dart` | `ReaderEngine` 的 TXT 实现；连接书籍仓库和解析服务，管理当前章节、三章缓存、搜索与阅读位置持久化。 |

### 3.7 数据仓库：`lib/repositories/`

| 文件 | 作用 |
| --- | --- |
| `lib/repositories/book_repository.dart` | 数据访问边界；封装书籍、章节和阅读进度的 Drift CRUD，并负责从旧版 `books_v1` SharedPreferences 数据迁移。 |

### 3.8 业务服务：`lib/services/`

| 文件 | 作用 |
| --- | --- |
| `lib/services/file_import_service.dart` | 调用系统文件选择器导入 TXT，将文件复制到应用目录，创建初始书籍记录，并区分取消与导入失败。 |
| `lib/services/book_storage_service.dart` | 旧版 JSON/SharedPreferences 书架存储及书籍文件删除服务；主要用于兼容与迁移。 |
| `lib/services/text_encoding_service.dart` | 识别并解码 UTF-8、UTF-16、GBK/GB2312、Big5 等文本编码，支持强制编码。 |
| `lib/services/chapter_parser.dart` | 使用中文、英文和数字标题规则识别章节，生成每章在全文中的起止字符偏移；无目录时回退为“正文”。 |
| `lib/services/book_parsing_service.dart` | 在 Isolate 中完成大文件读取、编码识别、章节解析和 UTF-16 随机读取缓存生成；按偏移加载章节并维护内存缓存。 |
| `lib/services/txt_reader_service.dart` | 提供旧式 TXT 整文件验证、读取和按自然段分块能力，兼顾最大文本块大小。 |
| `lib/services/reader_settings_service.dart` | 使用 SharedPreferences 读取和保存全局阅读设置。 |
| `lib/services/epub_import_service.dart` | 解析 EPUB 元数据、目录、正文和封面，并区分损坏文件与加密文件错误。 |

### 3.9 通用工具：`lib/utils/`

| 文件 | 作用 |
| --- | --- |
| `lib/utils/formatters.dart` | 提供文件大小和最近阅读时间的界面格式化函数。 |

### 3.10 公共组件：`lib/widgets/`

| 文件 | 作用 |
| --- | --- |
| `lib/widgets/app_bottom_navigation.dart` | 常驻底部导航栏；覆盖系统底部安全区，并在书架和设置之间显示滑动胶囊动画。 |
| `lib/widgets/book_item.dart` | 三列书架中的单本书组件；展示封面、名称、进度，并提供详情和删除操作。 |
| `lib/widgets/empty_bookshelf.dart` | 空书架引导界面，提示用户导入第一本 TXT 小说。 |
| `lib/widgets/reader_settings_panel.dart` | 阅读器设置面板；调整字号、行高、边距、主题和阅读背景。 |
| `lib/widgets/book_cover_image.dart` | 统一展示书籍本地封面，并在无封面或加载失败时提供回退样式。 |

## 四、测试：`test/`

### 4.1 应用与 Widget 测试

| 文件 | 作用 |
| --- | --- |
| `test/widget_test.dart` | 验证空书架能够正确展示导入入口。 |
| `test/app/app_shell_test.dart` | 验证 Tab 切换时底栏保持同一实例，分支页面状态不会被销毁。 |
| `test/widgets/app_bottom_navigation_test.dart` | 验证底部胶囊在 Tab 状态变化时连续滑动，并且只存在一个底栏。 |
| `test/pages/reader_content_strategy_test.dart` | 验证普通章节完整渲染、超长章节分块渲染的阈值策略。 |

### 4.2 模型、Provider、数据库与阅读引擎测试

| 文件 | 作用 |
| --- | --- |
| `test/models/book_test.dart` | 验证书籍模型默认值、复制和序列化等行为。 |
| `test/providers/bookshelf_provider_test.dart` | 验证应用重启后可恢复处于解析中的 TXT 任务。 |
| `test/database/app_database_migration_test.dart` | 验证 Drift 数据库从 v1 原地升级到 v2，并保留旧数据和新增字段默认值。 |
| `test/repositories/book_repository_migration_test.dart` | 验证旧版 `books_v1` 数据成功迁移到 Drift 后再清理旧 JSON。 |
| `test/repositories/epub_book_repository_test.dart` | 验证 EPUB 元数据、章节和封面信息能够通过书籍仓库正确持久化。 |
| `test/reader/txt_reader_engine_test.dart` | 验证 TXT 阅读器打开、章节跳转、内容加载、位置保存和恢复。 |

### 4.3 服务测试

| 文件 | 作用 |
| --- | --- |
| `test/services/text_encoding_service_test.dart` | 覆盖 UTF-8、UTF-16、GBK/GB2312、Big5 等编码识别与解码。 |
| `test/services/chapter_parser_test.dart` | 覆盖多种章节标题规则、偏移范围和无章节回退行为。 |
| `test/services/book_parsing_service_test.dart` | 验证后台 Isolate 解析、缓存随机读取、重复解析和真实 50MB TXT 不阻塞 UI。 |
| `test/services/txt_reader_service_test.dart` | 验证 TXT 校验、读取和文本分块行为。 |
| `test/services/epub_import_service_test.dart` | 验证 EPUB 元数据、目录、正文、封面及异常文件解析行为。 |
| `test/services/file_import_service_epub_test.dart` | 验证文件导入服务对 EPUB 文件的选择、复制和初始记录创建。 |
| `test/helpers/epub_fixture.dart` | 为 EPUB 单元测试生成可控的最小 EPUB 测试文件和资源。 |

### 4.4 视觉回归测试：`test/visual/`

| 文件 | 作用 |
| --- | --- |
| `test/visual/visual_golden_test.dart` | 在固定手机尺寸下渲染书架和阅读器，与基准图片进行像素级比较。 |
| `test/visual/goldens/bookshelf-mobile.png` | 书架移动端视觉基准图。 |
| `test/visual/goldens/reader-mobile.png` | 阅读器移动端视觉基准图。 |
| `test/visual/failures/` | 视觉测试失败时自动生成差异图的临时目录；成功测试通常为空或不存在。 |

## 五、资源：`assets/`

### 5.1 应用和书籍图片

| 文件 | 作用 |
| --- | --- |
| `assets/app_icon.png` | 应用图标的高分辨率源图片，用于生成平台图标。 |
| `assets/splash_logo.png` | 带透明留白的三层书页标识，专用于 Android 和 iOS 原生启动页。 |
| `assets/covers/cover_1.webp` | 内置书籍封面样式 1。 |
| `assets/covers/cover_2.webp` | 内置书籍封面样式 2。 |
| `assets/covers/cover_3.webp` | 内置书籍封面样式 3。 |
| `assets/covers/cover_4.webp` | 内置书籍封面样式 4。 |

### 5.2 字体

| 文件 | 作用 |
| --- | --- |
| `assets/fonts/NotoSansCJKsc-Regular.otf` | 应用实际注册的思源黑体简体中文常规字重。 |
| `assets/fonts/NotoSansCJKsc-Bold.otf` | 应用实际注册的思源黑体简体中文粗体字重。 |
| `assets/fonts/NotoSansCJKsc-VF.ttf` | 思源黑体可变字体源文件，当前未在 `pubspec.yaml` 中直接注册。 |
| `assets/fonts/OFL.txt` | 字体对应的 SIL Open Font License 授权文本。 |

## 六、Android 工程：`android/`

### 6.1 构建配置

| 文件 | 作用 |
| --- | --- |
| `android/.gitignore` | Android 工程专用忽略规则。 |
| `android/settings.gradle.kts` | 注册 Flutter Gradle 插件、仓库和 `app` 模块。 |
| `android/build.gradle.kts` | Android 根工程构建配置和统一构建目录设置。 |
| `android/gradle.properties` | Gradle JVM 参数及 AndroidX 等项目级开关。 |
| `android/app/build.gradle.kts` | Android 应用模块配置；定义包名、SDK、构建类型，并接入原生 CMake。 |
| `android/gradle/wrapper/gradle-wrapper.properties` | 固定项目使用的 Gradle 发行版本和下载地址。 |
| `android/gradle/wrapper/gradle-wrapper.jar` | Gradle Wrapper 启动程序。 |
| `android/gradlew` | macOS/Linux 使用的 Gradle Wrapper 脚本。 |
| `android/gradlew.bat` | Windows 使用的 Gradle Wrapper 脚本。 |
| `android/local.properties` | 本机 Flutter SDK 与 Android SDK 路径；由本地环境生成，不应跨机器共享。 |
| `android/novel_reader_android.iml` | IntelliJ 生成的 Android 模块配置。 |

### 6.2 Android 应用源码与清单

| 文件 | 作用 |
| --- | --- |
| `android/app/src/main/AndroidManifest.xml` | Android 正式应用清单；声明应用、Activity、主题和系统能力。 |
| `android/app/src/debug/AndroidManifest.xml` | Debug 构建专用清单覆盖项。 |
| `android/app/src/profile/AndroidManifest.xml` | Profile 构建专用清单覆盖项。 |
| `android/app/src/main/kotlin/com/tpbook/www/MainActivity.kt` | Flutter Android 主 Activity，是原生应用启动入口；包名与 Android App ID `com.tpbook.www` 一致。 |
| `android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java` | Flutter 自动生成的 Android 插件注册代码，不应手工修改。 |
| `android/app/src/main/cpp/CMakeLists.txt` | 使用项目内 SQLite 源码构建 Android `libsqlite3.so`，供 Drift/sqlite3 使用。 |

### 6.3 Android 资源

| 文件 | 作用 |
| --- | --- |
| `android/app/src/main/res/drawable/launch_background.xml` | Android 旧版本启动背景。 |
| `android/app/src/main/res/drawable-v21/launch_background.xml` | Android 5.0 及以上启动背景。 |
| `android/app/src/main/res/drawable-night/launch_background.xml` | Android 夜间模式旧版本启动背景。 |
| `android/app/src/main/res/drawable-night-v21/launch_background.xml` | Android 5.0 及以上夜间模式启动背景。 |
| `android/app/src/main/res/drawable/background.png` | 日间启动页的暖纸色背景图片。 |
| `android/app/src/main/res/drawable-v21/background.png` | Android 5.0 及以上日间启动页背景图片。 |
| `android/app/src/main/res/drawable-night/background.png` | 夜间系统模式下仍保持一致的暖纸色启动背景。 |
| `android/app/src/main/res/drawable-night-v21/background.png` | Android 5.0 及以上夜间系统模式启动背景。 |
| `android/app/src/main/res/values/styles.xml` | 日间模式的启动主题和应用主题样式。 |
| `android/app/src/main/res/values-night/styles.xml` | 夜间模式的启动主题和应用主题样式。 |
| `android/app/src/main/res/values-v31/styles.xml` | Android 12 及以上日间原生 SplashScreen 主题。 |
| `android/app/src/main/res/values-night-v31/styles.xml` | Android 12 及以上夜间原生 SplashScreen 主题。 |
| `android/app/src/main/res/mipmap-mdpi/ic_launcher.png` | mdpi 密度的应用启动图标。 |
| `android/app/src/main/res/mipmap-hdpi/ic_launcher.png` | hdpi 密度的应用启动图标。 |
| `android/app/src/main/res/mipmap-xhdpi/ic_launcher.png` | xhdpi 密度的应用启动图标。 |
| `android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png` | xxhdpi 密度的应用启动图标。 |
| `android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png` | xxxhdpi 密度的应用启动图标。 |

下列图片由 `flutter_native_splash` 生成；`splash.png` 用于 Android 11 及以下，`android12splash.png` 用于 Android 12 及以上：

| 文件 | 作用 |
| --- | --- |
| `android/app/src/main/res/drawable-mdpi/splash.png` | mdpi 日间启动图标。 |
| `android/app/src/main/res/drawable-hdpi/splash.png` | hdpi 日间启动图标。 |
| `android/app/src/main/res/drawable-xhdpi/splash.png` | xhdpi 日间启动图标。 |
| `android/app/src/main/res/drawable-xxhdpi/splash.png` | xxhdpi 日间启动图标。 |
| `android/app/src/main/res/drawable-xxxhdpi/splash.png` | xxxhdpi 日间启动图标。 |
| `android/app/src/main/res/drawable-night-mdpi/splash.png` | mdpi 夜间系统模式启动图标。 |
| `android/app/src/main/res/drawable-night-hdpi/splash.png` | hdpi 夜间系统模式启动图标。 |
| `android/app/src/main/res/drawable-night-xhdpi/splash.png` | xhdpi 夜间系统模式启动图标。 |
| `android/app/src/main/res/drawable-night-xxhdpi/splash.png` | xxhdpi 夜间系统模式启动图标。 |
| `android/app/src/main/res/drawable-night-xxxhdpi/splash.png` | xxxhdpi 夜间系统模式启动图标。 |
| `android/app/src/main/res/drawable-mdpi/android12splash.png` | mdpi Android 12+ 启动图标。 |
| `android/app/src/main/res/drawable-hdpi/android12splash.png` | hdpi Android 12+ 启动图标。 |
| `android/app/src/main/res/drawable-xhdpi/android12splash.png` | xhdpi Android 12+ 启动图标。 |
| `android/app/src/main/res/drawable-xxhdpi/android12splash.png` | xxhdpi Android 12+ 启动图标。 |
| `android/app/src/main/res/drawable-xxxhdpi/android12splash.png` | xxxhdpi Android 12+ 启动图标。 |
| `android/app/src/main/res/drawable-night-mdpi/android12splash.png` | mdpi 夜间系统模式 Android 12+ 启动图标。 |
| `android/app/src/main/res/drawable-night-hdpi/android12splash.png` | hdpi 夜间系统模式 Android 12+ 启动图标。 |
| `android/app/src/main/res/drawable-night-xhdpi/android12splash.png` | xhdpi 夜间系统模式 Android 12+ 启动图标。 |
| `android/app/src/main/res/drawable-night-xxhdpi/android12splash.png` | xxhdpi 夜间系统模式 Android 12+ 启动图标。 |
| `android/app/src/main/res/drawable-night-xxxhdpi/android12splash.png` | xxxhdpi 夜间系统模式 Android 12+ 启动图标。 |

### 6.4 Android 自动生成目录

| 目录 | 作用 |
| --- | --- |
| `android/.gradle/` | Gradle 下载、校验、任务历史、文件哈希和构建清理缓存。 |
| `android/.kotlin/` | Kotlin 编译器的增量构建与错误日志缓存。 |

## 七、iOS 工程：`ios/`

### 7.1 Flutter 与 Xcode 配置

| 文件 | 作用 |
| --- | --- |
| `ios/.gitignore` | iOS/Xcode/CocoaPods 工程专用忽略规则。 |
| `ios/Flutter/AppFrameworkInfo.plist` | Flutter iOS Framework 的版本和 Bundle 元数据。 |
| `ios/Flutter/Debug.xcconfig` | Debug 模式的 Flutter/Xcode 构建配置入口。 |
| `ios/Flutter/Release.xcconfig` | Release 模式的 Flutter/Xcode 构建配置入口。 |
| `ios/Flutter/Generated.xcconfig` | Flutter 自动生成的 SDK、工程路径和编译变量。 |
| `ios/Flutter/flutter_export_environment.sh` | Flutter 自动生成的 Xcode 环境变量导出脚本。 |
| `ios/Flutter/ephemeral/flutter_lldb_helper.py` | Flutter 自动生成的 LLDB 调试辅助脚本。 |
| `ios/Flutter/ephemeral/flutter_lldbinit` | Flutter 自动生成的 LLDB 初始化配置。 |
| `ios/Runner.xcodeproj/project.pbxproj` | Xcode 工程主体配置，记录 Target、资源、Build Phase 和签名设置。 |
| `ios/Runner.xcodeproj/project.xcworkspace/contents.xcworkspacedata` | Xcode 项目内 Workspace 的文件引用。 |
| `ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/IDEWorkspaceChecks.plist` | 项目内 Workspace 的 Xcode 检查配置。 |
| `ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/WorkspaceSettings.xcsettings` | 项目内 Workspace 的共享设置。 |
| `ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme` | Runner 的共享构建、运行、测试和发布 Scheme。 |
| `ios/Runner.xcworkspace/contents.xcworkspacedata` | 实际开发使用的顶层 Xcode Workspace 文件引用。 |
| `ios/Runner.xcworkspace/xcshareddata/IDEWorkspaceChecks.plist` | 顶层 Workspace 的 Xcode 检查配置。 |
| `ios/Runner.xcworkspace/xcshareddata/WorkspaceSettings.xcsettings` | 顶层 Workspace 的共享设置。 |

### 7.2 iOS 应用源码

| 文件 | 作用 |
| --- | --- |
| `ios/Runner/AppDelegate.swift` | iOS 应用委托，完成 Flutter 引擎与插件启动。 |
| `ios/Runner/SceneDelegate.swift` | iOS Scene 生命周期入口，管理窗口场景连接。 |
| `ios/Runner/Info.plist` | iOS 应用名称、Bundle、方向、场景和系统能力配置。 |
| `ios/Runner/Runner-Bridging-Header.h` | Swift 与 Objective-C Flutter 插件代码之间的桥接头。 |
| `ios/Runner/GeneratedPluginRegistrant.h` | Flutter 自动生成的 iOS 插件注册头文件。 |
| `ios/Runner/GeneratedPluginRegistrant.m` | Flutter 自动生成的 iOS 插件注册实现。 |
| `ios/RunnerTests/RunnerTests.swift` | iOS 原生 Runner 测试入口。 |

### 7.3 iOS 启动页

| 文件 | 作用 |
| --- | --- |
| `ios/Runner/Base.lproj/LaunchScreen.storyboard` | iOS 启动屏布局。 |
| `ios/Runner/Base.lproj/Main.storyboard` | Flutter 主窗口和 ViewController 的 Storyboard。 |
| `ios/Runner/Assets.xcassets/LaunchImage.imageset/Contents.json` | 启动图资源尺寸映射。 |
| `ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage.png` | 1x 启动图。 |
| `ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage@2x.png` | 2x 启动图。 |
| `ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage@3x.png` | 3x 启动图。 |
| `ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImageDark.png` | 深色系统外观下的 1x 启动图。 |
| `ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImageDark@2x.png` | 深色系统外观下的 2x 启动图。 |
| `ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImageDark@3x.png` | 深色系统外观下的 3x 启动图。 |
| `ios/Runner/Assets.xcassets/LaunchImage.imageset/README.md` | Flutter 默认启动图替换说明。 |
| `ios/Runner/Assets.xcassets/LaunchBackground.imageset/Contents.json` | iOS 启动背景的日间/夜间资源映射。 |
| `ios/Runner/Assets.xcassets/LaunchBackground.imageset/background.png` | iOS 日间暖纸色启动背景。 |
| `ios/Runner/Assets.xcassets/LaunchBackground.imageset/darkbackground.png` | iOS 夜间系统外观暖纸色启动背景。 |

### 7.4 iOS 应用图标

`ios/Runner/Assets.xcassets/AppIcon.appiconset/` 保存 iPhone、iPad、通知、设置、Spotlight 和 App Store 所需的全部图标尺寸：

| 文件 | 作用 |
| --- | --- |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json` | 将下列 PNG 映射到对应设备、尺寸和像素倍率。 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@1x.png` | 20pt、1x 图标。 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@2x.png` | 20pt、2x 图标。 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@3x.png` | 20pt、3x 图标。 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29@1x.png` | 29pt、1x 图标。 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29@2x.png` | 29pt、2x 图标。 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29@3x.png` | 29pt、3x 图标。 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40@1x.png` | 40pt、1x 图标。 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40@2x.png` | 40pt、2x 图标。 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40@3x.png` | 40pt、3x 图标。 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-60x60@2x.png` | iPhone 60pt、2x 主屏图标。 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-60x60@3x.png` | iPhone 60pt、3x 主屏图标。 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-76x76@1x.png` | iPad 76pt、1x 主屏图标。 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-76x76@2x.png` | iPad 76pt、2x 主屏图标。 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-83.5x83.5@2x.png` | iPad Pro 83.5pt、2x 主屏图标。 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png` | App Store 1024px 发布图标。 |

## 八、第三方原生代码：`third_party/`

| 文件 | 作用 |
| --- | --- |
| `third_party/sqlite/README.md` | 说明项目内 SQLite 源码的来源、版本和用途。 |
| `third_party/sqlite/sqlite3.c` | SQLite amalgamation C 实现，由 Android CMake 编译为原生动态库。 |
| `third_party/sqlite/sqlite3.h` | SQLite C API 头文件，与 `sqlite3.c` 配套。 |

## 九、临时开发资料：`tmp/`

`tmp/` 不参与应用打包，主要用于需求核对、视觉验收和本地调试。

### 9.1 设计验收：`tmp/design-qa/`

| 文件 | 作用 |
| --- | --- |
| `tmp/design-qa/bookshelf-empty.png` | 空书架页面的真机/模拟器视觉验收截图。 |
| `tmp/design-qa/file-picker.xml` | Android 文件选择器界面的 UI 层级导出，用于定位自动化或交互问题。 |
| `tmp/design-qa/splash-screen.png` | Android 真机冷启动时的最终启动页验收截图。 |

### 9.2 需求 PDF 页面：`tmp/pdfs/`

| 文件 | 作用 |
| --- | --- |
| `tmp/pdfs/requirements-01.png` | 需求 PDF 第 1 页渲染图。 |
| `tmp/pdfs/requirements-02.png` | 需求 PDF 第 2 页渲染图。 |
| `tmp/pdfs/requirements-03.png` | 需求 PDF 第 3 页渲染图。 |
| `tmp/pdfs/requirements-04.png` | 需求 PDF 第 4 页渲染图。 |
| `tmp/pdfs/requirements-05.png` | 需求 PDF 第 5 页渲染图。 |
| `tmp/pdfs/requirements-06.png` | 需求 PDF 第 6 页渲染图。 |
| `tmp/pdfs/requirements-07.png` | 需求 PDF 第 7 页渲染图。 |
| `tmp/pdfs/requirements-08.png` | 需求 PDF 第 8 页渲染图。 |
| `tmp/pdfs/requirements-09.png` | 需求 PDF 第 9 页渲染图。 |
| `tmp/pdfs/requirements-10.png` | 需求 PDF 第 10 页渲染图。 |
| `tmp/pdfs/requirements-11.png` | 需求 PDF 第 11 页渲染图。 |

### 9.3 示例书籍：`tmp/sample-books/`

| 文件 | 作用 |
| --- | --- |
| `tmp/sample-books/changan.txt` | 《长安十二时辰》的 ASCII 文件名测试副本。 |
| `tmp/sample-books/长安十二时辰.txt` | 《长安十二时辰》的中文文件名导入测试副本。 |
| `tmp/sample-books/renjian.txt` | 《人间失格》的 ASCII 文件名测试副本。 |
| `tmp/sample-books/人间失格.txt` | 《人间失格》的中文文件名导入测试副本。 |
| `tmp/sample-books/xuezhong.txt` | 《雪中悍刀行》的 ASCII 文件名测试副本。 |
| `tmp/sample-books/雪中悍刀行.txt` | 《雪中悍刀行》的中文文件名导入测试副本。 |
| `tmp/sample-books/moon.txt` | 《月亮与六便士》的 ASCII 文件名测试副本。 |
| `tmp/sample-books/月亮与六便士.txt` | 《月亮与六便士》的中文文件名导入测试副本。 |

### 9.4 图像生成中间件：`tmp/imagegen/`

| 文件 | 作用 |
| --- | --- |
| `tmp/imagegen/splash_logo_chroma.png` | 启动页透明标识的绿色键控源图；最终去背资源为 `assets/splash_logo.png`。 |

## 十、开发工具与代理配置

### 10.1 Git 提交规范

| 文件 | 作用 |
| --- | --- |
| `.husky/commit-msg` | 每次创建 Git commit 时读取提交信息，并执行 commitlint。 |
| `.husky/_/` | `npm install` / `npm run prepare` 自动生成的 Husky 运行文件，不应手工修改。 |

提交信息采用 Conventional Commits 格式，例如：

```text
feat: 增加 EPUB 阅读支持
fix(reader): 修复章节滚动位置恢复
docs: 更新项目结构说明
```

### 10.2 `.agens/`

| 文件 | 作用 |
| --- | --- |
| `.agens/skills/chinese-code-style/SKILL.md` | 中文代码风格辅助规则正文。 |
| `.agens/skills/chinese-code-style/agents/openai.yaml` | 上述 Skill 的代理展示与调用配置。 |

### 10.3 `.idea/`

| 文件 | 作用 |
| --- | --- |
| `.idea/modules.xml` | IntelliJ 工程模块列表。 |
| `.idea/libraries/Dart_SDK.xml` | IntelliJ 的 Dart SDK 库索引配置。 |
| `.idea/libraries/KotlinJavaRuntime.xml` | IntelliJ 的 Kotlin/Java Runtime 库配置。 |
| `.idea/runConfigurations/main_dart.xml` | 从 `lib/main.dart` 启动 Flutter 的运行/调试配置。 |
| `.idea/workspace.xml` | 当前开发者的 IDE 窗口、任务和工作区状态，通常属于本机状态。 |

## 十一、自动生成文件维护规则

- 修改 Drift 表结构后，编辑 `lib/database/app_database.dart`，再运行 `dart run build_runner build --delete-conflicting-outputs` 更新 `app_database.g.dart`。
- 不要手工编辑 `.dart_tool/`、`build/`、`android/.gradle/`、`android/.kotlin/` 和 `ios/Flutter/ephemeral/`。
- `GeneratedPluginRegistrant.*`、`.flutter-plugins-dependencies`、`Generated.xcconfig` 和 `flutter_export_environment.sh` 由 Flutter 工具维护。
- 修改 `package.json` 中的 Node 工具依赖后，应运行 `npm install` 并提交更新后的 `package-lock.json`。
- 克隆仓库后运行 `npm install` 会通过 `prepare` 脚本自动安装 Husky hooks。
- 修改 `pubspec.yaml` 中的 `flutter_native_splash` 配置后，运行 `dart run flutter_native_splash:create` 重新生成 Android 和 iOS 启动资源，并确认 `NormalTheme` 背景仍为 `#F7F4EE`。
- `android/local.properties` 含本机 SDK 路径，不应作为跨机器配置依据。
- `tmp/` 中的资料可用于开发和验收，但运行时代码不得依赖这些文件。
- 新增、删除或移动业务文件时，应同步更新本项目结构文档。
