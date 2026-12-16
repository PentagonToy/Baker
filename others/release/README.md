# Release preparation

Update `VERSION`, `CHANGELOG.md` and the current release notes together. Build from a committed source revision using [the development guide](../../docs/help/development.md), with generated files outside the repository.

Run the checks for the changed behaviour, type-check the app and build its production bundle. Use `tools/release_check.py --app /path/to/Baker.app --output /external/check.json` to audit resources, licences and signing. Create the DMG with `tools/package_dmg.sh`, mount it and verify the packaged app’s version and signature. Check an installation with existing data and screen-recording permissions; distinguish that from clean-machine coverage.

Publish the matching Git tag, DMG, SHA-256 checksums and a concise validation report. State signing, notarisation and test limitations. Keep optional model and PDF-engine releases separate, with pinned hashes, licences, provenance and corresponding source. Update the Homebrew cask only after the app asset is public and its checksum is verified.

## Signed in-app updates

Use Sparkle's `generate_keys --account baker` to provision a Baker signing key in Keychain for the first update-enabled release. Set `BAKER_SPARKLE_PUBLIC_KEY` to the corresponding public key when creating the Developer ID app. Sparkle's tools are in the SwiftPM scratch directory under `artifacts/sparkle/Sparkle/bin/`. Build and notarise with the normal Baker release process.

After stapling the final DMG, place it in a clean distribution directory with an optional same-stem Markdown release-notes file. Set `VERSION` to the release version, then run:

```sh
/path/to/generate_appcast --account baker --maximum-deltas 0 --embed-release-notes \
  --download-url-prefix "https://github.com/PentagonToy/Baker/releases/download/v${VERSION}/" \
  /absolute/distribution
```

Upload `appcast.xml` with the DMG and checksum to the stable app release. The app reads the feed from the latest stable GitHub release. Keep model and engine releases out of that channel. Verify the signed appcast and archive, and keep the final DMG bytes unchanged after generating the feed.
