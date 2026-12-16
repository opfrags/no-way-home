"""Plan and audit bounded DSM chunks for the current repo's district geometry.
Run with local source files. Does not modify the game, upload data, or claim new districts.
"""
from argparse import ArgumentParser
from pathlib import Path
import hashlib, json, math, struct
from PIL import Image

p=ArgumentParser()
p.add_argument("--atlas",type=Path,required=True)
p.add_argument("--repo",type=Path,required=True)
p.add_argument("--out",type=Path,required=True)
a=p.parse_args()
a.out.mkdir(parents=True,exist_ok=False)
m=json.loads((a.atlas/"harare_terrain.json").read_text())
png=a.atlas/"harare_cop30_height_cm.png"
im=Image.open(png)
im.load()
assert im.mode in ("I;16","I") and im.size==(m["width"],m["height"])
pix=im.load()
source_lon,source_lat=m["origin_lon_lat"]
git_lon,git_lat=31.0522,-17.8292
x_unit=111320*math.cos(math.radians(source_lat))
git_x_unit=111320*math.cos(math.radians(git_lat))
cell=m["cell_m"]
CHUNK=32
chunks={};points={"roads":0,"buildings":0}
datasets={}
def local(lon,lat):return (lon-source_lon)*x_unit,(source_lat-lat)*110650.0
def world(x,z):return ((source_lon+x/x_unit-git_lon)*git_x_unit,(git_lat-(source_lat-z/110650.0))*110574.0)
def indices(lon,lat):
 x,z=local(lon,lat)
 return (x-m["x0_east_m"])/cell,(z-m["z0_south_m"])/cell
for f in sorted((a.repo/"data/osm").glob("*.json")):
 raw=json.loads(f.read_text())
 seen=set()
 for kind in points:
  for row in raw[kind]:
   previous=None
   for lat,lon,*_ in row["pts"]:
    u,v=indices(lon,lat)
    assert 0<=u<=im.width-1 and 0<=v<=im.height-1, (f,lat,lon)
    points[kind]+=1
    # Include every chunk intersecting the bounding box of each real edge.
    # Bbox over-coverage is harmless; no editable feature locations are invented.
    u0,v0=previous or (u,v)
    for y in range(math.floor(min(v,v0)/CHUNK),math.floor(max(v,v0)/CHUNK)+1):
     for x in range(math.floor(min(u,u0)/CHUNK),math.floor(max(u,u0)/CHUNK)+1):
      seen.add((x,y));chunks.setdefault((x,y),set()).add(f.stem)
    previous=(u,v)
 datasets[f.stem]=len(seen)
records={}; raw_grids={}
for (x,y),names in sorted(chunks.items()):
 i,j=x*CHUNK,y*CHUNK
 end_i,end_j=min(i+CHUNK,im.width-1),min(j+CHUNK,im.height-1)
 grid=[[int(pix[ii,jj]) for ii in range(i,end_i+1)]for jj in range(j,end_j+1)]
 assert len(grid)>1 and len(grid[0])>1 and all(0<=v<=65535 for row in grid for v in row)
 flat=[v for row in grid for v in row]
 name=f"{x}_{y}"
 payload=struct.pack("<"+"H"*len(flat),*flat)
 (a.out/f"{name}.u16le").write_bytes(payload)
 lo=world(m["x0_east_m"]+i*cell,m["z0_south_m"]+j*cell)
 hi=world(m["x0_east_m"]+end_i*cell,m["z0_south_m"]+end_j*cell)
 records[name]={"grid_samples":[len(grid[0]),len(grid)],"corner_world_xz_m":[lo,hi],
 "district_extracts":sorted(names),"sha256":hashlib.sha256(payload).hexdigest()}
 raw_grids[(x,y)]=grid
seams=0
for (x,y),grid in raw_grids.items():
 east=raw_grids.get((x+1,y));south=raw_grids.get((x,y+1))
 if east:
  assert [r[-1]for r in grid]==[r[0]for r in east];seams+=1
 if south:
  assert grid[-1]==south[0];seams+=1
manifest={"schema":"nwh-relief-plan-1","source_kind":"Copernicus GLO-30 resampled DSM; not surveyed street grades",
"source_sha256":hashlib.sha256(png.read_bytes()).hexdigest(),"source_datum":"EGM2008","source_spacing_m":cell,
"height_decode":{"base_asl_m":m["png_base_elevation_m"],"units_m":m["png_step_m"],"godot_zero_asl_m":1481.5},
"scope":"only chunks touched by existing repo feature extracts; no added roads, buildings, collision, runtime mounts or playable claims",
"input_vertices":points,"district_extract_counts":datasets,"shared_edges_equal":seams,"chunks":records}
(a.out/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
print(f"districts={len(datasets)} chunks={len(records)} shared_source_edges_exact={seams} road_vertices={points['roads']} building_vertices={points['buildings']}")
