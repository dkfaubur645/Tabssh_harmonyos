# 当前仓库状态

更新时间：2026-08-26

## 定位

`Tabssh_harmonyos` 是面向 HarmonyOS / OpenHarmony 的 OpenTabSsh 原生 SSH 客户端工程，使用 ArkTS / ArkUI 与 Native C++ N-API。当前基础功能已在 arm64 USB 真机运行：IPv4/IPv6 密码 SSH、PTY 终端、安全凭据读取、已保存设备监控和主题化界面；仍不是完整 xterm、Netdata 或全功能桌面 SSH 客户端。

## 当前工程信息

- `oh-package.json5`：`modelVersion` 为 `6.1.1`，工程名为 `10_tabssh_harmonyos`，版本字段为 `0.1.0`。
- 技术栈：HarmonyOS ArkTS / ArkUI + Native C++ N-API。
- 许可证：MIT。

## 当前能力边界

- 已验证：固定双 ABI 依赖、真实 libssh2 Core、HostKey 确认、密码认证、PTY、IPv4/IPv6、终端输入/滚动、arm64 USB 安装和真实连接。
- 已实现：密码与私钥口令使用 HarmonyOS Asset Store 独立加密保存；RDB、日志、导出和文档保持脱敏，应用连接与监控按需读取。
- 监控：从同一保存设备仓库选择目标，手动连接/断开，保持独立 SSH exec 会话，实时展示 CPU、内存、磁盘、网络和 uptime；设备切换不自动连接。
- 终端视觉与交互的可复用配置见 `TERMINAL_UI_BASELINE.md`。
- 扩展键盘采用 75% 自定义半透明按键磨砂；Ctrl/Alt/Shift 支持单独或组合锁定，手机键盘字符及方向/编辑/F1–F12 特殊键发送后自动解除。
- 未完成：完整 xterm/复杂 TUI 矩阵、私钥认证真机证据、三类转发真实流量、SFTP 大文件与中断恢复、后台长期运行和发布商店流程。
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
