Your own figure models go here.

Name a file after the figure it replaces, and the game shows it instead of the
built one (the figure still turns, breathes, walks its route and talks):

  hostess.glb    the Hostess in the court
  usher.glb      the Usher with the lamp
  choir.glb      the robed singers (all of them)
  floater.glb    the one drifting over the pool
  visitor.glb    the cat
  tall.glb       the Lamplighter
  saucer.glb     the little orange shuttle
  diver.glb      the pink figure in the booth
  face.glb       the giant face in the garden
  operator.glb   the figure with the headset in the lane

.gltf works too. Models should stand on their feet at 0, face +Z (toward you
when you look at the figure from the front), and be about life size in metres.

If a model comes in the wrong size or facing the wrong way, add a text file with
the same name and one line: scale, height offset, turn in degrees. For example
hostess.txt containing:

  1.7 0 180

Image-to-3D tools such as Meshy or Tripo can turn one of your pictures into a
.glb file. Check each tool's terms for what you may do with what it makes.
If a model has an animation, the first one loops.

The townspeople and furniture from the models you sent are in two folders here:

  citizens/citizen_01.glb to citizen_14.glb   the fourteen townspeople, rigged
  props/                                      couch set, pod shelf, the cloaked one,
                                              candle console, chairs, sconce

To give a figure a townsperson's body, add "citizen": n (1 to 14) to its options in
the wing's script, for example:

  figure("traveller", Vector3(-7, 0, -22), 0.5, "wander", {"citizen": 8})

To put a piece of furniture somewhere, use prop() in a wing's script:

  prop("couch", Vector3(10.5, 0, -69.75), PI)

A file in props/ named <name>_lite.glb is used on phones in place of <name>.glb.
You can replace any of these files with your own as long as the name stays the same.
Townspeople need the same bone names (Hips, Spine, Chest, Head, Shoulder_N, Elbow_N,
Shoulder_P, Elbow_P, Thigh_N, Knee_N, Ankle_N, Thigh_P, Knee_P, Ankle_P) to move.
