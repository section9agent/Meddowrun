"""Stylize the Grand Votive from his textured Hyper3D model, matched to his picture.

usage: votive.py <base_basic_pbr.glb> <out.glb> <target_tris>

The model is light (5,500 triangles), so it is split finer first (texture coordinates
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
    "robe":  ([0.86, 0.4, 0.2], 0.65, 0.0, 0.0),    # burnt-orange cloth
    "skin":  ([0.88, 0.62, 0.52], 0.35, 0.0, 0.0),  # warm painted skin
    "hair":  ([0.09, 0.06, 0.08], 0.55, 0.0, 0.0),   # long hair and beard, dark plum-black
    "bust":  ([0.72, 0.68, 0.9], 0.12, 0.0, 0.0),   # the small lilac porcelain bust he holds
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

lab = np.full(len(V), "robe", dtype=object)
gr = g / np.maximum(r, 1.0)
lab[(gr > 0.6) & (lum > 110) & (b < r)] = "skin"            # face, hands
lab[y < 0.36] = "skin"                                     # bare legs and feet below the hem
lab[(y > 1.665) & (y < 1.83) & (z > 0.04) & (np.abs(x) < 0.075)] = "skin"   # the face
near_bust = (y > 1.1) & (y < 1.3) & (np.abs(x) < 0.16) & (z > 0.03)
lab[near_bust & (gr > 0.5) & (lum > 95) & (b < r)] = "skin"               # the hands holding it
face = (y > 1.665) & (y < 1.83) & (z > 0.04) & (np.abs(x) < 0.075)
lab[(lum < 50) & (y > 1.45) & ~face] = "hair"
lab[(lum < 28) & face] = "hair"                                            # brows and eyes
lab[(b > r + 10) & (y > 1.12) & (y < 1.45) & (np.abs(x) < 0.09) & (z > 0.05)] = "bust"
# Weld seams, then tidy: each point takes the part most of its neighbours have.
_, first, inv = np.unique(np.round(V, 5), axis=0, return_index=True, return_inverse=True)
inv = inv.ravel(); lab2 = np.empty(len(first), dtype=object); lab2[inv] = lab
V, F, lab = V[first], inv[F], lab2
F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]
nb = trimesh.Trimesh(V, F, process=False).vertex_neighbors
for _ in range(3):
    new = lab.copy()
    for i, ns in enumerate(nb):
        if ns and lab[i] != "bust":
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
        if len(vals) >= 2 and flab[fi] != "bust":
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
print(f"votive: {len(Fs)} tris, size {np.round(Vs.max(0) - Vs.min(0), 2)}, parts { {p: int((flab == p).sum()) for p in sorted(set(flab))} }")
