#!/bin/bash
# Exports the game and puts it on GameTapGo:  bash web/publish.sh <gametapgo folder>   (needs GODOT, version 4.3, with web templates)
set -e
cd "$(dirname "$0")/.."; SITE="$1/games/future-warfront"; mkdir -p build "$SITE"; touch build/.gdignore
"$GODOT" --headless --import --path . >/dev/null 2>&1 || true
"$GODOT" --headless --path . --export-release Web build/index.html >/dev/null 2>&1
python3 - "$SITE" <<'P'
import gzip,os,sys,json,glob,re
s=sys.argv[1]+'/';b='build/'
for a,c in (('index.wasm','engine.bin'),('index.pck','game.bin')): open(s+c,'wb').write(gzip.compress(open(b+a,'rb').read(),9,mtime=0))
for a in ('index.js','index.audio.worklet.js'): open(s+a,'wb').write(open(b+a,'rb').read())
v=re.search(r'VERSION := "v([\d.]+)"',open('src/game.gd').read())[1]
t=open('web/index.html').read()
for k,x in {'@V@':v,'@TOT@':os.path.getsize(s+'engine.bin')+os.path.getsize(s+'game.bin'),'@PCK@':os.path.getsize(b+'index.pck'),'@WASM@':os.path.getsize(b+'index.wasm')}.items(): t=t.replace(k,str(x))
open(s+'index.html','w').write(t); open(s+'guide.js','w').write(open('web/guide.js').read())
json.dump({f:open(f).read() for f in sorted(glob.glob('src/*.gd')) if 'autotest' not in f},open(s+'code.json','w'))
print('Future Warfront v'+v+' is in',s)
P
