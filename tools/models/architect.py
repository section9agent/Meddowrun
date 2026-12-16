"""Stylize the Architect from his textured Hyper3D model, matched to his picture.

usage: architect.py <base_basic_pbr.glb> <out.glb> <target_tris>

The model is light (5,400 triangles), so it is split finer first (texture coordinates
carried along) so the colour borders are not cut along big triangles. Each point gets a
part from its texture colour and place on the body, borders are cleaned, then the mesh is
simplified to target_tris and each new face takes the part of the nearest fine face.
"""
import sys, numpy as np, trimesh, fast_simplification
from scipy.spatial import cKDTree

src, dst, target = sys.argv[1], sys.argv[2], int(sys.argv[3])

def lin(c):
    c = np.asarray(c, float)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)

# Colours from the picture, nudged onto the game's palette.
PART = {  # sRGB, roughness, metallic, emission
    "suit":   ([0.76, 0.3, 0.2], 0.6, 0.0, 0.0),     # rust-orange jumpsuit
    "hat":    ([0.86, 0.38, 0.22], 0.25, 0.0, 0.0),  # orange top hat, enamel
    "hair":   ([0.09, 0.05, 0.07], 0.55, 0.0, 0.0),  # long hair and full beard
    "skin":   ([0.86, 0.76, 0.76], 0.3, 0.0, 0.0),   # pale painted face
    "gloves": ([0.2, 0.13, 0.14], 0.45, 0.0, 0.0),   # dark gloves
    "boots":  ([0.84, 0.4, 0.24], 0.2, 0.0, 0.0),    # orange boots, glossy
}

m = trimesh.load(src, force='mesh', process=False)
V = np.asarray(m.vertices, float); F = np.asarray(m.faces); uv = np.asarray(m.visual.uv)
for _ in range(2):
    V, F, attr = trimesh.remesh.subdivide(V, F, vertex_attributes={"uv": uv})
    uv = attr["uv"]
tex = np.asarray(m.visual.material.baseColorTexture.convert('RGB')).astype(float)
h, w, _ = tex.shape
px = tex[((1 - uv[:, 1]) % 1 * (h - 1)).astype(int), (uv[:, 0] % 1 * (w - 1)).astype(int)]
r, g, b = px.T; lum = px.mean(1)
x, y, z = V.T

lab = np.full(len(V), "suit", dtype=object)
head = y > 1.5
XC = V[head, 0].mean(); ZF = V[(y > 1.64) & (y < 1.77), 2].max()
lab[y >= 1.775] = "hat"
lab[head & (y < 1.775) & (lum < 60)] = "hair"
lab[(y > 1.55) & (y < 1.775)] = "hair"                # everything on the head that isn't face
face = (y > 1.64) & (y < 1.775) & (z > ZF - 0.07) & (np.abs(x - XC) < 0.07)
lab[face & (lum >= 60)] = "skin"
lab[face & (lum < 40)] = "hair"                       # eyes and brows
lab[(lum < 45) & (y > 1.3) & (y < 1.5)] = "hair"      # the dark shoulder tab
lab[(np.abs(x) > 0.17) & (y > 0.73) & (y < 0.9) & (lum < 120)] = "gloves"
lab[y < 0.13] = "boots"
# Weld seams, then tidy: each point takes the part most of its neighbours have.
_, first, inv = np.unique(np.round(V, 5), axis=0, return_index=True, return_inverse=True)
inv = inv.ravel(); lab2 = np.empty(len(first), dtype=object); lab2[inv] = lab
V, F, lab = V[first], inv[F], lab2
F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]
nb = trimesh.Trimesh(V, F, process=False).vertex_neighbors
for _ in range(3):
    new = lab.copy()
    for i, ns in enumerate(nb):
        if ns and lab[i] != "skin":
            vals = list(lab[ns]) + [lab[i]]
            new[i] = max(set(vals), key=vals.count)
    lab = new
flab_hi = np.array([max(set(t), key=list(t).count) for t in lab[F]], dtype=object)
cent_hi = V[F].mean(1)

Vs, Fs = fast_simplification.simplify(V.astype(np.float32), F, target_reduction=max(0.0, 1 - target / len(F)), agg=7)
Vs = np.asarray(Vs, float)
_, idx = cKDTree(cent_hi).query(Vs[Fs].mean(1))
flab = flab_hi[idx]
low = trimesh.Trimesh(Vs, Fs, process=False)
nbf = [[] for _ in range(len(Fs))]
for a_, b_ in low.face_adjacency:
    nbf[a_].append(b_); nbf[b_].append(a_)
for _ in range(2):
    new = flab.copy()
    for fi, ns in enumerate(nbf):
        vals = list(flab[ns])
        if len(vals) >= 2 and flab[fi] != "skin":
            best = max(set(vals), key=vals.count)
            if vals.count(best) >= 2:
                new[fi] = best
    flab = new
Vs = np.asarray(low.vertices)
N = low.vertex_normals

scene = trimesh.Scene()
for part in sorted(set(flab)):
    fs = Fs[flab == part]
    used = np.unique(fs); remap = -np.ones(len(Vs), int); remap[used] = np.arange(len(used))
    col, rough, metal, emit = PART[part]
    mat = trimesh.visual.material.PBRMaterial(
        name=part, baseColorFactor=list(lin(col)) + [1.0], roughnessFactor=rough, metallicFactor=metal,
        emissiveFactor=list(lin(col) * emit) if emit else None)
    sub = trimesh.Trimesh(Vs[used], remap[fs], vertex_normals=N[used], process=False,
                          visual=trimesh.visual.TextureVisuals(material=mat))
    scene.add_geometry(sub, geom_name=part)
scene.export(dst, include_normals=True)
print(f"architect: {len(Fs)} tris, size {np.round(Vs.max(0) - Vs.min(0), 2)}, parts { {p: int((flab == p).sum()) for p in sorted(set(flab))} }")
