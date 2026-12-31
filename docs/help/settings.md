# Settings

| Category | Controls |
| --- | --- |
| General | Appearance, launch at login and update checks |
| Capture | Capture behavior, clipboard, text languages and Screen Recording access |
| Formula | Local formula engine and Unicode maths font |
| Storage | Save location, history retention, caches and presets |
| Shortcuts | Capture and recording shortcuts |
| Menu | Menu group order, command order and visibility |
| Extensions | OCR plugin, starter project, provider priorities and local usage |
| Advanced | Offline PDF model and developer runtime overrides |

Choose Retro or Broadsheet under [Appearance](appearance.md). Open **Quick Start…** at the bottom of the sidebar from any settings page. Settings remembers its selected page and window position during the session. Closing it leaves Baker running in the menu bar. See [storage and history](storage.md) for retention and presets.

## Display capture

**Include menu bar in display captures** is on by default. Turn it off under **Capture** to omit the menu bar from **Capture Display** and `baker capture --format all`. Baker still captures the full display width and includes the Dock.

## OCR languages

Select 1–5 languages in Capture. Labels pair English and native names, such as **Korean — 한국어**. The thirteen choices include Arabic, Persian, Spanish, French, simplified and traditional Chinese, Japanese and the Nordic languages. Deselect a language before replacing it when all five slots are used.

Apple Vision handles supported selections. Finnish, Persian or another language unavailable in Vision switches the complete selection to bundled Tesseract. Review mixed-script layouts and right-to-left text. These settings affect text capture and fallback PDF text OCR; structured PDF conversion uses its separate document engine. See [models and references](recognition.md).

## Menu layout

The default menu groups extra commands under **More Capture Options**, **Clipboard** and **Latest Results**. When only one command remains in a submenu, it appears directly in its group.

Drag the three-line handles in **Settings → Menu** to reorder groups or commands. Commands stay within their group. When you reorder commands in a group, they appear at the top level together. Untick a command to hide it. Stop and Cancel remain at the top while an operation is active. Handles also offer accessible move actions and a right-click menu.

**Apply** saves the layout for the next menu opening. **Revert** discards pending changes. **Restore Defaults** prepares the original layout; choose Apply to save it. A restart is unnecessary.

Settings, Quit and active Stop/Cancel controls remain available. Hidden commands retain their shortcuts. Layout preferences stay on this Mac and are excluded from presets. Video and GIF share **Record Screen…** and have separate shortcuts. You can also assign shortcuts to **Repeat Area** and **Pick Color**.

## Keyboard commands

With a Baker window focused, **⌘Q** quits, **⌘W** closes the window and **⌘,** opens Settings. Text fields support standard macOS editing commands. An ellipsis (`…`) marks a command that opens a chooser or dialog.

## Usage

**Settings → Extensions → Usage** counts completed image recognitions, PDF conversions and PDF pages on this Mac. **Reset…** asks for confirmation and restarts the counts and Since date without deleting captures or results. No account or online allowance is involved.

## PDF engine

**Settings → Advanced → Offline Model** shows download and installed sizes, progress, cancellation and removal. The engine stays under `~/Library/Application Support/Baker/Engines/pdf-engine-v1.0.0`. Removing it preserves captures, history and exports. See [PDF conversion](../guide/clipboard-and-files.md#pdf-conversion).

## Launch at Login

Baker offers a one-time choice on the first launch after this feature becomes available. **Not Now** leaves startup disabled; **Enable Launch at Login** registers Baker with macOS. Already registered apps skip the offer.

Change the choice in **General → Startup**. If macOS requires approval, use **Open Login Items…**. The control reflects actual registration status and reports failures beside it. This preference stays on the Mac and is excluded from presets.

## Updates

Choose **Check for Updates…** from the Baker menu, the menu bar icon, or **Settings → General → Updates**. On a direct installation with a signed update feed, Baker shows the release notes and offers **Install Update**. If the menu already lists a new version, select it to open Settings and choose **View Update…**. Homebrew installations continue to use `brew upgrade --cask baker`.

Automatic checks are off initially. When enabled, Baker checks GitHub at most once a day while running and shows an available version in Settings and the menu. Background checks show no pop-up and failures stay quiet. Manual checks work regardless of this option. Offline capture and OCR remain available; update preferences stay on this Mac and are excluded from presets.

## OCR plugin

Add one ZIP in Settings → Extensions, then choose Baker or Plugin first separately for Formula OCR, PDF → Markdown and PDF → LaTeX. Baker is the local fallback. Use **Configure…** for a plugin that supplies its own setup, or save an optional API key in Keychain. **Manage Plugin** holds maintenance actions. See [OCR plugins](plugins.md) for connection tests, usage and removal.
