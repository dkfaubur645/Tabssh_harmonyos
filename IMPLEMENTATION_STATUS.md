# 当前实现状态（2026-08-26）

## 可以直接测试

- 导入 DevEco Studio（仓库外 stage）
- 构建 Mock entry 模块
- 启动 OpenTabSsh
- 首页查看示例连接
- 新建/编辑连接
- 打开 Terminal 页面
- Terminal 输入 mock 命令
- 打开 SFTP mock 列表（明确标识）
- 查看端口转发开发中提示（不会创建 Mock 成功记录）
- 查看 native version
- 在 x86_64 模拟器验证基础 ANSI/VT 网格和 Mock `pwd` 输出
- 在 x86_64 模拟器通过隔离回环测试端验证 HostKey 首次/变化阻断、密码认证、PTY、真实 channel 命令和 SFTP 根目录列表
- 在外部 IPv6 Windows OpenSSH 验证 ECDSA HostKey、密码认证、PTY、命令输出、SFTP 列表、异步关闭与再次连接
- 在 x86_64 模拟器验证四标签悬浮底栏、连接/监控/我的/系统设置参考页和 54–62 vp 紧凑选项行
- 在 x86_64 模拟器通过回环内存 SFTP 端验证上传/下载回读一致、建目录、改名、`0644`、文件/空目录删除
- arm64 USB 真机连接 IPv6 SSH、完成密码认证并打开 PTY
- 监控页直接读取已保存设备和加密凭据，使用独立 SSH exec 通道采集 CPU、内存、磁盘、网络速率与 uptime
- HostKey 首次确认/变更拦截后持久化指纹、算法和信任时间，后续连接与监控复用
- 终端浅色白底/深色黑底、透明文字背景、蓝色可见光标、紧凑等宽字体和扩展键独立磨砂样式
- 终端整区点击唤起 IME、重复唤起抑制、键盘/导航条避让、稳定 PTY 网格、手动浏览和新输出恢复自动滚动
- 扩展键使用 75% 自定义半透明磨砂，不调用系统 BlurStyle；Ctrl/Alt/Shift 可叠加锁定、高亮显示并在下一个字符或特殊键后解除
- SSH/TUI 特殊键已包含 Esc、Tab、Enter、Backspace、Insert、Delete、Home、End、PgUp/PgDn、四方向键和 F1–F12，并生成标准 VT/xterm 修饰序列
- 监控页手动连接/断开、最近设备优先浮层切换、实时响应式刷新、Netdata 风格指标与图表；百分比条刷新不播放从零动画

## 已编码、尚不能标记完成

- HarmonyOS Asset Store 密码/私钥口令安全存储已编码并用于连接/监控，仍需补覆盖升级和异常路径专项证据
- 关于区域调试常亮开关，默认开启
- 双架构固定依赖构建/manifest/真实 HAP 脚本
- libssh2 非阻塞握手、HostKey、密码/私钥认证、PTY、SFTP list/写操作、清理
- HostKey 首次信任与变化警告 UI
- 基础 ANSI/VT 网格和控制键（不是完整 xterm）
- `connect`、`openShell`、`sftpList`、`read`、`write`、`resize`、`closeChannel`、`disconnect` N-API async work / Promise（已完成 x86_64 流量回归）

## 尚未实现，不能标记完成

- 私钥认证的 arm64 真机成功证据
- 真实终端模拟器
- 真实端口转发
- SFTP 大文件/中断恢复、系统保存选择器自动化和外部服务器写操作证据
- 安全凭据存储的保存后强停/重启、覆盖升级和异常路径真机证据
- 异步取消、重连退避和全部断开清理路径
- 监控长时间运行、网络切换、异常断线和多类 Linux/BusyBox 主机兼容矩阵

## 验收规则

真实 SSH 完成前必须以实际服务器、真实终端输出、SFTP 文件校验、端口转发流量和断开后的资源清理为证据。每次重要修改执行一次完整基线审计、构建和相关设备功能检查；不得以 Mock 返回、页面存在或函数名存在代替端到端结果。
