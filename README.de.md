# Menschenwerkstatt

**Menschen und ihre Bewegungen gestalten und ins eigene Spiel übernehmen.** Freies Programm, freie Daten, auch für verkaufte Spiele.
[English version](README.md)

![Acht Personen aus dem Programm](docs/bilder/gesichter.jpg)

## Was es kann

- **Menschen:** Alter, Geschlecht, Statur, Proportionen, Gesicht, Haut, Augen, Haare, Bart, Kleidung. Mit Reglern oder per Zufall, einzeln oder als Gruppe, in der keiner dem anderen gleicht.
- **Köpfe aus Bildern:** Aus einem oder mehreren fotoähnlichen Bildern eines Gesichts, zum Beispiel erfundenen aus ChatGPT, werden Form, Haut und Frisur des Kopfes. [So geht es](docs/koepfe_aus_bildern.md). Nur die Köpfe, für ein Spiel mit eigenen Körpern: [Dateiaufbau](docs/kopf_ausgeben.md)
- **Mimik:** 55 Gesichtsformen, 17 Stimmungen, Lippenbewegung aus deutschem und englischem Text, Blinzeln, Blicke, Atmung.
- **Bewegung:** 322 Clips, die meisten von echten Menschen aufgenommen, auch Reden mit allen Fingern. Jede Person geht, steht, wartet, sitzt und redet auf ihre eigene Art, vom Schlendern bis zum Laufen; Gesten fallen auf betonte Wörter. Dazu Ebenen für einzelne Körperteile, eigene Gelenkstellungen, Hände und Griffe. Füße bleiben stehen, wo sie auftreten.
- **Ausgabe:** GLB, FBX, BVH und Godot-`.res`, mit bis zu vier Detailstufen, fertigen Bildern und Bewegungen.
- **Stapelbetrieb** für alles, ohne störendes Fenster.

![Sechs Personen von Kopf bis Fuß](docs/bilder/koerper.jpg)
![Gehen](docs/bilder/gehen.jpg)
![Mimik](docs/bilder/mimik.jpg)
![Das Fenster](docs/bilder/fenster_kleidung.jpg)

## Wie gut ist es?

Noten einer unabhängigen KI, die das Ziel nicht kannte; 10 sind die besten aktuellen Großproduktionen:

- **Gesamtbild: 5,0 bis 5,3** in acht Runden. Das reicht für Menschen im Hintergrund und in mittlerer Entfernung, nicht für lange Nahaufnahmen. Am besten ist die Haut, am schwächsten sind Haare und Hände.
- **Bewegung allein: 7,5 bis 8,1** in den letzten Runden, seit sie auf Aufnahmen echter Menschen beruht. Am besten sind Gehen und Laufen, am schwächsten Gesten beim Reden und das Drehen auf der Stelle. Die Prüfer sahen Bildfolgen, keinen laufenden Film.

Alle Noten und Gründe: [docs/noten.md](docs/noten.md).

## Starten

Nötig sind [Godot 4.8](https://godotengine.org/download) (Standardversion) und eine Grafikkarte mit Vulkan. Geprüft nur unter Windows 11.

```
godot --headless --path app --import     einmal, dauert etwa eine Minute
godot --path app
```

Die Sprache lässt sich oben rechts umschalten. Personen und Bewegungen werden als kleine JSON-Dateien gespeichert.

## Stapelbetrieb

`menschen.cmd` unter Windows, sonst `./menschen.sh`. Die Variable `GODOT` kann die Programmdatei von Godot nennen.

```
menschen person  --out anna.json --seed 7 --sex 0 --age 30-40 --outfit casual --build athletic
menschen photo   vorn.png links.png rechts.png --out karl.json --sex 1 --hair crop
menschen head    gesichter --people gesichter/liste.json --out koepfe
menschen export  anna.json --out anna.glb --levels 4 --motions walk_w,run_w,@walk:1.6
menschen export  anna.json --out anna.res --format res --motions walk_w
menschen crowd   --out gruppe --count 12 --seed 3 --outfit work
menschen picture anna.json --out anna.png --view half
menschen list    motions
menschen help
```

Fertige Beispiele liegen in [examples/](examples): drei Personen, eine Begrüßung mit Gehen, Geste und Sprache und eine Auftragsdatei.
Ausprobieren: `cd examples`, dann `..\menschen.cmd run jobs.json` (Windows) oder `../menschen.sh run jobs.json`.

## Ins Spiel

- **GLB:** ins Projekt ziehen. Ein Skelett mit 84 Knochen in Godots Menschen-Namen, Netze `Face_LOD0` bis `Hair_LOD3`, 55 Gesichtsformen auf `Face_LOD0`.
- **FBX:** erzeugt ein [Blender](https://www.blender.org) auf dem eigenen Rechner. Den Ort im Fenster oder in der Variable `BLENDER` angeben.
- **`.res`:** Person auf einem kleinen Skelett mit 54 Knochen. `app/addons/menschen/game_rig.gd` kopieren und `make(load("res://anna.res"))` aufrufen.

Eine Person hat etwa 100.000, 45.000, 18.000 und 8.000 Dreiecke und braucht 25 bis 42 MB, mit kleinen Bildern und ohne Mimik 12 MB.


![Ausgabe in einem eigenen Godot-Projekt, drei Detailstufen](docs/bilder/export_godot.jpg)

## Prüfungen

```
godot --headless --path app -s tests/run.gd
```

## Lizenzen

Der Programmcode steht unter der [MIT-Lizenz](LICENSE). Die Daten stammen von ICT-FaceKit (MIT), MakeHuman (CC0), Quaternius (CC0), ACCAD (CC BY 3.0), Microsoft Rocketbox (MIT), BEAT und O3DE (Apache 2.0), Schreiber und Moissenet (CC BY 4.0), CMU und MediaPipe (Apache 2.0).
**Wer Ausgaben benutzt, nennt, was in [SOURCES.md](SOURCES.md) steht:** den MIT-Hinweis des Kopfmodells und bei Bewegungen einen fertigen Absatz zum Einfügen.
Eingebaut sind keine echten Personen. Für Köpfe aus Bildern bitte nur erfundene Personen, dich selbst oder Menschen, die zugestimmt haben.

## Mehr

[Entwurf](docs/entwurf.md), [Recherche mit Quellen](docs/recherche), [Liste der Bewegungen](docs/bewegungen.md), [Bau der Daten](pipeline/README.md) (englisch).
