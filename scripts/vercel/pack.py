"""Prepare a private Build Output API directory outside the checkout."""
import json, re, shutil, sys
from pathlib import Path
root = Path(sys.argv[1]).resolve()
if root.is_relative_to(Path.cwd()) or root.exists():
    sys.exit('Choose a new directory outside the repository')
web = Path('build/web')
data = Path(sys.argv[2]).read_bytes()
bank = json.loads(data)
assert len(bank)==11 and sum(map(len,bank.values()))==6325 and 20_000_000<len(data)<=24_000_000
assert '/api/bank' in (web/'main.dart.js').read_text()
out = root/'.vercel/output'
func = out/'functions/api/bank.func'
func.mkdir(parents=True)
for i in range(6):
    (func/f'part{i}').write_bytes(data[4000000*i:4000000*(i+1)])
config=Path('lib/firebase_options.dart').read_text().split('FirebaseOptions web =')[1].split(');')[0]
(func/'firebase.json').write_text(json.dumps(dict(re.findall(r"(apiKey|projectId): '([^']+)'",config))))
shutil.copy(Path(__file__).with_name('index.cjs'),func)
(func/'.vc-config.json').write_text(json.dumps(dict(runtime='nodejs22.x',handler='index.cjs',launcherType='Nodejs',shouldAddHelpers=False)))
static=out/'static'
for line in (web/'study-worker.js').read_text().splitlines():
    if line.startswith('const files = '):
        files=list(json.loads(line[14:-1]))
        break
for name in files+['study-worker.js']:
    if name.startswith('https://'): continue
    assert (web/name).resolve().is_relative_to(web.resolve())
    assert not name.endswith(('.pdf','.map')) and 'bundle.json' not in name
    (static/name).parent.mkdir(exist_ok=True,parents=True)
    shutil.copy(web/name,static/name)
(out/'config.json').write_text(json.dumps({'version':3,'routes':[{'src':'/(.*)','headers':{'Cache-Control':'no-store','X-Content-Type-Options':'nosniff','X-Robots-Tag':'noindex'},'continue':True},{'handle':'filesystem'}]}))
print(root)
