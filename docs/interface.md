# Vellune on macOS · 界面预览

These are macOS screenshots captured by XCUITest with fictional clipboard items. The test Mac has Reduce Transparency enabled. On macOS 26, turn off Reduce Transparency to see Liquid Glass.

以下截图来自运行 XCUITest 的 macOS 环境，剪贴板内容均为虚构样本。测试环境启用了“降低透明度”。在 macOS 26 上关闭这一系统选项后，可看到液态玻璃效果。

## Center · 屏幕中央

![Centered panel with text, color and link cards](../Artwork/Panels/center.png)

![简体中文深色界面](../Artwork/Panels/dark-zh.png)

## Top and bottom · 顶部与底部

All three positions show one horizontal row of cards. Top and bottom share a size. The centered panel remembers its own size.

三种位置都显示一排横向卡片。顶部和底部共用一套尺寸，中央面板单独记住尺寸。

![Bottom panel with two entries selected in order](../Artwork/Panels/selection.png)

## Inspect and filter · 预览与筛选

Click the round search button or press **⌘F**. Tabs stay centered on the panel as long as there is room. When you resize the panel, add a tab or expand search, spacing tightens before the row starts scrolling. Scroll inside the tab strip or press **⌘[** and **⌘]**. Escape collapses search first.

点击圆形搜索按钮或按 **⌘F**。空间充足时，标签始终位于面板中央。缩小窗口、增加标签或展开搜索时，会先收窄文字两侧的间距。空间仍不足时，在标签栏内横向滚动或用 **⌘[** 和 **⌘]** 切换。按 Esc 先收起搜索。

Use **⌃Space** for details. Select a category to renumber the visible results. **⌘1** copies the first numbered item with default settings.

按 **⌃空格** 查看详情。筛选分类会重新分配数字快捷键。在默认设置下，按 **⌘1** 即可复制编号为 1 的项目。

![Preview beside the history](../Artwork/Panels/preview.png)

![Image category](../Artwork/Panels/images.png)

## App tabs · 应用分组

Open **Panel → Manage tabs → Add tab**. Name the tab, then select the apps yourself. **+** supports multiple selections in the macOS app chooser. You can also pick a running app. Edit the group to add or remove apps at any time.

前往 **面板 → 管理标签 → 添加标签**。输入标签名称，点按 **+** 在 macOS 选择器中多选应用，也可以从正在运行的应用中点选。点击「编辑」可随时增删应用。

## Settings · 设置

The Keychain switch is unavailable in the disposable UI fixture. The native integration suite tests migration separately using temporary entries in the login Keychain.

界面测试使用内存中的临时历史，因此钥匙串开关呈灰色。原生集成测试会另外在登录钥匙串中创建临时项目，检查迁移、重新打开与清理。

![Panel preferences](../Artwork/Panels/settings-panel.png)

![Privacy preferences](../Artwork/Panels/settings-privacy.png)

![从卡片菜单排除来源应用](../Artwork/Panels/excluded-app.png)

![面板选项](../Artwork/Panels/zh-panel.png)

![隐私选项](../Artwork/Panels/zh-privacy.png)
