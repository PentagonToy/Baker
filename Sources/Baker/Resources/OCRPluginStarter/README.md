# Make an OCR extension

This starter sends a fixed formula to Baker. It uses no account, network or dependencies, so you can test the protocol before writing your recognition code.

1. Run `baker plugin-check /absolute/project` to execute the adapter against local fixtures.
2. Run `baker plugin-pack /absolute/project --output /absolute/path/to/Starter.zip`.
3. Open Baker → Settings → Extensions, add the ZIP and review the approval prompt. Use **Test Connection** to run its probe.
4. To try the demo result, temporarily select **Plugin first** for Formula OCR and capture a formula. Set the priority back to Baker after the test.
5. Rename the adapter and give it a unique ID in `plugin.json`, then replace `recognize_formula` in `plugin.py`. Review the protocol for PDF conversion and distribution.

The CLI uses Baker’s included Python. With your own Python 3.10 or later, you can also run `python3 sdk.py check` and `python3 sdk.py pack /absolute/Starter.zip` from this folder. The demo result is always `x^2 + 1`. The ZIP contains only `plugin.json` and `plugin.py`. If your implementation needs more code, explicitly add the required files to the archive. Keep credentials and mutable data outside the package. Update the version when distributing a new ZIP.

[Full plugin protocol and CLI commands](https://pentagontoy.github.io/Baker/help/plugins/)
