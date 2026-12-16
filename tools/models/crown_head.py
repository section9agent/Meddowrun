"""Stylize the pin-crown head (a generic townswoman's head) for the townspeople.

usage: crown_head.py <base_basic_pbr.glb> <texture_emissive.png> <out.glb> <tex_px>

The model is already light (5,900 triangles) and its pins are too thin to simplify, so
the mesh is kept. Each triangle gets a part from its texture colour and height; every
part is one flat palette colour except the glowing band, pins and balls of the hat,
which keep their own colours and glow (texture and glow map shrunk to tex_px).
Cut below the choker, the cut put at y 0, scaled so the face matches a townsperson's.
"""
import sys, numpy as np, trimesh
from PIL import Image

src, emis_path, dst, tex_px = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
CUT, SCALE = 0.47, 0.39

def lin(c):
    c = np.asarray(c, float)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)

PART = {  # sRGB, roughness, metallic, emission
    "hat":    ([0.05, 0.04, 0.07], 0.12, 0.0, 0.0),   # glossy black bowl
    "skin":   ([0.62, 0.5, 0.64], 0.3, 0.0, 0.0),     # mauve painted skin
    "hair":   ([0.06, 0.04, 0.07], 0.45, 0.0, 0.0),   # black bob
    "lips":   ([0.95, 0.42, 0.18], 0.25, 0.0, 0.0),   # orange lips
    "neck":   ([0.05, 0.04, 0.06], 0.75, 0.0, 0.0),   # black turtleneck
    "choker": ([0.85, 0.85, 0.9], 0.2, 1.0, 0.0),     # silver choker
}

m = trimesh.load(src, force='mesh', process=False)
V = np.asarray(m.vertices, float); F = np.asarray(m.faces); uv = np.asarray(m.visual.uv)
tex_img = m.visual.material.baseColorTexture.convert('RGB')
tex = np.asarray(tex_img).astype(float); h, w, _ = tex.shape
emis_img = Image.open(emis_path).convert('RGB')
emis = np.asarray(emis_img).astype(float); eh, ew, _ = emis.shape

fuv = uv[F].mean(1)
def sample(img, hh, ww, u):
    return img[((1 - u[:, 1]) % 1 * (hh - 1)).astype(int), (u[:, 0] % 1 * (ww - 1)).astype(int)]
px = sample(tex, h, w, fuv); pe = sample(emis, eh, ew, fuv)
r, g, b = px.T; lum = px.mean(1); lit = pe.max(1) > 30
c = V[F].mean(1); x, y, z = c.T

keep = y >= CUT
lab = np.full(len(F), "hair", dtype=object)
lab[y < 0.58] = "neck"
lab[(y < 0.58) & (lum > 95) & (np.abs(r - b) < 40)] = "choker"
face = (y >= 0.58) & (y < 0.92)
ZF = z[face].max()
front = face & (z > ZF - 0.12) & (np.abs(x - 0.005) < 0.125)
lab[front & (lum >= 25)] = "skin"                      # the face, by place (one side is in shadow)
lab[face & (r > 140) & (r - g > 50)] = "lips"
hat = y >= 0.92
lab[hat] = "hat"
lab[hat & lit] = "jewels"                              # rim band, jewel, pins, balls: own colours, glowing
lab[y >= 1.45] = "jewels"

# Tidy flat parts: a triangle takes the part most of its neighbours have (jewels untouched).
mesh = trimesh.Trimesh(V, F, process=False)
nbf = [[] for _ in range(len(F))]
for a_, b_ in mesh.face_adjacency:
    nbf[a_].append(b_); nbf[b_].append(a_)
for _ in range(2):
    new = lab.copy()
    for fi, ns in enumerate(nbf):
        if lab[fi] in ("jewels", "lips", "skin"):
            continue
        vals = [v for v in lab[ns] if v != "jewels"]
        if len(vals) >= 2:
            best = max(set(vals), key=vals.count)
            if vals.count(best) >= 2:
                new[fi] = best
    lab = new

Vo = (V - [0, CUT, 0]) * SCALE
N = mesh.vertex_normals
small_tex = tex_img.resize((tex_px, tex_px), Image.LANCZOS)
small_emis = emis_img.resize((tex_px, tex_px), Image.LANCZOS)
scene = trimesh.Scene()
for part in sorted(set(lab[keep])):
    fs = F[keep & (lab == part)]
    used = np.unique(fs); remap = -np.ones(len(V), int); remap[used] = np.arange(len(used))
    if part == "jewels":
        mat = trimesh.visual.material.PBRMaterial(name=part, baseColorTexture=small_tex, emissiveTexture=small_emis,
                                                  emissiveFactor=[1.0, 1.0, 1.0], roughnessFactor=0.25, metallicFactor=0.0)
        vis = trimesh.visual.TextureVisuals(uv=uv[used], material=mat)
    else:
        col, rough, metal, emit = PART[part]
        mat = trimesh.visual.material.PBRMaterial(
            name=part, baseColorFactor=list(lin(col)) + [1.0], roughnessFactor=rough, metallicFactor=metal,
            emissiveFactor=list(lin(col) * emit) if emit else None)
        vis = trimesh.visual.TextureVisuals(material=mat)
    scene.add_geometry(trimesh.Trimesh(Vo[used], remap[fs], vertex_normals=N[used], process=False, visual=vis), geom_name=part)
scene.export(dst, include_normals=True)
kept = lab[keep]
print(f"crown head: {int(keep.sum())} tris, height {round((V[F[keep]].reshape(-1,3)[:,1].max() - CUT) * SCALE, 3)} m, "
      f"parts { {p: int((kept == p).sum()) for p in sorted(set(kept))} }")
