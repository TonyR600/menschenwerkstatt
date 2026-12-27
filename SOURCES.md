# Sources and licences / Quellen und Lizenzen

**Deutsch in Kürze:** Der Programmcode steht unter der MIT-Lizenz ([LICENSE](LICENSE)). Alle eingebauten Daten dürfen
weitergegeben, verändert und in verkauften Spielen benutzt werden. **Eine Nennung ist Pflicht**, wenn Bewegungen von ACCAD
benutzt werden (Text unten). Der MIT-Hinweis des Gesichtsmodells muss mitgegeben werden, wenn das Programm, seine
Datendateien oder ausgegebene Figuren weitergegeben werden, also auch in einem Spiel. Keine Rechtsberatung.

Code in this repository: MIT, see [LICENSE](LICENSE). No code of other projects is included.
Checked on 27 December 2026. This is not legal advice.

## What is built in

| Part | Source | Licence | What we changed | Where |
|---|---|---|---|---|
| Head: shape, 100 identity directions, 53 expressions, teeth, eyes, lashes | [ICT-FaceKit Light](https://github.com/ICT-VGL/ICT-FaceKit), USC Institute for Creative Technologies | MIT, text in [licences/ICT-FaceKit-MIT.txt](licences/ICT-FaceKit-MIT.txt) | joined to the body, new points order, expressions split and cleaned, detail levels | `app/data/body.mwd` |
| Body: shape, sliders for age, sex, build, proportions | [MakeHuman](http://www.makehumancommunity.org), base mesh and targets (assets only, none of its AGPL code) | CC0 1.0 | combined with the head, new skeleton and skin weights | `app/data/body.mwd` |
| Colour variation of the skin | MakeHuman system assets, six skins | CC0 1.0 | split into melanin, blood and lightness, mixed | `head_tone.png`, `body_tone.png` |
| Shoes and boots | MakeHuman system assets `shoes01`, `shoes02` | CC0 1.0 | fitted, maps recomputed | `cloth.mwd`, `cloth_shoes*.png`, `cloth_boots*.png` |
| 62 motions | [Quaternius](https://quaternius.com), Universal Animation Library 1 and 2, Standard | CC0 1.0 | other skeleton, feet locked, loops cut | `app/data/motion.mwd` |
| 70 motions | [ACCAD Open Motion Project](https://accad.osu.edu/research/motion-lab/mocap-system-and-data), The Ohio State University | **CC BY 3.0** | other skeleton, feet locked, loops cut | `app/data/motion.mwd` |
| Finding faces and 478 points in pictures | [MediaPipe Face Landmarker](https://github.com/google-ai-edge/mediapipe) (BlazeFace short range, Face Mesh V2), Google | Apache 2.0, text in [licences/MediaPipe-Apache-2.0.txt](licences/MediaPipe-Apache-2.0.txt) | other file format, run by our own code | `app/data/face_net.mwd` |
| Hair, brows, lashes, beards, all other clothes, pores and wrinkles, eye maps, shaders, corrective joints | made by the programs in [pipeline/](pipeline/README.md) | MIT like the code | | `hair.mwd`, `cloth.mwd`, `tex/` |

The list of every motion with its source is in [docs/bewegungen.md](docs/bewegungen.md).

## What you must do when you use exports in a game

- Models: put the MIT notice of ICT-FaceKit ([licences/ICT-FaceKit-MIT.txt](licences/ICT-FaceKit-MIT.txt)) into your credits or
  next to the game, because every exported head is made from that model. The body, clothes and hair need nothing.
- Motions marked ACCAD need this line in your credits:

  > Contains motion capture data from the Open Motion Project by ACCAD / The Ohio State University
  > (https://accad.osu.edu), licensed under CC BY 3.0 (https://creativecommons.org/licenses/by/3.0/), modified.

- Motions marked Quaternius need nothing.
- The face networks are part of the program only, not of exports. Who passes on the program passes on their licence text, too.

## Only read, not included

Measurements used as numbers for ranges and checks: ANSUR II, NIOSH head and face survey, Fukuchi et al. 2017 and 2018
(CC BY 4.0), Schreiber and Moissenet 2019 (CC BY 4.0), Lencioni et al. 2019 (CC BY 4.0), CMU Graphics Lab Motion Capture
Database (mocap.cs.cmu.edu, created with funding from NSF EIA-0196217). The means and curves computed from them are in
`docs/recherche/daten/`, with sources in the files and in [docs/recherche/](docs/recherche/).

## Programs used, not included

[Godot 4.8](https://godotengine.org) (MIT) runs the program. [Blender](https://www.blender.org) (GPL) is started as a separate
program for FBX export and for cloth simulation while the data are built. Python with NumPy, SciPy and Pillow builds the data.

## Not used on purpose

SMPL and its relatives, AMASS, Mixamo, MetaHuman, Daz, LaFAN1, FaceScape, BFM: their terms do not allow what this project wants to allow. Details in [docs/recherche/01_programme.md](docs/recherche/01_programme.md).

The people are drawn by chance from statistics. No real person is built in. Heads from pictures are made on the computer of the user from the pictures of the user;
they belong to the user, and so does the duty to ask the person shown.
