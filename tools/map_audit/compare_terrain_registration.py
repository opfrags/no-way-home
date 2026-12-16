"""Compare source tile coordinates with GitHub without modifying either checkout."""
import argparse, collections, json, math, pathlib, statistics, struct
p=argparse.ArgumentParser()
p.add_argument('--dot-project', required=True,type=pathlib.Path)
p.add_argument('--github-project', required=True,type=pathlib.Path)
p.add_argument('--output',required=True,type=pathlib.Path)
a=p.parse_args()
base=a.dot_project/'real_world_build/godot'
read=lambda f:json.loads(f.read_text())
local=read(a.dot_project/'city/terrain/harare_terrain.json')
lon0,lat0=local['origin_lon_lat']
gitlon,gitlat=31.0522,-17.8292
sx_local=111320*math.cos(math.radians(lat0)); sx_git=111320*math.cos(math.radians(gitlat))
def project(lat,lon):return ((lon-gitlon)*sx_git,(gitlat-lat)*110574)
def align(x,z):return project(lat0-z/110650,lon0+x/sx_local)
def segment_distance(p,q,r):
 u,v=r[0]-q[0],r[1]-q[1]; norm=u*u+v*v
 t=min(1,max(0,((p[0]-q[0])*u+(p[1]-q[1])*v)/norm)) if norm else 0
 return math.hypot(p[0]-q[0]-t*u,p[1]-q[1]-t*v)
def normalize(s):
 return ' '.join(s.casefold().replace('ave ','avenue ').replace(' avenue west',' avenue').split())
tiles=read(base/'world_source/tiles.json')
rd=read(base/'ridgeway/tile.json')
nw,sout=rd['northwest_lon_lat'],rd['southeast_lon_lat']
x0,z0=rd['origin_xz'];dx,dz=rd['extent_xz_m']
corners=[]
for (x,z),(lon,lat) in zip([(x0,z0),(x0+dx,z0+dz)],[nw,sout]):
 corners.append(math.dist(align(x,z),project(lat,lon)))
assert max(corners)<1e-5,corners
slots=[("central",["cbd_core","cbd_frontages","eastgate_fourth"]),("highlands_park",["highlands_park"]),("ridgeway",["ridgeway","highlands_park"])]
report={'flat_datum_in_github':True,'source_datum_m':1481.5,'vertical_reference':'EGM2008 DSM','scale_x':sx_git/sx_local,'scale_z':110574/110650,'translate_xz_m':align(0,0),'ridgeway_corner_residual_m':corners,'zones':{}}
for i,(label,sources) in enumerate(slots):
 by_name=collections.defaultdict(list)
 for src in sources:
  for r in read(a.github_project/f'data/osm/{src}.json')['roads']:
   if r.get('name'):
    geo=[project(*pt[:2]) for pt in r['pts']]
    by_name[normalize(r['name'])].extend(zip(geo,geo[1:]))
 if i<2:
  t=tiles[i];x,z=t['x'],t['z']; w=(t['n']-1)*t['d']; h=w
  raw=(base/f'world_source/{label}.bin').read_bytes()
  y=struct.unpack('<'+'f'*(len(raw)//4),raw)
  roads=[(r[2],[[p for p in r[3]]])for r in read(base/f'world_source/{label}_roads.json')]
 else:
  x,z=x0,z0;w,h=dx,dz;y=[p[1] for p in rd['vertex']]
  roads=[(r.get('name'),[[(p[0],p[2]) for p in part] for part in r['segments']]) for r in rd['roads']]
 res=collections.defaultdict(list)
 for n,parts in roads:
  if not n:continue
  ns=normalize(n)
  if ns in by_name:
   for ps in parts:
    for u,v in ps: res[n].append(min(segment_distance(align(x+u,z+v),q,r) for q,r in by_name[ns]))
 report['zones'][label]={'aligned_bbox_corners_m':[align(x,z),align(x+w,z+h)],'vertical_range_m':[min(y),max(y)],
   'road_residuals':{n:{'samples':len(rr),'median_m':round(statistics.median(rr),3),'within_2m':sum(d<=2 for d in rr),'max_m':round(max(rr),3)} for n,rr in sorted(res.items())}}
# Cross-tile edge is checked against the original triangulated height row.
hp=tiles[1]
raw=(base/'world_source/highlands_park.bin').read_bytes()
nh=hp['n']; hz=hp['z']; step=hp['d']
hp_y=struct.unpack('<'+'f'*(len(raw)//4),raw)
assert x0==hp['x']+(nh-1)*step
seam={z:h for x,h,z in rd['vertex'] if abs(x)<=1e-7}
errors=[]
for z,h in seam.items():
 v=(z0+z-hz)/step;j=min(nh-2,max(0,int(v)));f=v-j
 assert 0<=f<=1
 interp=hp_y[j*nh+nh-1]*(1-f)+hp_y[(j+1)*nh+nh-1]*f
 errors.append(abs(h-interp))
assert len(errors)>=18 and max(errors)<1e-5
report['highlands_ridgeway_seam']={'samples':len(errors),'max_vertical_gap_m':max(errors)}
a.output.write_text(json.dumps(report,indent=2)+'\n')
for k,v in report['zones'].items():
 d=v['road_residuals'];print(k,'terrain m',v['vertical_range_m'],'road names',len(d),'road samples',sum(x['samples'] for x in d.values()),'<=2m',sum(x['within_2m'] for x in d.values()))
print('transform',report['translate_xz_m'],report['scale_x'],report['scale_z'],'corner check',corners)
