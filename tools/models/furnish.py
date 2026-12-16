"""Slim a textured single-mesh GLB for the game, keeping its UVs and PBR textures.

usage: furnish.py in.glb out.glb target_tris max_tex height_m [front_turn_deg]
Scales the model so it is height_m tall, stands it on y=0, centres it in x/z,
decimates with MeshLab's texture-aware quadric collapse, shrinks every texture
to at most max_tex pixels, and writes a GLB with baseColor, metallicRoughness
and normal maps.
"""
import sys, io
import numpy as np, trimesh, pymeshlab
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
target, max_tex, height = int(sys.argv[3]), int(sys.argv[4]), float(sys.argv[5])
turn = float(sys.argv[6]) if len(sys.argv) > 6 else 0.0

m = trimesh.load(src, force='mesh', process=False)
uv = np.asarray(m.visual.uv, dtype=np.float64)
mat = m.visual.material

ms = pymeshlab.MeshSet()
ms.add_mesh(pymeshlab.Mesh(vertex_matrix=np.asarray(m.vertices, np.float64),
                           face_matrix=np.asarray(m.faces, np.int32),
                           v_tex_coords_matrix=uv))
ms.compute_texcoord_transfer_vertex_to_wedge()
ms.meshing_merge_close_vertices(threshold=pymeshlab.PercentageValue(0.0001))
ms.meshing_decimation_quadric_edge_collapse_with_texture(
    targetfacenum=target, qualitythr=0.5, extratcoordw=1.0,
    preserveboundary=True, optimalplacement=True, preservenormal=True, planarquadric=True)
out = ms.current_mesh()
V = out.vertex_matrix(); F = out.face_matrix(); W = out.wedge_tex_coord_matrix().reshape(-1, 3, 2)

# glTF wants one UV per vertex: split a vertex wherever its wedges disagree.
key = {}
nv, nuv, nf, src_i = [], [], np.zeros_like(F), []
for fi in range(len(F)):
    for k in range(3):
        vi = F[fi, k]; t = (vi, round(W[fi, k, 0], 6), round(W[fi, k, 1], 6))
        if t not in key:
            key[t] = len(nv); nv.append(V[vi]); nuv.append(W[fi, k]); src_i.append(vi)
        nf[fi, k] = key[t]
nv = np.array(nv); nuv = np.array(nuv); src_i = np.array(src_i)

# Real size: stand on the floor, centred, height_m tall, optional turn about y.
if turn:
    a = np.radians(turn); R = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
    nv = nv @ R.T
lo, hi = nv.min(0), nv.max(0)
s = height / (hi[1] - lo[1])
nv = (nv - [(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2]) * s

def shrink(img):
    if img is None:
        return None
    img = img.copy()
    if max(img.size) > max_tex:
        img = img.resize((max_tex, max_tex), Image.LANCZOS)
    return img

pbr = trimesh.visual.material.PBRMaterial(
    baseColorTexture=shrink(getattr(mat, 'baseColorTexture', None)),
    baseColorFactor=getattr(mat, 'baseColorFactor', None),
    metallicRoughnessTexture=shrink(getattr(mat, 'metallicRoughnessTexture', None)),
    normalTexture=shrink(getattr(mat, 'normalTexture', None)),
    metallicFactor=getattr(mat, 'metallicFactor', None) if getattr(mat, 'metallicFactor', None) is not None else 1.0,
    roughnessFactor=getattr(mat, 'roughnessFactor', None) if getattr(mat, 'roughnessFactor', None) is not None else 1.0)
# Smooth normals from the welded mesh, so the texture seams don't show as creases.
Vw = V.copy()
if turn:
    Vw = Vw @ R.T
welded = trimesh.Trimesh(Vw, F, process=False)
vn = welded.vertex_normals[src_i]
mesh = trimesh.Trimesh(nv, nf, vertex_normals=vn, visual=trimesh.visual.TextureVisuals(uv=nuv, material=pbr), process=False)
mesh.export(dst, include_normals=True)
sz = nv.max(0) - nv.min(0)
print(f"{dst}: {len(m.faces)} -> {len(nf)} tris, {len(nv)} verts, size {np.round(sz, 3)}")
