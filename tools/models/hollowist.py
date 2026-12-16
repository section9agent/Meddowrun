"""Stylize the Hollowist from his textured Hyper3D model, matched to the source picture.

usage: hollowist.py <holo40k.glb> <out.glb> <target_tris>

Input is furnish.py's texture-preserving 40k reduction at 1.9 m. Each point gets a part
from its texture colour and place on the body, borders are cleaned, then the mesh is
simplified to target_tris and each new face takes the part of the nearest original face.
"""
import sys, numpy as np, trimesh, fast_simplification
from scipy.spatial import cKDTree

src, dst, target = sys.argv[1], sys.argv[2], int(sys.argv[3])

def lin(c):
    c = np.asarray(c, float)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)

# Colours from the picture, nudged onto the game's palette.
PART = {  # sRGB, roughness, metallic, emission
    "robe":   ([0.82, 0.42, 0.78], 0.62, 0.0, 0.0),   # orchid pink cloth
    "hat":    ([0.96, 0.56, 0.45], 0.2, 0.0, 0.0),    # round salmon halo-hat, enamel
    "skin":   ([0.93, 0.85, 0.86], 0.18, 0.0, 0.0),   # pale porcelain face and hands
    "badge":  ([0.7, 0.55, 0.95], 0.2, 0.0, 0.0),     # lilac triangle on the forehead
    "eye":    ([0.75, 0.7, 1.0], 0.3, 0.0, 2.2),      # the third eye, glowing
    "tights": ([0.08, 0.06, 0.1], 0.8, 0.0, 0.0),
    "shoes":  ([0.05, 0.04, 0.07], 0.08, 0.0, 0.0),   # glossy black
}

m = trimesh.load(src, force='mesh', process=False)
V = np.asarray(m.vertices, float); F = np.asarray(m.faces); uv = np.asarray(m.visual.uv)
tex = np.asarray(m.visual.material.baseColorTexture.convert('RGB')).astype(float)
h, w, _ = tex.shape
px = tex[((1 - uv[:, 1]) % 1 * (h - 1)).astype(int), (uv[:, 0] % 1 * (w - 1)).astype(int)]
r, g, b = px.T; lum = px.mean(1)
x, y, z = V.T

lab = np.full(len(V), "robe", dtype=object)
skinlike = (r - g > 25) & (g > 130) & (np.abs(r - b) < 45)            # peach/pale, not pink
lab[(y < 0.45) & (lum < 90)] = "tights"
lab[(y < 0.13) & (lum < 90)] = "shoes"
lab[(np.abs(x) > 0.45) & skinlike] = "skin"                              # hands
head = y > 1.665
lab[head] = "hat"
XC = 0.03                                                                # head's centre line
face = head & (z > -0.035) & (y < 1.85) & (np.abs(x - XC) < 0.085)
lab[face] = "skin"
badge = head & (y > 1.745) & (z > 0.0) & (b - g > 25)
lab[badge] = "badge"
if badge.any():
    bc = V[badge].mean(0)
    lab[badge & (np.linalg.norm(V - bc, axis=1) < 0.02)] = "eye"

# Weld seams, then tidy: each point takes the part most of its neighbours have.
_, first, inv = np.unique(np.round(V, 5), axis=0, return_index=True, return_inverse=True)
inv = inv.ravel(); lab2 = np.empty(len(first), dtype=object); lab2[inv] = lab
V, F, lab = V[first], inv[F], lab2
F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]
nb = trimesh.Trimesh(V, F, process=False).vertex_neighbors
for _ in range(3):
    new = lab.copy()
    for i, ns in enumerate(nb):
        if ns and lab[i] != "eye":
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
        if len(vals) >= 2 and flab[fi] != "eye":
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
print(f"hollowist: {len(Fs)} tris, size {np.round(Vs.max(0) - Vs.min(0), 2)}, parts { {p: int((flab == p).sum()) for p in sorted(set(flab))} }")
