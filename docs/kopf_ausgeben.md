# Nur den Kopf ausgeben

Für Spiele, die eigene Körper und Kleider haben: `menschen head` schreibt Kopfform, Mimik, Hautbild und Relief, ohne Körper, Haare und Gerüst.
Braucht eine Grafikkarte, wie `photo`.

*English: the file layout below uses the English keys of the files; numbers are little endian, metres, y up, the face looks along +z.*

## Befehl

```
menschen head gesichter --people gesichter/liste.json --out koepfe      # viele Personen
menschen head karl/ --sex 1 --age 35 --out koepfe                       # ein Ordner mit Bildern ist eine Person
menschen head vorn.png links.png --name karl --sex 1 --out koepfe       # einzelne Bilder sind eine Person
menschen head karl.json anna.json --out koepfe                          # fertige Personen aus dem Programm
```

- Ein Ordner mit Bildern ist eine Person und heißt wie der Ordner. Ein Ordner mit solchen Ordnern sind viele.
- `--people` nennt eine JSON-Datei mit Angaben je Person. Sie gehen den Angaben in der Befehlszeile vor, die für alle gelten:
  `{"karl": {"sex": 1, "age": 35, "weight": 0.5, "african": 0, "size": 2048}, "anna": {"sex": 0}}`.
  Möglich sind `sex` (0 Frau bis 1 Mann, nötig bei Bildern), `age`, `weight`, `muscle`, `african`, `asian` und `size` (Kantenlänge des Hautbilds, 1024).
- Die angepasste Person bleibt als `NAME.person.json` im Zielordner. Beim nächsten Lauf wird sie genommen, statt neu zu rechnen; **mit `--again` wird neu
  gerechnet.** Das ist nötig, wenn sich Bilder, Angaben oder das Programm geändert haben.
- Geht eine Person schief, laufen die anderen weiter. Am Ende steht dann der Fehlercode 1.

## Dateien

| Datei | Inhalt |
|---|---|
| `shared.bin` | was bei allen Köpfen gleich ist: Grundform, Flächen, Bildlage, Mimik |
| `mouth.png` | 1024 × 512: links Mundhöhle, Zahnfleisch und Zunge (`mouth`), rechts Zähne (`teeth`), nach hinten schon dunkler |
| `NAME.bin` | Punkte dieser Person |
| `NAME_color.png` | Hautbild der Fläche `head`, sRGB, ohne Licht und Glanz, mit Brauen, ohne Haare und Bart |
| `NAME_normal.png` | Relief, Grün zeigt nach oben (OpenGL, Godot) |
| `NAME_orm.png` | Rot Verdeckung, Grün Rauheit, Blau Metall |
| `NAME.person.json` | die Person zum Weiterarbeiten im Programm, nur bei Bildern. **Enthält das Gesicht als Bild.** |

### Aufbau der `.bin`-Dateien

1. `uint32`: Länge der Beschreibung in Byte.
2. Beschreibung als JSON (UTF-8), mit Leerzeichen auf ein Vielfaches von vier aufgefüllt.
3. Zahlenblöcke. `blocks` nennt für jeden `[Anfang, Länge, Art]`: Anfang und Länge in Byte, gezählt ab dem Ende der Beschreibung, Art `float32` oder `int32`.

In beiden Dateien steht `format` = `menschenwerkstatt-head` und `version` = 1.

**`shared.bin`:** `points` (Zahl aller Punkte), `head_points`, `surfaces` (`name`, `points`, `triangles`), `expressions` (55 Namen). Blöcke:

| Block | Werte |
|---|---|
| `base` | `points` × 3: Grundform |
| `FLÄCHE/point` | je Eckpunkt die Nummer des Punkts in `base` und in `NAME.bin` |
| `FLÄCHE/uv` | je Eckpunkt 2: Lage im Bild, Nullpunkt oben links |
| `FLÄCHE/color` | je Eckpunkt 4: Rot wie viel Licht hinkommt (Mundhöhle, Haaransatz), Grün Boden unter den Haaren, Blau Boden unter den Brauen, Alpha Rand |
| `FLÄCHE/triangle` | je Dreieck 3 Eckpunkte der Fläche; von außen gesehen im Uhrzeigersinn |
| `expression/NAME` | `points` × 3: Verschiebung bei voller Stärke |

**`NAME.bin`:** `name`, `skin` (Hautfarbe linear, sie steht auch am Rand des Hautbilds), `eyes` und `hair` (sRGB, hexadezimal),
`expression` (Mimik, die zu dieser Person gehört, etwa wie weit die Lider offen stehen). Block `points`: `points` × 3 in derselben Reihenfolge wie `base`.
Hier steht die Person mit den Füßen auf Höhe 0 und in ihrer eigenen Größe, der Kopf sitzt also dort, wo er bei ihr hingehört. `base` ist dagegen eine Form
mittlerer Größe, deren Nullpunkt etwa im Becken liegt; für eine Person gelten immer die Punkte aus `NAME.bin`.

Ein Gesicht mit Mimik ist `points` + Summe aus Stärke × `expression/NAME`. Die Stärken aus `expression` kommen immer dazu.

### Stolperstelle: `head` ist nur die vordere Hälfte

Die Fläche `head` ist das Gesicht mit Stirn, Kiefer und vorderem Hals. **Schädeldecke, Seiten, Hinterkopf und Nacken gehören zur Fläche `body`.** Wer nur `head`
nimmt, hat eine Maske. In `body` sind es die Dreiecke, deren drei Punkte alle eine Nummer unter `head_points` haben.

Genau diese Dreiecke stehen noch einmal für sich als Fläche `skull`. Ein ganzer Kopf ist also `head` + `skull`, dazu `eye`, `tear`, `eyeshade`, `lash`,
`mouth` und `teeth`; `body` braucht nur, wer auch den Körper will.

- `head` und `skull` haben an der Naht dieselben Punktnummern. Darüber lassen sie sich ohne Spalt verbinden.
- `skull` benutzt die Bildlage des Körpers, **nicht** die von `NAME_color.png`. Dafür nimmt man die Farbe `skin`; das Hautbild läuft zum Rand hin in sie aus.

### Lesen in Python

```python
import json, struct, numpy as np

def read(path):
    raw = open(path, "rb").read()
    n = struct.unpack("<I", raw[:4])[0]
    info = json.loads(raw[4:4 + n])
    data = {k: np.frombuffer(raw, "<i4" if kind == "int32" else "<f4", size // 4, 4 + n + at)
            for k, (at, size, kind) in info["blocks"].items()}
    return info, data

shared, s = read("koepfe/shared.bin")
karl, k = read("koepfe/karl.bin")
points = k["points"].reshape(-1, 3).copy()
for name, much in {**karl["expression"], "jawOpen": 0.5}.items():
    points += much * s["expression/" + name].reshape(-1, 3)
corners = points[s["head/point"]]                    # zu s["head/uv"] und s["head/triangle"]
```

In Godot liest `HeadExport.read(pfad)` aus `app/core/head_export.gd` dieselben Dateien.
