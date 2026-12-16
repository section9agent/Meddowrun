"""Stylize a model for Meddowrun: flat palette colours per part, no textures,
softened surfaces, gloss or matte per part.

usage: stylize.py <which> <in.glb> <out.glb> [target_tris]
which: end_table | potted_plant | radio | hollowist | architect

Furniture input is the real-size textured GLB from furnish.py (its texture is only
read to tell the parts apart). Figures are the raw sculpts, simplified here.
Each part becomes its own surface with one flat colour, so Godot needs no textures
and no vertex colours; the game adds its own soft grain on top.
"""
import sys, numpy as np, trimesh, fast_simplification

which, src, dst = sys.argv[1], sys.argv[2], sys.argv[3]
target = int(sys.argv[4]) if len(sys.argv) > 4 else 0

def lin(c):
    c = np.asarray(c, float)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)

# The game's palette (design doc: warm base, pastel structure, deep sky, gloss).
PART = {  # name: (sRGB colour, roughness, metallic, emission strength)
    "peach_enamel": ([0.96, 0.66, 0.56], 0.22, 0.0, 0.0),
    "burnt_orange": ([0.88, 0.42, 0.2], 0.2, 0.0, 0.0),
    "apricot":      ([0.97, 0.7, 0.45], 0.6, 0.0, 0.0),
    "cream":        ([0.95, 0.89, 0.78], 0.55, 0.0, 0.0),
    "terracotta":   ([0.8, 0.42, 0.3], 0.65, 0.0, 0.0),
    "plum_soil":    ([0.28, 0.17, 0.22], 0.9, 0.0, 0.0),
    "leaf":         ([0.42, 0.62, 0.36], 0.45, 0.0, 0.0),
    "indigo":       ([0.22, 0.2, 0.48], 0.25, 0.0, 0.0),
    "bronze":       ([0.78, 0.55, 0.3], 0.3, 0.9, 0.0),
    # the Hollowist (his colours from npc.gd LOOKS)
    "robe":         ([0.2, 0.14, 0.42], 0.7, 0.0, 0.0),
    "trim":         ([0.45, 0.35, 0.95], 0.3, 0.0, 0.0),
    "porcelain":    ([0.78, 0.73, 0.9], 0.18, 0.0, 0.0),
    "cap":          ([0.16, 0.1, 0.32], 0.2, 0.0, 0.0),
    "eye":          ([0.55, 0.5, 1.0], 0.3, 0.0, 2.5),
    # the Architect: a porcelain idol with a bronze face
    "lavender_porcelain": ([0.8, 0.72, 0.93], 0.16, 0.0, 0.0),
}

m = trimesh.load(src, force='mesh', process=False)
V = np.asarray(m.vertices, float); F = np.asarray(m.faces)

if which in ("end_table", "potted_plant", "radio"):
    tex = np.asarray(m.visual.material.baseColorTexture.convert('RGB')).astype(float)
    h, w, _ = tex.shape; uv = np.asarray(m.visual.uv)
    px = tex[((1 - uv[:, 1]) % 1 * (h - 1)).astype(int), (uv[:, 0] % 1 * (w - 1)).astype(int)]
    lum = px.mean(1)
    lab = np.empty(len(V), dtype=object)
    if which == "end_table":
        lab[:] = "peach_enamel"
    elif which == "potted_plant":
        r, g, b = px[:, 0], px[:, 1], px[:, 2]
        lab[:] = "cream"                                     # the concrete X frame
        lab[(r - b > 30) & (lum > 95)] = "apricot"           # the wood box
        lab[(r - b > 30) & (lum <= 95)] = "terracotta"       # wood in shadow / end grain
        lab[(lum < 75) & (V[:, 1] > 0.40)] = "plum_soil"     # only the soil at the top
        lab[V[:, 1] > 0.445] = "leaf"                        # the seedling above the rim
    else:  # radio: labelled per triangle from the cabinet's own depth, so the
        # borders follow the moulded frame instead of the noisy texture.
        _, first, inv = np.unique(np.round(V, 6), axis=0, return_index=True, return_inverse=True)
        V, F = V[first], inv.ravel()[F]
        lab = np.full(len(V), "burnt_orange", dtype=object)
        c = V[F].mean(1)
        fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
        fn /= np.linalg.norm(fn, axis=1, keepdims=True) + 1e-12
        cx, cy, cz = c[:, 0], c[:, 1], c[:, 2]
        flab_fixed = np.full(len(F), "burnt_orange", dtype=object)
        grille = (fn[:, 2] > 0.0) & (cz < 0.112) & (cy > 0.163) & (cy < 0.293) & (np.abs(cx) < 0.208)
        flab_fixed[grille] = "cream"                         # the cloth grille
        rim = (fn[:, 2] > 0.3) & (np.abs(cx) < 0.152) & (cy > 0.057) & (cy < 0.156) & (cz < 0.115)
        flab_fixed[rim] = "bronze"                           # brass rim round the dial
        dial = (fn[:, 2] > 0.5) & (cz < 0.112) & (np.abs(cx) < 0.141) & (cy > 0.067) & (cy < 0.146)
        flab_fixed[dial] = "indigo"                          # the dial window
        for kx in (-0.172, 0.181):                           # the two knobs
            kn = (np.hypot(cx - kx, cy - 0.103) < 0.031) & (cz > 0.104)
            flab_fixed[kn] = "cream"
        # Tidy stray triangles: each takes the part most of its edge neighbours have.
        adj = trimesh.Trimesh(V, F, process=False).face_adjacency
        nbf = [[] for _ in range(len(F))]
        for a_, b_ in adj:
            nbf[a_].append(b_); nbf[b_].append(a_)
        for _ in range(2):
            new = flab_fixed.copy()
            for fi, ns in enumerate(nbf):
                vals = list(flab_fixed[ns])
                if len(vals) >= 2:
                    best = max(set(vals), key=vals.count)
                    if vals.count(best) >= 2 and best != flab_fixed[fi]:
                        new[fi] = best
            flab_fixed = new
        # Snap points on a colour border onto the straight edge (or knob circle)
        # it belongs to, so the borders read as clean painted lines.
        on = {}
        for fi, t in enumerate(F):
            for vi in t:
                on.setdefault(vi, set()).add(flab_fixed[fi])
        rects = {"cream": (0.208, 0.163, 0.293), "indigo": (0.141, 0.067, 0.146), "bronze": (0.152, 0.057, 0.156)}
        for vi, parts in on.items():
            if len(parts) < 2:
                continue
            px_, py_ = V[vi, 0], V[vi, 1]
            if "cream" in parts and abs(px_) > 0.13 and py_ < 0.16:
                kx = -0.172 if px_ < 0 else 0.181
                d = np.hypot(px_ - kx, py_ - 0.103)
                if abs(d - 0.031) < 0.012 and d > 1e-6:
                    V[vi, 0] = kx + (px_ - kx) * 0.031 / d; V[vi, 1] = 0.103 + (py_ - 0.103) * 0.031 / d
                continue
            for part in ("indigo", "cream", "bronze"):
                if part not in parts:
                    continue
                hx, y0, y1 = rects[part]
                edges = [(abs(abs(px_) - hx), 0, np.sign(px_) * hx), (abs(py_ - y0), 1, y0), (abs(py_ - y1), 1, y1)]
                dist, ax, val = min(edges, key=lambda e: e[0])
                if dist < 0.012:
                    V[vi, ax] = val
                break
    # Weld the texture seams away: parts are flat colours now.
    keyv = np.round(V, 6)
    _, first, inv = np.unique(keyv, axis=0, return_index=True, return_inverse=True)
    inv = inv.ravel()
    V2 = V[first]; F = inv[F]
    lab2 = np.empty(len(V2), dtype=object)
    lab2[inv] = lab  # last writer wins at seams; fine for flat parts
    V, lab = V2, lab2
    smooth_iters = {"end_table": 6, "potted_plant": 1, "radio": 3}[which]
else:
    m.merge_vertices(merge_tex=True, merge_norm=True)
    V = np.asarray(m.vertices, float); F = np.asarray(m.faces)
    red = max(0.0, 1.0 - target / len(F))
    V, F = fast_simplification.simplify(V.astype(np.float32), F, target_reduction=red, agg=7)
    V = V.astype(float)
    top = V[V[:, 1] > V[:, 1].max() - 0.45 * (V[:, 1].max() - V[:, 1].min())]
    V = V - [(top[:, 0].min() + top[:, 0].max()) / 2, V[:, 1].min(), (top[:, 2].min() + top[:, 2].max()) / 2]
    smooth_iters = 0 if which == "hollowist" else 4
    lab = None

# Soften the scanned lumps into a moulded, fibreglass-like surface, then put the
# height back exactly (smoothing shrinks a model a little).
h0 = V[:, 1].max() - V[:, 1].min()
mesh = trimesh.Trimesh(V, F, process=False)
if smooth_iters:
    trimesh.smoothing.filter_taubin(mesh, lamb=0.5, nu=-0.53, iterations=smooth_iters)
Vs = np.asarray(mesh.vertices).copy()
Vs[:, 1] -= Vs[:, 1].min()
Vs *= h0 / (Vs[:, 1].max())
mesh.vertices = Vs
V = np.asarray(mesh.vertices); N = mesh.vertex_normals
x, y, z = V[:, 0], V[:, 1], V[:, 2]

if which == "hollowist":
    lab = np.full(len(V), "robe", dtype=object)
    lab[y < 0.34] = "cap"                                              # shoes
    lab[(y >= 1.10) & (y < 1.20)] = "trim"                             # belt
    lab[(np.abs(x) > 0.40) & (np.abs(x) <= 0.47) & (y > 1.2)] = "trim" # cuffs
    lab[(np.abs(x) > 0.47) & (y > 1.2)] = "porcelain"                  # hands
    lab[(y >= 1.58) & (y < 1.66)] = "porcelain"                        # neck
    head = y >= 1.66
    lab[head] = "cap"
    lab[head & (y < 1.80) & (z > -0.05) & (np.abs(x) < 0.075)] = "porcelain"  # face
    lab[head & (y >= 1.79) & (N[:, 2] > 0.3) & (np.abs(x) < 0.05)] = "eye"
elif which == "architect":
    lab = np.full(len(V), "lavender_porcelain", dtype=object)
    H = y.max()
    lab[y > H - 0.24] = "bronze"                                       # the top hat
    face = (y > H - 0.62) & (y <= H - 0.24) & (np.abs(x) < 0.2) & (N[:, 2] > -0.2)
    lab[face] = "bronze"                                               # face and beard
    lab[(np.abs(x) > 0.40) & (y > 0.52) & (y < 0.78)] = "bronze"       # hands, below the cuffs
    lab[y < 0.1] = "bronze"                                            # bare feet

# Clean ragged borders: each point takes the part most of its neighbours have.
nb = mesh.vertex_neighbors
for _ in range(0 if which == "radio" else 3):
    new = lab.copy()
    for i, ns in enumerate(nb):
        if ns and lab[i] != "eye":
            vals = list(lab[ns]) + [lab[i]]
            new[i] = max(set(vals), key=vals.count)
    lab = new

# One surface per part: a face takes the part most of its corners have.
F = np.asarray(mesh.faces)
if which == "radio":
    flab = flab_fixed
else:
    flab = np.array([max(set(t), key=list(t).count) for t in lab[F]], dtype=object)
scene = trimesh.Scene()
for part in sorted(set(flab)):
    fs = F[flab == part]
    used = np.unique(fs); remap = -np.ones(len(V), int); remap[used] = np.arange(len(used))
    col, rough, metal, emit = PART[part]
    mat = trimesh.visual.material.PBRMaterial(
        name=part, baseColorFactor=list(lin(col)) + [1.0], roughnessFactor=rough, metallicFactor=metal,
        emissiveFactor=list(lin(col) * emit) if emit else None)
    sub = trimesh.Trimesh(V[used], remap[fs], vertex_normals=N[used], process=False,
                          visual=trimesh.visual.TextureVisuals(material=mat))
    scene.add_geometry(sub, geom_name=part)
scene.export(dst, include_normals=True)
counts = {p: int((flab == p).sum()) for p in sorted(set(flab))}
print(f"{which}: {len(F)} tris, size {np.round(V.max(0) - V.min(0), 2)}, parts {counts}")
