"""Prepare a local-only unified terrain manifest from two pinned Copernicus fixtures."""
from pathlib import Path
from hashlib import sha256
import json, struct, sys
a,b,out=map(Path,sys.argv[1:])
docs=[json.loads(p.read_text()) for p in (a,b)]
d=docs[0]
for k in ['source_sha256','grid_step_m','datum_m']:
    assert d[k]==docs[1][k],('mismatched atlas',k)
assert d['grid_step_m']==32 and d['datum_m']==1481.5
tiles={}
for p,doc in zip((a,b),docs):
    for t in doc['tiles']:
        k=t['x'],t['z']
        name=t['name']
        assert '/' not in name and '..' not in name
        blob=(p.parent/(name+'.bin')).read_bytes()
        assert sha256(blob).hexdigest()==t['sha256'] and len(blob)==4356
        if k in tiles: assert tiles[k][0]['sha256']==t['sha256']
        else: tiles[k]=(t,blob,struct.unpack('<1089f',blob))
for (x,z),(t,b,values) in tiles.items():
    if (x+1024,z) in tiles:
        neighbor=tiles[(x+1024,z)][2]
        assert values[32::33]==neighbor[::33],('east seam',x,z)
    if (x,z+1024) in tiles:
        neighbor=tiles[(x,z+1024)][2]
        assert values[-33:]==neighbor[:33],('south seam',x,z)
out.mkdir(parents=True,exist_ok=True)
for t,b,_ in tiles.values(): (out/(t['name']+'.bin')).write_bytes(b)
d['tiles']=[t for _,(t,b,vals) in sorted(tiles.items())]
(out/'assembly_terrain.json').write_text(json.dumps(d,indent=2))
print(f'{len(tiles)} exact terrain chunks; duplicate keys and shared edges verified')
