# Menschenwerkstatt

**Menschen und ihre Bewegungen gestalten und ins eigene Spiel übernehmen.** Freies Programm, freie Daten, auch für verkaufte Spiele.
[English version](README.md)

![Acht Personen, mit dem Programm gemacht](docs/bilder/gesichter.jpg)

Die Köpfe auf allen Bildern hier hat das Programm aus Porträts erfundener Menschen gebaut, die mit ChatGPT entstanden sind: je drei Bilder, von vorn, schräg und im Profil. Haare und Kleidung kommen aus dem Programm. Zufällig erzeugte Personen ohne Bilder haben schlichtere Gesichter.

## Was es kann

- **Menschen:** Alter, Geschlecht, Statur, Proportionen, Gesicht, Haut, Augen, Haare, Bart, Kleidung. Mit Reglern oder per Zufall, einzeln oder als Gruppe, in der keiner dem anderen gleicht.
- **Köpfe aus Bildern:** Aus einem oder mehreren fotoähnlichen Bildern eines Gesichts, zum Beispiel erfundenen aus ChatGPT, werden Form, Haut und Frisur des Kopfes. [So geht es](docs/koepfe_aus_bildern.md). Nur die Köpfe, für ein Spiel mit eigenen Körpern: [Dateiaufbau](docs/kopf_ausgeben.md)
- **Mimik:** 55 Gesichtsformen, 17 Stimmungen, Lippenbewegung aus deutschem und englischem Text, Blinzeln, Blicke, Atmung.
- **Bewegung:** 350 Clips, die meisten von echten Menschen aufgenommen, auch Reden mit allen Fingern. Betrunkene, Erschöpfte, Wütende, Ängstliche, Treffer, Stürze, In-Deckung-Gehen und zwei der drei Humpelnden sind aus Sätzen entstanden, mit [NVIDIA Kimodo](https://github.com/nv-tlabs/kimodo). Jede Person geht, steht, wartet, sitzt und redet auf ihre eigene Art, vom Schlendern bis zum Laufen; Gesten fallen auf betonte Wörter. Dazu Ebenen für einzelne Körperteile, eigene Gelenkstellungen, Hände und Griffe. Füße bleiben stehen, wo sie auftreten.
- **Ausgabe:** GLB, FBX, BVH und Godot-`.res`, mit bis zu vier Detailstufen, fertigen Bildern und Bewegungen.
- **Stapelbetrieb** für alles, ohne störendes Fenster.

![Sechs Personen von Kopf bis Fuß](docs/bilder/koerper.jpg)
![Gehen](docs/bilder/gehen.jpg)
![Laufen](docs/bilder/laufen.jpg)
![Hinsetzen und reden](docs/bilder/sitzen.jpg)
![Humpeln, erschöpft, betrunken, getroffen, nach hinten stürzen, in Deckung](docs/bilder/kimodo.jpg)
![Mimik](docs/bilder/mimik.jpg)
![Das Fenster: Bewegung auf der Zeitleiste](docs/bilder/fenster_bewegung.jpg)
![Das Fenster: Gesicht](docs/bilder/fenster_gesicht.jpg)
![Das Fenster: Kleidung](docs/bilder/fenster_kleidung.jpg)
![Das Fenster: Gruppe](docs/bilder/fenster_gruppe.jpg)

## Wie gut ist es?

Noten einer unabhängigen KI, die das Ziel nicht kannte; 10 sind die besten aktuellen Großproduktionen:

- **Gesamtbild: 5,0 bis 5,3** in acht Runden. Das reicht für Menschen im Hintergrund und in mittlerer Entfernung, nicht für lange Nahaufnahmen. Am besten ist die Haut, am schwächsten sind Haare und Hände.
- **Bewegung allein: 7,5 bis 8,1** in den letzten Runden, seit sie auf Aufnahmen echter Menschen beruht. Am besten sind Gehen und Laufen, am schwächsten Gesten beim Reden und das Drehen auf der Stelle. Die Prüfer sahen Bildfolgen, keinen laufenden Film.

Die 20 Bewegungen von Kimodo und 8 zugleich ergänzte Aufnahmen sind neuer als diese Noten. Die von Kimodo hat ein Mensch nach Augenschein aus über 300 Varianten ausgewählt, in der ersten Runde ohne zu wissen, welcher Film von Kimodo kam und welcher eine ältere Bewegung von uns war.

Alle Noten und Gründe: [docs/noten.md](docs/noten.md).

**Bekannte Schwächen**

- In tiefer Hocke sticht die Hose hinten durch die Jacke.
- Kleidung und Haare folgen dem Skelett, sie schwingen nicht.
- Locken verlieren in den groben Detailstufen einige Strähnen an der Stirn.
- Ein guter Sturz nach vorn fehlt noch, und auf dem Bauch liegen ist nicht gelöst.
- Geprüft ist nur Windows 11. Linux und macOS sollten gehen, soweit Godot dort läuft, ausprobiert hat es niemand.

## Starten

Nötig sind [Godot 4.8](https://godotengine.org/download) (Standardversion) und eine Grafikkarte mit Vulkan. Geprüft nur unter Windows 11.

```
git clone https://github.com/TonyR600/menschenwerkstatt.git
cd menschenwerkstatt
godot --headless --path app --import     einmal, dauert etwa eine Minute
godot --path app
```

**Erste Schritte:** So oft auf **Neuer Mensch** drücken, bis jemand gefällt, nach Wunsch ändern, auf der Seite **Bewegung** etwas aussuchen und beides auf der Seite **Export** ausgeben.
Die Sprache lässt sich oben rechts umschalten. Personen und Bewegungen werden als kleine JSON-Dateien gespeichert, Köpfe aus Bildern brauchen etwa ein halbes Megabyte.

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

## Eigene Bewegungen

- **Zusammenstellen:** Clips hintereinander auf der Zeitleiste, Ebenen für Körperteile, eigene Gelenkstellungen, Sprache. Gespeichert als `*.motion.json`, siehe [Beispiel](examples/greeting.motion.json).
- **Aus einem Satz:** Mit einer NVIDIA-Karte erzeugt Kimodo neue, der Import gehört zu diesem Projekt. [So geht es](pipeline/README.md#motions-from-a-sentence) (englisch)

## Prüfungen

```
godot --headless --path app -s tests/run.gd                  alle, dauert einige Minuten
godot --headless --path app -s tests/run.gd -- clips export  nur Prüfungen mit diesen Wörtern im Namen
```

## Was liegt wo

| Ordner | Inhalt |
|---|---|
| `app` | das Programm, ein Godot-Projekt: `core` ohne Fenster, `ui`, `cli` für den Stapelbetrieb, `data`, `tests` |
| `app/addons/menschen` | Shader und Bilder, dazu `game_rig.gd` für Spiele |
| `examples` | Personen, eine Bewegung und eine Auftragsdatei zum Ausprobieren |
| `pipeline` | Bau der Grunddaten in Python. Zum Benutzen nicht nötig |
| `tools` | Bilder und Kontrollen für Entwickler |
| `docs` | [Entwurf, Anleitungen, Recherche](docs/README.md) |

## Lizenzen

Der Programmcode steht unter der [MIT-Lizenz](LICENSE). Die Daten stammen von ICT-FaceKit (MIT), MakeHuman (CC0), Quaternius (CC0), ACCAD (CC BY 3.0), Microsoft Rocketbox (MIT), BEAT und O3DE (Apache 2.0), Schreiber und Moissenet (CC BY 4.0), CMU und MediaPipe (Apache 2.0). Einige Bewegungen sind mit NVIDIA Kimodo erzeugt; das Modell selbst ist nicht enthalten.
**Wer Ausgaben benutzt, nennt, was in [SOURCES.md](SOURCES.md) steht:** den MIT-Hinweis des Kopfmodells und bei Bewegungen einen fertigen Absatz zum Einfügen.
Eingebaut sind keine echten Personen. Für Köpfe aus Bildern bitte nur erfundene Personen, dich selbst oder Menschen, die zugestimmt haben.

## Mehr

[Was sich geändert hat](CHANGELOG.md) (englisch), [alle Dokumente](docs/README.md), [Liste der Bewegungen](docs/bewegungen.md), [Bau der Daten](pipeline/README.md) (englisch).

Fehler gefunden oder etwas vermisst? Gern als [Issue](https://github.com/TonyR600/menschenwerkstatt/issues), auf Deutsch oder Englisch. Am meisten hilft die JSON-Datei der Person und der Bewegung.
