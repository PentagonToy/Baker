# Capture

Choose a capture action from Baker’s menu-bar icon. Drag to select an area; Escape cancels. The centred hint disappears when dragging begins and stays out of the capture. **Capture Display** under **More Capture Options** immediately captures the monitor containing the pointer, including its menu bar and Dock by default. Turn off **Include menu bar in display captures** in **Settings → Capture** to crop the top strip.

| Action | Result |
| --- | --- |
| <picture><source media="(prefers-color-scheme: dark)" srcset="../assets/symbols/capture-all-dark.svg"><img src="../../others/assets/symbols/capture-all.svg" width="22" alt="All"></picture> Capture Display | Captures the monitor containing the pointer without dragging |
| <picture><source media="(prefers-color-scheme: dark)" srcset="../assets/symbols/capture-area-dark.svg"><img src="../../others/assets/symbols/capture-area.svg" width="22" alt="Area"></picture> Capture Area | Shows an image preview at the bottom left |
| Pick Color | Magnifies the area under the pointer. Click a pixel to copy its sRGB colour as a hex value such as `#0080FF`. Click the colour swatch or hex value beside Pick Color to copy it again until Baker quits. Escape preserves the previous colour and clipboard. No image is saved. |
| Capture Window… | Captures one selected application window without surrounding desktop content |
| <picture><source media="(prefers-color-scheme: dark)" srcset="../assets/symbols/capture-scroll-dark.svg"><img src="../../others/assets/symbols/capture-scroll.svg" width="22" alt="Scrolling"></picture> Capture Scrolling Area | Joins a page as you scroll down |
| <picture><source media="(prefers-color-scheme: dark)" srcset="../assets/symbols/capture-text-dark.svg"><img src="../../others/assets/symbols/capture-text.svg" width="22" alt="Text"></picture> Copy Text from Screen | Saves the source and recognises text without a thumbnail |
| <picture><source media="(prefers-color-scheme: dark)" srcset="../assets/symbols/capture-formula-dark.svg"><img src="../../others/assets/symbols/capture-formula.svg" width="22" alt="Formula"></picture> Recognise Formula | Saves the source, previews the result under the menu-bar icon and copies the selected format |

Text copies automatically when **Settings → Capture → Copy recognised text** is enabled. Formula always copies the selected format. Review the original, edit the equation and browse history under **Formula** in the workspace. Both save the source in history without a thumbnail. Baker warms text recognition after launch; the first use can still take longer.

Image thumbnails fit without cropping. They first appear on the captured display and then follow the pointer to the active monitor. Use the arrow on the topmost preview to move the stack to the opposite edge. Baker remembers the chosen side. The stack moves gently between displays and stays in place during a drag.

Hover over an image thumbnail to copy, save, pin or recognise it. Scroll through a pinned image and pinch to zoom. **Save** adds the image to the capture folder and History, then closes the thumbnail. For another destination, use **Save a Copy As…** in the context menu.

A successful drop closes an unsaved thumbnail without adding it to History. A cancelled or rejected drop keeps the thumbnail. Click **X** to discard an unsaved capture. For an existing History image, **X** moves the saved file to Trash. When Baker quits, choose whether to save or discard open captures. Previews left by an unexpected termination reopen when Baker starts again.

In **Settings → Capture**, enable **Hide desktop icons** to exclude Finder’s desktop icons from images, scrolling captures and recordings. Your desktop stays unchanged; open Finder windows remain visible.

## Shortcuts

Assign shortcuts in **Settings → Shortcuts**, including Command or Control. They work across apps and appear beside menu commands; for example, Control–Tab appears as `⌃⇥`. **Record Screen…** shows the Video shortcut; the GIF shortcut opens the same recorder with GIF selected. Escape cancels shortcut entry, Delete clears it and conflicting assignments are reported.

While entering a shortcut, Baker pauses its capture shortcuts. Switching away cancels entry. Settings stays visible during capture.

## Scrolling

Select the content and use the grid and handles to adjust the area, then choose **Start Capture**. Scroll down steadily or choose **Auto Scroll**. Stationary browser headers remain once at the top; keep fixed footers and scrollbars outside the selection. **Done** saves one long image. **Finish Scrolling Capture** and **Cancel Scrolling Capture** are also available at the top of the menu-bar menu during capture.

The compact controls show captured pixel dimensions, with a small overview beside the selection. Saved and copied images retain the capture’s pixel dimensions. The overview is reduced for display.

Choose **Auto Scroll** to start scrolling the selected content immediately. It requires control permission and leaves the pointer in place. **Pause** returns to manual scrolling. Reaching the bottom after scrolling finishes the capture. If scrolling does not start or alignment fails, Baker pauses so you can scroll manually. Switching or moving windows also pauses automatic input. Keep the captured content visible. At the image or five-minute limit, Baker finishes with the accepted portion.

## Formula results

Compare **Original**, **Rendered** or **Both** in the Formula Workspace. Choose a format to copy immediately:

| Format | Paste into |
| --- | --- |
| LaTeX | An equation editor; choose bare source or delimiters |
| Markdown | A document that supports display maths between `$$` lines |
| Keynote | Keynote’s equation editor; compatible arrays become matrices |
| Unicode | Ordinary text, including table cells |

Use **Edit → Apply & Copy** to correct a result. Unicode shows a warning only when conversion is unavailable. Click it for details. The model score reflects token confidence, not guaranteed correctness.

Results and edits are saved. Find them in [Recent](recent.md) without repeating OCR. See [formula help](../help/formula.md), [Unicode pasting](../help/unicode-maths.md) or [setup](../help/getting-started.md#capture-a-formula).

## Edit a capture

Double-click an image thumbnail, or choose its **Edit** action. Add a pen stroke, rectangle, ellipse, arrow or text. **Crop** shows a grid and resize handles; drag inside an existing crop to move it. **Undo** removes the last edit; **Redo** restores it. The drawing canvas supports Command–Z and Shift–Command–Z.

Choose from the eight **Okabe–Ito** colours or Baker’s additional white masking swatch. **Mask** selects a white, filled rectangle; **Fill** makes rectangles and ellipses opaque. **Done** replaces the capture, removes its previous OCR result and returns it to the thumbnail stack. **Cancel** preserves the original. Previously exported copies remain unchanged.

**Remove Background → Paper & Slides** removes plain or softly shaded backgrounds from diagrams. **Photo Cutout** isolates a subject but can omit graph axes and labels. A checkerboard shows transparency. Both support Undo and images up to eight megapixels.

**Vectorise** traces the edited image as Colour or Black & White, after applying masks and crops. Undo restores the image and edits. Done replaces the PNG with one SVG; Save, Copy and drag use that SVG. Tracing supports up to four megapixels. Inspect small text and fine lines before confirming.

Reopening a thumbnail’s SVG editor converts it to an image in memory. Done saves one PNG, or one SVG if vectorised again; Cancel preserves the SVG. History offers SVG preview, copy, save and drag. To recognise text or maths again, first edit the SVG as an image.

Area, Text and Formula prepare a snapshot of the pointer’s monitor to help capture open menus. Other monitors and failed snapshots use live capture; menu preservation depends on the app and timing. Scrolling and recording remain live.

Baker workspaces remain visible and can be captured. Thumbnails hide temporarily; selection controls stay out of the image.

## Repeat an area

<picture><source media="(prefers-color-scheme: dark)" srcset="../assets/symbols/capture-repeat-dark.svg"><img src="../../others/assets/symbols/capture-repeat.svg" width="22" alt="Repeat Area"></picture> **Capture → Repeat Area** captures the last successfully saved Area, Text or Formula selection again without showing the selector. It creates a new image through the normal save, clipboard and thumbnail flow; it does not rerun the previous OCR action. Assign its own shortcut in **Settings → Shortcuts** for repeated capture workflows.

The area follows its original display. Disconnecting or resizing that display disables Repeat Area until a new selection is captured. All, Scrolling and Record leave the remembered area unchanged. The selection stays on this Mac and is excluded from presets.

Palette values follow Masataka Okabe and Kei Ito’s [Color Universal Design](https://jfly.uni-koeln.de/color/). Names and selection marks supplement colour.
