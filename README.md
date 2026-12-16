# Meddowrun

A fan tribute to GLUMLOT's The Fold, made by Emmanuel. Not affiliated with GLUMLOT.
Everything in it (art, figures, sounds and code) is made for this game; no frames or
audio from GLUMLOT's videos are included.

You are a traveler in a lilac robe who wakes in Commonplace and carries one star seed. The
Grand Votive, the warm, vain voice over every speaker, is very proud of you. There are nine
wings, all places from The Fold: Commonplace, Skye Mall, Seafold, Evapopark, Meridian Conclave,
the Drapevine Mires, Suburbia, Thundertop and, last, the Everhalls.

Each wing hides a glow behind a gentle puzzle, and each glow makes your star seed brighter.
At the end of each wing a threshold offers a basin of Sacred Indigo: leave the wing's glow in
it, or drink a cup. The Indigo calms the way but makes you forget something: your face, your
voice, your weight, your shadow, then your name. The natural Indigo in the cave under
Thundertop, where the Hollowist waits, gives every memory back.

In the Everhalls you can sit in the control-room chair and let it all hum on, or go up to the
glossy pink face, give your star seed to the three orange robes, answer "Emerge." with
"Unfold.", say Meadow Run, tell the one who asks to come along "No, you cannot.", and ride the
Ghoulith home through Lumenara. How many glows your star seed carries colours the dawn.

Everything is built from code at runtime: no imported models, textures or sounds.
Floors and walls get their patterns from a shader, the figures are jointed humanoid shapes
that walk, idle, breathe, blink, turn their heads to look at you and wave, and you bump into
everything solid. The whole game is roughly 8 to 10 hours at an easy pace.

**Heads up:** this was written without a copy of Godot to test it in. Level 1 has been
through your phone a few times now, but Levels 2 to 9 have never been run, so expect a
script error or two the first time each wing loads. Send me the red text from the Debugger
or Output panel and I'll fix it.

## Saving and the wing menu

The game saves itself every time you pick up a glow or cross a threshold. The title screen
offers **Continue**, **Begin a new journey**, and a button for every wing you've reached,
so you can go back to any of them.

## The nine wings

1. **Commonplace** (was the Welcome Dome): the peach court and the speaking bust, the mauve tunnel, the mirror hall and Lost Property, the smoke-tube gallery, the arch garden with the cat, the pyramid plaza, the snowy lamp lane, the misty forest and the overlook. Puzzle: match the niche lamps to the slide.
2. **Skye Mall** (was the Concourse): the Grand Votive's one night of reward above the clouds, with Kyron and Zyra out shopping. Two long escalators up into a three-storey atrium round an open well: a travel agency, a record hall, an arcade vault with a slide down into it, the food court and its lounge seat, and the monorail platform with its board and three switches.
3. **Seafold** (was the Hydro Level): three orange robes chant "Turn the wheel. Bestow the wet." in the pump room. Changing rooms, a lido under a painted-sky dome with a pump room above it, the hydroponic garden, a corridor of steam, a current that carries you to a huge drained pool, a dark tunnel under the floor, and a lounge under knee-high still water.
4. **Evapopark** (was Sundown Springs), "where water once was": a desert water park: pink tiles across the sand, the gate and its turnstile, a lazy river round an island of rock spires and three slide towers, the snack terrace, a wave pool where the sun drops to the horizon and stops, and a dark slide through the mountain.
5. **Meridian Conclave** (was the Office of Tomorrow), where the Votive hands out purposes and Vexel aims the projector: reception with a clock running backward, a typing pool all typing the same line, a colour-coded cubicle maze, the machine room and the file archive upstairs, a boardroom set for you, and a lounge with the glass elevator outside.
6. **The Drapevine Mires** (was the Residential Pods): Marin's kept seat and a voice on the stage that says the Architect is "up there". A ring of homes round an open shaft, four sleepers and their door plates, the laundry and wardrobe hall, a spiral ramp past the same room four times, and the curtained chapel.
7. **Suburbia** (was the Evening Streets): lanterns let go over the flooded street for the submerged. Porch lights that go out behind you, a storm drain, the flooded canal street on planks, the Screen Host's living room, the terraces and the orange stair, the singing windows round the fountain, and the last lane. Puzzle: light the windows in the order of the song.
8. **Thundertop** (was the Night Grounds): the Hollowist and the natural Indigo pool in the cave. A violet cave with pink waterfalls, a pillar avenue toward a red planet that creeps closer whenever you look away, the pink wood, floating stairs over the trees, an eye on a spire doubled in a still pool, a circle of seated figures with one gap, and the pyramid. Puzzle: wake the three sleeping Ghoulith.
9. **The Everhalls** (was the Broadcast Tower): a fog bridge, a hall of monitors that turn to face just behind you, the radio studio where the microphone talks to nobody, the spine stair where the Sunray Guards bow, the control room, and the deck with the glossy pink face, the Goblet, three orange robes and the pool where the Ghoulith waits. Puzzle: tune the four dials to the song. The two endings are here: sit in the control-room chair, or give your star seed and ride the Ghoulith home.

## Opening it

1. Install Godot 4.8 (released December 10, 2026). The project is set up for 4.8 and
   should still open in 4.4 to 4.7. Use the standard build, not the .NET one.
   - Windows: download from godotengine.org, or install through Steam.
   - Steam Deck: in Desktop Mode, install **Godot** from the Discover store.
   - Android phone or tablet: install the Godot editor from Google Play or godotengine.org.
2. Open Godot, choose **Import**, and pick the `project.godot` file in this folder.
3. Press **F5** (or the play button at the top right) to run it.

If Godot offers to run its project upgrade tool when you open the project, it's safe to say yes.
Nothing in the game uses anything that 4.8 removed or changed.

The first launch compiles shaders, so the first minute can stutter.

## Playing on the Steam Deck in Game Mode

Easiest route: export a Linux build from Godot on your Windows laptop.

1. In Godot: **Project > Export > Add > Linux**. If it asks for export templates, let it download them.
2. Export to a folder, copy that folder to the Deck (USB stick or network share).
3. On the Deck in Desktop Mode: Steam > **Add a Non-Steam Game** > browse to the exported `.x86_64` file.
4. Switch back to Game Mode and launch it from your library. Use the **Gamepad** controller layout.

## Playing on a phone or tablet

On Android (including running it straight from Godot's Android editor) on-screen controls
appear by themselves, and the game turns the screen sideways. On any other device they
appear the moment you touch the screen, and go away again when you use a keyboard,
mouse or gamepad.

- **Walk:** put your thumb down anywhere on the left side of the screen and drag. The stick appears under your thumb.
- **Run:** push the stick all the way to its edge. The ring around it lights up while you run.
- **Jump:** the Jump button, just left of Use.
- **Look:** drag anywhere on the right side.
- **Use:** the round button at the bottom right talks to people, sits you down and stands you up. It glows when there's something to use.
- **Emerge and Unfold:** some figures greet you with "Emerge." The prompt then says "Answer: Unfold". Press Use to answer, and they go on.
- **Pause:** the two bars at the top right. Tap the menu buttons to change settings or resume.
- **Start, or visit again:** tap anywhere.

Phones use Godot's lighter Mobile renderer, so the volumetric fog is off there and the game
starts on the "light" setting.

On phones every wing also builds a lighter world: no fog volumes or reflection probes, snow made
on the processor, a smaller fog sea and fewer towers at the overlook, a plainer film pass, no
glow, and no spoken announcement on the walkway at the end (the words still show). Music files
over about 40 MB are skipped on phones.

**If it still crashes on your phone:** open Project > Project Settings, turn on Advanced
Settings, go to Rendering > Renderer, and set **Rendering Method Mobile** to
`gl_compatibility`. That swaps Vulkan for the older OpenGL path, which some phones handle
better. Then copy any red text from the Debugger or Output panel and send it over.

## Controls

| Action | Keyboard and mouse | Controller | Touch |
| --- | --- | --- | --- |
| Walk | W A S D | Left stick or D-pad | Drag on the left side |
| Look | Mouse or arrow keys | Right stick | Drag on the right side |
| Run | Hold Shift | Hold the left trigger, or click the left stick | Push the stick to its edge |
| Jump | Space | A | Jump button |
| Interact, sit, stand | E | X | Use button |
| Pause and settings | Esc | Start (Menu) or View | Two bars, top right |
| Back out of the pause menu | Esc | B or Start | Resume button |
| Move through the pause menu | Mouse | D-pad or left stick, A to pick | Tap |
| Start, or visit again | Enter | A | Tap anywhere |
| Fullscreen | F11 (or Alt+Enter in Godot 4.8) | | |

Nothing can hurt you. If you fall off something, you're put back where you were.

## Sound

- **Footsteps** change with the floor: tile, carpet, stone, grass, snow and wood. Each
  step is a heel and then a toe, and rooms add a faint echo of their own.
- **Voices:** the figures, the speaking busts and the ceiling speakers say their actual lines, with a soft chorus and short room echo baked in to match the Fold's voices.
  Each line is pre-rendered speech in `voices/` (small .ogg files), made with Piper, a free
  neural speech engine, and shaped per figure: the Hostess bright and delighted, pitched a
  hair high; the Lamplighter very low and slow, with the pitch dropped but the vowels left
  alone; the caller a worried voice squeezed down a telephone line; the ceiling a calm,
  unhurried woman. In the game they play through a fast chorus and a soft reverb (the
  "Voice" and "PA" buses), so they sound nearly human but not quite. The cat and the choir
  still use the made-up voice in `scripts/voice.gd`, and so does any new line without a file.
  Children and the low, kindly ushers and gardeners have their own Piper voices too.
  `tools/make_voices.py` finds the lines in the scripts by itself; to remake them after you
  change a line, run
  `pip install piper-tts` and
  `python3 tools/make_voices.py --model en-us-libritts-high.onnx` (add `--new` to only make missing ones)
  (the model is `voice-en-us-libritts-high.tar.gz` from Piper's v0.0.2 release on GitHub;
  it is 130 MB, so it isn't included). Without `--model` it uses ffmpeg's stiffer Flite voices.
  Voice credit: made with Piper (rhasspy, piper-tts) and its LibriTTS model, trained on LibriTTS
  (openslr.org/60, CC BY 4.0, by Zen et al., from LibriVox public domain audiobooks).
  To change how someone sounds, edit `PROFILES` at the top of `voice.gd`.

## Your models

The 3D models you sent are in `models/`, turned into `.glb` files Godot reads as they are:

- **Citizen NPC** became 14 townspeople in `models/citizens/` (citizen_01 to citizen_14),
  each with its own textures and a 14-bone skeleton, arms lowered from the A-pose. They walk,
  sit, kneel, wave, breathe and turn their heads to look at you, using the same animation as
  the built figures. They play the traveller in Commonplace, the
  record clerk, a traveller and two passers-by in Skye Mall, the receptionist, the six
  typists, the presenter and the traveller at the window in Meridian Conclave, the
  launderer and a neighbour in the Drapevine Mires, and the neighbour, the caretaker, a
  passer-by and the reader on the bench in Suburbia. To give any figure a
  townsperson's body, add `"citizen": 5` (any number 1 to 14) to its options in that wing's
  script.
- **Midcentury Modern Couch Set** (by beeclark, CC BY 4.0, see `CREDITS.txt`): couch, lounge
  chair, coffee table, floor lamp and shag rug, in flat 70s orange, mustard, avocado and walnut
  because its texture images weren't in the files. They furnish the Skye Mall lounge, the
  flooded lounge in Seafold, Meridian Conclave's window lounge, every pod, and the
  living room in Suburbia.
- **Self_13** became `pod_shelf`, the rounded cubby shelf in each pod (`pod_shelf_lite` is the
  lighter VR version, used on phones).
- **The room scene OBJ** gave `cloaked_one`, the very tall figure in the blue cloak standing in
  the flooded lounge (it turns to face you only while you aren't looking), plus a candle
  console, side chair, piano bench, side table and wall sconce, kept in `models/props/` for
  later.

If you send the couch set's `textures` folder (the PNG files) or `OBJ.mtl` as loose files,
they can replace the flat colours.

## Your music

Put audio files (`.mp3`, `.ogg` or `.wav`) in the `music` folder inside this game folder,
right next to `project.godot`. On your phone that's wherever you unzipped the game, for
example `Internal storage/meddowrun/music`. Songs in folders inside it are found too.
For an exported build, make a `music` folder next to the game file. As a backup the game
also looks in a `Meddowrun` folder inside your phone's Music, Download or Documents folder.

Godot can't play `.m4a`, `.opus`, `.webm` or `.flac`. Songs saved from YouTube Music are
often one of those, so convert them to `.mp3` first.

The title screen shows one line about the music: how many songs it found, in which
folder, and how many matched an area by name (or which files it had to skip).

Names only need to be close to the playlist title. "Bloom.mp3", "GLUMLOT - Bloom.mp3" and
"01 bloom (official).mp3" all match "Bloom", and "Nebulas Whisper" matches "Nebula's
Whisper". Songs that match no area still play, in any area whose own songs weren't found.

Each wing has its own areas, and each area looks for a few tracks from your playlist
(for example the Thundertop cave wants "Tauk" or "Beneath the Sky", and the tower's
control room wants "Retire"). The full list, area by area, is the `ZONES` table at the top
of `scripts/music.gd`. To change which songs go where, edit it there.

With no songs at all, each area plays a soft built-in drone instead, so it's never silent.

## Settings (pause menu)

- **Film look:** grain, soft glow, slight colour fringing and vignette.
- **Head bob:** turn it off if the walking motion bothers you.
- **Fog and reflections:** "light" turns off volumetric fog, screen reflections, ambient
  occlusion and moon shadows. The game picks "light" by itself on a 1280x800 screen (the Deck).
- **Look speed:** for both mouse and stick.

## Where things live

- `scripts/main.gd`: controls, lighting, menus, saving, the thresholds and their Sacred Indigo, announcements and the two endings.
- `scripts/level1.gd` to `scripts/level9.gd`: one file per wing. Each area has its own `_build_...` function.
- `scripts/level_base.gd`: the building blocks every wing shares (walls, stairs, ramps, collision, seats, speaking busts, seed stands, dials, areas).
- `scripts/npc.gd`: every figure: the Level 1 cast plus about forty humanoid looks (the `LOOKS` table) built after your pictures, and what each one does with its time (stand, wander, pace, follow a route, sit, kneel, work, dance, float).
- `models/citizens/` and `models/props/`: the townspeople and furniture made from your models (see Your models above).
- `models/`: drop your own `.glb` model named after a figure (for example `hostess.glb`) and the game uses it in place of the built one. See `models/README.txt`.
- `scripts/player.gd`: walking, running, jumping, looking, sitting.
- `scripts/touch.gd`: the on-screen stick, look area, Use and Jump buttons and pause button.
- `scripts/voice.gd`: plays the spoken lines, the made-up fallback voice, and the chorus and reverb.
- `voices/` and `tools/make_voices.py`: the pre-rendered speech files and the script that makes them.
- `scripts/music.gd`, `synth.gd`, `sfx.gd`: music crossfades, drones, footsteps and sound effects.
- `shaders/surface.gdshader`: the floor and wall patterns (plaster, terrazzo, tile, carpet, stone, grass, snow, wood, metal).
- `shaders/`: the sky, the film look, smoke plumes (plume.gdshader works on phones too), fog smoke for PC, fog sea, waterfall, sigils, painted backdrops and light beams.
