"""Stylize the planet head for the townspeople.

usage: head.py <head40k.glb> <out.glb> <target_tris>

Reads the texture-preserving 40k reduction (furnish.py output, 1.88 m tall), gives
each point a part from its texture colour, cleans the borders, then simplifies to
target_tris and carries the parts over by nearest face. Keeps only the head and
turtleneck (cut at y 0.35), puts the cut at y 0 and scales so the head is about
0.17 m wide: the size of a townsperson's own head above their Head bone.
"""
import sys, numpy as np, trimesh, fast_simplification
from scipy.spatial import cKDTree

src, dst, target = sys.argv[1], sys.argv[2], int(sys.argv[3])
CUT, SCALE = 0.35, 0.17

def lin(c):
    c = np.asarray(c, float)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)

PART = {  # sRGB, roughness, metallic, emission  (colours from the planet head picture)
    "skin":      ([0.72, 0.45, 0.33], 0.4, 0.0, 0.0),    # terracotta clay
    "porcelain": ([0.88, 0.78, 0.82], 0.25, 0.0, 0.0),   # the pale patch over one eye
    "black":     ([0.03, 0.025, 0.06], 0.08, 0.0, 0.0),  # brow, eye line, the socket: glossy
    "neck":      ([0.05, 0.045, 0.07], 0.75, 0.0, 0.0),  # black turtleneck
    "brow":      ([0.03, 0.025, 0.06], 0.3, 0.0, 0.0),   # the one black eyebrow
    "lips":      ([0.75, 0.3, 0.28], 0.3, 0.0, 0.0),
    "chrome":    ([0.95, 0.7, 0.95], 0.3, 0.0, 1.5),     # the glowing pink orbit ring
    "planet":    ([1.0, 1.0, 1.0], 0.35, 0.0, 0.5),      # rainbow world (texture below)
}

def rainbow_texture(n=64):
    """Blue at the left through green, yellow and orange to red at the right, purple below."""
    from PIL import Image
    stops = np.array([[0.2, 0.3, 0.75], [0.22, 0.5, 0.6], [0.4, 0.6, 0.3], [0.8, 0.68, 0.25],
                      [0.8, 0.4, 0.2], [0.62, 0.2, 0.28]])
    u = np.linspace(0, 1, n); idx = u * (len(stops) - 1); i0 = np.floor(idx).astype(int).clip(0, len(stops) - 2)
    t = (idx - i0)[:, None]; row = stops[i0] * (1 - t) + stops[i0 + 1] * t
    img = np.zeros((n, n, 3))
    for j in range(n):                      # image row 0 = top of the planet
        k = max(0.0, (j / (n - 1) - 0.6) / 0.4)
        img[j] = row * (1 - 0.7 * k) + np.array([0.55, 0.35, 0.75]) * 0.7 * k
    return Image.fromarray((img * 255).astype(np.uint8))

m = trimesh.load(src, force='mesh', process=False)
V = np.asarray(m.vertices, float); F = np.asarray(m.faces); uv = np.asarray(m.visual.uv)
tex = np.asarray(m.visual.material.baseColorTexture.convert('RGB')).astype(float)
h, w, _ = tex.shape
px = tex[((1 - uv[:, 1]) % 1 * (h - 1)).astype(int), (uv[:, 0] % 1 * (w - 1)).astype(int)]
r, g, b = px.T; lum = px.mean(1)
x, y, z = V.T

lab = np.full(len(V), "skin", dtype=object)
# The pale patch: the face's right side (model -x), forehead to chin.
lab[(x < 0.0) & (z > -0.05) & (y > 0.5) & (y < 1.62)] = "porcelain"
socket = (x > -0.02) & (y > 0.95) & (y < 1.6) & (z > 0.15)
lab[(lum < 50) & (y < 0.6)] = "neck"
lab[(lum < 50) & socket] = "black"
lab[(z > 0.3) & (lum < 60) & (x < 0.0) & (y > 1.2) & (y < 1.6)] = "brow"    # brow and eye line
lab[(z > 0.3) & (r - g > 70) & (g < 105) & (r > 120) & (y > 0.6) & (y < 0.8) & (np.abs(x) < 0.15)] = "lips"
GLOBE, GR = np.array([0.123, 1.237, 0.323]), 0.23
d = np.linalg.norm(V - GLOBE, axis=1)
lab[(np.abs(d - GR) < 0.035) & (z > 0.33)] = "planet"      # the world in the eye
ring = (np.abs(y - 1.245) < 0.03) & (d > GR + 0.02) & (d < GR + 0.12) & (z > 0.25)
lab[ring] = "chrome"                                         # the thin orbit ring
# Weld seams, then tidy: each point takes the part most of its neighbours have.
_, first, inv = np.unique(np.round(V, 5), axis=0, return_index=True, return_inverse=True)
inv = inv.ravel(); lab2 = np.empty(len(first), dtype=object); lab2[inv] = lab
V, F, lab = V[first], inv[F], lab2
F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]
mesh = trimesh.Trimesh(V, F, process=False)
nb = mesh.vertex_neighbors
for _ in range(4):
    new = lab.copy()
    for i, ns in enumerate(nb):
        if ns and lab[i] not in ("brow", "lips"):
            vals = list(lab[ns]) + [lab[i]]
            new[i] = max(set(vals), key=vals.count)
    lab = new
flab_hi = np.array([max(set(t), key=list(t).count) for t in lab[F]], dtype=object)

# Keep the head and neck only. A light copy drops the thin ring, which a coarse
# mesh can only draw as spikes.
keep = V[F].mean(1)[:, 1] >= CUT
if target < 3000:
    keep &= flab_hi != "chrome"
F, flab_hi = F[keep], flab_hi[keep]
cent_hi = V[F].mean(1)

# Simplify, then each new face takes the part of the nearest original face.
Vs, Fs = fast_simplification.simplify(V.astype(np.float32), F, target_reduction=max(0.0, 1 - target / len(F)), agg=7)
Vs = np.asarray(Vs, float)
_, idx = cKDTree(cent_hi).query(Vs[Fs].mean(1))
flab = flab_hi[idx]
low = trimesh.Trimesh(Vs, Fs, process=False)
adj = low.face_adjacency
nbf = [[] for _ in range(len(Fs))]
for a_, b_ in adj:
    nbf[a_].append(b_); nbf[b_].append(a_)
for _ in range(2):
    new = flab.copy()
    for fi, ns in enumerate(nbf):
        vals = list(flab[ns])
        if len(vals) >= 2 and flab[fi] not in ("brow", "lips"):
            best = max(set(vals), key=vals.count)
            if vals.count(best) >= 2:
                new[fi] = best
    flab = new

trimesh.smoothing.filter_taubin(low, lamb=0.5, nu=-0.53, iterations=2)
Vs = np.asarray(low.vertices).copy()
Vs[:, 1] -= CUT
Vs *= SCALE
N = trimesh.Trimesh(Vs, Fs, process=False).vertex_normals

scene = trimesh.Scene()
for part in sorted(set(flab)):
    fs = Fs[flab == part]
    used = np.unique(fs); remap = -np.ones(len(Vs), int); remap[used] = np.arange(len(used))
    col, rough, metal, emit = PART[part]
    mat = trimesh.visual.material.PBRMaterial(
        name=part, baseColorFactor=list(lin(col)) + [1.0], roughnessFactor=rough, metallicFactor=metal,
        emissiveFactor=list(lin(col) * emit) if emit else None)
    vis = trimesh.visual.TextureVisuals(material=mat)
    if part == "planet":
        P = Vs[used] / SCALE + [0, CUT, 0] - GLOBE
        uvp = np.c_[np.clip((P[:, 0] - 0.25 * P[:, 1]) / (2.2 * GR) + 0.5, 0, 1),
                    np.clip(P[:, 1] / (2 * GR) + 0.5, 0, 1)]
        img = rainbow_texture()
        mat = trimesh.visual.material.PBRMaterial(name=part, baseColorTexture=img, emissiveTexture=img,
                                                  emissiveFactor=[0.22, 0.22, 0.22], roughnessFactor=rough, metallicFactor=0.0)
        vis = trimesh.visual.TextureVisuals(uv=uvp, material=mat)
    sub = trimesh.Trimesh(Vs[used], remap[fs], vertex_normals=N[used], process=False, visual=vis)
    scene.add_geometry(sub, geom_name=part)
scene.export(dst, include_normals=True)
print(f"head: {len(Fs)} tris, size {np.round(Vs.max(0) - Vs.min(0), 3)}, parts { {p: int((flab == p).sum()) for p in sorted(set(flab))} }")
