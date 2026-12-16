<p align="center"><img src="Artwork/Vellune.png" width="96" height="96" alt="Vellune"></p>
<h1 align="center">Vellune</h1>
<p align="center">随手复制，随时找回。为 macOS 设计的原生剪贴板管理器。</p>
<p align="center"><a href="README.md">English</a> · <a href="docs/privacy.zh-CN.md">隐私与存储</a> · <a href="docs/acceptance.zh-CN.md">测试与验收</a> · <a href="LICENSE">MIT 许可</a></p>

[![macOS 构建和测试](https://github.com/zacharyhuo/Vellune/actions/workflows/macos.yml/badge.svg?branch=main)](https://github.com/zacharyhuo/Vellune/actions/workflows/macos.yml)

按 **⇧⌘C** 打开历史记录。点击放大镜或按 **⌘F** 展开搜索。按 **回车** 复制选中项，按 **⌥回车** 粘贴到之前的应用。Vellune 基于 [Maccy](https://github.com/p0deje/Maccy) 开发，用 SwiftUI 和 AppKit 实现，历史记录保存在这台 Mac 上。

![Vellune 简体中文深色界面，显示来自备忘录、预览和 Safari 的卡片](Artwork/Panels/dark-zh.png)

[更多面板与设置截图](docs/interface.md)

## 让面板适应你的习惯

- 在 **面板** 中选择卡片的展示位置。卡片始终横向排列，默认在屏幕中央淡入，也可从顶部或底部滑出。还可以切回经典列表。拖动边缘即可调整大小。面板和卡片共用液态玻璃开关，默认开启。macOS 26 使用原生 Liquid Glass，macOS 14 和 15 使用系统材质，并尊重“减弱动态效果”和“降低透明度”。
- 在 **面板 → 管理标签** 中隐藏或调整标签顺序。点按 **添加标签**，输入名称后用 **+** 多选应用，也可以从正在运行的应用中选择。比如新建 *Dev*，手动选中 Xcode 和 Visual Studio Code。它们的记录仍会出现在「全部」和原有分类中。修改或移除标签不会删除历史，也不会改变「忽略」规则。
- 搜索支持精确、模糊、正则和混合模式，可按文本、链接、图片、文件及固定项目筛选。图片文字由系统 Vision 在本地识别。卡片显示来源应用与图标、复制时间、内容类型和可用快捷键。
- **忽略** 中保留了应用排除列表、仅允许指定应用、忽略剪贴板类型和正则表达式。默认跳过标记为保密、临时或自动生成的内容。[复制来源识别有局限](docs/privacy.zh-CN.md#先决定要记录什么)，处理敏感信息时也可暂停记录。
- **隐私** 中可独立开启触控 ID 或 Mac 密码验证、钥匙串存储、系统支持的截屏隐藏，以及两个定时清理选项。上述功能默认均关闭。两个计时器都能选择预设时长或自定义秒数。
- 开启 **面板 → 多选批量粘贴** 后，按选择顺序用换行、空格、制表符或空分隔符拼接文本。文件和混合内容使用系统多项目剪贴板，接收应用决定能读取哪些项目。
- 开启 **面板 → 模拟输入** 后，可将文本用 Unicode 键盘事件送入之前的应用，系统剪贴板保持不变。需要辅助功能权限。切换应用、开启安全输入或按下修饰键会中断发送。

## 默认快捷键

| 按键或操作 | 功能 |
| --- | --- |
| ⇧⌘C | 打开或关闭面板 |
| ⌘F / ⌃U | 展开搜索 / 清空搜索词 |
| Esc | 收起卡片搜索，再按一次关闭面板 |
| ⌘[ / ⌘] | 切换到上一个或下一个可见标签 |
| ← / → | 切换卡片，搜索时移动光标 |
| ↑ / ↓ | 切换搜索结果或历史记录 |
| ⌘1 到 ⌘9 | 选取对应编号的结果 |
| 回车 / ⌥回车 / ⇧⌥回车 | 复制 / 粘贴 / 粘贴纯文本 |
| ⌥P / ⌥Delete | 固定或取消固定 / 删除选中项 |
| ⌃空格 | 切换预览 |
| ⌘点按或 ⇧ 加方向键 | 多选，需在面板设置中开启 |
| ⌃回车 | 模拟输入选中文本，需在面板设置中开启 |
| ⌥⌘P | 暂停或继续记录 |
| ⌥⌘Delete / ⇧⌥⌘Delete | 清除未固定的历史记录 / 清除全部记录（含固定项） |
| ⌘, / ⌘Q | 打开设置 / 退出 |
| ⌥点按 / ⇧⌥点按菜单栏图标 | 暂停或继续记录 / 跳过下一次复制 |
| 按住 ⇧ 点按废纸篓 | 清除包括固定项在内的全部历史，遵循确认设置 |

在 **设置 → 快捷键** 中修改按键。只有唤起面板的快捷键全局生效，其余自定义快捷键仅在面板打开时生效。复制或粘贴的默认动作仍在 **通用** 中设置。右键点按卡片可以编辑、预览、粘贴、管理固定项，或忽略来自该应用的后续复制。已有记录会保留。面板右上角从左到右依次为清除历史、设置、暂停或继续记录、退出。

## 构建与运行

支持 **macOS 14 及以上版本**，兼容 Apple 芯片与 Intel Mac。目前是开发预览版。CI 构建使用临时签名，未经 Apple 公证，下载后可能受系统安全策略限制。建议使用固定的签名身份在本机构建，特别是准备使用钥匙串时。

1. 下载[源码压缩包](https://github.com/zacharyhuo/Vellune/archive/refs/heads/main.zip)，或用支持 SHA-256 仓库的新版 Git 克隆。
2. 用 Xcode 26.6 或更高版本打开 `Vellune.xcodeproj`，选择 Vellune 和 My Mac。在签名设置中选择自己的开发团队或 Sign to Run Locally，运行项目。
3. 点击菜单栏的叠层图标。建议先在 **忽略** 中排除密码管理器等敏感应用。直接粘贴或模拟输入需要辅助功能授权，请只授权给自己信任的构建。

运行 `Scripts/package.sh` 可以生成通用程序。脚本验证两种架构、签名权限和随包附带的[第三方许可](THIRD_PARTY_NOTICES.txt)，并在 `dist/` 输出 ZIP 和 SHA-256 校验文件。[macOS 工作流](.github/workflows/macos.yml) 在分支推送后生成预览构建，为版本标签创建发布草稿。校验和只能帮助验证文件完整性，无法证明发布者身份。

## 隐私与常见问题

**会导入或修改已有的 Maccy 数据吗？** Vellune 使用独立的应用标识和数据目录。原有 Maccy 的设置和历史保持原样。若快捷键冲突，退出其中一款或修改快捷键即可。

**开启触控 ID 后历史是否已加密？** 身份验证负责打开面板、受保护的设置入口和快捷指令。需要保护落盘内容时请另行开启钥匙串存储。小记录直接存入登录钥匙串，大记录用独立的 AES-256-GCM 密钥加密，密钥存于钥匙串。系统剪贴板中的当前内容仍受 macOS 自身权限规则管理。

**定时清理会误删新复制的内容吗？** 系统剪贴板计时器只针对本次运行期间记录的那次复制，写入计数变化后旧计时器失效。历史清理按最后复制时间计算，保留固定项。如果新时限会立即删除已有记录，应用会先请你确认。

**屏幕共享时一定能隐藏吗？** 部分现代录屏软件使用 ScreenCaptureKit，可能忽略窗口共享限制。分享屏幕前请关闭包含敏感内容的面板。更多说明见[隐私与存储](docs/privacy.zh-CN.md)。

**会联网吗？** 没有遥测、账号或应用内云同步。手动检查更新或主动开启自动检查后，会从 GitHub 请求公开版本信息，下载由用户自行发起。

## 开发

`swift test` 可运行布局、策略和加密存储的跨平台测试。原生测试、UI 自动化和硬件检查请见[验收指南](docs/acceptance.zh-CN.md)。[提交问题](https://github.com/zacharyhuo/Vellune/issues)时请使用虚构样本，避免上传真实剪贴板、数据库、钥匙串或未脱敏日志。

## 致谢

Vellune 是基于 **[Maccy](https://github.com/p0deje/Maccy)** 独立开发的项目。感谢 [Alex Rodionov](https://github.com/p0deje) 和 [Maccy 的所有贡献者](https://github.com/p0deje/Maccy/graphs/contributors)。Vellune 的剪贴板历史、搜索、应用排除和经典列表等功能都建立在他们的工作之上。

Vellune 以 [Maccy 提交 `4f633766`](https://github.com/p0deje/Maccy/commit/4f63376667ef8f104f3e211d615551b1983df0ef) 的源码快照为起点，依照 [MIT 许可](LICENSE) 使用 Maccy 的代码。原始版权声明为 Copyright (c) 2025 Alex Rodionov。

[Deck](https://github.com/yuzeguitarist/Deck) 仅用于功能参考，项目中没有使用其源码和美术资源。

Vellune 的名字取自 *vellum*（书写用的羊皮纸）和 *lune*（月亮）。
