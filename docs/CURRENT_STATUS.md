# 当前仓库状态

更新时间：2026-08-29

## 定位

`Tabssh_harmonyos` 是面向 HarmonyOS / OpenHarmony 的 OpenTabSsh 原生 SSH 客户端工程，使用 ArkTS / ArkUI 与 Native C++ N-API。当前基础功能已在 arm64 USB 真机运行：IPv4/IPv6 密码 SSH、PTY 终端、安全凭据读取、已保存设备监控和主题化界面；仍不是完整 xterm、Netdata 或全功能桌面 SSH 客户端。

## 当前工程信息

- `oh-package.json5`：`modelVersion` 为 `6.1.1`，工程名为 `10_tabssh_harmonyos`；当前构建版本由 `AppScope/app.json5` 和 `BuildInfo.ets` 统一维护，界面不显示内部升级代码。
- 技术栈：HarmonyOS ArkTS / ArkUI + Native C++ N-API。
- 许可证：MIT。

## 当前能力边界

- 已验证：固定双 ABI 依赖、真实 libssh2 Core、HostKey 确认、密码认证、PTY、IPv4/IPv6、终端输入/滚动、arm64 USB 安装和真实连接。
- 已实现：密码与私钥口令使用 HarmonyOS Asset Store 独立加密保存；RDB、日志、导出和文档保持脱敏，应用连接与监控按需读取。
- 监控：从同一保存设备仓库选择目标，手动连接/断开，保持独立 SSH exec 会话，实时展示 CPU、内存、磁盘、网络和 uptime；设备切换不自动连接。
- 终端视觉与交互的可复用配置见 `TERMINAL_UI_BASELINE.md`。
- 本地终端复用 SSH 终端界面；系统拒绝应用启动完整 PTY 时进入沙箱 Shell，支持应用可见文件操作、`ping`、`nslookup`、`ip` 和从终端发起 SSH 客户端连接。
- 工具箱打开期间提供带六位临时口令的局域网远程沙箱终端，监听实际设备 IPv4 的 `8022/tcp`；支持 `appinfo` 查询进程、沙箱、系统、网络接口和能力。该接口不是 SSH Server，不提供系统级 Shell 权限。
- 扩展键盘采用 75% 自定义半透明按键磨砂；Ctrl/Alt/Shift 支持单独或组合锁定，手机键盘字符及方向/编辑/F1–F12 特殊键发送后自动解除。
- 页面配色已统一为明暗自适应语义色；正文不直接使用随机图标色，选中控件使用高对比 `controlBg/controlText`。页面根卡片保持从 Logo/标题栏下方顶部排列，规则见 `COLOR_CONTRAST_AUDIT.md`。
- 2026-08-29 完成签名 Real HAP `0.3.68 (151)` 构建；SHA256 为 `8D61CAD7BC889C350D5BA98D3BBC693ACA9EFE20F508700D8EE96C1345B63E19`，真实 Core 构建与验包通过。上一安装版本 `0.3.67 (150)` 已在 x86_64 虚拟机通过安装冒烟 9/9；远程沙箱终端已通过 HDC 端口转发从电脑侧认证并真实执行 `appinfo`。
- 已通过逻辑审计：所有已注册页面可达，工作台可见动作均有实际路由或服务；IPv4/IPv6 模式已贯通到 native `getaddrinfo` 地址族，连接后脚本已真实写入 PTY。
- 尚需验证而非界面占位：复杂 TUI 兼容矩阵、私钥认证多服务器证据、三类转发真实流量、SFTP 大文件/中断恢复、后台长期运行和商店发布。
- 禁止把凭据、签名口令、连接地址或包含隐私的设备日志写入源码、文档和提交记录。

## 当前分支和备份

- `main`：当前主工作分支。
- `backup`：`main` 的快照备份分支。
- `.github/workflows/force-backup-main.yml`：手动输入 `YES` 后，把 `main` 当前提交强制覆盖到 `backup`。

## 文档入口

- `docs/AGENT_HANDOFF.md`：当前事实、边界和第一执行序列。
- `docs/README.md`：文档阅读顺序。
- `docs/WORKSPACE_PATHS.md`：唯一允许的构建、测试、日志、备份和清理路径。
- `docs/PROGRESS.md`：已实现与未实现功能。
- `docs/ANDROID_TO_HARMONY_MAPPING.md`：Android 版能力矩阵和当前 HarmonyOS 对齐状态。
- `docs/CORE.md`：Mock / 真实 Native Core 架构和安全要求。

## 合规边界

- 不提交私钥、签名证书、SDK 压缩包、专有 SDK 文件、凭据、token、包含敏感信息的设备日志或用户连接信息。
- 不宣称未完成或未端到端验证的真实 SSH、SFTP、转发、持久化或安全存储能力已经完成。
- HarmonyOS、OpenHarmony、Huawei、SSH、OpenSSH、libssh2 等名称仅用于兼容、构建或平台识别。

任何功能、路径、构建、测试或发布状态变化，都必须同步更新本文件、根 README 和相关专项文档。真实功能只能以端到端证据标记完成。
## 当前视觉与图标状态

- 界面 SVG 与启动图标统一采用 Iconoir 7.12.1 regular；图标容器无填充背景，线条支持多彩或固定色覆盖。
- 多彩启动图标按日切换色彩，固定配色保持选择颜色；配色规则见 `DYNAMIC_APP_ICON.md`。
- 全页面正文使用高对比主题语义色，图标颜色不直接充当正文色；规则和静态检查见 `COLOR_CONTRAST_AUDIT.md`。
- 工具箱使用带四字以内说明的紧凑图标网格；搜索框和单项分类选择器同处一行。打开工具后，工具面板替换本机卡片、搜索、分类和图标列表，关闭后恢复；逻辑和可视化规则见 `TOOLBOX_LOGIC_AUDIT.md`。
