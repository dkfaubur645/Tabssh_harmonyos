# Iconoir 图标规范与来源

## 统一规则

- 应用启动图标以及全部界面 SVG 来自 [Iconoir](https://iconoir.com/) 官方 `iconoir@7.12.1` 包。
- Iconoir 使用 MIT License，当前资产统一为 24×24、`stroke-width="1.5"`、`fill="none"` 的线性图标。
- 禁止自绘、Emoji 和 Unicode 字符图标。新增图标从同版本 Iconoir regular 目录提取并登记。
- ArkUI 对 stroke 图标统一使用 `colorFilter(BlendMode.SRC_IN)`；不得用 `fillColor` 重绘，也不得修改原始路径。
- 默认配色模式根据功能位置稳定分配蓝、青、紫、绿、橙、玫红等颜色。设置为单色后，`IconUtils.resolveIconColor()` 对所有图标统一覆盖。
- 图标容器保持透明，不给图标单独增加实色方块或圆形填充背景；颜色直接赋给 Iconoir SVG 线条。
- 页面卡片、文字按钮和选中态可保留自身背景，这些属于信息层级与点击反馈，不属于图标背景。
- App 启动图标的动态图标变体沿用 Iconoir `terminal.svg` 路径，仅改变线条颜色；运行规则和 AppGallery 配置见 `DYNAMIC_APP_ICON.md`。

## 资源映射

| 项目资源 | Iconoir 官方文件 | 用途 |
|---|---|---|
| `ft_back.svg` | `arrow-left.svg` | 返回 |
| `ft_delete.svg` | `trash.svg` | 删除 |
| `ft_file.svg` | `page.svg` | 文件 |
| `ft_folder.svg` | `folder.svg` | 文件夹 |
| `ft_new_folder.svg` | `folder-plus.svg` | 新建/添加 |
| `ft_up.svg` | `nav-arrow-up.svg` | 上级/箭头 |
| `refresh.svg` | `refresh.svg` | 刷新 |
| `settings_cpu.svg` | `cpu.svg` | CPU/Redis |
| `settings_display.svg` | `computer.svg` | 显示/工作台 |
| `settings_folder.svg` | `folder.svg` | 目录 |
| `settings_info.svg` | `info-circle.svg` | 信息 |
| `settings_language.svg` | `language.svg` | 语言 |
| `settings_monitor.svg` | `database-monitor.svg` | 监控 |
| `settings_network.svg` | `network.svg` | 网络 |
| `settings_palette.svg` | `palette.svg` | 主题与配色 |
| `settings_person.svg` | `user-circle.svg` | 用户/分组 |
| `settings_privacy.svg` | `page-edit.svg` | 文档/笔记 |
| `settings_remark.svg` | `message-text.svg` | 文本处理 |
| `settings_router.svg` | `wifi.svg` | 路由/无线网络 |
| `settings_server.svg` | `server.svg` | 主机/服务器 |
| `settings_shield.svg` | `shield-check.svg` | 安全 |
| `settings_terminal.svg` | `terminal.svg` | 终端 |
| `settings_timer.svg` | `timer.svg` | 时间/历史 |
| `settings_tune.svg` | `settings.svg` | 设置 |
| `iconoir_toolbox.svg` | `suitcase.svg` | 工具箱 |
| `iconoir_xmark.svg` | `xmark.svg` | 关闭当前工具 |
| `iconoir_slash.svg` | `slash.svg` | 工具打开时禁用页面级返回 |
| `settings_update.svg` | `refresh-double.svg` | 同步/导入导出 |
| `sr_add.svg` | `plus.svg` | 添加监控设备 |
| `sr_plug.svg` | `ev-plug.svg` | 连接监控 |
| `sr_plug_disconnected.svg` | `ev-plug-xmark.svg` | 断开监控 |
| `sr_switch.svg` | `network-reverse.svg` | 切换设备 |
| `app_icon_iconoir.svg` | `terminal.svg` | 应用启动图标 |

## 配色设置

- `colorful`：默认模式，各功能位置使用稳定的多色序列，不在重绘时随机跳色。
- 单色覆盖：蓝、青、紫、绿、橙、玫红、灰。
- 偏好键：`iconColorMode`，通过 Preferences 持久化，并同步到 AppStorage。
- stroke 图标处理参考 `E:\Visual_Studio_Code\11_Rustdesk_harmonyos\docs\UI.md` 的“SVG图标主题适配”规则。

## 审计

`scripts/audit_project.ps1` 检查 rawfile 中包含 77 个 Iconoir SVG，均保持 1.5 线宽/currentColor stroke。监控未连接时显示 `link` 并逆时针旋转 45°，连接后显示 `link-slash` 作为断开动作；设备网页入口使用 `open-in-browser`。页面内功能图标优先保持唯一，返回与下拉箭头等通用导航标记除外。
