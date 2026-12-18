#!/usr/bin/env python3
"""Exercise CLI discovery, output, and mailbox use without starting Baker."""
import argparse
import json
from pathlib import Path
import subprocess
r = Path(__file__).resolve().parents[1]
p = argparse.ArgumentParser(description=__doc__)
p.add_argument('--output', type=Path, required=True)
o = p.parse_args().output.resolve()
if o == r or r in o.parents:
    p.error('Keep evidence outside the repository')
o.mkdir(parents=True, exist_ok=True)
names = ['Sources/BakerCore/BakerError.swift', 'Sources/BakerCore/AutomationResponse.swift', 'Sources/BakerCore/PDFProvider.swift', 'Sources/BakerCore/LocalProcess.swift', 'Sources/BakerCore/LatexWhitespace.swift', 'Sources/BakerCore/UnicodeMath.swift', 'Sources/Baker/RuntimeDiagnostics.swift', 'Sources/Baker/BakerCLI.swift']
s = '\n'.join((r/n).read_text().replace('import BakerCore\n', '') for n in names)
s += '\nextension Bundle { static let module = Bundle.main }\n'
s += (r/'Sources/Baker/OCRPluginStarter.swift').read_text().replace('import BakerCore\n', '')
s += '\nenum FormulaAdapter { struct Failure: LocalizedError { let message: String; var errorDescription: String? { message } } }\n'
s += (r/'Tests/BakerCLIRegression/main.swift').read_text()
f = o/'checks.swift'
f.write_text(s)
a = subprocess.run(['swift', str(f)], capture_output=True, text=True, timeout=120)
(o/'checks.log').write_text(a.stdout+a.stderr)
if a.returncode:
    print(a.stdout + a.stderr)
    raise SystemExit(a.returncode)
lines = a.stdout.splitlines()
legacy_help = next(json.loads(line) for line in lines if line.startswith('{"captureFormats"'))
assert 'pdf' in legacy_help['commands']
assert legacy_help['pdfProviders'] == ['auto', 'local', 'plugin']
assert 'Usage: baker COMMAND [OPTIONS]' in lines
assert any(line.startswith('Usage: baker pdf PATH -o PATH') for line in lines)
assert 'x+1' in lines
assert 'its reply has no field' in a.stderr
compact = next(line for line in lines if line.startswith('{"available"'))
print(f'Unicode response: {len(compact)} bytes as JSON, {len("x+1")} as a single field.')
print('\n'.join(lines[-2:]))
