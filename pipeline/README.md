# How the data in `app/data` and `app/addons/menschen/tex` are made

You only need this folder when you want to change the base data. The program runs without it.

**You need:** Python 3.13 with `numpy scipy pillow meshoptimizer`, Blender 5.2 (path in `BLENDER`), Godot 4.8 (path in `GODOT`),
about 2 GB for the raw data. `MW_CACHE` names the folder for raw data and intermediate results (default `~/.cache/menschenwerkstatt`).

| Put here | What | From |
|---|---|---|
| `$MW_CACHE/roh/ict` | ICT-FaceKit | https://github.com/ICT-VGL/ICT-FaceKit |
| `$MW_CACHE/roh/mh/makehuman-master` | MakeHuman, only `makehuman/data` is read | https://github.com/makehumancommunity/makehuman |
| `$MW_CACHE/roh/mh/sys` | MakeHuman system assets (skins, clothes) | https://static.makehumancommunity.org |
| `$MW_CACHE/roh/ual1/a.zip`, `ual2/a.zip` | Universal Animation Library 1 and 2, Standard | https://quaternius.com |
| `$MW_CACHE/roh/accad/{Female1,Male1,Male2}.zip` | ACCAD BVH files | https://accad.osu.edu/research/motion-lab/mocap-system-and-data |
| `$MW_CACHE/roh/rocketbox/<name>.fbx` | Rocketbox animations named in `s15_library.py` and `s18_later.py` | https://github.com/microsoft/Microsoft-Rocketbox, `Assets/Animations`, without `.max` in the name |
| `$MW_CACHE/roh/beat/<name>.bvh`, `.TextGrid` | BEAT recordings named in `s15_library.py` | https://huggingface.co/datasets/haiyangliu0/BEAT |
| `$MW_CACHE/roh/schreiber/gait.zip` | Walking of 50 people, 381 MB | https://doi.org/10.6084/m9.figshare.7734767 |
| `$MW_CACHE/roh/cmu` | CMU recordings as BVH | https://github.com/una-dinosauria/cmu-mocap |
| `$MW_CACHE/roh/o3de/<name>.fbx` | Motion Matching gem | https://github.com/o3de/o3de/tree/development/Gems/MotionMatching |
| `$MW_CACHE/roh/kimodo/<name>/` | Motions made with NVIDIA Kimodo, only when some are wanted | see [Motions from a sentence](#motions-from-a-sentence) |
| `$MW_CACHE/dl/mediapipe/face_landmarker.task` | MediaPipe Face Landmarker, float16, 3.8 MB | https://ai.google.dev/edge/mediapipe/solutions/vision/face_landmarker |

## Order

| Step | Makes |
|---|---|
| `s01_load.py`, `s02_register.py`, `s03_template.py`, `s03b_uv.py` | one body from the scanned head and the MakeHuman body |
| `s04_data.py` | `body.mwd`: shape, sliders, expressions, weights, levels |
| `tools/arm_positions.gd` (Godot), then `s04b_shoulder.py solve m`, `solve w`, `s04b_shoulder.py fit` | the shoulder's skin weights in `body.mwd`: flesh as a soft body around rib cage, collar bone, blade and arm bone in 18 arm positions, weights fitted to where the skin comes out. Only needed when body, skeleton or shoulder rhythm change |
| `s05_skin.py head`, `body`, `wrinkles`, `region` | skin maps |
| `s06_eyes.py` | eye maps |
| `s07_hair.py all`, then `s07_pack.py data` | `hair.mwd`; the shade in nostrils and ears is computed with Blender |
| `s08_cloth.py`, `panels.py <garment>`, `s08_folds.py`, then `s08_pack.py maps` and `s08_pack.py data` | garments: cut, draped, laid flat, folds, maps, `cloth.mwd` |
| `s15_library.py <part>` for `base`, `run`, `o3de`, `walk0` to `walk3`, `rocket0` to `rocket3`, `beat0` to `beat3`, then `s15_library.py pack` | `motion.mwd` and `docs/bewegungen.md`. Uses `s09_motion.py` (Quaternius, ACCAD, file format), `s12_walk.py` (walks from markers), `s13_cmu.py`, `s14_people.py` (Rocketbox, BEAT, repairs), `s16_o3de.py`, `fbx.py` |
| `s17_kimodo.py` | optional: motions made with Kimodo, see below. `s15_library.py pack` adds the chosen ones by itself |
| `s18_later.py` | recordings of CMU and Rocketbox that were added later. `s15_library.py pack` and `s17_kimodo.py keep` add them by themselves |
| `joint_check.py` | checks every joint of all motions against the ranges measured on people |
| `s10_face_net.py` | `face_net.mwd`: the two networks that find faces and their points |
| `face_points.gd` (Godot), then `s11_face_points.py` | `face_points.json`: where these points lie on our head |
| `ear_pattern.gd` (Godot) with ears marked by hand | `ear.json`: average edge directions of an ear, by which it is found in pictures from the side |

`casting.json` holds marks from 0 to 10 for every two seconds of the talks, the mean of two independent AI reviewers who saw only pictures.
The program prefers the better stretches.

After that open the project once: `godot --headless --path app --import`.

`preview_bl.py` renders any mesh from a small `.npz`, handy while working on a step.

## Motions from a sentence

[Kimodo](https://github.com/nv-tlabs/kimodo) by NVIDIA makes motions from a sentence. It fills gaps for which there are no free
recordings: hurt, drunk, hit, falling. It knows no fingers, so it is not for talking.

You need an NVIDIA graphics card with about 17 GB, or less than 3 GB when the text model runs on the processor. The text model is
Llama 3 8B: ask for access on [its page](https://huggingface.co/meta-llama/Meta-Llama-3-8B-Instruct) with your own account.

1. Install Kimodo in an environment of its own and sign in once:
   `pip install git+https://github.com/nv-tlabs/kimodo.git`, then `hf auth login`.
   On Windows it needs the C++ build tools of Visual Studio. Install `torch` (with CUDA), `setuptools wheel cmake` first, put
   `Lib/site-packages/cmake/data/bin` of the environment in front of `PATH` and add `--no-build-isolation`.
2. `python s17_kimodo.py ask` writes `ask.cmd` (Windows) and `ask.sh` to `$MW_CACHE/roh/kimodo`. The sentences stand in `ASK`.
3. In the environment of Kimodo start `kimodo_textencoder` in one window and `ask.cmd` or `ask.sh` in another. With a small card
   set `TEXT_ENCODER_DEVICE=cpu` before. Set `GRADIO_SERVER_NAME=127.0.0.1` as well, or the whole network can reach the text model.
4. `python s17_kimodo.py look` measures every sample, `python s17_kimodo.py try` puts all of them beside our motions in
   `$MW_CACHE/work/motion_kimodo.mwd`. Set `MENSCHEN_MOTION` to this file and start the program to see them.
5. Write the good ones into `KEEP` and run `python s17_kimodo.py keep`. German names go to `CLIPS` in `app/ui/words.gd`, a line
   about the source to `SOURCES.md`.

Motions made elsewhere, for example in the window of Kimodo, work as well: save them as `<name>/<name>_00.npz`, or as BVH with a
T pose at rest (`--bvh --bvh_standard_tpose`), and give the name a line in `ASK`. Only the SOMA models fit; the SMPL-X model is for
research only.

## File format

All data files `.mwd` are built the same way: four letters, `uint32` length of the head, the head as JSON, then blocks packed with
deflate. The head names every block as `[offset, stored size, raw size]`. `mwd.py` reads them in Python.
