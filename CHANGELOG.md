# Changelog

## Unreleased

- Show new capture thumbnails on the captured display before following the pointer between monitors.

## 0.1.5 — 2026-11-28

- Install from a disk image by double-clicking Baker and choosing Install. Verify the copied app and retain the previous version until the new app launches.

- Shorten new capture names to `img`, `fx`, `vid` or `gif` plus a compact local timestamp through seconds. Keep existing names readable and add a numbered suffix for collisions.

## 0.1.4 — 2026-11-23

- Adjust scrolling regions and image crops with a grid, directional resize cursors and larger handle targets. Keep capture actions in a compact bar with an overview beside the selection.
- Start Auto Scroll directly from its button, with pause, window checks and end detection after successful scrolling. Keep an unresponsive session open for manual capture. Save the accepted portion at the image limit.
- Match scrolling content beneath stationary browser headers, including toolbar focus-colour changes, while preserving the original header once.
- Follow faster manual scrolling with more frequent moving-frame sampling and a wider overlap search. Reduce alignment work and redundant preview updates, and pace faster Auto Scroll against accepted content.
- Preserve Retina capture dimensions and keep the complete scrolling overview within its preview. Pinned images support scrolling and zooming.
- Move the thumbnail stack from a single button on its topmost preview, aligned with the close button, and remember the chosen side.
- Keep history searches responsive, with consistent search fields and brief copy feedback. Reduce temporary memory in local formula image preparation.

## 0.1.3 — 2026-11-13

- Import web pages and PDFs into Clipboard & Files from a link. Sign in when needed, then export queued documents as PDF, Markdown or LaTeX.
- Group file, web and clipboard commands under **Add Sources**. Show output options for queued documents and the provider on each conversion result.
- Keep PDF progress in place as page counts and timing become available. Read plugin export sizes from file metadata.
- Show the area capture overlay across all connected displays, including portrait monitors.
- Keep **Capture** visible in Formula Workspace and group image import and blank inputs under **New**. Put preview cache clearing under **Storage** and secondary plugin actions under **Manage Plugin**. Show Scan’s **Pause** or **Resume** in one place.
- Validate CLI replies against the request ID. Accept regular files owned by the current user up to 8 MiB.
- Add process, PDF and formula rendering regression checks to macOS CI.

## 0.1.2 — 2026-10-29

- Stop Scan safely during setup, source selection and processing; retain captured pages for recovery.
- Support Down Arrow page turns and prevent overlapping Scan setup work.
- Move a capture to Trash only when its thumbnail close button is clicked; saving and dragging keep it.
- Preserve separate formula rows and annotations in previews and Keynote output. Refine formula controls and the Workspace icon.
- Add build and core-test checks, with macOS 26 SDK compatibility fixes.

## 0.1.1 — 2026-10-27

- Collect screen pages in a recoverable Scan draft, review their order and save one PDF with optional on-device searchable text.
- Choose a reader from window previews, capture the whole window or an area within it, and turn pages without moving the pointer. Include automatic stopping, manual capture and CLI inspection, pause, resume and draft recovery.
- Prepare capture and control permissions together on first launch.
- Simplify website navigation into three tabs with collapsible task groups.
- Refine Scan controls, pause/resume actions and review thumbnails.

## 0.1.0 — 2026-10-27

- Distribute Baker with Developer ID signing and Apple notarisation.
- Release closed formula popover content to reduce retained resources.
- Cancel unused thumbnail requests and keep the image cache bounded.
- Cancel superseded image-copy work and expose its status in CLI diagnostics.

## 0.0.9 — 2026-10-26

- Add one optional OCR plugin from a ZIP, with explicit approval, Keychain credentials and separate priorities for formulas, Markdown and LaTeX.
- Support compact in-app plugin setup, a reusable login helper and separate plugin usage. Baker remains the local fallback; cancellation never retries.
- Harden ZIP imports, limit inherited process variables and remove saved credentials with their plugin.
- Align history controls and provider badges; offer 7-, 10-, 30- and 90-day formula retention.
- Display update notes with readable headings, lists, emphasis and links instead of raw Markdown.

## 0.0.8 — 2026-10-26

- Add one optional, approved OCR plugin with a generic JSON protocol and optional Keychain credentials.
- Keep local recognition as fallback, keep cancellation final and distinguish local and plugin usage.

## 0.0.7 — 2026-10-26

- Process image, formula and PDF recognition locally, with no OCR account login or cloud conversion.
- Offer Pix2Text, Texo and PP-FormulaNet plus-S as separate verified model downloads; retain the optional offline PDF engine.
- Keep capture editing, recording, formula history, direct copy, confirmed metadata deletion and the agent CLI.
- Preserve local usage counts and saved results when upgrading from an earlier installation.

This repository starts from the local-processing edition. Earlier release history is not mirrored here.
