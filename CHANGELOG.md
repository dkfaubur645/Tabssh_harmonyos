# Changelog

All notable changes to TabSSH / OpenTabSsh should be documented in this file.

This project aims to follow a simple, human-readable changelog format and semantic versioning where possible.

## Unreleased

- 发布候选调试包更新为 `0.2.1`：完成全页面明暗主题文字对比度审计，新增危险、警告、成功、信息等自适应语义文字色；装饰色仅用于图标、线条、状态点和图表。
- 选中控件统一使用高对比 `controlBg/controlText`，修复自定义强调色、浅黄/浅青/浅蓝和暗色红字造成的文字不清晰问题。
- 全屏页面卡片保持从 Logo/标题栏下方顶部排列，并新增根容器垂直居中静态检查；关于与设置只显示用户版本号，内部 `versionCode` 不再显示。
- 完成 `0.2.0` 全量构建及 `0.2.1` 增量构建；`0.2.1` Real HAP 已覆盖安装到 arm64 USB 手机并通过 9/9 启动冒烟。
- 将“局域网传输”和“发现局域网设备”从工具箱拆分为独立功能：前者通过手机端 HTTP 下载服务分享所选文件，后者扫描当前 IPv4 网段内的 SSH/HTTP/HTTPS 服务。
- 工具箱改为更紧凑的三列小图标卡片，工具运行与输出卡片移到全部工具列表之后。
- 修复不带路由参数的两个普通工具箱入口触发空对象访问、导致应用退出的问题；局域网带参入口行为保持不变。
- 完成可见功能逻辑审计：工作台的凭据管理、Redis、本地文件/SFTP、LAN 发现和运维备忘均改为可运行页面或真实服务。
- 终端字体、字号、扩展键，文件自动保存/压缩/大小限制，缓存统计/清理和文件占用统计全部接入 Preferences 持久化或实际文件系统逻辑。
- 连接编辑新增 Auto/IPv4/IPv6 选择，native Core 按设置限制 `getaddrinfo` 地址族；连接后脚本在 PTY 打开后自动发送。
- 清理页面中的开发中/待接入文案，并将项目审计扩展为 136 项逻辑与接线检查。
- 监控页升级为手动连接/断开的持续 SSH exec 会话，使用 Netdata 风格 KPI、折线图、自动刻度与密集网格实时显示；设备切换使用贴近按钮的小型浮层并按最近连接排序，切换后不自动连接。
- 修复监控状态仅在切换页面后刷新；采样状态显式进入 ArkUI 响应链。百分比进度条关闭平滑效果，避免每次采样都从零播放动画。
- 终端应用浅色白底/深色黑底与透明 Span 背景，新增蓝色块状光标；字号、行高、字距和 PTY 列宽进一步压缩。
- 修复终端 IME 关闭后不能再次唤起、输入后自动关闭、已显示时重复唤起闪动、系统键盘覆盖扩展键盘和开关键盘造成 PTY 空白区的问题。
- 终端自动滚动改为“手动滚动后暂停，新输出时恢复”，内容可延伸至顶部渐变覆盖层与底部独立磨砂扩展键下方。
- 扩展按键移除系统 BlurStyle，改为 75% 主题色的自定义半透明磨砂、细高光边框和轻阴影；监控首次进入默认选中最近使用设备。
- 扩展键盘移除固定 `Ctrl-C` / `Ctrl-D` 按钮，改为一次性高亮的 `Ctrl` 修饰键，与手机英文键盘 A–Z 组合产生对应控制码。
- 扩展键盘增加可叠加锁定的 `Alt`、`Shift`，任意组合在输入下一个字符后自动解除；方向键恢复为 `← ↑ ↓ →` 标签。
- 扩展键盘补齐 Enter、Backspace、Insert、Delete、Page Up/Down 和 F1–F12，并为方向、编辑、功能键生成支持修饰参数的标准 VT/xterm 序列。
- 新增 `docs/TERMINAL_UI_BASELINE.md`，沉淀可供其他 HarmonyOS 项目复用的终端配色、字体、焦点、键盘避让和滚动配置。
- 使用 HarmonyOS Asset Store 按连接加密保存 SSH 密码与私钥口令；RDB、日志和导出继续保持脱敏，连接/重连时按需读取，删除连接时同步清理凭据。
- 关于页新增可持久化的“调试时屏幕常亮”开关，仅作用于应用窗口。
- 设置页移除独立“关于”入口，将版本、Native Core、开发状态和调试常亮直接展开在原关于容器中；调试常亮默认开启。
- 终端显示容器改为直接承接软键盘输入，移除可见输入框与发送按钮；扩展键盘改为主题匹配的透明线框文字键，并通过不抢焦点与串行输入队列保持连续输入。
- 监控页直接读取连接页的已保存 SSH profiles，复用安全凭据与 HostKey 流程并可点击直连，不再维护隔离的监控设备来源。
- 终端顶部与扩展键盘区域改为透明覆盖风格，状态栏下方保持终端底色；点击终端显式请求系统 IME，使用 RESIZE 模式让扩展键盘随系统键盘上移，并压缩终端行距。
- 监控设备点击改为独立 SSH 认证探测，不打开交互 PTY；卡片显示检测中、SSH 在线、认证失败或 HostKey 待确认状态，检测后立即释放会话。

### Added

- Added four-artifact CI build flow for HarmonyOS/OpenHarmony named packages across `arm64-v8a` and `x86_64`.
- Added MIT `LICENSE` file.
- Added `NOTICE` with copyright, trademark, platform, and unofficial-project notices.
- Added `THIRD_PARTY_NOTICES.md` dependency and redistribution inventory.
- Added `SECURITY.md` security reporting policy.
- Added `CODE_OF_CONDUCT.md` community rules.
- Added `CONTRIBUTING.md` contribution guide.
- Added `SUPPORT.md` support policy.
- 建立统一的接力、路径、构建测试、清理、备份、审计和 GitHub 发布规范。
- 新增固定版本双 ABI zlib/OpenSSL/libssh2 构建、真实 HAP stage 和 real-marker 验包脚本。
- 编码 libssh2 非阻塞握手、HostKey SHA256 阻断/确认、密码/私钥认证、PTY、SFTP list 和断开清理；尚待真实构建与端到端验证。
- 新增基础 ANSI/VT 网格、输出轮询和控制键；端口转发不再呈现 Mock 成功。
- 新增并收敛 GitHub 托管 `ubuntu-latest` 手动最小 HAP 格式 workflow，先验证 unsigned HAP zip 和双 ABI `libentry.so`。
- 首页工作台与连接页接入连接分组管理入口，连接页增加分组筛选芯片；已通过 HAP 编译、安装和首屏可见性检查，仍待完整设备点击证据。
- 连接仓库接入 HarmonyOS `relationalStore` RDB，保存分组、主机配置、收藏、排序、HostKey 元数据和连接统计，写库前清空密码与私钥口令。
- 连接页新增搜索命中高亮、批量模式、批量收藏/取消收藏、批量移组和批量删除；仍待逐项设备点击和跨重启验证。
- 应用开启全屏布局、透明系统栏、窗口隐私保护和系统避让区 padding；仍待多设备全屏避让矩阵。
- 新增访问日志摘要页、RDB `connection_audit_logs` 表和工作台入口；当前只记录认证结果、批量操作和分组变更摘要，不记录命令输出或凭据。
- 所有已注册 ArkUI 页面接入全屏避让区 padding；最新 Real HAP 已完成单台 x86_64 模拟器多页无凭据 UI hierarchy 抽样。
- 访问日志页新增 summary-only JSON 导出入口，可唤起系统保存选择器并使用 `opentabssh-audit-*.json` 默认文件名。
- 访问日志页新增本地事件筛选芯片，对齐 Android Filter 入口。
- 新增连接历史页，对齐 Android 只读历史视图，基于 RDB profile 统计字段展示历史主机、成功主机和失败记录。
- 新增连接导入导出页，对齐 Android Import / Export 的安全核心路径，支持 OpenSSH config 与脱敏 JSON 连接备份导入/导出。
- 新增工具箱页，并从工作台右上角和“设置 / 工具 / 工具箱”接入；首批纯 ArkTS / 纯 HarmonyOS 工具支持 JSON 格式化/压缩、Base64 编解码、FNV-1a 快速校验、文本统计、颜色转换、单位换算、系统/存储/IP 基础信息、访问审计跳转、默认网络/DNS/网关摘要、TCP 连通性探测、端口扫描、HTTP 下载样本测速、Nginx 配置摘要和 QR 负载摘要。
- 新增应用级浅色/深色主题偏好和中文/English 语言偏好，当前覆盖首页主壳、工作台、设置 Tab、设置页、工具箱页、关于、终端设置、连接历史、访问日志、连接分组和连接导入导出页。
- 底部 Tab 胶囊导航接入浅色/深色主题色板，并增加底部安全距离与内容区预留，避免与页面底部控件或手势条重叠。
- 新增 `BuildInfo.ets` 和 `scripts/update_build_info.ps1`，构建脚本刷新版本号与构建时间，关于页展示应用版本和构建时间。
- 第四个底部 Tab 改为“设置”，并将主题/语言、文件、缓存、终端、工具和关于分组直接展开到主 Tab。
- 连接编辑、终端、SFTP 和端口转发页面接入应用主题色板与中文/English 双语刷新。

### Changed

- Documented that the project is independent and not an official Huawei, HarmonyOS, OpenHarmony, OpenSSH, SSH, or libssh2 project.
- Documented that proprietary SDKs, signing materials, credentials, and third-party binaries must not be committed unless redistribution rights and notices are confirmed.
- Updated build configuration to support separate ABI artifacts.
- 明确当前版本是 Mock SSH 工程骨架，真实 SSH/SFTP/转发尚未完成。
- 统一 Bundle 文档为 `com.open.tabssh`。
- 构建和测试统一迁移到工作区共享 `99_Temp` 的项目专属子目录。
- 将 TabSSH Web、Android、Desktop 三份上游源码浅克隆到 `99_Temp\tabssh_reference` 供对照，不纳入本仓库。
- 访问日志和 RDB 文档状态更新为“新增分组与分组变更摘要已通过基础强停重启回显”，不再笼统写成跨重启完全未验。
- `stage_project_for_build.ps1` 清理旧 stage 时增加重试与空目录镜像兜底，降低 Windows 深路径缓存导致的无人值守构建失败。
- 工作台右上角入口改为工具箱，不再跳转系统设置。
- 工作台主机列表改为直接显示已保存主机信息和连接按钮，不再通过“主机列表”动作切换到连接 Tab。
- 顶部 Logo/标题区改为 RustDesk HarmonyOS 风格的半透明渐变过渡，底部 Tab 区保留半透明 Thin blur 胶囊；全局浅色/深色色板同步调整为更清透的 `#F0F4FA` / `#171A1E` 基底。

### Fixed

- Replaced ArkTS-incompatible standard library usage in connection profile normalization.
- Added missing build targets needed by the CI matrix.
- Improved HAP artifact discovery and packaging verification in CI.
- Mock unsigned HAP 已通过仓库外构建并验证双 ABI native entries。
- Mock fallback 已在 x86_64 模拟器覆盖安装、冷启动并完成无凭据 UI hierarchy 冒烟。
- 真实连接测试定位到同步 N-API 导致的 ArkUI `APP_INPUT_BLOCK`；将 connect/openShell/SFTP list 迁移到 async work / Promise，并修复连接编辑返回后的列表刷新。

### Security

- Added explicit rules against committing SSH credentials, private keys, tokens, signing materials, SDK archives, and sensitive logs.
- 移除源码中的示例密码，凭据仅允许在测试运行内存中使用。
- 修复全屏顶部覆盖层吞掉设置 Tab 滚动手势的问题，空白覆盖层改为透明命中。

## 0.1.0

### Added

- Initial TabSSH / OpenTabSsh HarmonyOS ArkTS + Native C++ project skeleton.
- UI structure for connection management, terminal placeholder, SFTP placeholder, settings, and about pages.
- Native N-API bridge structure.
- Explicit Mock native fallback when real SSH third-party libraries are absent.
# 2026-08-25 监控与输入

- 新增原生 SSH exec 命令通道，监控不再借用交互式终端。
- 监控页共享保存的设备与安全凭据，采集在线状态、CPU、内存、磁盘、网络速率和运行时间。
- 终端透明输入目标扩展为整个终端画面，修复点击画面无法唤起系统键盘的问题。
# 0.1.42

- 工具箱改为紧凑三列图标卡片，仅保留独立多彩图标与名称，移除重复色块、副标题和强制单色滤镜。
- 工作台入口、底部导航、监控和设置采用 SVG Repo 多彩图标；修复监控/设置图标语义错误及字符删除图标。
- 新增 SVG 真实性、来源映射和专属图标静态审计，并修复 USB 断连时安装烟测误报通过的问题。
# 0.1.46

- 完成 20 个页面的视觉一致性审计，并以工作台、连接、监控、设置和工具箱实机截图复核。
- 一级入口与底部导航统一为同尺寸圆角底色图标容器；监控顶部操作统一点击区域和图标画布。
- 删除自绘监控连接/断开图标，改用 SVG Repo CC0 的添加、切换、连接和断开资源。
- 蓝色交互按钮统一为主题感知的淡蓝底与蓝色文字，危险操作继续使用红色。
# 0.1.50

- 将启动图标及全部 29 个界面 SVG 全量迁移到 Iconoir 7.12.1 regular；统一 24×24、1.5 线宽和 stroke `colorFilter` 渲染，删除旧多彩图标与混合图标库资产。
- 新增图标配色偏好：默认稳定多彩，以及蓝、青、紫、绿、橙、玫红、灰七种全局单色覆盖；设置持久化并即时刷新主界面。
- 图标格式与颜色处理遵循 RustDesk HarmonyOS 的 stroke/fill 审计经验，禁止重绘路径和混用 `fillColor`。
- 无线安装到 `192.168.8.152:36169`；修复安装烟测使用 `-NoLaunch` 时仍错误检查 PID。
