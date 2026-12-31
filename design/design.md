# Baker interface design

Baker turns screen selections, images and PDFs into material people can reuse. Let the capture or typeset result occupy the largest uninterrupted area. Keep the next action near its input. Use empty space to expose input choices or show the actual output syntax. Leave decorative artwork out of the workflow.

[Reference decisions](references.md) · [Verification](checks.md) · [Appearance guide](../docs/help/appearance.md)

## Two styles, one workflow

| Decision | Retro | Broadsheet |
| --- | --- | --- |
| Character | Precise, compact, instrument-like | Warm, quiet, editorial |
| Composition | Flush panels with a single rule | An open page with a double rule below the heading |
| Heading | System monospaced, 22 pt semibold | System serif, 28 pt semibold |
| Main intake | Avenir Next Demi Bold, 38 pt | Georgia, 46 pt |
| Compact empty state | System monospaced, 18 pt semibold | System serif, 24 pt semibold |
| Section title | Monospaced, 13 pt semibold | Serif, 15 pt semibold |
| Body / supporting text | Monospaced, 13 / 12 pt | System sans serif, 13 / 12 pt |
| Action label | Monospaced, 12 pt medium | System sans serif, 13 pt medium |
| Selection | Solid segment with contrasting text | Tinted tab with a 2 pt underline |
| Settings | Monospaced headings on an open page | Serif headings on an open page |
| Workspace inset | 20 pt | 24 pt |
| Component corners | Square | Up to 2 pt, square menus and tabs |

Use regular weight for reading, medium for actions and semibold for hierarchy. Preserve maths fonts, literal source, original pixels and user annotations. Keep counts tabular. Never shrink long labels to make a row fit. Use the compact toolbar with accessible names when space runs out.

## Colour roles

The values below are standard contrast sRGB. [BakerTheme.swift](../Sources/Baker/Interface/BakerTheme.swift) resolves the system appearance and the increased contrast variants. Pick colours by role. Broadsheet reserves gold for primary commands. Keep navigation and the idle drop area on the same light paper. Use ink for focus and selection indicators.

| Role | Retro light | Retro dark | Broadsheet light | Broadsheet dark |
| --- | --- | --- | --- | --- |
| Background | `#EDF1F3` | `#182129` | `#F2EFE6` | `#201F1D` |
| Sidebar | `#DFE6EA` | `#222E38` | `#F2EFE6` | `#1C1B19` |
| Surface | `#F8FBFC` | `#24313D` | `#F7F4EB` | `#282724` |
| Panel header | `#E4ECEF` | `#2C3B48` | `#E8E3D8` | `#32302C` |
| Ink | `#24313A` | `#F7EFDF` | `#232223` | `#F5F0E4` |
| Secondary ink | `#515C61` | `#BCC8CE` | `#59564F` | `#C2BEB4` |
| Border | `#A0AEB6` | `#5D717E` | `#BCB6A8` | `#555149` |
| Accent | `#805018` | `#E7B76B` | `#343436` | `#E7E4DA` |
| Selection | `#EADFC7` | `#3A382E` | `#E4E2DA` | `#393937` |
| Text on accent | `#FFF9E8` | `#1B252E` | `#FFFFFF` | `#201C17` |
| Primary command | `#805018` | `#E7B76B` | `#EACDA0` | `#E1BC84` |
| Primary command text | `#FFF9E8` | `#1B252E` | `#292119` | `#251F19` |

## Component contracts

| Surface | Layout and behaviour | Implementation |
| --- | --- | --- |
| Workspace | Use an 88 pt navigation rail with 64 pt targets. Centre each 16 pt symbol above its label with an 8 pt gap. Keep Settings at the bottom. Settings uses a 176 pt sidebar with 40 pt rows and the same selection marker. | [BakerWorkspace](../Sources/Baker/Workspace/BakerWorkspace.swift) |
| Files | Centre three 72 pt source rows in a column up to 560 pt wide. Align commands at the trailing edge. Highlight the whole intake only during a drag. Retain the output binding when switching to the queue. | [FilesWorkspace](../Sources/Baker/Workspace/Files/FilesWorkspace.swift) |
| Formula | One command row. Centre Capture Formula and Choose Image below the example. Hide the example when recent results are available. Move Capture to the toolbar for a result or history. Keep Detail and All Formulas at the trailing edge. | [FormulaWorkspace](../Sources/Baker/Workspace/Formula/FormulaWorkspace.swift) |
| Specimens | Set the Pythagorean identity in Georgia at 48 pt above its 15 pt source. Use the actual history formatter and the user’s preferred output. Keep the example up to 480 pt wide separate from real results. | [FormulaSpecimen](../Sources/Baker/Workspace/Formula/FormulaSpecimen.swift) |
| History | Align search, filters and results. Keep selection actions separate from card actions. | [CaptureHistoryView](../Sources/Baker/Workspace/CaptureHistoryView.swift) |
| Controls | 32 pt actions, 12 pt horizontal padding, 2 pt focus indication. Keep arrow key navigation and a selected trait. | [Controls](../Sources/Baker/Interface/BakerControls.swift) · [Segments](../Sources/Baker/Interface/BakerSegmentedPicker.swift) |
| Menus | Anchor action and value menus to the control. Mark the current value and support Escape. Keep native system prompts under macOS control. | [BakerPopup](../Sources/Baker/Interface/BakerPopup.swift) |
| Menu bar | Use native section headers. Keep active commands first. Anchor formula results and the brief colour confirmation beneath the icon. | [Menu](../Sources/Baker/BakerApp.swift) · [Panels](../Sources/Baker/Interface/MenuBarPanel.swift) |
| Capture | Match the hint to the style. Keep overlay controls legible over both bright and dark captures. | [CaptureService](../Sources/Baker/CaptureService.swift) · [Preview](../Sources/Baker/CaptureOverlayController.swift) |
| Appearance | Show the same equation as monospaced source on a dotted field and as typeset maths between rules. Keep the selection tick visible in both colour modes. Retro is the default. Read legacy `modern` as `broadsheet`. Colour mode stays independent. | [Style picker](../Sources/Baker/Settings/BakerStylePicker.swift) · [Settings](../Sources/Baker/Settings/BakerSettings.swift) |

Use SF Symbols for commands. Keep text on unfamiliar actions. Use a short change in fill or border for drop feedback and honour Reduce Motion. Keep the image and toolbar still when focus moves.
