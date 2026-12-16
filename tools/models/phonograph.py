"""Stylize the record player for Meddowrun, keeping its rig and animations.

usage: phonograph.py <in.glb> <out.glb> <max_tris_per_mesh>

- Every material becomes one flat palette colour (the walnut texture and its
  maps are dropped, so the file shrinks to geometry + animation).
- Any mesh over max_tris_per_mesh triangles is simplified. Skinned meshes keep
  their bone weights: each new point copies the weights of the nearest original
  point. Normals are recomputed smooth.
- The binary buffer is rebuilt from scratch, so nothing unused is left behind.
"""
import sys, numpy as np, trimesh, pymeshlab
from scipy.spatial import cKDTree
from pygltflib import GLTF2, BufferView, Accessor, Buffer

src, dst, cap = sys.argv[1], sys.argv[2], int(sys.argv[3])

def lin(c):
    c = np.asarray(c, float)
    return list(np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4))

# material name -> (sRGB colour, roughness, metallic)
LOOK = {
    "Black enamel":            ([0.22, 0.2, 0.48], 0.22, 0.0),   # indigo enamel
    "Polished tonearm":        ([0.86, 0.87, 0.92], 0.18, 1.0),  # chrome
    "Polished copper horn":    ([0.96, 0.6, 0.48], 0.2, 0.0),    # glossy salmon enamel
    "Satin walnut cabinet":    ([0.88, 0.42, 0.2], 0.62, 0.0),   # burnt-orange painted board
    "Brass fittings":          ([0.78, 0.55, 0.3], 0.3, 0.9),    # bronze
    "Satin brass controls":    ([0.78, 0.55, 0.3], 0.35, 0.9),
    "Ivory record":            ([0.95, 0.89, 0.78], 0.3, 0.0),   # cream
    "Dusty rose record label": ([0.72, 0.6, 0.9], 0.5, 0.0),     # lilac
    "Rubber feet and mat":     ([0.28, 0.17, 0.22], 0.85, 0.0),  # plum
}

g = GLTF2().load(src)
blob = g.binary_blob()
CT = {5120: 'b', 5121: 'B', 5122: 'h', 5123: 'H', 5125: 'I', 5126: 'f'}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
DT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}

def read(ai):
    a = g.accessors[ai]; bv = g.bufferViews[a.bufferView]
    n = NC[a.type]; dt = np.dtype(DT[a.componentType])
    stride = bv.byteStride or n * dt.itemsize
    start = (bv.byteOffset or 0) + (a.byteOffset or 0)
    raw = np.frombuffer(blob, np.uint8, count=stride * (a.count - 1) + n * dt.itemsize, offset=start)
    rows = np.lib.stride_tricks.as_strided(raw, (a.count, n * dt.itemsize), (stride, 1))
    return np.ascontiguousarray(rows).view(dt).reshape(a.count, n) if n > 1 else np.ascontiguousarray(rows).view(dt).reshape(a.count)

# 1) Read every accessor still needed into memory (as arrays), keyed by index.
data = {i: read(i) for i in range(len(g.accessors)) if g.accessors[i].bufferView is not None}

# 2) Simplify big meshes.
before = after = 0
for me in g.meshes:
    for p in me.primitives:
        F = data[p.indices].reshape(-1, 3).astype(np.int64)
        before += len(F)
        if len(F) <= cap:
            after += len(F); continue
        at = p.attributes
        P = data[at.POSITION].astype(np.float64)
        _, first, inv = np.unique(np.round(P, 5), axis=0, return_index=True, return_inverse=True)
        Fw = inv.ravel()[F]
        Fw = Fw[(Fw[:, 0] != Fw[:, 1]) & (Fw[:, 1] != Fw[:, 2]) & (Fw[:, 0] != Fw[:, 2])]
        ms = pymeshlab.MeshSet(); ms.add_mesh(pymeshlab.Mesh(P[first], Fw))
        ms.meshing_decimation_quadric_edge_collapse(targetfacenum=cap, preservenormal=True, planarquadric=True)
        Vs = np.asarray(ms.current_mesh().vertex_matrix(), np.float64)
        Fs = np.asarray(ms.current_mesh().face_matrix(), np.int64)
        near = cKDTree(P).query(Vs)[1]
        Nn = trimesh.Trimesh(Vs, Fs, process=False).vertex_normals
        data[at.POSITION] = Vs.astype(np.float32)
        data[at.NORMAL] = Nn.astype(np.float32)
        for name in ("TEXCOORD_0", "JOINTS_0", "WEIGHTS_0"):
            ai = getattr(at, name)
            if ai is not None:
                data[ai] = data[ai][near]
        if at.TANGENT is not None:
            at.TANGENT = None
        data[p.indices] = Fs.astype(np.uint32).ravel()
        g.accessors[p.indices].componentType = 5125
        after += len(Fs)

# 3) Flat palette materials, no textures.
for m in g.materials:
    col, rough, metal = LOOK.get(m.name, ([0.95, 0.89, 0.78], 0.5, 0.0))
    pbr = m.pbrMetallicRoughness
    pbr.baseColorFactor = lin(col) + [1.0]
    pbr.roughnessFactor = rough; pbr.metallicFactor = metal
    pbr.baseColorTexture = None; pbr.metallicRoughnessTexture = None
    m.normalTexture = None; m.occlusionTexture = None; m.emissiveTexture = None
g.textures = []; g.images = []; g.samplers = []

# 4) Rebuild the buffer: one bufferView per accessor, 4-byte aligned.
out = bytearray(); views = []
for i, a in enumerate(g.accessors):
    if i not in data:
        continue
    arr = np.ascontiguousarray(data[i]).astype(DT[a.componentType])
    while len(out) % 4:
        out.append(0)
    bv = BufferView(buffer=0, byteOffset=len(out), byteLength=arr.nbytes)
    out += arr.tobytes()
    views.append(bv)
    a.bufferView = len(views) - 1; a.byteOffset = 0
    a.count = len(arr)
    if a.max is not None and arr.ndim > 0 and a.type != "SCALAR" or (a.max is not None and a.type == "SCALAR"):
        a.max = np.atleast_1d(arr.reshape(len(arr), -1).max(0)).astype(float).tolist()
        a.min = np.atleast_1d(arr.reshape(len(arr), -1).min(0)).astype(float).tolist()
        if a.componentType != 5126:
            a.max = [int(v) for v in a.max]; a.min = [int(v) for v in a.min]
g.bufferViews = views
g.buffers = [Buffer(byteLength=len(out))]
g.set_binary_blob(bytes(out))
g.save_binary(dst)
print(f"{src} -> {dst}: {before} -> {after} tris, {len(out)/1e6:.1f} MB")
