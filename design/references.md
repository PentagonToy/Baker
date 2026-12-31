# Reference decisions

[Interface specification](design.md) · [Verification](checks.md)

Use these references to evaluate a design decision. Baker owns its colours, illustrations and SwiftUI components. The paths in the first column identify the source material in the reference checkouts.

| Reference | What to examine | Baker decision | Limit |
| --- | --- | --- | --- |
| remile. — `design/workspace.md` | Mapping from a visible behaviour to its owner | Link each rule to Swift source and a check | Keep the table close to the implementation |
| remile. — Broadsheet home reference | Serif headline, thin paired rules, text beside a print illustration | Align each input with its commands and pair the equation with its copy syntax | Keep both the lighthouse and decorative book out of Baker |
| [Al Jazeera analysis](https://github.com/VoltAgent/awesome-design-md/blob/990a5dcc995de6690a4af28ad65c2cad0b2eb475/design-md/aljazeera/DESIGN.md) | Flat editorial layout, alignment, restrained colour | Use ink and whitespace to separate Broadsheet sections | Use the remile. print palette’s gold and dark lettering for primary commands |
| [Linear analysis](https://github.com/VoltAgent/awesome-design-md/blob/990a5dcc995de6690a4af28ad65c2cad0b2eb475/design-md/linear.app/DESIGN.md) | Small luminance changes across dark surfaces | Separate Retro navigation, content and controls with slate tones | Keep Baker’s amber selection |
| [Ghost analysis](https://github.com/VoltAgent/awesome-design-md/blob/990a5dcc995de6690a4af28ad65c2cad0b2eb475/design-md/ghost/DESIGN.md) | Short commands and compact publishing controls | Prefer an explicit verb beside an empty input | Keep workspace commands at desktop scale |

## Icons

Use the native SF Symbols set throughout the rail and source rows. The Open Symbols Lucide references in `lucide/symbols/` inform the action metaphors. Baker ships none of those SVG files.

| Reference | SF Symbol | Meaning |
| --- | --- | --- |
| `folder.svg` | `folder` | Files |
| `sigma.svg` | `sum` | Formula |
| `text-align-start.svg` | `text.alignleft` | Text |
| `file-output.svg` | `doc.badge.arrow.up` | Last export |
| `link.svg` | `link` | Web page |
| `clipboard.svg` | `clipboard` | Clipboard image |

## Review method

| Method | Question |
| --- | --- |
| [Unslop by Damir Sokolovsky](https://heydamir.design/unslop) | Does the actual result take priority over decoration and repeated controls? |
| Impeccable, Operate mode | Can a user find the next command in an empty, busy or populated view? |
| Peekaboo | Does the installed window match the source being reviewed? Record the window, style and state separately. |

Do not place two states in one mock window. Keep separate images for input, result and history. Label a fixture explicitly so reviewers can distinguish it from a running build.
