# Entwurf

## Zweck

Menschen gestalten, bewegen und an Spiele weitergeben. Alles, was herauskommt, darf in verkauften Spielen benutzt werden.
Grundlage sind die fünf Berichte in [recherche/](recherche/).

## Technik und Gründe

| Entscheidung | Grund |
|---|---|
| Programm in Godot 4.8, GDScript | Beide Zielspiele laufen damit. Was man sieht, sieht im Spiel ähnlich aus. Kein eigener Bildaufbau nötig. |
| Kopf aus ICT-FaceKit Light (MIT) | Einziges geprüftes Kopfmodell aus echten Messungen, das Weitergabe und Verkauf erlaubt, mit 100 Formrichtungen und 53 Ausdrücken. |
| Körper aus MakeHuman-Daten (CC0) | Breite Auswahl an Alter, Statur und Maßen. Der AGPL-Programmcode ist nicht benutzt. |
| Bewegungen aus Aufnahmen echter Menschen (Rocketbox, Schreiber und Moissenet, ACCAD, CMU, BEAT, O3DE), dazu Quaternius | Alle frei für Spiele, die meisten verlangen eine Nennung ([SOURCES.md](../SOURCES.md)). |
| Kimodo nur für Lücken | Erzeugt Bewegungen aus Sätzen: verletzt, betrunken, Stürze. Dafür gibt es keine freien Aufnahmen. Es kennt keine Finger, darum nie zum Reden. |
| Eigene Dateien `.mwd` statt fremder Formate | Ein Kopf mit Verzeichnis, gepackte Blöcke, lädt in Sekunden. |
| Blender nur als Helfer für FBX | FBX ist nicht offen beschrieben. Ohne Blender geht alles andere. |

## Datenmodell

- **Person** (`*.json`): Zahlen und Namen, keine Geometrie. Alter, Geschlecht, Maße, Gesicht, Haut, Augen, Haare, Kleidung. Rund 4 KB.
- **Bewegung** (`*.motion.json`): Stücke auf einer Zeitachse, Ebenen für Körperteile, eigene Gelenkstellungen, Griffe, Stimmungen, Sprache,
  Lebenszeichen (Blinzeln, Blicke, Atmung).
- **Grunddaten** (`app/data/*.mwd`): Körper, Haare, Kleidung, Bewegungen. Gebaut von [pipeline/](../pipeline/README.md).

## Aufbau

| Ordner | Inhalt |
|---|---|
| `app/core` | alles ohne Fenster: Form, Skelett, Haut, Haare, Kleidung, Bewegung, Mimik, Ausgabe |
| `app/ui`, `app/main.gd` | Fenster, Seiten, Zeitleiste, Gelenkringe |
| `app/cli` | Stapelbetrieb |
| `app/addons/menschen` | Shader und Bilder; `game_rig.gd` für Spiele |
| `app/tests` | Prüfungen ohne Bildschirm |
| `pipeline` | Bau der Grunddaten in Python |
| `tools` | Bilder und Kontrollen für Entwickler |

## Wie eine Person entsteht

1. Regler und Messrichtungen ergeben rund 46.000 Punkte für Haut, Augen und Mund.
2. Daraus folgen Gelenke, Skelett (84 Knochen mit Hilfsknochen) und Gewichte.
3. Kleidung liegt auf der Haut, Schicht für Schicht nach außen, und hängt unten frei. Haare wachsen aus der Kopfhaut.
4. Shader mischen Hautfarbe aus Melanin und Blut, dazu Poren, Falten, Bartschatten.

## Bewegung

- Aufnahmen werden auf Gelenkwinkel umgerechnet, Bodenkontakte erkannt und Füße festgehalten.
- Beim Gehen mit wählbarem Tempo mischt das Programm Aufnahmen gleicher Schrittphase. Zahlen aus Gangstudien prüfen das Ergebnis.
  Ohne Angabe geht jede Person in ihrem eigenen Tempo, ältere langsamer.
- Reden ist aus Aufnahmen echter Gespräche zusammengesetzt. Betonte Wörter und Gesten fallen zusammen. Gewählt wird nach unabhängigen
  Noten für je zwei Sekunden Aufnahme (`pipeline/casting.json`), und keine Geste kommt gleich noch einmal. Wo die Hände unten sind, darf
  die Aufnahme wechseln.
- Vor dem ersten Schritt geht das Gewicht auf das Standbein, nach dem Anhalten setzt sich der Körper noch einmal zurecht.
- Übergänge laufen mit Trägheit aus, statt überzublenden. Hände bleiben außerhalb von Rumpf und Schenkeln.

## Oberfläche

Links die Seiten (Person, Körper, Gesicht, Haut, Augen, Haare, Kleidung, Bewegung, Haltung, Mimik, Gruppe, Export), in der Mitte die Figur in
Echtzeit, unten die Zeitleiste. Deutsch und Englisch. Jede Änderung lässt sich zurücknehmen.

## Ausgabe

| Format | Inhalt |
|---|---|
| GLB | Figur mit bis zu 4 Detailstufen, gebackenen Bildern, 55 Gesichtsformen, Bewegungen |
| FBX | dasselbe, über Blender |
| BVH | nur Bewegung |
| `.res` | Figur und Bewegungen auf dem kleinen Skelett (54 Knochen) der beiden Zielspiele |

## Köpfe aus Bildern

1. Zwei kleine Netze (MediaPipe, Apache 2.0) finden Gesichter und 478 Punkte. Sie laufen im eigenen Code, ohne Zusatzprogramm.
2. Eine Tabelle sagt je Blickrichtung, wo jeder Punkt auf unserem Kopf liegt. Sie ist an 24 eigenen Köpfen gemessen.
3. 100 Formrichtungen, Kamera und Ausdruck werden gemeinsam angepasst, Profile über den Umriss des Gesichts.
4. Was über das Messrauschen hinaus übrig bleibt, verschiebt die Fläche direkt.
5. Die Bilder werden auf den Kopf gelegt, ihr Licht herausgerechnet und zu einer Hautkarte vereint. Außen läuft die Farbe in die berechnete Haut aus.

## Etappen

1. Recherche. 2. Kopf und Körper verbinden, Skelett. 3. Haut, Augen, Haare. 4. Kleidung. 5. Bewegung und Mimik. 6. Fenster und Stapelbetrieb.
7. Ausgabe mit Nachweis in Godot und Blender. 8. Bewerten und nachbessern in acht Runden ([noten.md](noten.md)). 9. Dokumente.

## Bewusst nicht dabei

- Keine eingebauten echten Personen. Köpfe aus Bildern sind für erfundene Personen und für Menschen gedacht, die zugestimmt haben ([Anleitung](koepfe_aus_bildern.md)).
- Keine Stoff- und Haarbewegung im Programm: Kleidung folgt dem Skelett.
- Keine geprüfte Zwei-Hand-Haltung für Waffen. Das lösen die Spiele selbst.
- Keine eigene Sprachausgabe. Lippenbewegung entsteht aus Text.
