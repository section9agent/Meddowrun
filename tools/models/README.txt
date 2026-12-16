How the second batch of models was repainted (Python 3; pip install trimesh pymeshlab
fast-simplification scipy pillow pygltflib networkx).

  furnish.py   in.glb out.glb tris tex_px height_m   cut a textured scan down, keep its texture, set real size
  stylize.py   end_table|potted_plant|radio in.glb out.glb [tris]   (its hollowist and architect
               modes made the first, untextured versions; replaced by the tools below)
               flat palette colour per part, smoothed; furniture input is furnish.py output
  phonograph.py in.glb out.glb max_tris_per_mesh   record player: palette colours, thinner horn,
               rig and animations kept
  head.py      head40k.glb out.glb tris   the planet head, cut at the neck and sized for the townspeople
  hollowist.py holo40k.glb out.glb tris   the Hollowist, parts read from his texture
  votive.py    base_basic_pbr.glb out.glb tris   the Grand Votive (12000 PC, 5000 phones)
  architect.py base_basic_pbr.glb out.glb tris   the Architect (12000 PC, 5000 phones)
  crown_head.py base_basic_pbr.glb texture_emissive.png out.glb tex_px   the pin-crown head
               (mesh kept; 1024 px PC, 256 px phones)
               (holo40k = furnish.py base_basic_pbr.glb at 40000 tris, 1024 px, 1.9 m)

Used as: furnish.py at 9000 tris (3000 for _lite), 1024 px (512); stylize/head at 40000/5000
for PC and 6000/3000 for phones; hollowist.py at 20000 and 6000; phonograph.py at 8000 and 1500.
