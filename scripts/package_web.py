"""Package a Flutter --no-web-resources-cdn release with its offline worker."""
import base64
import hashlib
import json
from pathlib import Path
import re
import sys

root = Path(sys.argv[1] if len(sys.argv) > 1 else 'build/web')
if '--hosting' in sys.argv:
    bank = root / 'database_bundle.json'
    if not bank.exists():
        sys.exit('Missing database_bundle.json. A hosting deploy would remove offline downloads.')
    data = json.loads(bank.read_bytes())
    if not isinstance(data, dict) or not data or any(
            not isinstance(rows, list) or not rows for rows in data.values()):
        sys.exit('Missing or empty question volumes')
    if 'demo-anesthesia-release' in (root / 'main.dart.js').read_text():
        sys.exit('Refusing to publish an emulator build')
bootstrap = (root / 'flutter_bootstrap.js').read_text()
if 'study-worker.js' not in bootstrap or '"useLocalCanvasKit":true' not in bootstrap:
    sys.exit('Rebuild using flutter build web --release --no-web-resources-cdn')
assets = {}
for pattern in ['index.html', 'flutter_bootstrap.js', 'main.dart.js*', 'assets/**/*',
                'canvaskit/canvaskit.js', 'canvaskit/canvaskit.wasm', 'manifest.json',
                'icons/*.png', 'favicon.png', 'version.json']:
    for path in sorted(root.glob(pattern)):
        if path.is_file() and path.suffix != '.map':
            digest = hashlib.sha256(path.read_bytes()).digest()
            assets[path.relative_to(root).as_posix()] = 'sha256-' + base64.b64encode(digest).decode()
if 'main.dart.js' not in assets or 'canvaskit/canvaskit.wasm' not in assets:
    sys.exit('Incomplete Flutter build')
# FlutterFire injects these modules at runtime, even for an offline session.
code = (root / 'main.dart.js').read_text()
if not re.search(r'\b12\.14\.0\b', code):
    sys.exit('Check FlutterFire SDK version and startup modules after upgrading')
for module in ['app', 'app-check', 'auth', 'firestore-pipelines', 'storage']:
    assets[f'https://www.gstatic.com/firebasejs/12.14.0/firebase-{module}.js'] = ''
worker = 'const files = ' + json.dumps(assets, sort_keys=True) + ';\n'
worker += Path(__file__).with_name('study-worker.js').read_text()
revision = hashlib.sha256(worker.encode()).hexdigest()[:20]
(root / 'study-worker.js').write_text(f'const revision = "{revision}";\n' + worker)
print(f'Packaged {len(assets)} offline resources for {revision}')
