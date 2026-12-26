# FlipSheet

<p align="center">
  <img src="assets/social-preview.png" alt="FlipSheet cover — manual duplex printing, without the manual page sorting" width="100%">
</p>

Manual duplex printing, without the manual page sorting. A native macOS app with no extra runtime to install.

**Version 1.0.0 (build 31)** · [MIT License](LICENSE) · [Download the latest release](https://github.com/WayneXu-350/FlipSheet/releases/latest)

Version numbering: build 31 and later use versions starting at 1.0.0. Earlier builds 24–30 are renumbered 0.0.1–0.0.7 (previously 2.3.1–2.3.7).

**English** | [简体中文](#简体中文)

## English

### What FlipSheet does

FlipSheet is a manual-duplex helper for one-sided printers. It splits a PDF into two passes. Print the odd pages first, flip the whole paper stack once, then print the even pages in the learned order and rotation. There is no special brand driver, and the source PDF is never modified.

FlipSheet is a native SwiftUI macOS app. PDF handling uses PDFKit, Core Graphics and Core Text; printer discovery, CUPS queues and print jobs use the macOS built-in CUPS tools.

### Screenshots

| Dark appearance — 4-up layout | Light appearance — 4-up layout |
|:---:|:---:|
| <img src="assets/screenshot-review-dark.jpg" alt="FlipSheet dark-mode review screen showing a four-up landscape preview" width="100%"> | <img src="assets/screenshot-review-light.jpg" alt="FlipSheet light-mode review screen showing a four-up portrait preview" width="100%"> |
| **Calibration feedback** | **Check first, then reprint** |
| <img src="assets/screenshot-calibration.jpg" alt="Calibration feedback with the upright, upside-down and not-2 choices" width="100%"> | <img src="assets/screenshot-check-first.jpg" alt="Check-first screen with printing checks and a confirmation button" width="100%"> |
| **Flip instructions** | **Calibration successful** |
| <img src="assets/screenshot-flip-instructions.jpg" alt="Flip instructions asking for a sideways flip with the blank side up" width="100%"> | <img src="assets/screenshot-calibration-success.jpg" alt="Calibration successful after automatic 180-degree correction" width="100%"> |

The interface is shown in Simplified Chinese in these screenshots; the app is fully localized for English too.

### Features

- **English and Simplified Chinese interface.** The whole app follows the macOS app language setting — menus, sheets, printer statuses, calibration guidance and errors. When English is requested, the UI uses the English strings bundled in Localizable.xcstrings; Simplified Chinese is the source language.
- **Two-column review workspace with a divider.** Select or drop a PDF in the left-hand file box. The right-hand card shows both print passes with their first-sheet thumbnails and compact, horizontally scrollable page chips. The divider makes the file/printer controls and the print-order preview easy to scan. Long documents (tested with 370 pages) scroll horizontally instead of turning the card into a wall of text.
- **1, 2 or 4 pages per side (N-up).** Use Pages per side to choose 1, 2 or 4 pages per side before printing. Two-up places two pages side by side on a landscape sheet. Four-up uses a 2×2 grid and also offers a 4-up layout choice: Portrait (A4 portrait) or Landscape (A4 landscape); the option appears when four-up is selected. The odd-side → flip → even-side workflow is unchanged, and the page chips and preview update immediately. For example, an 8-page PDF at 4-up has odd-side sheet 1·2·3·4 and even-side sheet 5·6·7·8, using one A4 sheet for both sides.
- **Per-printer calibration.** Calibration prints a four-page A4 test. Look at the back of page 1 and choose **Back is 2, upright**, **Back is 2, upside down**, or **Not 2 or blank**. Upright confirms the current direction; upside down is corrected and saved automatically by rotating Pass 2 by 180°. Both show Calibration Successful immediately and require no further test print. Only the wrong-page/blank answer opens the check-first screen and, after confirmation, reprints from Pass 1 using the other even-page order. A cancelled or unsuccessful run never overwrites a confirmed profile.
- **Automatic printer awareness.** Existing macOS CUPS queues are listed automatically and checked periodically; auto-refresh can be turned off in Settings. Use the **Add Printer** button for the separate Local, Cloud and Manual sheet (a reusable native SwiftUI segmented Picker with a light-gray track and a pale rounded selected capsule). Offline printers stay visible with a white warning triangle; online printers use a round status dot.
- **Manual network printers.** Add an IPP/IPPS printer with a display name and URI. The app sanitizes the CUPS queue name and uses the system IPP Everywhere support. Supported schemes: ipp, ipps, http and https.
 - **Cloud printer addresses.** Most cloud printers do not advertise on the local network. Open the Cloud tab to paste the address supplied by the service, or add the printer with the vendor's app and select the resulting macOS queue under Local. The clipboard button fills in the first usable IPP/AirPrint link.
 - **Address privacy.** Discovered printers hide the host part of their address (only the scheme and path remain visible), and manual examples use the hostname printer.local rather than an IP address.
- **Light and dark appearance.** Both modes follow the system appearance. In light mode, cool-gray panels sit on a pale lavender-to-mint glass backdrop for comfortable contrast; the dark view is a deeper, low-transparency violet-to-teal glass backdrop with restrained glows.
- **Resizable window and scrolling.** The default window is 900 by 640. It shrinks down to roughly 560 by 472 including the title bar; the layout switches to a single-column fallback when narrow, and scrolls when the content is taller than the window. Width is unrestricted, while height is capped at 640 so the workspace cannot grow into a huge empty area. While scrolled, a compact centered FlipSheet icon-and-title header stays pinned at the top; scrolling back restores the full header. The Reset Window Size button in Settings closes the sheet first, then restores the centered 900×640 window. The wide/narrow layout observes only the width-threshold crossing, so live resizing does not rebuild the review view on every pixel.
- **Settings.** The gear button opens a separate Settings sheet: auto-refresh, pages per side, the 4-up orientation option, the selected printer's calibration status/reset, update checks, and Reset Window Size. The Add Printer button under the printer list is a different sheet.
- **Automatic updates.** FlipSheet checks its GitHub releases for a newer version at launch and at most once every 24 hours. Turn automatic checks off or check immediately in Settings, then view release notes, download the update, verify it and restart into the new version. See Automatic updates below.
- **Prepare only.** Writes the two print-ready PDFs without sending anything to a printer.

### Requirements

- macOS 26 or later (tested on macOS 27; Apple silicon).
- A CUPS print queue, or a network printer that macOS can reach.

### Install and run

1. Download the latest `FlipSheet-<version>.dmg` and double-click it to open the installer window.
2. Drag **FlipSheet** onto the **Applications** folder beside it.
3. Eject the FlipSheet disk image, then open FlipSheet from Applications.

No extra software is needed for this installation. FlipSheet is ad-hoc signed and not notarized, so macOS may block its first launch with an unidentified-developer warning. This is Gatekeeper’s normal response, not a corrupt signature. Choose either method:

**Option A — Privacy & Security (recommended).** Try to open FlipSheet once. After macOS blocks it, open System Settings → Privacy & Security, scroll to Security, and click **Open Anyway**. Click **Open Anyway** again in the prompt that appears, then confirm with Touch ID or your Mac password. After this approval, open FlipSheet normally from Applications.

**Option B — Terminal.** To use the command line instead, open Terminal and run:

~~~bash
xattr -dr com.apple.quarantine "/Applications/FlipSheet.app"
open "/Applications/FlipSheet.app"
~~~

This removes the quarantine flag from this copy of FlipSheet only. It does not change the ad-hoc signature, disable Gatekeeper system-wide, or notarize the app. Use it only for a copy you trust. If you see “No such xattr”, the quarantine flag is already absent; just run the open line.

### Build from source

FlipSheet is a Swift package (Swift Package Manager) and does not require an `.xcodeproj`. Open `Package.swift` in an editor with Swift support, or from the project root run:

~~~bash
./tools/build_and_install.sh --no-install
~~~

This builds a signed macOS app at `build/FlipSheet.app` using the Apple Swift toolchain and the macOS SDK. `./tools/build_dmg.sh` packages that app as a DMG; `./tools/test_native.sh` runs the native checks.

### Quick start

1. Open FlipSheet. Select a printer from the left panel, or use the Add Printer button to add or rediscover one. Press Refresh to check queues immediately. The gear button opens Settings.
2. Drop a PDF of at least two pages onto the file box, or click the box to choose a file.
3. The first time a printer is selected, press Start Calibration. Use two A4 sheets, follow the two-pass test and flip the stack sideways so the blank side is up when prompted. Then compare the back of page 1 with the three choices: **Back is 2, upright**, **Back is 2, upside down**, or **Not 2 or blank**. Upright or upside down completes calibration immediately (upside down saves the 180° correction). Only the wrong-page/blank choice asks you to check the paper and printer, then offers a reprint from Pass 1. The verified layout is saved for that queue.
4. For printing, press the main action to print pass 1. Wait for the job to finish. Flip the whole stack once without reordering the sheets, then press the second-pass action. Check that the back of page 1 is page 2.
5. The thumbnails and page chips in Auto Layout always show the first sheet and exact sequence for both passes. Page numbering starts at 1. Choose Pages per side 1 / 2 / 4 for single-page, 2-up or 4-up sheets; the same flip workflow applies. When Pages per side is 4, also choose 4-up layout: Portrait or Landscape.

### Automatic updates

FlipSheet checks the public GitHub Releases feed for `WayneXu-350/FlipSheet` for a newer release. In Settings, **Automatically Check for Updates** is on by default. Automatic checks run at launch and when the app becomes active, at most once every 24 hours. **Check for Updates** checks immediately, and **View Update…** opens the update window. You can also choose **Check for Updates…** from the FlipSheet app menu; it opens the update window to show the result. Checking update information does not send documents, account details or device information.

When a newer stable release is available, the update window shows its notes and the DMG package. Choose **Download and Install Update** to download it, verify its SHA-256 checksum and app signature, confirm the app is a newer FlipSheet build, replace the installed app, and reopen FlipSheet. FlipSheet needs to be in a writable location, normally Applications. If a check fails, the installed app is left alone.

The default repository is `WayneXu-350/FlipSheet`. To use another repository, set owner/repo and reopen FlipSheet:

~~~bash
defaults write com.xudayu.FlipSheet FlipSheetUpdateRepository -string "OWNER/REPO"
~~~

To publish an update, create a public GitHub Release with a higher tag such as `v1.0.1` and attach `FlipSheet-1.0.1.dmg`. Also attach a same-named `.sha256` file, or rely on the SHA-256 digest GitHub reports for the asset. Drafts and pre-releases are ignored. FlipSheet reads the repository's latest release through the GitHub API; if there is no release or no connection, it shows a message and printing is unaffected.

### Calibration details

Calibration creates a four-page A4 PDF. The pages have a red top edge and large numerals 1–4. After Pass 1, follow the prompts: flip the whole stack sideways (like turning a book page) so the blank side faces up, then print Pass 2.

- **Back is 2, upright** — the original print direction is correct. Calibration succeeds and the confirmed profile is saved.
- **Back is 2, upside down** — FlipSheet corrects Pass 2 by 180° automatically and saves the profile. Calibration succeeds immediately; there is no additional test print.
- **Not 2 or blank** — only this answer asks you to check the paper stack and printer settings first. Nothing is reprinted until you press **Checked — Reprint Pass 1**. The test then starts again from Pass 1 using the other even-page order. If that also does not show 2, calibration is not saved; exit and check the paper and settings.

At most two even-page orders are tried, never the same one twice. Per-queue settings are saved at:

~~~
~/Library/Application Support/FlipSheet/config.json
~~~

### Adding a printer

Press the Add Printer button below the printer list. This is separate from the gear button, which opens Settings:

- **Local** shows nearby / system-visible printers, with a green check for queues already added to macOS. Rescan rescans the local network. For a discovered printer that is not yet a queue, its host is hidden and only the scheme and path are shown.
- **Cloud** requires no FlipSheet account or cloud login. Cloud printers usually do not advertise on the local network, so they are not listed automatically. Paste the address given by the service (ipp://, ipps://, http:// or https://), or click Paste Clipboard Address to fill in the first usable link on your clipboard. You can also add the printer with its provider app and pick the resulting macOS queue under Local. The built-in IPP Everywhere support creates the queue.
- **Manual** accepts a printer name and an IPP/AirPrint address. The built-in IPP Everywhere support creates the queue; no vendor driver is needed. The example address uses the hostname printer.local, not an IP address.

The Add Printer sheet uses three native macOS segmented tabs. The app never removes or edits your existing queues when you switch printers. When a new queue appears (or is removed), the printer list refreshes automatically.

### Files and privacy

- The original PDF is never modified.
- Generated odd/even PDFs go to ~/Downloads/FlipSheet Print Output/ in a timestamped folder. Calibration test files are temporary: FlipSheet deletes the calibration source and split-output folders when calibration ends, and removes the shared output folder when it is empty except for .DS_Store. Ordinary print output is kept.
- FlipSheet does not upload documents anywhere. It sends pages only to the CUPS queue you choose.
- The app uses standard macOS printer queues, so any printer that has a working macOS queue can be used regardless of brand.
- Discovered printers show only the scheme and path of their address; the host (which may be a local IP address) is masked. Only an address you type yourself is shown in the address field.
- FlipSheet requires no account and has no analytics or telemetry. Printer discovery uses Bonjour on the local network, and documents go only to the macOS queue you select.
- Update checks contact the GitHub API for the configured repository. They send no document, account or device information; document pages are still sent only to the macOS queue you choose.

### Troubleshooting

- **Printer is offline** — check power and network, then press Refresh.
- **Some macOS logs mention com.apple.linkd.autoShortcut, AppIntents, NSXPCDecoder, or a WindowServer task-name port** — these are macOS system/XPC messages and can also appear for other apps and for the system file picker. They do not mean FlipSheet needs a developer licence or that a file could not be selected.
- **A new network printer is not listed yet** — wait a few seconds for the automatic refresh, press Refresh, or enter its IPP address in the Cloud or Manual tab.
- **A cloud printer is not listed automatically** — most cloud printers do not advertise via Bonjour. Use the Cloud tab to paste the service's address, or add the printer with the provider's app and choose the resulting queue under Local.
- **The second side is in the wrong order or upside down** — run calibration again for that printer. Page order and rotation are learned per queue.

### License

FlipSheet is available under the [MIT License](LICENSE). Copyright © 2026 Dayu Xu.

---

## 简体中文

界面截图见上方 [Screenshots](#screenshots)。

版本编号：build 31 起使用从 1.0.0 开始的版本号；更早的 build 24–30 重编号为 0.0.1–0.0.7（原 2.3.1–2.3.7）。

### FlipSheet 是什么

FlipSheet 是给不支持自动双面的打印机使用的手动双面助手。它把 PDF 拆成两遍：先打奇数页，手动把整叠纸翻一次面，再按校准学到的页序和旋转打偶数页。不依赖品牌专用驱动，也绝不会修改原 PDF。

这是原生 SwiftUI 的 macOS 应用：PDF 处理使用 PDFKit、Core Graphics 和 Core Text；打印队列、发现和任务交给 macOS 自带的 CUPS 工具。

### 功能

- **简体中文 / English 界面**：整个应用的菜单、窗口、打印机状态、校准引导和错误信息都会跟随 macOS 的 App 语言设置。英语资源来自应用内的 Localizable.xcstrings，简体中文为源语言。
- **带分隔线的双栏工作区**：左侧大文件框支持拖入或点选 PDF；右侧显示两遍流程的首张纸缩略图和可横向滚动的页码块，中间的细分隔线把文件/打印机操作和打印顺序预览分开。长文档（已测 370 页）的页码块可横向滚动，不会把卡片撑爆。
- **每面 1 / 2 / 4 页（N-up）**：打印前可选择每面 1 页、2 页或 4 页。2 页会把两页并排放在横向 A4 上；4 页用 2×2 网格，并且可以选择「竖排版」（A4 纵向）或「横排版」（A4 横向）。选择每面 4 页后，主页和设置里都会出现「4 页版式」选择；页码块和首张预览会立即更新。流程仍然是奇数面 → 翻纸 → 偶数面。例如 8 页 PDF 用 4 页/面时，第 1 遍是 1·2·3·4，第 2 遍是 5·6·7·8，一张 A4 正反面即可打完 8 页。
- **按打印机校准**：打印 4 页 A4 测试页，根据第 1 页背面的情况回答「背面是 2，方向正」「背面是 2，但倒着」或「不是 2 或空白」。方向正会确认当前方向并立即成功；倒着会自动把第 2 遍旋转 180° 并立即保存成功，不需要再印。只有「不是 2 或空白」会先让你检查纸张和打印机设置，确认后再从第 1 遍重新打印，并换一种偶页顺序。取消或未成功的校准不会覆盖已有配置。
- **自动识别打印机**：自动列出 macOS 已有打印队列并定时刷新；自动刷新可在「设置」关闭。点「添加打印机」按钮打开独立的「本地 / 云端 / 手动」窗口，封装为可复用的原生 SwiftUI 分段 `Picker`：浅灰轨道、浅色圆角选中胶囊，切换带缓动。离线用白色三角形警示，在线用圆形状态点。
- **手动添加网络打印机**：输入名称和 IPP/AirPrint 地址；支持 ipp、ipps、http、https，队列名会自动清理并交给系统 IPP Everywhere。
 - **云端打印机地址**：多数云端打印机不会在局域网广播。可在「云端」粘贴服务商提供的地址；也可以先用厂商 App 添加到 Mac，再从「本地」选择系统队列。「粘贴剪贴板地址」会填入剪贴板中第一个可用的 IPP/AirPrint 链接。
 - **地址隐私**：发现列表会隐藏打印机地址中的主机部分，只显示协议和路径；手动示例也使用主机名 printer.local，不显示 IP 地址。
- **浅色 / 深色**：跟随系统外观。浅色采用偏冷灰的面板配淡紫到淡青玻璃背景；深色是压暗、较低透明度的紫→墨青背景。
- **窗口缩放与滚动**：默认窗口 900×640，可缩小到约 560×472（含标题栏）；变窄时自动改为单栏布局，内容超出时滚动。宽度不受额外限制，高度上限为 640，避免内容下方出现大片空白。滚动后顶部固定一个居中的 FlipSheet 小图标和小标题，回到顶部恢复完整标题。在「设置」点「重置窗口大小」会先关闭设置，再把窗口恢复为居中的 900×640，不会又弹回旧位置。宽/窄布局只监听宽度阈值是否跨越，实时拖动窗口时不会逐像素重建整个复习视图。
- **设置**：点右上角齿轮打开独立的设置窗口，可切换「每 3 秒自动刷新打印机列表」、设置每面页数（每面 4 页时还可选竖排版/横排版）、查看/重置所选打印机的校准、检查更新，以及重置窗口大小。「添加打印机」是打印机列表下方的独立按钮。
- **自动更新**：启动时自动查询 GitHub Releases，最多每 24 小时一次；也可以在设置里关闭自动检查或立即检查。发现新版本后可查看更新说明，下载、校验并重启到新版本。详见下方「自动更新」。
- **只生成两份 PDF**：只输出奇偶页文件，不向打印机发送任务。

### 系统要求

- macOS 26 或更高（已在 macOS 27 上测试；Apple 芯片）。
- 一个 macOS CUPS 打印队列，或 macOS 能连到的网络打印机。

### 安装与运行

1. 下载最新的 `FlipSheet-<版本号>.dmg`，双击打开安装窗口。
2. 把 **FlipSheet** 拖到旁边的 **Applications** 文件夹。
3. 推出 FlipSheet 磁盘映像，然后从「应用程序」打开 FlipSheet。

安装不需要额外软件。应用使用临时（ad-hoc）签名，未经过公证，首次打开时 macOS 可能以「无法验证开发者」拦截。这是 Gatekeeper 的正常提示，不代表签名损坏。下面两种方式可任选一种：

**方式 A：隐私与安全性（推荐）**：先尝试打开一次 FlipSheet；被拦截后，打开「系统设置」→「隐私与安全性」，向下滚到「安全性」，点「仍要打开」，在随后出现的提示中再次点「仍要打开」，再按提示用触控 ID 或 Mac 登录密码确认。系统接受这份 App 后，就可以从「应用程序」正常打开。

**方式 B：终端**：也可以打开「终端」，运行：

~~~bash
xattr -dr com.apple.quarantine "/Applications/FlipSheet.app"
open "/Applications/FlipSheet.app"
~~~

这只会移除这份 FlipSheet 的隔离标记，不会改动临时签名，不会全局关闭 Gatekeeper，也不会让 App 变成已公证；请只对来自可信来源的副本使用。若提示「No such xattr」，说明隔离标记已经不存在，直接运行第二行 open 即可。

### 从源码构建

FlipSheet 是一个 Swift Package（Swift Package Manager），不需要 `.xcodeproj`。可以用支持 Swift 的编辑器打开 `Package.swift`，或在项目根目录运行：

~~~bash
./tools/build_and_install.sh --no-install
~~~

只要 macOS 自带的 Swift 工具链和 macOS SDK，就会生成签名的 `build/FlipSheet.app`。`./tools/build_dmg.sh` 可将其打包为 DMG；`./tools/test_native.sh` 运行原生自测。

### 快速使用

1. 打开 FlipSheet，在左侧选择打印机；点「添加打印机」可添加或重新扫描。点「刷新」可立即检查队列。点右上角齿轮打开设置。
2. 把两页以上的 PDF 拖进文件框，或点击文件框选择文件。
3. 第一次使用某台打印机时点「开始校准」。按提示用两张 A4 纸；第 1 遍完成后，请按屏幕提示左右翻整叠纸，让空白页朝上，再打印第 2 遍。然后看第 1 页背面对照三个选项：「背面是 2，方向正」「背面是 2，但倒着」「不是 2 或空白」。选方向正或倒着都会立即校准成功（倒着会自动校正第 2 遍的 180° 旋转）；只有选第三项才会先提示检查，并从第 1 遍重新打印。校准会按这台队列保存。
4. 日常打印时，点主按钮打印第 1 遍并等待完成；把整叠纸翻一次面，不用重新排页；再点第二遍按钮。检查第 1 页背面是否是第 2 页。
5. 「自动排版」里的缩略图和页码块始终显示这一遍的第一张纸和真实打印顺序（从 1 开始编号）。「每面」可选 1 / 2 / 4 页，对应单页、2 合 1 或 4 合 1 版面；翻纸流程相同。每面选 4 页时，还可以在「4 页版式」里选择「竖排版」或「横排版」。

### 自动更新

FlipSheet 会查询 `WayneXu-350/FlipSheet` 的公开 GitHub Releases，检查有没有更新的正式版本。设置里的「自动检查更新」默认开启：启动时以及应用回到前台时自动检查，最多每 24 小时一次。点「检查更新」可以立即查询；「查看更新…」会打开更新窗口。也可以从菜单栏的 FlipSheet 菜单选择「检查更新…」，它会立即查询并打开更新窗口显示结果。查询更新信息不会发送文档、账号资料或设备信息。

发现更新的正式版本后，更新窗口会显示更新说明和 DMG 安装包。点「下载并安装更新」后，FlipSheet 会自动下载并校验 SHA-256 和 app 签名，确认它是更新的 FlipSheet 版本，然后替换已安装的 app 并重新打开。FlipSheet 需要放在可写的位置（通常是「应用程序」）。任何一步校验失败时，原来的 app 会保留不动。

默认仓库是 `WayneXu-350/FlipSheet`。如果你的仓库不同，请把 owner/repo 写入下面这项设置，然后重新打开 FlipSheet：

~~~bash
defaults write com.xudayu.FlipSheet FlipSheetUpdateRepository -string "OWNER/REPO"
~~~

发布更新时，请创建一个公开的 GitHub Release，tag 要高于当前版本（例如 `v1.0.1`），并附上 `FlipSheet-1.0.1.dmg`。同时附上同名 `.sha256` 文件，或使用 GitHub 为该安装包提供的 SHA-256 digest。草稿和预发行版会被忽略。FlipSheet 通过 GitHub API 查询仓库的最新 Release；若还没有 Release 或网络不可用，只会显示提示，不影响打印。

### 校准细节

校准会生成 4 页 A4 测试 PDF，带红色顶边和大号数字 1–4。第 1 遍完成后按提示整叠对齐，左右翻面（像翻书页一样），让空白页朝上，再打印第 2 遍。看第 1 页背面：

- **背面是 2，方向正**：说明原来的打印方向正确。校准成功，保存当前配置。
- **背面是 2，但倒着**：软件会自动把第 2 遍旋转 180° 并保存；立即提示校准成功，不用再打测试页。
- **不是 2 或空白**：只有这一项会先让你检查纸叠、纸张和打印机设置。按「检查好了，重新打印第 1 遍」之前不会发送任务；之后从第 1 遍重新开始，并换一种偶页顺序。如果仍不是 2，不会保存校准；退出后请检查纸张和设置。

最多会尝试两种偶页顺序，不会重复试同一种。每台打印机的配置保存在：

~~~
~/Library/Application Support/FlipSheet/config.json
~~~

### 添加打印机

点打印机列表下方的「添加打印机」按钮。它与右上角齿轮的「设置」是两个不同的窗口：

- **本地**：显示已有/附近的打印机，已在 macOS 里的打印机有绿色勾号；点「重新扫描」刷新。尚未加入系统的发现结果会隐藏主机，只显示协议和路径。
- **云端**：不需要 FlipSheet 账号，也不用登录云服务。云端打印机通常不在局域网广播，所以不会自动列出来。可以直接粘贴服务商给出的地址（ipp://、ipps://、http:// 或 https://），也可以点「粘贴剪贴板地址」填入剪贴板中第一个可用的链接；还可以先用服务商 App 把打印机加入 Mac，再到「本地」选择。系统用它自带的 IPP Everywhere 创建队列。
- **手动**：填打印机名称和 IPP/AirPrint 地址。使用 macOS 自带的 IPP Everywhere，不需要装厂商驱动。地址示例使用主机名 printer.local，不是 IP 地址。

三个标签可点击切换。切换打印机不会编辑或删除现有队列。新队列接入后，列表会自动出现。

### 文件与隐私

- 原 PDF 绝不会被修改；生成的奇数页/偶数页 PDF 放在 ~/Downloads/FlipSheet Print Output/ 下的时间戳文件夹。校准测试文件是临时的：校准结束后会删除这次校准生成的原稿和拆分输出文件夹；如果 ~/Downloads/FlipSheet Print Output/ 为空（可只剩 .DS_Store），也会删除该文件夹。普通打印的输出会保留。
- 所有处理都在本机进行；只把页面发送给你选择的 macOS 打印队列，不上传文档。
- 使用系统自带的打印队列，所以打印机品牌不限。
- 发现列表只显示打印机地址中的协议和路径，主机会打码（主机可能是局域网 IP）；地址输入框只显示你自己填写的内容。
- FlipSheet 没有账号、统计或遥测；发现打印机只使用局域网的 Bonjour，文档只发送到你选择的 macOS 队列。
- 检查更新会连接已配置仓库的 GitHub API，不发送文档、账号或设备信息；文档页面仍然只发送到你选择的 macOS 打印队列。

### 常见问题

- **打印机离线**：检查电源和网络，点「刷新」。
- **控制台里出现 com.apple.linkd.autoShortcut、AppIntents、NSXPCDecoder 或 WindowServer 的 task name port 日志**：这些是 macOS 系统/XPC 日志，其他应用以及系统文件选择器也会出现，不代表 FlipSheet 需要开发者许可，也不代表文件选择失败。
- **新网络打印机没出现**：等自动刷新，点「刷新」，或在「云端」「手动」填入 IPP 地址。
- **云端打印机没有自动出现**：多数云端打印机不会通过 Bonjour 广播。请在「云端」粘贴服务商提供的地址，或先用厂商 App 添加到 Mac，再到「本地」选择。
- **第二面页序/方向不对**：给这台打印机重新校准；页序和旋转是按队列单独学的。

### 许可证

FlipSheet 以 [MIT 许可证](LICENSE) 发布。Copyright © 2026 Dayu Xu。
