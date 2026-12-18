# Vellune on macOS · 界面预览

These screenshots show sample clipboard entries during UI tests on macOS 27. The test Mac has Reduce Transparency enabled. To see the glass effects, enable Liquid Glass in **Panel** and turn off **Reduce transparency** in macOS Accessibility settings.

以下截图来自 macOS 27 上的界面测试，内容均为示例。测试环境开启了「降低透明度」。要查看玻璃效果，请在「面板」中开启液态玻璃，并在 macOS 辅助功能设置中关闭「降低透明度」。

## First launch · 首次设置

Choose a language and record the shortcut on the first page. Clear it to see **Restore default shortcut**. The last page offers optional Accessibility access for direct paste and Type Text. Use **Next** and **Back** to review the four steps. Pick a layout before choosing the position. The preview follows both choices. Each layout keeps its draft position when you go back. **Use Defaults** opens the centered horizontal panel.

在首页选择语言、录制快捷键。清除快捷键后可点「恢复默认快捷键」。最后一步可为直接粘贴和模拟输入授予辅助功能权限。用「下一步」和「上一步」查看或修改四步设置。先选布局，再选展示位置。预览会随选择变化。返回切换布局时，向导会分别保留两个位置草稿。「使用默认设置」会打开居中的横向面板。

| Step | 步骤 |
| --- | --- |
| 1 · [Shortcut](../Artwork/Setup/shortcut.png) | [快捷键](../Artwork/Setup/shortcut-zh.png) · 设置唤出面板的快捷键 |
| 2 · [Layout](../Artwork/Setup/layout.png) | [布局](../Artwork/Setup/layout-zh.png) · 横向并排展示大卡片，纵向使用紧凑列表 |
| 3 · [Position](../Artwork/Setup/position.png) | [位置](../Artwork/Setup/position-zh.png) · 横向可选中央、顶部、底部。纵向可选中央、左侧、右侧 |
| 4 · [Privacy and startup](../Artwork/Setup/privacy.png) | [隐私与启动](../Artwork/Setup/privacy-zh.png) · 分别设置历史加密与登录时启动 |

## History · 剪贴板历史

Press **⇧⌘C** to open the panel. In **Settings → Panel**, choose the layout and position. Both layouts fade at the center. Horizontal slides from the top or bottom. Vertical slides from the left or right. Each layout remembers a centered size and a separate size shared by its two edges.

按 **⇧⌘C** 打开面板。在「设置 → 面板」里先选布局，再选位置。两种布局在中央淡入淡出。横向可从顶部或底部滑入，纵向可从左侧或右侧滑入。两种布局分别保存中央与边缘的尺寸，同一布局的两个边缘共用一套尺寸。

### Vertical · 纵向

Start typing to search. The category menu on the right uses the same order, visibility and app groups as the horizontal tabs. Scroll or use **↑** and **↓** to browse. Each row shows a thumbnail or content type, a short preview, the source app and time. The shortcut gives way to the selection number during batch selection. **Esc** clears the query, or closes the panel when the field is empty.

Clear, Settings, Pause or Resume, and Quit stay below the list while it scrolls. Hiding the optional toolbar leaves these four actions available.

打开面板就能输入搜索词。右侧分类菜单沿用横向标签的顺序、可见性和应用分组。滚动或按 **↑**、**↓** 浏览记录。每行显示缩略图或类型图标、内容摘要、来源应用和时间，多选时快捷键会换成选中顺序。按 **Esc** 清空搜索词，搜索框为空时按 **Esc** 关闭面板。

清除、设置、暂停或继续记录、退出四个按钮固定在列表下方，隐藏底部工具栏后仍可使用。

### Horizontal · 横向

[Scroll horizontally](../Artwork/Panels/row-middle.png) to browse. The row keeps a 14 pt inset on each side. Clipped cards fade through the inner 6 pt, leaving 8 pt clear. With search closed, press **⌘←** or **⌘→** to jump to the first or [last card](../Artwork/Panels/row-end.png). Color cards show the copied code above the swatch.

[横向滚动](../Artwork/Panels/row-middle.png)时，卡片行两侧各留 14 点。滑出边缘的卡片在内侧 6 点内淡出，外侧 8 点始终留空。收起搜索框后，按 **⌘←** 或 **⌘→** 跳到第一张或[最后一张](../Artwork/Panels/row-end.png)。颜色卡片在色块上方显示复制的色值。

![Centered panel with text, color and link cards](../Artwork/Panels/center.png)

![简体中文深色界面](../Artwork/Panels/dark-zh.png)

![Bottom panel with two entries selected in order](../Artwork/Panels/selection.png)

## Horizontal tabs and search · 横向标签与搜索

Click a tab or drag the selection to filter the cards. [AppKit handles the drag](../Vellune/Cards/CategoryPicker.swift) and draws the selection. Click the magnifying glass or press **⌘F** to search. With room to spare, the tab strip stays centered. As you narrow the panel, add tabs or expand search, the space around each label shrinks first. When all labels reach their minimum padding, scroll within the strip or press **⌘[** and **⌘]**. Escape collapses the search field before dismissing the panel.

点击标签或拖动选中项即可筛选卡片。拖动和选中效果由 [AppKit 原生控件](../Vellune/Cards/CategoryPicker.swift) 处理。点击放大镜或按 **⌘F** 展开搜索。空间充足时，展开搜索不会移动居中的标签栏。缩小窗口、增加标签或展开搜索都会先收窄文字两侧的间距。所有标签都已收至最小间距后，可在标签栏内滚动，或用 **⌘[** 和 **⌘]** 切换。按 Esc 先收起搜索，再按一次关闭面板。

**While dragging · 拖动中**

![The system selection lifted between Text and Links during a drag](../Artwork/Panels/tab-tracking.png)

**After releasing · 松开后**

![从“全部”拖到“链接”后只显示链接卡片](../Artwork/Panels/tab-drag.png)

![Expanded search with centered filters](../Artwork/Panels/search.png)

![缩小窗口后自动收窄间距的标签栏](../Artwork/Panels/tight-tabs.png)

## App groups · 应用分组

In **Panel → Manage tabs → Add tab**, name your group and choose the apps yourself. For example, create **Dev** and select Xcode and Visual Studio Code with **+**. You can also pick a running app. Items stay in their original categories. Excluded apps remain excluded.

在「面板 → 管理标签 → 添加标签」中命名分组，点按 **+** 在系统选择器中多选应用。例如，建立 **Dev**，勾选 Xcode 和 Visual Studio Code。也可以从正在运行的应用中逐一选择。记录仍会出现在原有分类中，已排除的应用仍不记录。

![Selecting Finder as the source for a Workspace tab](../Artwork/Panels/edit-tab.png)

![选择 Workspace 后只显示来自访达的项目](../Artwork/Panels/custom-tab.png)

## Preview and actions · 预览与操作

Hover over an item for 0.5 seconds or press **⌃Space**. The details window opens beside the history and moves to another side if space is tight. Set the preferred side for the vertical list in **Appearance**. Move into the window to pin, edit, delete or copy recognized text from an image. Edit an alias without changing what gets copied, or drag pinned cards to reorder them. The number shortcuts follow the filtered results. With the default settings, **⌘1** copies the item marked 1.

悬停半秒或按 **⌃空格**，详情会在独立浮窗中打开，空间不足时自动换边。纵向列表可在「外观」中选择浮窗靠左或靠右。移入浮窗后可固定、编辑、删除，或复制图片中的文字。可以编辑别名并保留复制原文，也可以拖动固定卡片来调整顺序。筛选后数字快捷键会重新分配，默认按 **⌘1** 复制标有 1 的项目。

![Preview beside the history](../Artwork/Panels/preview.png)

![Image category](../Artwork/Panels/images.png)

## Settings · 设置

Click the gear or press **⌘,**. Select a section in the left sidebar with the mouse or arrow keys. The detail pane on the right scrolls independently. Change languages under **General**. Pick an accent color under **Appearance**, or click the last swatch to choose your own. Change the global shortcut and panel actions under **Shortcuts**.

点击齿轮或按 **⌘,**。用鼠标或方向键在左侧切换分类，右侧设置内容独立滚动。在「通用」中切换语言，在「外观」中选择预设主题色，或点最后一个色点自定义颜色。在「快捷键」中修改全局唤起键和面板内操作。

![General settings and sidebar](../Artwork/Panels/settings-general.png)

![面板选项](../Artwork/Panels/zh-panel.png)

![Panel preferences](../Artwork/Panels/settings-panel.png)

![Customize shortcuts](../Artwork/Panels/settings-shortcuts.png)

![从卡片菜单排除来源应用](../Artwork/Panels/excluded-app.png)

The Keychain switch is disabled for the in-memory UI fixture. A separate integration test checks migration, reopening and cleanup with temporary items in the login Keychain.

界面测试使用内存中的临时历史，因此钥匙串开关呈灰色。原生集成测试会另外在登录钥匙串中创建临时项目，检查迁移、重新打开与清理。

![Privacy preferences](../Artwork/Panels/settings-privacy.png)

![隐私选项](../Artwork/Panels/zh-privacy.png)
