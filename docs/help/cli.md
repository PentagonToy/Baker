# Agent CLI

Use `baker --help` to find a command and `baker COMMAND --help` to see its options. Start Baker for live commands. Version, Unicode, formula OCR, and extension development commands can run with the app closed.

```sh
baker pdf "My paper.pdf" -o "My paper.md"
baker pdf "My paper.pdf" -o "My paper.tex" --format latex --provider plugin
baker plugins --field priorities.markdown
baker status --field files.queued
```

Input and output paths can be relative to the current directory. Use a new output path. Commands return compact JSON by default. Use `--field` with a key or dotted path for a single value. Strings are printed directly and other values remain JSON. With `--field`, failures go to standard error. Use `baker help` for JSON command discovery.

The bundled launcher is `/Applications/Baker.app/Contents/Resources/CLI/baker`. The source checkout also supplies `tools/baker` to call the installed app.

| Command | Result |
| --- | --- |
| `version` | Installed app version |
| `status` | Busy state, storage, capture count, Files queue and last status |
| `diagnostics` | App memory, caches, preview queues and Scan/OCR/PDF work; no captured content or file paths |
| `history --limit 20 --offset 0` | Capture metadata and saved formula source |
| `formulas --text softmax --format markdown --limit 20` | Search saved formulas and read formatted output without OCR or clipboard changes |
| `copy-formula --text UUID --format latex` | Copy a saved formula without opening it or changing the selected format |
| `result` | Current text, LaTeX, Unicode and export path |
| `capture --format all` | Capture the pointer’s display using the menu bar preference in Settings → Capture |
| `capture --format area` | Interactive area selection |
| `capture --format window` | Interactive window selection |
| `capture --format repeat` | Repeat the saved area |
| `capture --format formula` | Interactive formula capture |
| `record --format video` | Interactive recording setup; GIF is also supported |
| `stop` | Stop recording |
| `cancel` | Cancel work; Scan keeps its draft for review |
| `scan --format status --limit 20 --offset 0` | Read Scan state and a page of draft metadata |
| `import /absolute/image.png` | Add an image to capture history |
| `open-formula --text UUID` | Open a saved equation |
| `copy` | Copy the current result |
| `clear-cache` | Clear preview caches and reconcile history |
| `settings --text Advanced` | Open a settings category |
| `workspace --format formula` | Open Files, Formula, Text Result, Last Export or History using `files`, `formula`, `text`, `exports` or `history` |
| `open-files` | Open Files in the workspace |
| `queue-file /absolute/input.pdf --format markdown` | Add to the Files queue and open it for review |
| `plugin-starter /absolute/new-folder` | Create the offline extension starter without launching the app |
| `plugin-check /absolute/project` | Run the extension’s development probe and formula fixture with Baker’s Python |
| `plugin-pack /absolute/project --output /absolute/plugin.zip` | Package the starter manifest and program without running the extension |
| `plugins` | List approved extensions, supported operations, and saved priorities |
| `plugin-probe` | Test the approved extension |
| `plugin-use ID --format markdown` | Change the saved Markdown priority. Use `local` for Baker |
| `plugin-install plugin.zip` | Open the native approval prompt in Extensions |
| `pdf input.pdf -o new.md` | Convert one PDF to Markdown or LaTeX and report the provider that completed it |
| `formula /absolute/image.png` | Headless recognition without clipboard or history changes |
| `unicode --text '\mathbf{x}+1'` | Headless plain Unicode approximation |

For `queue-file`, choose `pdf`, `markdown` or `latex` for PDF sources. The choice applies to all waiting documents. Press **Convert Files** in the workspace to begin, or use `baker pdf` to run a single export from the CLI. Capture and recording commands acknowledge the request. Use `status` and `result` to check progress and retrieve the output. Screen Recording permission and interactive selection still apply. Start model downloads in the app.

Baker receives requests through an owner-only mailbox. Each reply must be a regular file owned by the current user, at most 8 MiB, and match the request ID. Invalid replies fail without returning their contents.

`clipboard.preparingImage` reports pending image encoding. `diagnostics` is read-only and remains available during conversion. `process.residentBytes` and `physicalFootprintBytes` describe the app process, excluding OCR workers and WebKit services. Compare repeated samples under the same workload; one reading cannot establish a leak. Cache limits are budgets, not the total memory retained by visible views.

`scrollCapture` reports the current or last scrolling session, control permissions, whether the pointer is inside the selection, automatic start requests, posted scroll events, accepted frames and the last automatic-input issue. Posted events do not prove that the source accepted them. The last state remains available after cancellation.

For structured input, pipe a JSON object to `baker request`, for example `{"operation":"history","limit":5}`. The CLI supplies a fresh request identity and timestamp. Unhandled operations return `ok: false`. Nonzero exit status indicates failure. Use absolute paths inside raw JSON requests.

To expose the bundled launcher on PATH, create a link in your own command directory without replacing an existing command:

```sh
mkdir -p "$HOME/.local/bin"
ln -s /Applications/Baker.app/Contents/Resources/CLI/baker "$HOME/.local/bin/baker"
```

The link is optional. Existing `--adapter` and `--adapter-info` remain available.


Headless `formula` uses the local model. Download it in Baker before starting.

## OCR plugins

For `pdf`, `--provider auto` uses the saved priority. Choose `local` to use Baker’s offline model, or `plugin` to try the approved PDF extension for this job. A failed extension attempt falls back to Baker if the offline model is ready. The reply’s `provider` names the route that completed the export. The default CLI wait is 600 seconds. After a timeout, check `baker status` before retrying.

See [OCR plugins](plugins.md) for ZIP registration and extension configuration. Registration requires native approval.

## Scan

Choose the reader window and any crop or next-page button in Baker. The CLI does not grant permissions or choose a target on your behalf.

| `scan --format` | Action |
| --- | --- |
| `start` | Open or resume the draft; repeat calls leave an active scan unchanged |
| `status --limit 20 --offset 0` | Read state, settings, readiness and page UUIDs with image paths; at most 100 items per call |
| `configure --text '{"delay":2.5,"searchable":true}'` | Set delay or searchable PDF text while paused; delay accepts 0.1–60 seconds |
| `add` | Add one page from a prepared manual scan |
| `pause` / `resume` | Pause or resume a prepared automatic scan |
| `review` | Stop turning pages and review the draft |
| `continue` | Return from review to manual capture; a restored draft needs its reader selected again |
| `select` / `retake` / `remove --text UUID` | Select, retake or remove a reviewed page |
| `move --text UUID --offset -1` | Move a reviewed page earlier; use `1` for later |
| `save --output /absolute/book.pdf` | Save a reviewed draft to a new PDF |
| `close` | Stop the session and close its windows, keeping the draft |

Changes return `accepted` with a small state summary. Poll `status` until `working` is false; `captureReady` indicates that a manual page can be added. Successful saving closes the session; read `result.export` for the output path. Failed or cancelled saves keep the draft. Removing a page is destructive; `close` is the safe way to leave a draft for later.

`diagnostics.scan` contains counts and resource state. Detailed page paths are returned only by `scan --format status`, not by general diagnostics. Scan is available in Baker 0.1.1 and later.
