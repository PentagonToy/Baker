# Getting started

Open the disk image, double-click **Baker.app** and choose **Install**. Baker copies itself to Applications, opens there and appears in the menu bar. Quit an existing Baker before installing an update. You can also drag the app to Applications manually. Normal use needs no Python, Homebrew or model configuration file.

The capture app supports Apple Silicon and macOS 26.0 or later; the optional PDF engine requires macOS 26.2 or later. Baker is distributed outside the Mac App Store. A source archive needs a [development build](development.md) before it can run.

## Try the essentials

On first launch, choose **On This Mac** or **iCloud Drive** for captures, formulas and recordings. You can change the save folder later in **Settings → Storage**.

Quick Start introduces formulas, the workspace, copy formats, scrolling, recording and history. Allow Screen Recording before practising, or continue without capturing. The guide resumes after a requested reopen.

Use the step list, Back and Next to move around. Skip Tour closes the guide. Reopen it from **Baker → Quick Start…** or the **Quick Start…** button in the Settings sidebar. Practice saves and copies a normal capture. Recording starts only after you choose a region and press Record.

## Install with Homebrew

If you already use Homebrew, install from [Baker’s tap](https://github.com/PentagonToy/homebrew-tap):

```sh
brew install --cask pentagontoy/tap/baker
```

This installs the same app as the DMG. Open Baker from Applications, then allow screen capture. Use `brew upgrade --cask baker` for updates. See the tap’s instructions for adopting an identical app already in Applications. Removing the cask keeps your captures, models and preferences.

## Allow screen capture

The first capture needs permission in **System Settings → Privacy & Security → Screen Recording**. Enable Baker and reopen it if macOS requests a restart. Imported images and clipboard images do not need screen capture permission.

Allow Accessibility access to use automatic [Scan](scan.md) page turns. You can capture pages manually without that permission.

## Capture a formula

Choose Pix2Text or Texo in **Quick Start → Capture a formula** and download it there after allowing screen recording. You can also manage models in **Settings → Formula**. The model files occupy about 77 MB for Pix2Text and 100 MB for Texo; downloads are compressed. Baker verifies the files before recognition becomes ready. Existing installed models are reused.

Capture previews fit the current display’s usable height. When the stack fills, older previews wait behind the visible ones. Choose **Settings → Capture → Quick previews** to use a fixed limit instead.

Choose **Save** to keep a capture in your save folder and History. Click **X** to discard an unsaved preview, or drag it to another app without adding it to History. When you quit Baker, choose whether to save or discard any remaining previews.

Choose **Recognise Formula**, drag around one equation and release. Compare **Original** and **Rendered**, then select **LaTeX**, **Markdown**, **Keynote** or **Unicode**. Baker copies the selected format automatically.

Formula models live under `~/Library/Application Support/Baker/Models` and work offline after download. **Repair Model** downloads a verified replacement; **Remove Model** removes the selected model without deleting captures. Existing optimised Pix2Text caches remain usable; repair downloads the verified optimised package.

## Daily use

Use the menu to capture, record or convert a PDF. **Open Workspace** shows Files, Formula, Text, History and Export on the left. Choose **Text** for recognised text or **Export** for the last export. Set global shortcuts in **Settings → Shortcuts** and your save folder in **Settings → Storage**. Close a workspace with its red window button; Baker continues in the menu bar. **Quit Baker** stops the app.

## Appearance and storage

In **Settings → General**, choose Retro or Broadsheet, then set **Color mode** to **System**, **Light** or **Dark**. Storage groups the save folder, history, caches and presets. Clipboard options live in Capture. The sidebar shows Baker’s version.
