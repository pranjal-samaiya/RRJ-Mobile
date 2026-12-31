from pathlib import Path
import shutil,json,hashlib
base=Path('build/web')
out=Path('build/pwa')
if out.exists():shutil.rmtree(out)
items=[]
digest=hashlib.sha256()
template=Path('tool/sw.template').read_text()
digest.update(template.encode())
for f in sorted(base.rglob('*')):
 if not f.is_file():continue
 name=f.relative_to(base).as_posix()
 if not (name.startswith(('icons/','assets/')) or name in ['index.html','favicon.png','flutter_bootstrap.js','main.dart.js','manifest.json','canvaskit/canvaskit.js','canvaskit/canvaskit.wasm']):continue
 dest=out/name
 dest.parent.mkdir(exist_ok=True,parents=True)
 shutil.copyfile(f,dest)
 items.append('./'+name)
 digest.update(name.encode());digest.update(dest.read_bytes())
(out/'sw.js').write_text(template.replace('__VERSION__',digest.hexdigest()[:16]).replace('__FILES__',json.dumps(items)))
print(len(items),'files ready')
