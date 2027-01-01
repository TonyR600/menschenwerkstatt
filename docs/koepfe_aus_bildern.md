# Köpfe aus Bildern

Aus einem oder mehreren Bildern eines Gesichts baut das Programm Form, Haut und Frisur des Kopfes nach. Das dauert etwa zehn Sekunden,
läuft ganz auf dem eigenen Rechner und braucht kein Internet.

**Bitte nur** erfundene Personen, dich selbst oder Menschen, die zugestimmt haben. Die gespeicherte Person enthält ihre Gesichtshaut als Bild.

*English version of the texts for ChatGPT at the end of this page.*

![Acht Köpfe aus Bildern erfundener Menschen](bilder/gesichter.jpg)

Alle acht sind aus je drei Porträts erfundener Menschen entstanden: von vorn, schräg und im Profil.

## Welche Bilder

| Bilder | Ergebnis |
|---|---|
| 1 von vorn | Gesicht von vorn stimmt, die Seitenansicht ist geschätzt |
| dazu 45° links und rechts | Wangen, Kiefer und die Haut an den Seiten stimmen |
| dazu Profil links und rechts | Nase, Lippen und Kinn stimmen auch von der Seite |

Mehr als sieben Ansichten bringen nichts. Ein einzelner Bogen mit mehreren Ansichten derselben Person geht auch.

- PNG, JPG oder WebP. Das Gesicht sollte mindestens 500 Punkte breit sein, besser 1000.
- Gleichmäßiges, weiches Licht. Weichen Glanz rechnet das Programm heraus, harte Schatten und starke Glanzflecken landen zum Teil in der Haut.
- Neutraler Ausdruck, Mund zu, Augen offen. Stirn und Ohren frei, keine Brille.
- Einfarbiger Hintergrund, der sich von der Haarfarbe abhebt. Umriss, Profil und Frisur werden darüber ausgewertet, dafür ist er nötig.
- Aus zwei Metern mit Zoom, nicht aus Armlänge: Nahaufnahmen verzerren die Nase.

## Bilder mit ChatGPT machen

Zuerst das Bild von vorn. Das Stück in eckigen Klammern anpassen:

> Erstelle ein fotorealistisches Porträtfoto einer frei erfundenen Person, die keiner echten Person ähnelt: [Mann, 35 Jahre, mitteleuropäisch, kurze braune Haare, Dreitagebart]. Genau von vorn, Kamera auf Augenhöhe, Blick in die Kamera. Neutraler Gesichtsausdruck, Mund geschlossen, Augen normal offen. Ganzer Kopf mit Hals im Bild, etwas Rand über dem Kopf. Stirn und beide Ohren frei, keine Brille, kein Schmuck, kein Make-up. Aufnahme wie mit 100-mm-Objektiv aus 2 Metern, keine Verzerrung, alles scharf von der Nase bis zu den Ohren. Sehr weiches, gleichmäßiges Licht von allen Seiten, keine Schatten, keine Glanzstellen. Einfarbiger mittelgrauer Hintergrund. Echte, unbearbeitete Haut: Poren, feine Fältchen, kleine Unregelmäßigkeiten, leicht ungleiche Gesichtshälften. Hochformat, höchste Auflösung.

Dann im selben Gespräch die anderen Richtungen, eine nach der anderen:

> Dieselbe Person, gleiches Licht, gleicher Ausdruck, gleiche Größe im Bild: Kopf 45 Grad nach links gedreht, Blick in Blickrichtung des Kopfes.

> Dieselbe Person, gleiches Licht, gleicher Ausdruck, gleiche Größe im Bild: Kopf 45 Grad nach rechts gedreht, Blick in Blickrichtung des Kopfes.

> Dieselbe Person, gleiches Licht, gleicher Ausdruck, gleiche Größe im Bild: genaues Profil nach links, 90 Grad.

> Dieselbe Person, gleiches Licht, gleicher Ausdruck, gleiche Größe im Bild: genaues Profil nach rechts, 90 Grad.

Die Bilder herunterladen, keine Bildschirmfotos. Kleine Widersprüche zwischen den Ansichten sind normal: Dann gilt das Bild von vorn.
ChatGPT dreht den Kopf selten genau: für „45 Grad“ meist um 22 bis 36, für „90 Grad“ um 70 bis 88. Das ist in Ordnung, das Programm misst die Richtung selbst,
im Profil am Umriss des Gesichts und am Ohr. Beides muss dafür frei und der Hintergrund einfarbig sein.
Im Fenster gibt es diese Texte auf der Seite „Aus Bildern“ zum Kopieren.

## Im Fenster

1. Seite **Aus Bildern**, **Bilder wählen …** oder die Dateien ins Fenster ziehen.
2. Die gefundenen Gesichter ansehen. Ein falsches verschwindet mit einem Klick.
3. Geschlecht, Alter und Frisur einstellen. **Kopf bauen.**

Körper und Kleidung bleiben, wie sie waren. Alle Regler gehen danach weiter, auch Mimik, Bewegung und Ausgabe.

## Im Stapelbetrieb

```
menschen photo vorn.png links.png rechts.png --out karl.json --sex 1 --age 35 --hair crop
menschen export karl.json --out karl.glb
```

Nur der Kopf, auch für viele Personen in einem Lauf: `menschen head`, beschrieben in [kopf_ausgeben.md](kopf_ausgeben.md).

## Was es kann und was nicht

Geprüft an drei eigenen Figuren, deren wahre Form bekannt ist: Mittlerer Abstand der Gesichtsfläche **1,4 bis 2,3 mm mit einem Bild, 1,2 bis 1,7 mm mit fünf**.
Ein Durchschnittskopf läge 1,7 bis 3,6 mm daneben. Größe und Neigung sind herausgerechnet, denn Bilder zeigen keine Maße.

- **Haare** wachsen nach den Bildern: Haaransatz, Umriss, Richtung und Helligkeit der Strähnen. Am besten klappt es bei kurzen und mittleren
  Frisuren, die am Kopf anliegen, mit Bildern von vorn und beiden Seiten. Den Hinterkopf zeigt kein Bild, dort laufen die Haare wie üblich vom Wirbel weg.
  Sehr kurze Haare und Glatzen erkennt das Programm und nimmt dafür die fertige Form.
- **Lange Haare, Zöpfe, Locken und hohe Frisuren** (mehr als etwa 8 cm vom Kopf weg) kann es so nicht. Bei unruhigem Hintergrund oder wenn Haar und Haut fast
  gleich aussehen, lässt es die Frisur ebenfalls weg. Dann auf der Seite „Haare“ eine aus der Liste wählen; dort lässt sich auch jederzeit wechseln.
- **Bärte:** Stoppeln kommen mit der Haut. Ein voller Bart wird ausgelassen, dafür auf der Seite „Haare“ einen Bart wählen.
- **Helligkeit der Haut:** Das Hautbild ist im Mittel so hell wie die Haut im Bild, Glanz und Licht sind herausgerechnet. Auf sehr roter Haut,
  etwa roten Wangen, bleibt von starkem Glanz bis zur Hälfte stehen: Aus einem Bild ist er dort nicht von blasserer Haut zu unterscheiden.
- **Ohren:** Lage und Größe stimmen, wenn ein Bild fast von der Seite dabei ist, die Form der Ohrmuschel nicht. Sehr lange Ohrläppchen werden bis zu
  1,5 cm zu kurz. Das Ohr der anderen Seite wird gleich angenommen, wenn es kein Bild zeigt.
- **Hinterkopf** ist geschätzt. Der Hals bekommt die passende Farbe, aber keine Einzelheiten.
- Ob alle Bilder dieselbe Person zeigen, merkt das Programm nur in groben Fällen. Bitte selbst hinsehen.

## The texts for ChatGPT in English

First the picture from the front. Change the part in square brackets:

> Create a photorealistic portrait photo of an entirely invented person who resembles no real person: [man, 35 years old, Central European, short brown hair, three-day stubble]. Exactly from the front, camera at eye level, looking into the camera. Neutral expression, mouth closed, eyes normally open. Whole head and neck in the picture, some space above the head. Forehead and both ears uncovered, no glasses, no jewellery, no make-up. Taken as with a 100 mm lens from 2 metres, no distortion, everything sharp from the nose to the ears. Very soft, even light from all sides, no shadows, no shiny spots. Plain medium grey background. Real, unretouched skin: pores, fine lines, small irregularities, slightly uneven halves of the face. Portrait format, highest resolution.

Then in the same chat, one after the other:

> The same person, same light, same expression, same size in the picture: head turned 45 degrees to the left, eyes looking where the head points.

> The same person, same light, same expression, same size in the picture: head turned 45 degrees to the right, eyes looking where the head points.

> The same person, same light, same expression, same size in the picture: exact profile to the left, 90 degrees.

> The same person, same light, same expression, same size in the picture: exact profile to the right, 90 degrees.
