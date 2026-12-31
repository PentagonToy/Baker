# Interface verification

[Specification](design.md) · [References](references.md)

Check both styles in light and dark mode. Start at the minimum workspace content size of 870 × 530 pt, then resize to 940 × 650 pt and a wide window. Check System mode while changing the macOS appearance. Keep each screenshot to one state.

| Surface | Exercise | Expected result |
| --- | --- | --- |
| Upgrade | Read an absent value, legacy `modern`, then each current style | Default and unknown values resolve to Retro. Modern resolves to Broadsheet. The chosen colour mode remains independent. |
| Appearance | Switch styles at the minimum 780 × 560 pt Settings size | Only one sample is selected. Keyboard focus, tick and colour mode remain independent. |
| Menu bar | Hide all but one submenu command and reorder a group | The single command is directly accessible. The reordered group respects the saved order. |
| Colour | Pick a known sRGB pixel and repeat with Escape | The confirmation matches the pasted hex value. Cancelling leaves the pasteboard unchanged. History gains no item. |
| Updates | Start a manual check, cancel and retry, then check offline | One check runs at a time. Progress ends on cancellation or failure. Only a loaded feed advances the success date. |
| Navigation | Change tools while editing text and while a file job runs | Editing focus ends on route changes. The progress indicator replaces the Files icon without changing its width. |
| Files | Drag across both sides of the pane. Choose an output format, add a PDF, then clear the queue | The entire pane highlights during drag only. The output survives the transition. Web and both clipboard commands move from the source rows into the menu. |
| Formula | Open an empty input, an input with recent results, a saved equation and history | One Capture action per state. Previous returns to the recent result. Edit leaves the view selector in place. |
| Formula example | Switch between LaTeX, Markdown, Keynote and Unicode | The example shows a non-empty expression with the expected delimiters. Displaying the specimen starts no OCR request. |
| Scan | Compare the three next-page buttons, then cancel setup, selection and review | Buttons appear in order with equal widths. Cancellation leaves no open picker. |
| Menus and keyboard | Open a dropdown, move focus, press Escape, then use the arrow keys in a segmented control | The menu closes, the selection remains visible and the focus outline is distinct. |
| History | Search, filter and enter selection mode | The filters stay aligned. Keyboard focus remains visible. Verify deletion only with disposable data. |
| Capture | Select an area on light and dark backgrounds, then dismiss the preview | Hint and preview follow the chosen style. Dismissal leaves the capture unsaved. |

## Repeatable checks

Run the following scripts from the checkout with the project interpreter. Give each script a separate external directory using `--output`.

| Script | Coverage |
| --- | --- |
| [Scan session](../tools/test_scan_session.py) | Renders both styles, checks style compatibility, measures the accessible buttons and checks cancellation |
| [Workflow ownership](../tools/test_workflows.py) | History filtering and ordering, colour conversion and clipboard cancellation |
| [Menu layout](../tools/test_recording.py) | Menu migration, order, recording and placement |
| [Updates](../tools/test_updates.py) | Metadata selection, coalescing, scheduling and cancellation |
| [Preferences](../tools/test_preferences.py) | Persisted keys and defaults |
| [Window lifecycle](../tools/test_lifecycles.py) | Navigation and job ownership |
| [Preview layout](../tools/test_preview_layout.py) | Stacking limits across display sizes |
| [Launch at login](../tools/test_launch_at_login.py) | Settings behaviour with simulated services |

If an off-screen Scan fixture has no accessibility children, repeat the check with the fixture window visible and inspect its accessibility tree.

A component fixture establishes layout for its supplied states. Check the installed app separately before claiming end-to-end coverage. Use Peekaboo to identify the exact Baker window and inspect one state at a time. Avoid using personal captures in published examples.
