# Development builds

Normal use needs no Python path or JSON configuration. Developers can enable **Settings → Advanced → Developer overrides → Use external OCR runtimes** to select Python, model configuration and Tesseract paths.

## Local build

On a prepared Workspace Mac, run `others/builder/Build.command`. It checks runtimes, builds the app, validates PDF output, backs up the installed app and replaces it. It installs no packages and downloads no models. The [builder guide](https://github.com/PentagonToy/Baker/blob/main/others/builder/README.md) covers preparation and build-only checks.

The app contains the formula runtime; formula weights and the structured-PDF engine download separately. `VERSION` supplies the app version. Update it with `CHANGELOG.md` before packaging a release.

## Runtime packaging

Prepare standalone arm64 CPython 3.12 with `tools/formula-requirements.txt` and a local Tesseract installation. Keep generated files outside the checkout:

```sh
python tools/bundle_runtime.py --destination /external/build/runtime --tesseract /absolute/path/to/tesseract
BAKER_RUNTIME_DIRECTORY=/external/build/runtime BAKER_BUILD_DIRECTORY=/external/build/app ./tools/prepare_app.sh
```

The runtime tool copies the standalone interpreter and dependencies, retains notices, relocates non-system libraries and checks imports. The app build stages pinned image tools offline, relocates Potrace’s private library and signs nested native binaries. See [image-tool packaging](https://github.com/PentagonToy/Baker/tree/main/others/image-tools).

Current packaged libraries require macOS 26.0 for capture and 26.2 for PDF conversion. The Swift package also requires macOS 26.0. Runtime manifests can raise the minimum for a packaged engine.

Use `BAKER_SIGN_MODE=developer-id` and `BAKER_SIGN_IDENTITY` for Developer ID Application signing. This enables hardened runtime and secure timestamps for all bundled native code. The default `local` mode retains development signing and provides no notarisation. After building, `tools/package_dmg.sh /path/to/Baker.app /external/build/Baker.dmg` creates and verifies the disk image. See [release preparation](https://github.com/PentagonToy/Baker/blob/main/others/release/README.md) for final checks.

## Signing

The builder and `tools/prepare_app.sh` select signing in this order:

1. `BAKER_SIGN_IDENTITY`.
2. `signing_identity` in the ignored `others/builder/builder.local.json`.
3. An opt-in certificate fingerprint in `~/Library/Application Support/PentagonToy/Development/signing-identity`, also supported by remile.
4. Ad-hoc signing when none is configured.

A configured identity that cannot sign fails the build. The fingerprint file contains no private key. Keep the certificate and private key in Keychain.

Ad-hoc identity changes can invalidate privacy permissions after rebuilding. A fixed self-signed identity preserved Screen Recording permission across a tested rebuild and replacement on one development Mac. Other systems still require validation. Switching from an existing ad-hoc build can need one fresh approval.

Local signing provides neither Developer ID nor notarisation. Public Developer ID distribution requires [Apple Developer Program membership](https://developer.apple.com/programs/whats-included/). Creating or trusting a certificate requires the owner’s consent. See [Apple’s code-signing requirements](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements).

## Unbundled development

```sh
BAKER_BUILD_CONFIGURATION=debug BAKER_BUILD_DIRECTORY=/external/build/debug ./tools/prepare_app.sh
```

Enable developer overrides, select Python with the pinned formula requirements and prepare a model with `tools/provision_formula_model.py`. Its `baker-config.json` supports decoding experiments. `BAKER_BUILD_SYSTEM=native` remains available for affected Swift toolchains.

## Models and PDF distribution

`tools/optimize_document_models.py` prepares MFR `mlp-int8-v1`: encoder feed-forward matrices use INT8; attention and decoder remain FP32. It checks pinned inputs and records the recipe and output hashes. Existing variant caches remain usable. New installs and repairs download the verified optimised model from GitHub Releases. Base-app packaging strips formula weights from reused runtimes and retains only pinned descriptors and workers.

Use `tools/optimise_plus_s.py` and `tools/package_plus_s.py` for the optional plus-S FP32 CPU model. The [model package guide](../models/README.md) records export repairs, licence notices, validation and versioned release assets. Formula runtime requirements also include the small `ftfy` and `wcwidth` text-repair dependencies; regenerate the relocatable runtime when adding plus-S to an older build.

The PDF engine lazily loads mixed-precision GLM-OCR and exits after each job. Recognition and reconstruction remain separate, allowing text and geometry changes to be checked against cached page results. [Models and references](recognition.md) records the selected engines, source revisions and validation.

The builder creates an engine archive and pinned descriptor, tests extraction and compares PDF output. Follow the [PDF distribution procedure](https://github.com/PentagonToy/Baker/blob/main/others/builder/PDF-DISTRIBUTION.md) when changing its payload.

## Code ownership

Workbench forwards UI commands to capture, recognition, document, clipboard, storage and export coordinators. CaptureLibrary bounds its thumbnail cache to six images and serialises formula writes. ThumbnailRequests shares each decode between consumers and cancels it when the last consumer leaves. ClipboardCoordinator serialises image preparation, cancels superseded work and drains its worker at shutdown. WorkspaceWindows retains workspace content; ordinary Settings reopening preserves its page, while recovery actions select their destination. Files, Formula, Text Result, Last Export and Capture History use one window and retain their route while the window is closed. Shutdown cancels and awaits active work.

`PreferenceKeys` declares persisted names, types and defaults. `BakerPreferences` receives an explicit `UserDefaults` domain shared with SwiftUI bindings. Migrations preserve existing selections. `BakerError` codes determine recovery guidance; UI alerts omit bounded technical diagnostics and cancellation.

CaptureStore serialises archive access. Imports preserve the source on failure. PNG/SVG format replacement retains capture identity and uses a recovery journal. Recordings use a separate index and bounded first-frame previews. Recognition workers run per job rather than remaining resident.

Formula Workspace decodes the original only in Original or Both mode, limiting its display copy to 2,048 pixels on the longest side. Recognition, copying and exports retain the saved file. The formula renderer accepts up to 16 waiting requests; clearing its cache cancels pending work and releases the app’s WebKit view. Use the [CLI diagnostics](cli.md) to inspect app memory and work queues without loading models or clearing data.

ProcessCompletion observes termination before launch and wakes waiting callers. A 100 ms watchdog checks cancellation and output limits; PDF progress reads occur at most every 250 ms and read up to 16 KiB. Monotonic deadlines allow two seconds for termination before killing and reaping a child. Failure diagnostics retain at most 500 characters from the final 2 KiB of a log.

## Standard tests and CI

Use full Xcode for `swift test --scratch-path /absolute/external/baker-build --jobs 2`. If Command Line Tools are selected, prefix the command with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`. The core XCTest cases cover language selection and bounded process execution, including an explicit isolated child environment.

For relevant pushes to main and dev and for pull requests, macOS CI builds the Release executable and runs XCTest plus the capture archive, process, PDF and formula rendering regressions. These checks use local fixtures. Screen capture permissions, OCR model quality, third-party services and signed installations require separate validation.

## Focused checks

Run each tool with `--output /absolute/path/outside/the/repository`. Checks interpret Swift without building or installing the app.

`tools/test_scroll_capture.py` checks native scrolling pixels through stitching, PNG storage and clipboard encoding, along with selection geometry, automatic pacing and image limits. `tools/test_scroll_start.py` checks automatic focus transfer and cancellation during start, pause and resume without sending input. Both require `--output` pointing outside the source tree. `tools/test_preview_layout.py` checks stack capacity and left/right placement across display layouts.

| Tool | Coverage |
| --- | --- |
| `tools/test_app_installation.py` | Staged app copies, signature checks, retained backups, downgrade refusal and concurrent changes; optional `--signed-app` verifies an existing app |
| `tools/test_preferences.py` | Preference compatibility, migration, errors and recovery |
| `tools/test_workflows.py` | Ownership, cancellation, cache bounds and clipboard precedence |
| `tools/test_lifecycles.py` | Retained windows, settings state and PDF process protocol |
| `tools/test_capture_editor.py` | Drawing, masking, palette and repeat-area geometry |
| `tools/test_history_retention.py` | Retention, missing-file reconciliation and recoverable removal |
| `tools/test_image_tools.py` | Tracing, transparency, Undo, PNG/SVG replacement and SVG clipboard |
| `tools/test_background_removal.py` | Smooth light/dark backgrounds, filled figures and foreground preservation |
| `tools/test_updates.py` | Stable app release selection, daily opt-in scheduling, offline failures and cancellation |
| `tools/test_permissions.py` | Permission refresh and safe reopen arguments without modifying macOS settings |

`tools/test_recording_history.py` additionally needs `--fixtures` containing authored `synthetic.mp4` and `synthetic.gif`. Source checks supplement installed-app tests for recording, window focus, cancellation and clean-machine compatibility.

## Interface conventions

Keep Baker's warm accent for the current selection and primary action. Scan uses equal-width native segmented controls. Shared action buttons use 32-point hit areas, visible neutral borders and a keyboard-focus outline; menus and segmented controls retain native behaviour. Toolbar labels use equal icon slots and compact automatically when space is limited. Supporting text stays at least 13 points. Use the shared surfaces and short state transitions, and honour Reduce Motion.

Check narrow windows, keyboard focus, light and dark appearances, empty states, downloads and failures before shipping an interface change. Type checks and colour calculations do not replace inspection of the running app.

## Apple notarisation

Build with a Developer ID Application identity and `BAKER_SIGN_MODE=developer-id`. Configure a `notarytool` Keychain profile interactively; never put account passwords, private keys or certificate exports in the repository. Run `tools/notarise.sh /external/Baker.app /external/Baker.dmg PROFILE IDENTITY` to submit the app, staple its accepted ticket, package the DMG and notarise/staple the disk image. The script records submission IDs beside the output and resumes those IDs after a timeout. Inspect Apple’s log and correct rejected code before making a fresh submission in a new output folder. Do not reuse an output folder after changing its app or signing identity.

Verify `stapler validate` and Gatekeeper assessment before publication. Calculate release and Homebrew checksums only after stapling, which changes the DMG. Keep clean-machine and optional downloaded-runtime checks separate from base-app notarisation.

Scan draft and PDF checks use `python tools/test_scan.py --output /external/scan-checks`. Add `--ocr` to exercise one local Vision export with generated text. These checks do not capture the screen or read user documents.
