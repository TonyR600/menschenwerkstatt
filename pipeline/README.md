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
| `$MW_CACHE/dl/mediapipe/face_landmarker.task` | MediaPipe Face Landmarker, float16, 3.8 MB | https://ai.google.dev/edge/mediapipe/solutions/vision/face_landmarker |

## Order

| Step | Makes |
|---|---|
| `s01_load.py`, `s02_register.py`, `s03_template.py`, `s03b_uv.py` | one body from the scanned head and the MakeHuman body |
| `s04_data.py` | `body.mwd`: shape, sliders, expressions, weights, levels |
| `s05_skin.py head`, `body`, `wrinkles`, `region` | skin maps |
| `s06_eyes.py` | eye maps |
| `s07_hair.py all`, then `s07_pack.py data` | `hair.mwd`; the shade in nostrils and ears is computed with Blender |
| `s08_cloth.py`, `panels.py <garment>`, `s08_folds.py`, then `s08_pack.py maps` and `s08_pack.py data` | garments: cut, draped, laid flat, folds, maps, `cloth.mwd` |
| `s09_motion.py` | `motion.mwd` |
| `s10_face_net.py` | `face_net.mwd`: the two networks that find faces and their points |
| `face_points.gd` (Godot), then `s11_face_points.py` | `face_points.json`: where these points lie on our head |

After that open the project once: `godot --headless --path app --import`.

`preview_bl.py` renders any mesh from a small `.npz`, handy while working on a step.

## File format

All data files `.mwd` are built the same way: four letters, `uint32` length of the head, the head as JSON, then blocks packed with
deflate. The head names every block as `[offset, stored size, raw size]`. `mwd.py` reads them in Python.
