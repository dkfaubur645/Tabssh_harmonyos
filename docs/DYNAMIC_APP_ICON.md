# 动态 App 图标

## 行为

- 图标配色为 `colorful` 时，应用首次启动和每次回到前台都会检查日期并调用 `AppGalleryKit.appInfoManager.queryDynamicIcons()`；进程跨天后也会重新选择。
- 使用 Unix 日序号对可用动态图标取模，同一天选择保持稳定，跨日后自动选择下一项；不会在一次启动中反复闪烁。
- 选择固定颜色时，立即查找对应颜色的动态图标并固定选择。
- 如果设备、地区、应用市场或调试安装没有动态图标数据，构建脚本会按本地日期把当天单色变体写入应用与 Ability 清单。调试包安装后至少能显示当天颜色；无需再使用双色回退图标。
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

AppGallery 如果要求 PNG，应从这些 1024×1024、88 线宽的单色 SVG 等比例导出为平台要求的正方形尺寸，不修改路径形状。高分辨率整数坐标与加粗线条用于减轻启动器栅格化后的模糊感。

为避免透明图标在线框区域显得发灰，当前 7 个发布变体和 USB 回退图标在保持色相关系不变的前提下统一压深约 18%。

## 限制

HarmonyOS 不保证普通应用在完全未运行时获得精确的 24 小时后台执行窗口。因此这里采用“按日期确定颜色，并在应用启动、回到前台或用户修改配色时同步”的方式。应用市场动态图标目录不可用时，桌面图标不能由普通调试包在运行时任意替换，此时随下一次按日构建/安装更新颜色。
