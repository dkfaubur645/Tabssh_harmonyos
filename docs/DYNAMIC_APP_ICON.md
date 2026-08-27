# 动态 App 图标

## 行为

- 图标配色为 `colorful` 时，应用每次启动会调用 `AppGalleryKit.appInfoManager.queryDynamicIcons()`。
- 使用 Unix 日序号对可用动态图标取模，同一天选择保持稳定，跨日后自动选择下一项；不会在一次启动中反复闪烁。
- 选择固定颜色时，立即查找对应颜色的动态图标并固定选择。
- 如果设备、地区、应用市场或调试安装没有动态图标数据，安全回退到清单中的蓝色命令箭头与玫红色光标组合 `app_icon_iconoir.svg`，因此 USB 包至少会显示稳定的多彩图标。
- 自定义系统主题正在接管桌面图标时，系统可能拒绝切换；应用不会因此启动失败。

## AppGallery 配置

动态图标由华为应用市场服务下发，不能由普通三方应用直接把 HAP 内任意图片设置为桌面图标。发布前需要在 AppGallery Connect 为 `com.open.tabssh` 建立动态图标，并让 `iconId` 或 URL 包含以下任一颜色标识：

| 颜色 | 建议 iconId | 上传源文件 |
|---|---|---|
| 蓝 | `opentabssh-blue` | `app_icon_dynamic_blue.svg` |
| 青 | `opentabssh-cyan` | `app_icon_dynamic_cyan.svg` |
| 紫 | `opentabssh-purple` | `app_icon_dynamic_purple.svg` |
| 绿 | `opentabssh-green` | `app_icon_dynamic_green.svg` |
| 橙 | `opentabssh-orange` | `app_icon_dynamic_orange.svg` |
| 玫红 | `opentabssh-rose` | `app_icon_dynamic_rose.svg` |
| 灰 | `opentabssh-gray` | `app_icon_dynamic_gray.svg` |

AppGallery 如果要求 PNG，应从这些 Iconoir 24×24、1.5 线宽 SVG 等比例导出为平台要求的正方形尺寸，不修改路径形状。

为避免透明图标在线框区域显得发灰，当前 7 个发布变体和 USB 回退图标在保持色相关系不变的前提下统一压深约 18%。

## 限制

HarmonyOS 不保证普通应用在完全未运行时获得精确的 24 小时后台执行窗口。因此这里采用“按日期确定颜色，并在应用启动或用户修改配色时同步”的方式；它能保证 24 小时周期内颜色稳定，下一次进入应用时完成跨日更新。
