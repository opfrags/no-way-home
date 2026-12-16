"""MAP-40 provisional check of audited zone boxes, not a city-boundary dataset."""
from collections import Counter
import json, math, sys
from pathlib import Path

CELL = 200.0
LAT0, LON0 = -17.8292, 31.0522
XFACTOR = 111320.0 * math.cos(math.radians(LAT0))
ZFACTOR = 110574.0
EPS = 1e-5

def project_bounds(d):
    x0, x1 = [(float(d[k]) - LON0) * XFACTOR for k in ('min_lon','max_lon')]
    z0, z1 = [-(float(d[k]) - LAT0) * ZFACTOR for k in ('max_lat','min_lat')]
    if not (x0 < x1 and z0 < z1 and all(map(math.isfinite,(x0,x1,z0,z1)))):
        raise ValueError("Invalid district bounds")
    return x0,z0,x1,z1

def overlap(a,b):
    q=(max(a[0],b[0]),max(a[1],b[1]),min(a[2],b[2]),min(a[3],b[3]))
    return q if q[2]-q[0]>EPS and q[3]-q[1]>EPS else None

def area(box):
    return (box[2]-box[0])*(box[3]-box[1])

def union_area(boxes):
    if not boxes:
        return 0.0
    edges=sorted({q[i] for q in boxes for i in (0,2)})
    total=0.0
    for x0,x1 in zip(edges,edges[1:]):
        z_spans=sorted((q[1],q[3]) for q in boxes if q[0]<x1 and q[2]>x0)
        end=-math.inf
        length=0.0
        for low,high in z_spans:
            length+=max(0.0,high-max(low,end)); end=max(end,high)
        total+=(x1-x0)*length
    return total

def audit(matrix):
    zones=matrix['districts']
    rects={x['zone']:project_bounds(x['declared_bbox']) for x in zones}
    if len(rects)!=len(zones):
        raise ValueError("Duplicate zone slug")
    order=[x['zone'] for x in zones if x['data_provenance']!='synthetic_stub']
    osm=set(order)
    envelope=(min(r[0] for r in rects.values()),min(r[1] for r in rects.values()),max(r[2] for r in rects.values()),max(r[3] for r in rects.values()))
    nx=math.ceil(envelope[2]/CELL)-math.floor(envelope[0]/CELL)
    nz=math.ceil(envelope[3]/CELL)-math.floor(envelope[1]/CELL)
    if nx*nz>2_000_000: raise ValueError("Unexpected input bounds, CRS or denominator")
    counts=Counter(); proposed=Counter(); covered=0.0; osm_area=0.0
    for i in range(math.floor(envelope[0]/CELL),math.ceil(envelope[2]/CELL)):
        for j in range(math.floor(envelope[1]/CELL),math.ceil(envelope[3]/CELL)):
            unit=overlap((i*CELL,j*CELL,(i+1)*CELL,(j+1)*CELL),envelope)
            if unit is None: continue
            members={s:q for s,r in rects.items() if (q:=overlap(r,unit)) is not None}
            c=union_area(members.values())
            if c<=EPS: counts['no_seed_box']+=1
            elif c<area(unit)-EPS: counts['partly_in_seed_boxes']+=1
            else: counts['fully_in_seed_boxes']+=1
            covered+=c; osm_area+=union_area([q for s,q in members.items() if s in osm])
            if len(members)>1: counts['multiple_seed_box_candidates']+=1
            if members:
                # Priority for pilot ownership only: source-based zone, coverage, then stable tie-break.
                k=min(members,key=lambda s:(s not in osm,-area(members[s]),area(rects[s]),s))
                proposed[k]+=1
    assert sum(counts[k] for k in ('no_seed_box','partly_in_seed_boxes','fully_in_seed_boxes'))==nx*nz
    assert abs(covered-union_area(rects.values()))<0.01
    assert sum(proposed.values())==nx*nz-counts['no_seed_box']
    return {
        'scope_status':'HOLD_BOUNDARY_NOT_VERIFIED',
        'scope_explanation':'Existing district bounding-box envelope only; neither a city boundary nor measured geometry or approved assignments.',
        'grid_cell_m':int(CELL),'audit_envelope_grid_cells':nx*nz,'zone_count':len(rects),
        'audit_envelope_area_km2':round(area(envelope)/1e6,3),
        'seed_box_union_km2':round(covered/1e6,3),'osm_source_zone_box_union_km2':round(osm_area/1e6,3),
        'counts':dict(counts),'candidate_owner_cells_not_final':dict(sorted(proposed.items())),
        'named_gap_count':sum(a['coverage_status']=='uncovered_gap' for a in matrix['suburb_corridor_coverage']),
        'production_ready_cells_claimed':0
    }

if __name__=='__main__':
    assert union_area([(0,0,8,8),(4,4,12,12),(4,4,12,12)])==112
    assert overlap((0,0,200,200),(200,0,400,200)) is None
    doc=audit(json.loads(Path(sys.argv[1]).read_text()))
    print(json.dumps(doc,indent=2))
