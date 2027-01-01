# Sources and licences / Quellen und Lizenzen

**Deutsch in Kürze:** Der Programmcode steht unter der MIT-Lizenz ([LICENSE](LICENSE)). Alle eingebauten Daten dürfen
weitergegeben, verändert und in verkauften Spielen benutzt werden. **Eine Nennung ist Pflicht** bei den meisten Bewegungen; der
fertige Text zum Einfügen steht unten. Der MIT-Hinweis des Gesichtsmodells muss mitgegeben werden, wenn das Programm, seine
Datendateien oder ausgegebene Figuren weitergegeben werden, also auch in einem Spiel. Bewegungen von CMU dürfen in jedes Spiel,
aber nicht für sich allein verkauft werden. Keine Rechtsberatung.

Code in this repository: MIT, see [LICENSE](LICENSE). No code of other projects is included.
Checked on 28 December 2026, Kimodo on 1 January 2027. This is not legal advice.

## What is built in

| Part | Source | Licence | What we changed | Where |
|---|---|---|---|---|
| Head: shape, 100 identity directions, 53 expressions, teeth, eyes, lashes | [ICT-FaceKit Light](https://github.com/ICT-VGL/ICT-FaceKit), USC Institute for Creative Technologies | MIT, text in [licences/ICT-FaceKit-MIT.txt](licences/ICT-FaceKit-MIT.txt) | joined to the body, new points order, expressions split and cleaned, detail levels | `app/data/body.mwd` |
| Body: shape, sliders for age, sex, build, proportions | [MakeHuman](http://www.makehumancommunity.org), base mesh and targets (assets only, none of its AGPL code) | CC0 1.0 | combined with the head, new skeleton and skin weights | `app/data/body.mwd` |
| Colour variation of the skin | MakeHuman system assets, six skins | CC0 1.0 | split into melanin, blood and lightness, mixed | `head_tone.png`, `body_tone.png` |
| Shoes and boots | MakeHuman system assets `shoes01`, `shoes02` | CC0 1.0 | fitted, maps recomputed | `cloth.mwd`, `cloth_shoes*.png`, `cloth_boots*.png` |
| 114 motions: talking, listening, standing, sitting, turning, everyday things, hurt people | [Microsoft Rocketbox](https://github.com/microsoft/Microsoft-Rocketbox), folder Assets/Animations | MIT, text in [licences/Rocketbox-MIT.txt](licences/Rocketbox-MIT.txt) | other skeleton, feet locked, some slowed, cut or joined | `app/data/motion.mwd` |
| 56 walks of 14 people in four speeds | [Schreiber and Moissenet 2019](https://doi.org/10.1038/s41597-019-0124-4), a multimodal dataset of human gait at different walking speeds, [data](https://doi.org/10.6084/m9.figshare.7734767) | **CC BY 4.0** | joints computed from markers, arms eased, loops cut | `app/data/motion.mwd` |
| 36 motions, mostly running and waiting, two ladders (two with a hand from Rocketbox) | [CMU Graphics Lab Motion Capture Database](http://mocap.cs.cmu.edu), created with funding from NSF EIA-0196217 | free to use and pass on; the data must not be sold by themselves, not even converted | other skeleton, feet mended and locked, arms of runners swing more | `app/data/motion.mwd` |
| 27 talks | [BEAT](https://github.com/PantoMatrix/BEAT), Liu et al., ECCV 2022 | Apache-2.0 (since 18 November 2026), text in [licences/BEAT-Apache-2.0.txt](licences/BEAT-Apache-2.0.txt) | other skeleton, 30 frames per second, wrists and trunk corrected; no voices, no text | `app/data/motion.mwd` |
| 11 motions: first and last steps, turns | [Open 3D Engine](https://github.com/o3de/o3de/tree/development/Gems/MotionMatching), Motion Matching gem | Apache-2.0 or MIT, text in [licences/O3DE-Apache-2.0.txt](licences/O3DE-Apache-2.0.txt) | other skeleton, single moves cut out, feet locked | `app/data/motion.mwd` |
| 49 motions | [Quaternius](https://quaternius.com), Universal Animation Library 1 and 2, Standard | CC0 1.0 | other skeleton, feet locked, loops cut | `app/data/motion.mwd` |
| 37 motions | [ACCAD Open Motion Project](https://accad.osu.edu/research/motion-lab/mocap-system-and-data), The Ohio State University | **CC BY 3.0** | other skeleton, feet locked, loops cut | `app/data/motion.mwd` |
| 20 motions: hurt, tired, angry, scared, sneaking, drunk, backing away, dodging, hit, falling, taking cover, rising | made by us from sentences with [NVIDIA Kimodo](https://github.com/nv-tlabs/kimodo), model Kimodo-SOMA-RP-v1.2. They are not recordings of people | code Apache-2.0, model NVIDIA Open Model License: "NVIDIA claims no ownership rights in outputs". Neither is included here | other skeleton, feet locked, loops cut | `app/data/motion.mwd` |
| Finding faces and 478 points in pictures | [MediaPipe Face Landmarker](https://github.com/google-ai-edge/mediapipe) (BlazeFace short range, Face Mesh V2), Google | Apache 2.0, text in [licences/MediaPipe-Apache-2.0.txt](licences/MediaPipe-Apache-2.0.txt) | other file format, run by our own code | `app/data/face_net.mwd` |
| Hair, brows, lashes, beards, all other clothes, pores and wrinkles, eye maps, shaders, corrective joints | made by the programs in [pipeline/](pipeline/README.md) | MIT like the code | | `hair.mwd`, `cloth.mwd`, `tex/` |

The list of every motion with its source is in [docs/bewegungen.md](docs/bewegungen.md).

## What you must do when you use exports in a game

- Models: put the MIT notice of ICT-FaceKit ([licences/ICT-FaceKit-MIT.txt](licences/ICT-FaceKit-MIT.txt)) into your credits or
  next to the game, because every exported head is made from that model. The body, clothes and hair need nothing.
- Motions: the list says where each one comes from. **When you do not want to look, take all of these lines into your credits**, they
  cover every motion of the program (`@walk`, `@talk`, `@stand` and `@sit` use several sources):

  > Motion: Microsoft Rocketbox Avatar Library, Copyright (c) 2020 Microsoft, MIT licence.
  > BEAT dataset (Liu et al., ECCV 2022), Apache License 2.0. Open 3D Engine, Copyright (c) Contributors to the Open 3D Engine Project,
  > Apache License 2.0. Schreiber and Moissenet 2019, https://doi.org/10.1038/s41597-019-0124-4, licensed under CC BY 4.0
  > (https://creativecommons.org/licenses/by/4.0/). Open Motion Project by ACCAD / The Ohio State University (https://accad.osu.edu),
  > licensed under CC BY 3.0 (https://creativecommons.org/licenses/by/3.0/). All modified.
  > The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.

- Rocketbox (MIT), BEAT and O3DE (Apache-2.0) also want their licence text passed on: put the files from [licences/](licences) next to the game or into the credits.
- Motions marked Quaternius or Kimodo need nothing.
- Motions marked CMU may be in any game, sold or free, but must not be sold as motions by themselves.
- The face networks are part of the program only, not of exports. Who passes on the program passes on their licence text, too.

## Only read, not included

Measurements used as numbers for ranges and checks: ANSUR II, NIOSH head and face survey, Fukuchi et al. 2017 and 2018
(CC BY 4.0), Lencioni et al. 2019 (CC BY 4.0). The means and curves computed from them are in
`docs/recherche/daten/`, with sources in the files and in [docs/recherche/](docs/recherche/).
How joints move together and how people stand: Robert-Lachaine et al. 2013 (shoulder blade and collar bone follow the arm),
de Leva 1996 (weights of the body parts), [Di Giulio and Baltzopoulos 2019](https://doi.org/10.3389/fphys.2019.00625)
(where the centre of gravity is over the feet). Only their figures are used, in [docs/recherche/02_anatomie.md](docs/recherche/02_anatomie.md).

## Programs used, not included

[Godot 4.8](https://godotengine.org) (MIT) runs the program. [Blender](https://www.blender.org) (GPL) is started as a separate
program for FBX export and for cloth simulation while the data are built. Python with NumPy, SciPy and Pillow builds the data.

## Not used on purpose

SMPL and its relatives, AMASS, Mixamo, MetaHuman, Daz, LaFAN1, FaceScape, BFM: their terms do not allow what this project wants to allow. Details in [docs/recherche/01_programme.md](docs/recherche/01_programme.md).

The people are drawn by chance from statistics. No real person is built in. Heads from pictures are made on the computer of the user from the pictures of the user;
they belong to the user, and so does the duty to ask the person shown.

The heads on the pictures in `docs/bilder` were built with this program from portraits of invented people, made with ChatGPT. They show nobody who exists.
Neither the portraits nor these heads are part of the repository, only the finished pictures.
