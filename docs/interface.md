# Vellune on macOS · 界面预览

These are macOS screenshots captured by XCUITest with fictional clipboard items. The test Mac has Reduce Transparency enabled. On macOS 26, turn off Reduce Transparency to see Liquid Glass.

以下截图来自运行 XCUITest 的 macOS 环境，剪贴板内容均为虚构样本。测试环境启用了“降低透明度”。在 macOS 26 上关闭这一系统选项后，可看到液态玻璃效果。

## Center · 屏幕中央

![Centered panel with text, color and link cards](../Artwork/Panels/center.png)

![简体中文深色界面](../Artwork/Panels/dark-zh.png)

## From a screen edge · 从屏幕边缘滑出

The side layout puts category icons below the search and action buttons. Top and bottom placements use a horizontal strip. Each layout remembers its size.

左右两侧采用竖排，分类图标位于搜索和操作按钮下方。顶部和底部采用横排。横排、竖排和中央布局分别记住调整后的尺寸。

![Vertical panel](../Artwork/Panels/left.png)

![Bottom panel with two entries selected in order](../Artwork/Panels/selection.png)

## Inspect and filter · 预览与筛选

Use **⌃Space** for details. Select a category to renumber the visible results. **⌘1** copies the first numbered item with default settings.

按 **⌃空格** 查看详情。筛选分类会重新分配数字快捷键。在默认设置下，按 **⌘1** 即可复制编号为 1 的项目。

![Preview beside the history](../Artwork/Panels/preview.png)

![Image category](../Artwork/Panels/images.png)

## Settings · 设置

The Keychain switch is unavailable in the disposable UI fixture. The native integration suite tests migration separately using temporary entries in the login Keychain.

界面测试使用内存中的临时历史，因此钥匙串开关呈灰色。原生集成测试会另外在登录钥匙串中创建临时项目，检查迁移、重新打开与清理。

![Panel preferences](../Artwork/Panels/settings-panel.png)

![Privacy preferences](../Artwork/Panels/settings-privacy.png)

![从卡片菜单排除来源应用](../Artwork/Panels/excluded-app.png)

![面板选项](../Artwork/Panels/zh-panel.png)

![隐私选项](../Artwork/Panels/zh-privacy.png)
