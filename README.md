# Codex Sidebar Collapse

Collapse all expanded projects in the OpenAI Codex desktop sidebar on macOS with **Control–Option–Command–←**. Project names stay visible so you can switch projects without scrolling past long chat lists.

[Download v1.0.0 for Apple Silicon](https://github.com/ljtdsjtw/codex-sidebar-collapse/releases/tag/v1.0.0) · [中文说明](#中文说明)

## Install and use

1. On an Apple Silicon Mac running macOS 15 or later, download the release ZIP, unzip it, and move **Codex Sidebar Collapse.app** to **Applications**.
2. Open **System Settings → Privacy & Security → Accessibility**. Add the app with **+** and enable it. The service uses this permission to identify expanded project rows and click them.
3. Bring the **Codex** window to the front and show the project list in the sidebar. If you see the activity feed, turn off **Activity view**. Expand a couple of projects to try it.
4. Press **⌃⌥⌘←**, or choose **Services → Collapse All Codex Projects** from the active app’s menu next to the Apple logo. On the tested build, the menu is labeled **ChatGPT** and the bundle identifier is `com.openai.codex`.

If the service is missing from the menu, reopen the desktop app and check **System Settings → Keyboard → Keyboard Shortcuts → Services**. You can also change the shortcut there. If Accessibility is already enabled but stops working after you replace or rebuild the app, remove its old entry and add the installed copy again.

The release uses an ad-hoc signature and has no Apple notarization. If Gatekeeper blocks the download, you can build the app locally with Xcode Command Line Tools:

```sh
git clone https://github.com/ljtdsjtw/codex-sidebar-collapse.git
cd codex-sidebar-collapse
./build.sh
open build
```

Unzip the archive in `build/`, move the app to Applications, and follow steps 2–4. To uninstall, remove the app from Applications and its entry from Accessibility.

## Inspect or run from a terminal

Use `--inspect` to count project rows and see how many are expanded. Keep the project list visible. If you installed in `~/Applications`, set `tool` to `"$HOME/Applications/Codex Sidebar Collapse.app/Contents/MacOS/CollapseProjects"`.

```sh
tool='/Applications/Codex Sidebar Collapse.app/Contents/MacOS/CollapseProjects'
"$tool" --inspect
```

For an automated collapse, bring Codex to the foreground first. Check the counts in the final output.

```sh
open -b com.openai.codex
"$tool" --collapse
```

For example, `after: projects=12 expanded=0` means all 12 detected project rows are collapsed. `projects=0` means the tool found no project rows in the current view. If the final `expanded` count is above zero, some rows are still open. A terminal invocation may need Accessibility permission for the calling terminal as well.

## Compatibility

The sidebar interaction was tested on Apple Silicon with macOS 15.7.1 and the Codex view of ChatGPT desktop 26.1120.50957. The service looks for project rows in the accessibility tree and can scroll an offscreen row into view. The disclosure-button labels are recognized in English and Simplified Chinese. Changes to the desktop client's sidebar can affect detection. The downloadable binary is arm64.

Related feature request: [Collapse all projects in Codex Desktop, openai/codex#34452](https://github.com/openai/codex/issues/34452).

## 中文说明

**一键折叠 Codex 桌面版侧边栏里的所有项目，只留项目名。** 从上方下载链接获取 Apple Silicon 版 ZIP，解压后把 **Codex Sidebar Collapse.app** 拖到「应用程序」。打开「系统设置 → 隐私与安全性 → 辅助功能」，点「＋」添加并启用它。

回到 Codex，确保侧边栏显示项目列表，按 **Control + Option + Command + 左方向键**。也可以从屏幕顶部应用菜单的「服务」中选择「收起 Codex 侧边栏项目」或 **Collapse All Codex Projects**。终端和自动化工具可以用上面的 `--inspect` 查看项目数和展开数，用 `--collapse` 执行折叠。

下载版适用于 macOS 15 及以上的 Apple Silicon Mac，使用临时签名，未经 Apple 公证。如果系统阻止打开，可以按上方命令从源码构建。更新后若权限开着却无法折叠，请在「辅助功能」移除旧条目，再添加当前安装的 App。
