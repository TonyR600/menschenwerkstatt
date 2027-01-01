# Menschenwerkstatt

**Design people and their motion, and take them into your game.** Free program, free data, commercial use allowed.
[Deutsche Fassung](README.de.md)

![Eight people made with the program](docs/bilder/gesichter.jpg)

The heads on all pictures here were built with the program from portraits of invented people, made with ChatGPT: three pictures each, from the front, half from the side and in profile. Hair and clothes come from the program. People made by chance, without pictures, have plainer faces.

## What it does

- **People:** age, sex, build, proportions, face, skin, eyes, hair, beard, clothes. By slider or by chance, one or a whole crowd in which nobody looks like the next.
- **Heads from pictures:** one or more photo-like pictures of a face, for example invented ones from ChatGPT, become shape, skin and hairstyle of the head. [How to](docs/koepfe_aus_bildern.md). Only the heads, for a game with bodies of its own: [file format](docs/kopf_ausgeben.md)
- **Expression:** 55 face shapes, 17 moods, lip movement from text in English and German, blinking, glances, breathing.
- **Motion:** 350 clips, most of them recorded from real people, talking with all fingers included. Drunk, tired, angry, scared, hit, falling, taking cover and two of the three limps come from sentences, made with [NVIDIA Kimodo](https://github.com/nv-tlabs/kimodo). Everybody walks, stands, waits, sits and talks in an own way, from strolling to running; gestures fall on stressed words. Layers for parts of the body, your own joint keys, hands and grips. Feet stay where they step.
- **Export:** GLB, FBX, BVH and Godot `.res`, with up to four detail levels, baked textures and motions.
- **Batch mode** for everything, without a window in the way.

![Six people from head to toe](docs/bilder/koerper.jpg)
![Walking](docs/bilder/gehen.jpg)
![Running](docs/bilder/laufen.jpg)
![Sitting down and talking](docs/bilder/sitzen.jpg)
![Limping, tired, drunk, hit, falling backwards, taking cover](docs/bilder/kimodo.jpg)
![Expressions](docs/bilder/mimik.jpg)
![The window: motion on the time line](docs/bilder/fenster_bewegung_en.jpg)
![The window: the face](docs/bilder/fenster_gesicht_en.jpg)
![The window: a group](docs/bilder/fenster_gruppe_en.jpg)

## How good is it?

Reviews by an independent AI that did not know our goal, on a scale where 10 is the best of current big productions:

- **Whole picture: 5.0 to 5.3** in eight rounds. Good enough for people in the background and at medium distance, not for long close-ups. Skin does best, hair and hands worst.
- **Motion alone: 7.5 to 8.1** in the last rounds, after it was rebuilt on recordings of real people. Walking and running do best, talking gestures and turning on the spot worst. The reviewers saw picture sequences, not a running film.

The 20 motions from Kimodo and 8 recordings added with them are newer than these reviews. One person chose those of Kimodo by eye from more than 300 samples, the first round without knowing which film came from Kimodo and which was an older motion of ours.

All marks and the reasons are in [docs/noten.md](docs/noten.md) (German).

**Known weak spots**

- Somebody who squats low shows the trousers through the back of the jacket.
- Clothes and hair follow the skeleton, they do not swing.
- Curls lose some locks at the forehead in the coarse detail levels.
- Nobody falls forward well yet, and lying on the belly is not solved.
- Only tested on Windows 11. Linux and macOS should work, as far as Godot does, but nobody has tried.

## Start

You need [Godot 4.8](https://godotengine.org/download) (standard version) and a graphics card with Vulkan. Tested on Windows 11 only.

```
git clone https://github.com/TonyR600/menschenwerkstatt.git
cd menschenwerkstatt
godot --headless --path app --import     once, takes about a minute
godot --path app
```

**First steps:** press **New person** until you like somebody, change what you want, choose something on the page **Motion** and take both out on the page **Export**.
The language can be changed at the top right. People and motions are saved as small JSON files, heads from pictures take about half a megabyte.

## Batch mode

`menschen.cmd` on Windows, `./menschen.sh` elsewhere. The variable `GODOT` may name the program file of Godot.

```
menschen person  --out anna.json --seed 7 --sex 0 --age 30-40 --outfit casual --build athletic
menschen photo   front.png left.png right.png --out karl.json --sex 1 --hair crop
menschen head    faces --people faces/list.json --out heads
menschen export  anna.json --out anna.glb --levels 4 --motions walk_w,run_w,@walk:1.6
menschen export  anna.json --out anna.res --format res --motions walk_w
menschen crowd   --out crowd --count 12 --seed 3 --outfit work
menschen picture anna.json --out anna.png --view half
menschen list    motions
menschen help
```

Ready examples are in [examples/](examples): three people, a greeting with walk, gesture and speech, and a job file. Try them with

```
cd examples
../menschen.sh run jobs.json
```

On Windows: `..\menschen.cmd run jobs.json`

## Into a game

- **GLB:** drag into the project. One skeleton with 84 bones in Godot's humanoid names, meshes `Face_LOD0` … `Hair_LOD3`, 55 blend shapes on `Face_LOD0`.
- **FBX:** made by a [Blender](https://www.blender.org) on your computer. Name it in the window or in the variable `BLENDER`.
- **`.res`:** a person on a small rig with 54 bones. Copy `app/addons/menschen/game_rig.gd` and call `make(load("res://anna.res"))`.

A person has about 100,000, 45,000, 18,000 and 8,000 triangles and takes 25 to 42 MB, 12 MB with small textures and without expressions.

![Export loaded in a separate Godot project, three detail levels](docs/bilder/export_godot.jpg)

## Your own motions

- **Put together:** clips in a row on the time line, layers for parts of the body, own keys for joints, speech. Saved as `*.motion.json`, see [the example](examples/greeting.motion.json).
- **From a sentence:** with an NVIDIA card Kimodo makes new ones, the import is part of this repository. [How to](pipeline/README.md#motions-from-a-sentence)

## Tests

```
godot --headless --path app -s tests/run.gd                  all, takes some minutes
godot --headless --path app -s tests/run.gd -- clips export  only tests with these words in the name
```

## What is where

| Folder | Content |
|---|---|
| `app` | the program, a Godot project: `core` without a window, `ui`, `cli` for the batch mode, `data`, `tests` |
| `app/addons/menschen` | shaders and pictures, and `game_rig.gd` for games |
| `examples` | people, a motion and a job file to try |
| `pipeline` | how the data were built, in Python. Not needed to use the program |
| `tools` | pictures and checks for developers |
| `docs` | [design, guides, research](docs/README.md) |

## Licences

The code is under the [MIT licence](LICENSE). The data come from ICT-FaceKit (MIT), MakeHuman (CC0), Quaternius (CC0), ACCAD (CC BY 3.0), Microsoft Rocketbox (MIT), BEAT and O3DE (Apache 2.0), Schreiber and Moissenet (CC BY 4.0), CMU and MediaPipe (Apache 2.0). Some motions were made with NVIDIA Kimodo; the model itself is not included.
**If you use exports, name what [SOURCES.md](SOURCES.md) asks for:** the MIT notice of the head model, and a ready paragraph when you use motions.
No real person is built in. For heads from pictures please use only invented people, yourself, or people who agreed.

## More

[What has changed](CHANGELOG.md), [all documents](docs/README.md), [list of motions](docs/bewegungen.md) and [how the data are built](pipeline/README.md). Most documents are in German.

Found a mistake or missing something? Open an [issue](https://github.com/TonyR600/menschenwerkstatt/issues), in German or English. The JSON file of the person and the motion helps most.
