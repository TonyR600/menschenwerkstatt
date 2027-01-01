# Bewegung: Gehen, Laufen, Gleichgewicht, Technik, freie Bewegungsdaten

Stand: 27.12.2026. Dazu gehört die Datei `daten/gang.json` mit allen Kurven zum Einlesen.

**Wie zuverlässig sind die Angaben?**

| Kennzeichen | Bedeutung |
|---|---|
| (gemessen) | Von uns selbst aus frei lizenzierten Messdaten berechnet |
| ohne Zeichen | In der genannten Quelle gelesen (Zusammenfassung oder Volltext) |
| (Auszug) | Nur im Suchergebnis gelesen, die Quelle selbst nicht geöffnet |
| (Schätzung) | Unsere Annahme, keine Messung |
| nicht geprüft | Nicht in einer geöffneten Quelle bestätigt |

> **Nachtrag vom 28. Dezember 2026:** Zu Gesten, Armen und Aufnahmen gibt es eine zweite Recherche, [05_echte_bewegung.md](05_echte_bewegung.md).
> Sie korrigiert drei Stellen hier: Es gibt inzwischen freie Redegesten **mit Fingern** und eine freie echte **Sprint**-Aufnahme, und das
> Ausholen einer Geste beginnt 0,75 s, der Schlag 0,23 s vor dem Wort (nicht 0,8 und 0,4 s).

## Das Wichtigste in Kürze

1. Für Gehen und Laufen brauchen wir keine erfundenen Kurven. Offene Messdaten decken 0,5 bis 4,5 m/s ab. Nur der Sprint ist aus Stützpunkten gebaut und als geschätzt markiert.
2. Es gibt genug freie Bewegungsdaten, die wir weitergeben und in verkauften Spielen nutzen dürfen: CMU, ACCAD, Quaternius, Mesh2Motion, 100STYLE und einige Messreihen.
3. Mehrere bekannte Sammlungen fallen weg: LaFAN1, Bandai Namco, AMASS, Mixamo, BONES-SEED, ZeroEGGS, Motorica.
4. Empfohlener Weg: fertige Aufnahmen plus rechnerischer Gang aus `gang.json`, darüber Fußsperre, Beinkorrektur und weiche Übergänge. Physik nur beim Hinfallen. Neuronale Netze höchstens als Zusatz im Werkzeug, nicht im Spiel.

---

## 1. Gehen und Laufen in Zahlen

### 1.1 Woher die Kurven kommen

| Teil | Datensatz | Personen | Lizenz |
|---|---|---|---|
| Beine und Becken, Gehen | Fukuchi 2018 | 24 junge, 18 ältere Erwachsene, barfuß auf dem Boden; dazu Laufband | CC BY 4.0 |
| Beine, Laufen | Fukuchi 2017 | 31 bis 39 je Tempo, Laufband | CC BY 4.0 |
| Oberkörper und Arme, Gehen; Schrittmaße | Schreiber und Moissenet 2019 | 50 Erwachsene | CC BY 4.0 |
| Oberkörper und Arme, Laufen | CMU | wenige Aufnahmen (4 bis 14 Zyklen je Klasse) | frei, siehe Abschnitt 4 |
| Kinder, Stufen, Zehengang | Lencioni 2019 | 22 bis 27 Erwachsene je Aufgabe, 12 Kinder | CC BY 4.0 (Dateien teils CC0) |
| Sprint-Stützpunkte | Miyashiro 2019 | 79 geübte Sprinter | Zahlen aus dem Artikel |

Die Lehrbücher von Winter und Perry wurden nicht geöffnet (nicht geprüft). Schwartz 2008 und Bovi 2011 haben ihre Zahlen nur in kostenpflichtigen Anhängen. Die eigene Auswertung ersetzt sie.

**Vorzeichen:** 0 % ist das Aufsetzen des Fußes. Hüfte plus heißt Oberschenkel vorn, Knie plus heißt gebeugt, Sprunggelenk plus heißt Fußrücken zum Schienbein. Das andere Bein läuft um 50 % versetzt.

### 1.2 Gelenkwinkel an wichtigen Punkten (gemessen, Grad)

| Größe | langsam 0,88 m/s | normal 1,24 | zügig 1,58 | Joggen 2,5 | Laufen 3,5 | schnell 4,5 |
|---|---|---|---|---|---|---|
| Hüfte beim Aufsetzen | 28 | 30 | 33 | 33 | 38 | 42 |
| Hüfte, weiteste Streckung | −6 | −8 | −10 | −3 | −7 | −10 |
| Hüfte, größte Beugung | 29 | 32 | 33 | 43 | 52 | 60 |
| Knie beim Aufsetzen | −1 | 0 | 1 | 11 | 11 | 13 |
| Knie, Nachgeben im Stand | 6 | 14 | 18 | 43 | 44 | 45 |
| Knie, größte Beugung im Schwung | 57 | 61 | 61 | 93 | 106 | 114 |
| Sprunggelenk, größte Beugung | 13 | 13 | 12 | 22 | 23 | 23 |
| Sprunggelenk beim Abdruck | −9 | −13 | −14 | −19 | −21 | −24 |

Das Nachgeben des Knies direkt nach dem Aufsetzen wird in Animationen leicht vergessen. Ohne diese 14° wirkt der Gang steif und gewichtslos.

### 1.3 Becken, Brustkorb und Arme beim Gehen (gemessen)

| Größe | langsam | normal | zügig |
|---|---|---|---|
| Beckenneigung nach vorn, Mittel | etwa 10° | etwa 10° | etwa 10° |
| Seitliches Kippen des Beckens | ±4° | ±5,5° | ±7° |
| Drehung des Beckens, Hub | 9° | 13° | 16° |
| Drehung des Brustkorbs, Hub | 9° | 9° | 8° |
| Oberarm gegen die Senkrechte | −16 bis 3° | −18 bis 4° | −25 bis 6° |
| Ellbogen | 28 bis 44° | 27 bis 46° | 25 bis 58° |

- Der Brustkorb dreht gegen das Becken. Beim Aufsetzen ist das Becken auf dieser Seite vorn, die Schulter hinten.
- Der Arm schwingt weiter nach hinten als nach vorn. Das gilt gegen die Senkrechte; gegen den Brustkorb sind es 8° nach hinten und 17° nach vorn (Kahn 2019). Der Ellbogen ist dort mit im Mittel 12° deutlich gestreckter als in unserer Messung, vermutlich wegen einer anderen Nulllage.
- Der Ellbogen ist nie gestreckt. Er beugt sich, wenn der Arm nach vorn kommt.
- Der Armschwung entsteht fast von selbst. Wer die Arme festhält, verbraucht etwa 12 % mehr Energie (Collins 2009). Im Programm passt deshalb ein gedämpftes Pendel.

### 1.4 Schrittmaße beim Gehen (gemessen, 50 Erwachsene)

| Größe | 0,97 m/s | 1,14 m/s | 1,61 m/s |
|---|---|---|---|
| Dauer eines Doppelschritts | 1,21 s | 1,13 s | 0,95 s |
| Schritte je Minute | 100 | 107 | 128 |
| Länge eines Doppelschritts | 1,18 m | 1,28 m | 1,51 m |
| Spurbreite, Ferse zu Ferse | 9 cm | 9 cm | 9 cm |
| Standphase | 65 % | 64 % | 62 % |
| Beide Füße am Boden, zusammen | 30 % | 28 % | 22 % |
| Becken auf und ab | 3,3 cm | 3,7 cm | 5,2 cm |
| Becken seitlich | 4,9 cm | 4,3 cm | 3,3 cm |
| Fußwinkel beim Aufsetzen | 17° | 19° | 21° |
| Größte Fersenhebung | 59° | 63° | 67° |
| Füße nach außen gestellt | 8° | 8° | 8° |
| Luft unter den Zehen in der Schwungmitte | 1,4 cm | 1,4 cm | 1,5 cm |

Für den echten Schwerpunkt nennt Orendurff 2004 bei 0,7 bis 1,6 m/s seitlich 7,0 fallend auf 3,9 cm und senkrecht 2,7 steigend auf 4,8 cm. Das Becken übertreibt die senkrechte Bewegung bei hohem Tempo etwas (Gard 2004).

### 1.5 Formeln für jedes Tempo und jede Beinlänge (gemessen)

Zuerst das Tempo von der Beinlänge lösen: `v_norm = tempo / wurzel(9.81 * beinlänge)`. Die Beinlänge ist etwa 0,51 mal Körpergröße. Die Froude-Zahl ist `v_norm` zum Quadrat.

| Größe | Formel |
|---|---|
| Doppelschritt durch Beinlänge | 2,452 · v_norm^0,547 (erklärt 88 % der Unterschiede, Rest ±7 cm) |
| Standphase in % | 69,9 − 14,8 · v_norm |
| Doppelstand in % | 39,9 − 31,5 · v_norm |
| Becken auf und ab in cm | 0,6 + 8,1 · v_norm |
| Becken seitlich in cm | 6,8 − 6,3 · v_norm |
| Schwung des Oberarms in Grad | 0,3 + 57,8 · v_norm |
| Hub des Ellbogens in Grad | −8,6 + 77,6 · v_norm |

Gültig für Gehen mit `v_norm` von 0,24 bis 0,86. Der Wechsel zum Laufen liegt etwa bei Froude 0,5 (Kram 1997), bei 0,88 m Beinlänge also um 2,1 m/s. Der Wechsel geschieht in einem Schritt und mit einem Temposprung von etwa 0,4 m/s (Segers 2013). Ein langsames Überblenden von Gehen zu Laufen ist daher falsch.

### 1.6 Laufen und Sprint

| Größe | 2,5 m/s | 3,5 m/s | 4,5 m/s | Sprint 9,9 m/s |
|---|---|---|---|---|
| Quelle | gemessen | gemessen | gemessen | Miyashiro 2019 |
| Schritte je Minute | 161 | 170 | 180 | 276 |
| Länge eines Schritts | 0,93 m | 1,23 m | 1,50 m | 2,15 m |
| Bodenkontakt | 0,270 s | 0,229 s | 0,202 s | 0,104 s |
| Flugzeit | 0,104 s | 0,123 s | 0,132 s | 0,113 s |
| Anteil Bodenkontakt am Zyklus | 36 % | 33 % | 30 % | 24 % |
| Becken auf und ab (CMU, wenige Läufe) | 11 cm | 9 cm | 8 cm | 6 cm (Schätzung) |

- **Sprint-Stützpunkte:** Oberschenkel beim Aufsetzen 33° vor und beim Abheben 29° hinter der Senkrechten. Größter Kniehub 70°. Knie im Schwung bis etwa 148° gebeugt.
- Bis etwa 7 m/s wächst vor allem die Schrittlänge, darüber die Schrittfrequenz (Dorn 2012).
- Bei einem Halbmarathon setzten rund 75 % mit der Ferse auf, 24 % mit dem Mittelfuß, 1 % vorn (Hasegawa 2007).
- Ein Soldat mit Gepäck erreicht wohl eher 5 bis 7 m/s (Schätzung). Dafür zwischen `schnell_laufen` und `sprint` mischen.

### 1.7 Unterschiede zwischen Menschen

| Einfluss | Was sich ändert | Quelle |
|---|---|---|
| Geschlecht | Seitliches Kippen des Beckens im Schnitt 14° bei Frauen, 9° bei Männern; Hüfte seitlich 16° gegen 11°. Gleiches Tempo, 10 und 14 Personen | gemessen |
| Geschlecht | Frauen: mehr Drehung von Becken und Rumpf, mehr Armschwung, ruhigerer Kopf | Bruening 2015 |
| Alter ab 50 | Abdruck im Sprunggelenk etwa 3,5° kleiner, Knie im Stand 2 bis 3° stärker gebeugt | gemessen |
| Kinder 6 bis 11 | Doppelschritt 1,14 m bei 133 Schritten je Minute und 1,27 m/s; Knie im Schwung bis 67° | gemessen |
| Last bis 32 kg | Kürzere Schritte, längerer Doppelstand, Becken stärker geneigt, weniger Beckendrehung und Kniebewegung | Birrell und Haslam 2009 |
| Last 10 bis 30 % des Körpergewichts | Längerer Stand, stärkere Beugung in Hüfte, Knie und Sprunggelenk; kein Geschlechtsunterschied | Silder 2013 |
| Traurig | Langsamer, weniger Armschwung, weniger Auf und Ab, mehr seitliches Schwanken, zusammengesunken | Michalak 2009 |
| Wütend, fröhlich | Etwa 20 % schneller; traurig etwa 10 % langsamer | Auszug, IMU-Studie 2025 |

Beim Knie messen die beiden Laststudien Verschiedenes: Birrell den gesamten Bewegungsumfang, Silder die größte Beugung. Für den Regler „Last“ reicht zunächst: kürzere Schritte, längerer Stand, Becken nach vorn geneigt.

Troje 2002 zeigt, dass sich Gangarten als Mittelwert plus wenige Richtungen darstellen lassen. Die Bewegung verrät dabei mehr über das Geschlecht als der Körperbau. Genau so können Regler wie „schwer/leicht“ oder „traurig/fröhlich“ arbeiten. Labans Begriffe (Gewicht, Zeit, Raum, Fluss) taugen als Namen für Regler; Messwerte dazu wurden nicht gesucht (nicht geprüft).

**Natürliche Schwankung:** Das Tempo schwankt beim freien Gehen um etwa 2,3 %. Der Rest der Schrittlänge schwankt um 1,5 %, die Spurbreite unabhängig davon (Collins und Kuo 2013).

### 1.8 Anhalten, Losgehen, Drehen, Treppe

| Vorgang | Regel |
|---|---|
| Losgehen | Zuerst wandert der Druckpunkt nach hinten und zum Schwungbein, der Körper fällt nach vorn, dann erst hebt der Fuß ab. Dauer dieser Vorbereitung etwa 0,38 s, Weg nach hinten etwa 5 cm (Auszug, PMC3559329) |
| Anhalten | Vorn mehr bremsen, hinten weniger abdrücken. Kommt der Befehl spät im Schritt, folgt ein Zusatzschritt (Jaeger 1992) |
| Drehen | Schritt nach außen (stabiler) oder Drehung auf dem Standfuß (braucht mehr Beweglichkeit) (Hase und Stein 1999, Taylor 2005) |
| Drehen, Reihenfolge | Schwerpunkt, dann Kopf, dann Körper (Patla 1999) |
| Häufigkeit | 8 bis 50 % der Alltagsschritte gehören zu Drehungen (Glaister 2007) |
| Stufe hinauf, 0,47 m/s | Hüfte beim Aufsetzen 64°, Knie 63 bis 65°; 71 Schritte je Minute (gemessen) |
| Stufe hinab, 0,46 m/s | Knie im Schwung bis 92°, Fuß 29° gestreckt: der Vorfuß landet zuerst (gemessen) |

### Schluss für unser Programm

- `gang.json` direkt einlesen. Kurven als geschlossene Splines auswerten und nach `v_norm` mischen, nicht nach dem reinen Tempo.
- Gehen und Laufen als zwei getrennte Familien führen, mit hartem Wechsel innerhalb eines Schritts.
- Schrittlänge und Dauer aus den Formeln holen, dann die Füße per Beinkorrektur auf den Boden setzen. Die Winkel allein ergeben bei anderen Körpermaßen rutschende Füße.
- Regler anbieten für Tempo, Alter, Beckenkippen, Last, Stimmung und Schwankung. Die Stärken sind teils Annahmen und müssen am Bild geprüft werden.
- Hüftdrehung um die Längsachse schwach einsetzen, sie ist zwischen Studien unsicher.

---

## 2. Gleichgewicht, Gewicht, Alltagshandlungen

### 2.1 Gleichgewicht

| Begriff | Einfache Bedeutung | Einsatz |
|---|---|---|
| Druckpunkt | Punkt unter den Füßen, an dem der Boden den Körper trägt | Muss immer in der Standfläche liegen |
| Hochgerechneter Schwerpunkt (Hof 2005) | `x + v / wurzel(g / l)`, also Ort plus Schwung | Liegt er außerhalb der Standfläche, braucht es einen Schritt |

**Ruhiges Stehen** ist nie still:

- Kleines Schwanken: Druckpunkt etwa 9 mm/s mit offenen, 11 bis 12 mm/s mit geschlossenen Augen (Auszug).
- Kurzes Zappeln etwa alle 50 bis 60 Sekunden, größere Gewichtsverlagerung alle 3 bis 5 Minuten, je rund 2 cm (Duarte und Zatsiorsky 1999, freies langes Stehen).
- Für Spielfiguren sollte die Verlagerung häufiger kommen, etwa alle 8 bis 20 Sekunden (Schätzung).
- Standbein und Spielbein: Becken auf der Standbeinseite höher, Schultern gegenläufig. Startwerte 5° und 3° (Schätzung).

### 2.2 Hinsetzen, Aufstehen, Fallen

| Vorgang | Werte |
|---|---|
| Aufstehen, Ablauf | Vier Phasen: Oberkörper nach vorn, Abheben, Strecken, Beruhigen (Schenkman 1990) |
| Aufstehen, Dauer | 1,9 s; Hinsetzen 2,0 s (Kerr 1997). Andere Messung: 1,4 s jung, 1,8 s älter (Auszug) |
| Fallen, Dauer | Etwa 0,7 s bis zum Aufprall, Abwehr beginnt nach etwa 0,3 s (Auszug) |
| Fallen, Abwehr | Handgelenk und Becken treffen fast gleichzeitig auf, Abstand unter 40 ms; bei Seitstürzen dreht der Rumpf (Hsiao und Robinovitch 1998) |

### 2.3 Greifen

| Regel | Wert |
|---|---|
| Handweg | Glatte Glockenkurve: `s = 10t³ − 15t⁴ + 6t⁵` (Prinzip nach Flash und Hogan 1985) |
| Langsame Endphase, Finger beginnen zu schließen | ab etwa 75 % der Zeit (Jeannerod 1984) |
| Größte Öffnung der Hand | zwischen 2/3 und 3/4 der Zeit; 1 cm größeres Objekt gibt 0,8 cm mehr Öffnung (Auszug, Smeets und Brenner) |
| Dauer | Fitts-Gesetz: `a + b · log2(2 · Abstand / Breite)`; Werte für a und b nicht geprüft |
| Fingerhaltung | Zwei Grundbewegungen erklären über 80 % der Haltungen von 15 Gelenken (Santello 1998) |
| Griffarten | 33 Arten, ohne Rücksicht auf die Objektform auf 17 verkürzbar (Feix 2016, Auszug) |
| Alltag | 92 % der gegriffenen Dinge wiegen höchstens 500 g, 96 % der Griffe sind höchstens 7 cm breit (Feix 2014) |

### 2.4 Gesten und Blick

- Eine Geste hat Vorbereitung, Kern und Rückweg. Die Vorbereitung beginnt im Mittel 0,75 s vor dem zugehörigen Wort, der Kern 0,23 s davor (Ter Bekke 2024).
- Der Kern fällt auf betonte Silben (Shattuck-Hufnagel 2018).
- Halten nach dem Kern etwa 0,57 s (Gullberg und Kita 2009), Rückweg etwa 0,8 s (Neff und andere 2008).
- Große Drehung zu einem Ziel: Augen nach 0,5 s, Kopf 0,6 s, Rumpf 0,7 s, Fuß 1,1 s (Anastasopoulos 2009). Die Abstände zählen, nicht die lange Anlaufzeit im Labor.
- Kleine Blickwechsel macht nur das Auge, größere nimmt der Kopf anteilig mit (Stahl 1999).

### Schluss für unser Programm

- Stehen aus drei Schichten bauen: Atmen und Schwanken, Gewicht verlagern, seltene Gesten.
- Ein Prüfwerkzeug anbieten, das Schwerpunkt, Standfläche und hochgerechneten Schwerpunkt zeigt. So sieht man falsches Gewicht sofort.
- Hände über zwei Regler (öffnen/schließen, flach/rund) plus etwa 10 fertige Griffe steuern. Das genügt für Gewehr, Korb, Krug und Werkzeug.
- Blickfolge Auge, Kopf, Rumpf, Fuß als fertigen Baustein einbauen. Sie kostet fast nichts und wirkt stark.

---

## 3. Technik: Wie entsteht die Bewegung im Rechner?

### 3.1 Vergleich

| Verfahren | Was es tut | Aufwand | Urteil |
|---|---|---|---|
| Rechnerischer Gang | Kurven aus `gang.json` plus Regler | klein | **Ja, Kern des Werkzeugs** |
| Aufnahmen mischen | Fertige Clips nach Tempo und Richtung überblenden | klein | **Ja, Kern im Spiel** |
| Fußsperre und Zwei-Knochen-Korrektur | Fuß bleibt stehen, Knie wird passend berechnet | klein | **Ja, Pflicht** |
| Weiche Übergänge (Inertialization) | Neue Bewegung läuft sofort, der alte Unterschied klingt ab | klein | **Ja**; spart die zweite Pose beim Überblenden |
| Feder und Dämpfer | Nachschwingen von Armen, Kopf, Gepäck | klein | **Ja** |
| FABRIK, CCD | Ketten mit vielen Gliedern auf ein Ziel ziehen | klein | Ja, für Wirbelsäule, Finger, Seile |
| Motion Matching | Sucht laufend die passendste Stelle in vielen Aufnahmen | mittel | **Später**, nur mit schnellem Zusatzmodul |
| Gelerntes Motion Matching | Netz ersetzt die Datenbank | groß | Nein, langes Training |
| Ragdoll mit Übergang | Körper fällt physikalisch | mittel | Ja, nur bei Treffer und Sturz |
| DeepMimic, AMP | Physikfigur lernt per Belohnung | sehr groß | Nein |
| Diffusion (MDM, Kimodo) | Bewegung aus Text oder Vorgaben | groß, starke Grafikkarte | Nur als freiwilliger Zusatz im Werkzeug |

### 3.2 Zahlen zu Motion Matching

Aus Holden 2020 (Learned Motion Matching):

- 27 Merkmale je Bild: Füße, Hüfte und geplanter Weg in 20, 40 und 60 Bildern bei 60 Bildern je Sekunde.
- Gesucht wird typisch alle 10 Bilder. Eine Suche dauerte je nach Datenmenge etwa 60 bis 210 Mikrosekunden in optimiertem Code.
- Speicher: etwa 12 bis 137 MB klassisch, 5 bis 11 MB gelernt.
- Training der gelernten Fassung: etwa 15 bis 23 Stunden.

Für 20 Soldaten wäre die Suche in schnellem Code also kein Problem. In reinem GDScript ist sie vermutlich zu langsam (Schätzung, nicht gemessen). Ein freies Zusatzmodul gibt es: `GuilhermeGSousa/godot-motion-matching` (MIT, ab Godot 4.4, gepflegt). Mit Godot 4.8 nicht getestet. Die Beispiele von `orangeduck/Motion-Matching` sind als Code MIT, ihre Bewegungsdaten stammen aber aus LaFAN1 und sind tabu.

### 3.3 Was Godot mitbringt

Seit 4.6 gibt es wieder eingebaute Korrekturen für Knochenketten: `TwoBoneIK3D`, `SplineIK3D`, `FABRIK3D`, `CCDIK3D` und `JacobianIK3D`, alle unter `IKModifier3D`. Die geöffnete Dokumentation war Stand 4.7; Änderungen in 4.8 sind nicht geprüft.

### 3.4 NVIDIA Kimodo als Zusatz

Kimodo erzeugt Bewegungen aus Text, Posen und Wegen und schreibt BVH.

| Punkt | Stand |
|---|---|
| Code | Apache-2.0 |
| Gewichte | NVIDIA Open Model License; Fassung „SOMA-RP“ laut Modellkarte für kommerzielle Nutzung bereit; 1,13 GB |
| Ergebnisse | NVIDIA beansprucht kein Eigentum daran |
| Grenze | 30 Bilder je Sekunde, höchstens 10 Sekunden, keine Schleifen |
| Bedarf | etwa 17 GB Grafikspeicher, oder unter 3 GB, wenn der Textteil auf dem Prozessor läuft |
| Haken | Braucht das gesperrte Modell Llama 3 8B: Konto, Lizenzannahme und Zugangsschlüssel. Das kann nur ein Mensch selbst erledigen |
| Nicht nutzen | Fassung „SMPLX“, nur für Forschung |

**Nachtrag vom 31. Dezember 2026:** Der Import steht, [`pipeline/s17_kimodo.py`](../../pipeline/README.md#motions-from-a-sentence).
Eigene Bewegungen sind damit noch nicht erzeugt, dafür braucht es eine NVIDIA-Karte und den Zugang zu Llama 3. Geprüft ist er an den
Beispielen, die NVIDIA mitliefert. Was dabei auffiel (selbst gemessen):

| Punkt | Befund |
|---|---|
| Fassung | aktuell ist `Kimodo-SOMA-RP-v1.2` vom 15. Oktober 2026 |
| Füße | rutschen beim festen Stehen in sieben von acht Beispielen kaum (0,4 bis 1,6 cm/s), in einem mit 8,2 cm/s. Nach dem Import sind es 0,4 bis 2,3 cm/s, im Bereich unserer eigenen Aufnahmen |
| Knie | bleiben beim Gehen stärker gebeugt als bei echten Menschen, im Median 21 bis 28° statt 12° |
| Haltung | Das Skelett steht in Ruhe anders als unseres: Brust 12° und Kopf 17° Unterschied. Der Import rechnet das heraus |
| Schultern | gehen mit dem Arm mit. Das macht unser Programm selbst, darum nimmt der Import es heraus |
| Finger | fehlen, wie erwartet. Die Hand liegt in Ruhe |
| Tempo | laut NVIDIA 2 bis 5 s je Bewegung auf einer RTX 3090 |
| Ausgabe | Neben BVH immer auch NPZ mit fertigen Drehungen. Der Import nimmt am liebsten NPZ |

**Nachtrag vom 1. Januar 2027:** Kimodo läuft auf einer RTX 5080 mit dem Textteil auf dem Prozessor. Zehn Bewegungen mit je vier
Varianten sind erzeugt, später 50 weitere für „erschöpft“ und „in Deckung“ und 216 für die dritte Runde. Eingebaut sind 20 Clips.

| Punkt | Befund |
|---|---|
| Tempo | rund 20 s je Bewegung mit vier Varianten, Laden eingerechnet |
| Füße | rutschen roh mit 0,6 bis 5,6 cm/s |
| Brauchbar für den Blindvergleich | verletzt, erschöpft, schleichen, betrunken, zurückweichen, Treffer, Sturz nach hinten, in Deckung gehen |
| Sturz nach vorn | unbrauchbar, auch mit drei weiteren Sätzen zu je acht Varianten. Schon roh stecken die Liegenden meist 8 bis 18 cm im Boden |
| Offen im Import | Wer auf dem Bauch liegt, sinkt beim Umrechnen noch tiefer ein, und in `human_joints` springt dabei oft die Brust |

Blindvergleich am selben Tag, 22 Filme, eine Person hat gewertet. „Geht“ heißt: passt im Grunde, aber etwas steckt ineinander oder
sieht komisch aus. Zahlen sind die Nummern der Varianten, schräg steht, was wir schon hatten.

| Bewegung | gut (eingebaut) | geht | nein |
|---|---|---|---|
| verletzt gehen | 1, 3 | 0 | |
| erschöpft gehen | | 0 | 2 |
| schleichen | 0 | | 3 |
| betrunken gehen | 0, 2 | | |
| zurückweichen | 0, 2 | *`walk_back_m2`* | |
| Treffer Brust | 3 | 0 | *`hit_chest`* |
| Treffer Schulter | 1 | 3 | |
| Sturz nach hinten | 2 | 3 | *`fall_dead`* |
| in Deckung gehen | | 0, 2 | |

Zweite Runde nach den Korrekturen unten, mit neuen Varianten für die beiden Bewegungen ohne „gut“. Namen wie in `ASK`:

| Bewegung | gut (eingebaut) | geht |
|---|---|---|
| erschöpft gehen | `tired_trudge` 1, `tired_more` 8 | `tired_more` 5 |
| in Deckung gehen | `take_cover` 1, `cover_quick` 2 | `cover_quick` 8 |
| Sturz nach hinten | `fall_back` 2, 3 | |

Dritte Runde, 43 Filme, vorher nach Messwerten und Streifenbildern aus 216 Varianten ausgesucht. Namen sind die der Aufträge:

| Bewegung | gut (eingebaut) | geht | nein |
|---|---|---|---|
| frieren, im Stehen und Gehen | | | alle 6 |
| Leiter, Mauer, Fels hochklettern | | | alle 6 |
| ausweichen | `dodge_back` 2 | `dodge_side` 2, `dodge_duck` 4, `dodge_jump` 6 | `dodge_jump` 4, 5 |
| wütend gehen | `angry_stomp` 1 | `angry_stomp` 2 | `angry_march` 2 |
| ängstlich gehen | `scared_look` 7 | `scared_look` 1 | `scared_small` 4 |
| stolz gehen | | `proud_chest` 5 | `proud_strut` 0, 3 |
| Treffer in Rücken, Bein, Bauch | | je einer | die 6 anderen |
| angeschlagen rennen | | 2 | |
| vom Boden aufstehen | | `getup_a` 4 | 2 |
| aus dem Knien aufstehen | `kneelup` 3 | `kneelup` 6 | |

Was Kimodo schlecht kann: Arme, die den eigenen Körper umschlingen, alles mit unsichtbarem Gegenstand (Leiter, Mauer) und schnelles
Laufen. Aus dem Stand kommt es gleichmäßig auf etwa 4 m/s, verlangt waren 5 und 7. Für solche Bewegungen zuerst nach Aufnahmen suchen.

Vierte Runde, 23 Filme, fast alles Aufnahmen echter Menschen für die Lücken, an denen Kimodo gescheitert war. Was gut war, bringt
`pipeline/s18_later.py` herein:

| Bewegung | gut (eingebaut) | geht | nein |
|---|---|---|---|
| frieren, im Stehen | | CMU 79_68, 80_41 | CMU 80_42 |
| Leiter hoch und runter | CMU 14_33, 14_35 | | CMU 13_34 |
| vom Boden aufstehen | | | CMU 77_17, 77_18, 111_08 |
| ausweichen | CMU 76_03 | CMU 77_09, zweiter Teil | CMU 77_09, erster Teil |
| stolz gehen | | 100STYLE Proud, zweite Schleife; Rocketbox `f_walk_self-assured` | 100STYLE Proud, erste Schleife; Strutting |
| Treffer ins Bein | | `hitleg_b` 2 von Kimodo | |
| angeschlagen rennen | Rocketbox `m_run_injured`, `f_run_injured` | | |
| angeschlagen gehen | Rocketbox `f_walk_injured`, `m_walk_bruised` | | Rocketbox `f_walk_bruised` |
| schnell laufen | Rocketbox `m_run_fast_01`, 6,3 m/s | | |

Fünfte Runde, sechs Filme: die sechs „geht“ der vierten, nachdem Kleidung, Hände und Haltung verbessert waren.

| Bewegung | gut (eingebaut) | geht | nein |
|---|---|---|---|
| Treffer ins Bein | `hitleg_b` 2 von Kimodo | | |
| frieren, im Stehen | | CMU 79_68 | CMU 80_41 |
| stolz gehen | | 100STYLE Proud, zweite Schleife; Rocketbox `f_walk_self-assured` | |
| ausweichen | | CMU 77_09, zweiter Teil | |

Zusammensacken von Getroffenen gibt es nirgends frei als Aufnahme (gesucht in CMU, ACCAD und Rocketbox). Kimodo kann es gut, auch aus
dem Laufen, wenn der Satz nur sagt, was geschieht: „A sprinting person suddenly loses strength, their leg gives way …“.

Am Körpernetz nachgemessen, was ineinandersteckt:

| Punkt | Befund |
|---|---|
| Sturz nach hinten | Kopf und Gesäß lagen 7 cm im Boden, auch in der guten Variante. Der Import hebt Liegende jetzt an (`on_the_floor`), übrig sind am Ende 0 bis 3 cm wie bei unseren Aufnahmen |
| Hand am Kopf | Handgelenk und Unterarm steckten bis 5,6 cm im Kopf, weil das Programm nur Finger und Handrücken prüfte. Behoben in `motion.gd`; auch `wait3_m` springt nicht mehr mit der Hand durch den Kopf |
| Finger im Kinn | Fingerspitzen steckten bis 4 cm in Wange und Kinn, weil der Kopf für das Programm nur aus dem Schädel bestand. Jetzt gehört das Kinn dazu, gemessen an der jeweiligen Person. Ändert 22 bis 28 der 350 Bewegungen, je nach Person, alle mit der Hand am Kopf. `test_hands_at_face` prüft das |
| Treffer Schulter 3 | Der rechte Unterarm geht 7 cm durch den Bauch. Nicht behoben, Variante 1 ist gut |
| Aufstehen | Knie, Ellbogen und Hände sanken schon bei Kimodo bis 17 cm ein. `out_of_the_floor` hebt sie heraus, übrig sind 0 bis 4 cm |
| Kleidung | In tiefer Hocke sticht die Hose hinten durch die Jacke, auch bei `crouch_idle` und `crouch_walk`, bis 3 cm. Behoben am 1. Januar 2027: Was von der Hose unter dem Oberteil liegt, folgt denselben Knochen wie das Oberteil. Nachgemessen an vier Personen mit je zehn Bewegungen: nichts sticht mehr durch |
| Hemd unter der Jacke | Bei verschränkten Armen kamen neben dem Kragen weiße Flecken vom Hemd durch. Behoben am 1. Januar 2027: Unter einem stehenden Kragen (Jacke, Blouson, Hemd) bleiben Hemd und Haut nur noch direkt am Rand stehen |

### 3.5 Lebendigkeit

- Kleine Schwankung nach Abschnitt 1.7, langsam und gleitend statt zufällig je Bild.
- Jede Figur mit eigenem Startpunkt im Zyklus und 3 bis 5 % anderem Tempo (Schätzung). Sonst marschieren 20 Soldaten im Gleichtakt.
- Aus der Trickfilmlehre: Ausholen, Nachziehen, Überlappen, Bögen. Für realistische Figuren schwach dosieren.

### Schluss für unser Programm

Reihenfolge für den Bau:

1. Clips laden, auf unser Skelett übertragen, Schleifen sauber schließen.
2. Rechnerischer Gang mit Reglern und Export als glTF und BVH.
3. Fußsperre, Zwei-Knochen-Korrektur, weiche Übergänge.
4. Blick, Atmen, Gewicht, Griffe als Schichten darüber.
5. Ragdoll beim Sturz, danach Übergang in eine Aufsteh-Aufnahme.
6. Erst danach Motion Matching prüfen.

Im Shooter sollten ferne Soldaten einfacher rechnen: ohne Fußkorrektur und mit weniger Bildern je Sekunde.

---

## 4. Freie Bewegungsdaten

Maßstab: Weitergabe der Daten **und** Nutzung in verkauften Spielen müssen erlaubt sein.

### 4.1 Nutzbar

| Datensatz | Inhalt | Format, Bildrate | Lizenz | Größe |
|---|---|---|---|---|
| Quaternius UAL 1 Standard | 45 Clips: gehen, joggen, sprinten, ducken, sitzen, Pistole, sterben, rollen, reden, aufheben | GLB/FBX, von Hand animiert | CC0 | 14,5 MB |
| Quaternius UAL 2 Standard | 42 Clips: Feldarbeit, Tragen, Holzhacken, Telefon, Klettern, Werfen, Aufstehen, Schwert | GLB/FBX | CC0 | 10,3 MB |
| ACCAD Open Motion | 299 Clips: stehen, losgehen, anhalten, Drehungen 45 bis 180°, laufen, kriechen, Kiste heben, Gespräch, Kampfsport | BVH, 30 je Sekunde (an drei Dateien geprüft) | CC BY 3.0 | 15,7 MB |
| CMU Mocap | 2548 Clips, sehr breit | BVH, aufgenommen mit 120 je Sekunde | Frei nutzbar und weiterzugeben; die Daten selbst nicht verkaufen, auch nicht umgewandelt | einzeln 0,1 bis 3 MB; alles rund 1 GB |
| Mesh2Motion | Viele Einzelclips: schleichen, kriechen, Leiter, Holz hacken, sterben, Gesten | GLB | CC0 (Code MIT) | je 60 bis 90 kB |
| 100STYLE | 100 Gangstile, je vorwärts, rückwärts, seitlich, gehen und laufen, stehen, Übergänge; eine Person | BVH, 60 je Sekunde | CC BY 4.0 | 1,47 GB; einzelne Stile etwa 10 bis 27 MB |
| Sign Language Mocap Archive | 2643 Gebärden mit **Fingerbewegung** | glTF, FBX | CC0 | 392 MB |
| hhtools Parkour | 143 Clips: springen, klettern, überwinden | 120 je Sekunde; GLB-Fassung 60 | Apache-2.0 | 241 MB; GLB 16 bis 51 MB |
| Fukuchi Gehen | 42 Personen, Winkel und Kräfte | Text, C3D | CC BY 4.0 | 687 MB |
| Fukuchi Laufen | 39 Personen, drei Tempi | Text, C3D | CC BY 4.0 | 808 MB; fertige Kurven je 130 kB |
| Schreiber und Moissenet | 50 Personen, fünf Tempi, ganzer Körper | C3D, 100 je Sekunde | CC BY 4.0 | 381 MB |
| Lencioni | 50 Personen von 6 bis 72, auch Stufen | MAT | CC BY 4.0, Dateien teils CC0 | 247 MB |

**Direkte Adressen**

| Datei | Adresse | Bytes |
|---|---|---|
| UAL 1 | https://opengameart.org/sites/default/files/universal_animation_librarystandard.zip | 14.541.205 |
| UAL 2 | https://opengameart.org/sites/default/files/universal_animation_library_2standard.zip | 10.257.419 |
| ACCAD Female1 | https://accad.osu.edu/sites/accad.osu.edu/files/Female1_bvh.zip | 5.171.377 |
| ACCAD Male1 | https://accad.osu.edu/sites/accad.osu.edu/files/Male1_bvh.zip | 3.283.636 |
| ACCAD Male2 | https://accad.osu.edu/sites/accad.osu.edu/files/Male2_bvh.zip | 7.242.625 |
| CMU, einzeln | `https://raw.githubusercontent.com/una-dinosauria/cmu-mocap/master/data/<Person dreistellig>/<Datei>.bvh`, z. B. `…/data/104/104_53.bvh` | 229.705 im Beispiel |
| Mesh2Motion, einzeln | `https://raw.githubusercontent.com/Mesh2Motion/mesh2motion-app/main/static/assets/human/animations/crouch-walk.glb` | 60 bis 90 kB |
| 100STYLE | https://zenodo.org/api/records/8127870/files/100STYLE.zip/content | 1.468.515.354 |
| Gebärden, glTF | https://huggingface.co/datasets/StudioGaltMocap/sign-language-mocap-archive/resolve/main/packs/SLMA-2026-12-01-gltf.zip | 392.206.496 |
| Parkour, GLB | https://huggingface.co/datasets/codepawl/parkour-mocap-glb | Ordner 15,9 und 50,9 MB |
| Fukuchi Gehen | https://ndownloader.figshare.com/files/68194516 | 686.716.664 |
| Schreiber | https://ndownloader.figshare.com/files/22295019 | 381.392.112 |

100STYLE muss nicht ganz geladen werden. Der Server liefert Teilstücke, das Inhaltsverzeichnis der ZIP-Datei ließ sich so lesen. Gepackt sind zum Beispiel „Neutral“ 14 MB, „StartStop“ 27 MB, „March“ 13 MB, „Swat“ 11 MB und „Crouched“ 12 MB.

### 4.2 CMU-Auswahl nach Bedarf

| Bedarf | Dateien | zusammen |
|---|---|---|
| Aufstehen vom Boden | 111_06 bis 08, 139_16 bis 18, 140_01 bis 04, 140_08, 140_09 | 9,8 MB |
| Fallen | 88_04, 90_16, 90_18 | 1,8 MB |
| Sitzen, aufstehen | 13_01 bis 03, 14_27, 14_31, 75_17 bis 20, 113_15, 143_18, 143_19 | 13,8 MB |
| Aufheben | 26_09, 80_08, 111_17, 111_18, 115_01, 115_02, 115_06, 115_07, 137_27, 143_10, 143_11, 143_13 | 5,6 MB |
| Gespräch | 18_08 bis 11, 19_08, 19_10 | 7,5 MB |
| Stehen | 137_28, 137_32, 137_41, 140_06, 140_07, 141_20 | 14,7 MB |
| Schleichen, ducken | 77_25, 77_26, 77_29 bis 31, 136_09, 136_10, 139_29, 139_31, 139_33, 143_41 | 13,4 MB |
| Waffe, Marsch | 79_96, 80_03, 91_19, 111_13, 113_09, 138_01, 138_02, 139_05 | 5,9 MB |
| Anlaufen, anhalten | 16_08, 16_57, 104_06, 104_08 bis 10, 104_53, 104_54, 104_56, 104_57, 127_05, 127_17, 131_01, 131_02, 143_02, 143_03 | 5,0 MB |
| Drehen | 16_17, 16_19, 16_41, 16_43, 69_16, 69_18, 69_20, 69_24, 83_36, 83_37, 127_15, 127_16 | 5,2 MB |
| Laufen | 09_01, 09_02, 09_05, 16_55, 35_22, 104_37, 127_07, 127_08, 141_01, 143_01, 143_42 | 1,5 MB |
| Hinken, verletzt | 77_19, 91_16, 91_24, 139_19, 139_22 | 7 MB |
| Tragen | 70_01, 70_03, 111_36, 113_26 | 4,1 MB |

Die Auswahl folgt den Beschreibungen im Verzeichnis. Angesehen und berechnet wurden nur die Laufaufnahmen. Zu beachten:

- Das erste Bild ist eine T-Haltung und muss weg.
- Längen mal 0,056444 ergeben Meter.
- Finger und Daumen sind nicht erfasst, Zehen und Hände zittern.
- Einen echten Sprint haben wir nicht gefunden. Die schnellsten ausgewerteten Zyklen liegen bei 4 bis 5 m/s.
- Die CMU-Seite war nicht erreichbar. Die Bedingungen wurden in der Archivkopie vom Dezember 2026 gelesen.

### 4.3 Nicht nutzbar

| Datensatz | Grund |
|---|---|
| LaFAN1 (Ubisoft) und Umrechnungen für Unitree-Roboter | CC BY-NC-ND 4.0: nicht kommerziell, keine Änderung |
| ZeroEGGS (Ubisoft) | CC BY-NC-ND 4.0 |
| Bandai Namco 1 und 2 | CC BY-NC 4.0 |
| AMASS und Ableger | Nicht kommerziell, keine Weitergabe |
| BONES-SEED (142.220 Bewegungen) | Nur für Forschung und Firmen unter 1 Mio. USD, Rohdaten nicht weitergeben, kündbar. Passt nicht in ein offenes Projekt |
| SFU | Nur Forschung |
| Motorica Dance | Nicht kommerziell, keine Weitergabe |
| HiPHI (Noitom) | Nicht kommerziell (Auszug) |
| Mixamo | Rohdateien nicht weitergeben; Adobe-Seite nicht lesbar, daher an der Hauptquelle nicht geprüft |
| MoCap Online | Weitergabe als Dateien verboten |
| Rokoko, kostenlose Clips | Kommerziell erlaubt, aber Anmeldung nötig und Weitergabe nicht geregelt |
| KIT | Anmeldung, wissenschaftlicher Zweck, keine klare Lizenz |
| Truebones, Kevin Iglesias | Keine klare Erlaubnis zur Weitergabe gefunden, nicht geprüft |

### 4.4 Deckt das alles ab?

| Bedarf | Beste Quelle | Lücke |
|---|---|---|
| Gehen, Laufen in jedem Tempo | `gang.json`, 100STYLE, ACCAD | |
| Sprint | UAL 1, `gang.json` | inzwischen gefunden: HOLD, siehe [05](05_echte_bewegung.md) |
| Losgehen, Anhalten, Drehen | ACCAD, 100STYLE „StartStop“ | |
| Sitzen, Aufheben, Gesten | CMU, ACCAD, UAL 1 | Finger fehlen dort; inzwischen Rocketbox und BEAT, siehe [05](05_echte_bewegung.md) |
| Fallen und Aufstehen | CMU, ACCAD, UAL 1 und 2 | |
| Soldat mit Gewehr | 100STYLE „Swat“ und „Crouched“, CMU, UAL 1 (Pistole) | Gewehrhaltung per Handkorrektur aufsetzen; „Swat“ nicht angesehen |
| Dorfleben | UAL 2, Mesh2Motion | |
| Finger | Gebärden-Archiv | keine Griffe, aber echte Fingerbewegung |

### Schluss für unser Programm

- **Sofort laden:** UAL 1, UAL 2 und die drei ACCAD-Pakete, zusammen 40 MB. Dazu die CMU-Auswahl, rund 95 MB.
- **Danach:** 5 bis 10 Stile aus 100STYLE einzeln, zusammen etwa 100 bis 200 MB.
- **Vorher fragen:** ganzes 100STYLE (1,47 GB), ganzes CMU-Archiv (rund 1 GB).
- Eine Datei `LIZENZEN` führen mit Quelle, Lizenz und Änderung je Clip. Nennung ist Pflicht bei ACCAD, 100STYLE, Fukuchi, Schreiber und Lencioni und erbeten bei CMU.
- CMU-Clips nicht einzeln als Bewegungspaket verkaufen. In einem verkauften Spiel sind sie erlaubt.

---

## 5. Aufbau von `daten/gang.json`

| Bereich | Inhalt |
|---|---|
| `gangarten` | 12 Arten: `gehen_langsam`, `gehen_normal`, `gehen_schnell`, `gehen_normal_aeltere`, `gehen_kinder`, `zehengang`, `stufe_auf`, `stufe_ab`, `joggen`, `laufen`, `schnell_laufen`, `sprint` |
| je Kurve | 20 `werte` bei 0, 5, …, 95 %, dazu `quelle`, `geschaetzt`, meist Streuung und Tempo der Messung |
| `gehen_nach_tempo` | Sechs Stufen von 0,48 bis 1,89 m/s vom Laufband, zum stufenlosen Mischen |
| `geschlecht_gehen_normal` | Mittlere Hübe für Frauen und Männer |
| `formeln` | Schrittmaße nach Tempo und Beinlänge |

**Bekannte Schwächen**

- Alle 15 Kurven des Sprints sind geschätzt, ebenso die Beckenneigung beim Joggen, Laufen und schnellen Laufen.
- Oberkörper beim Laufen: wenige Aufnahmen. Die Kurven für 2,5 und 4,5 m/s stammen aus Läufen um 2,9 und 4,0 m/s.
- Die Vorneigung des Brustkorbs beim Laufen (7 bis 24°) ist wahrscheinlich zu groß, vor allem bei `schnell_laufen` mit nur 4 Zyklen. Als Startwert besser 6 bis 10° nehmen (Schätzung).
- `stufe_auf` und `stufe_ab` schließen nicht zur Schleife (`periodisch: false`).
- Beim Gehen kommen Beine und Oberkörper aus zwei Studien mit leicht verschiedenem Tempo.

---

## Quellen

**Messdaten**

- Fukuchi 2018, Gehen: https://doi.org/10.7717/peerj.4640, Daten https://doi.org/10.6084/m9.figshare.5722711
- Fukuchi 2017, Laufen: https://doi.org/10.7717/peerj.3298, Daten https://doi.org/10.6084/m9.figshare.4543435
- Schreiber und Moissenet 2019: https://doi.org/10.1038/s41597-019-0124-4, Daten https://doi.org/10.6084/m9.figshare.7734767
- Lencioni 2019: https://doi.org/10.1038/s41597-019-0323-z, Daten https://doi.org/10.6084/m9.figshare.c.4494755
- CMU: http://mocap.cs.cmu.edu, gelesen unter http://web.archive.org/web/20261207122856/http://mocap.cs.cmu.edu/faqs.php; BVH https://github.com/una-dinosauria/cmu-mocap
- ACCAD: https://accad.osu.edu/research/motion-lab/mocap-system-and-data
- 100STYLE: https://www.ianxmason.com/100style/ und https://zenodo.org/records/8127870
- Quaternius: https://quaternius.com
- Mesh2Motion: https://github.com/Mesh2Motion/mesh2motion-app
- Gebärden: https://huggingface.co/datasets/StudioGaltMocap/sign-language-mocap-archive
- Parkour: https://huggingface.co/datasets/YaojieShen/hhtools_parkour_mocap
- BONES-SEED, Lizenz: https://bones.studio/info/seed-license
- LaFAN1: https://github.com/ubisoft/ubisoft-laforge-animation-dataset; Umrechnung https://huggingface.co/datasets/lvhaidong/LAFAN1_Retargeting_Dataset

**Gehen und Laufen**

- Kram 1997: https://pubmed.ncbi.nlm.nih.gov/9076966/
- Segers 2013: https://doi.org/10.1242/jeb.087015
- Dorn 2012: https://doi.org/10.1242/jeb.064527
- Miyashiro 2019: https://doi.org/10.3389/fspor.2019.00037
- Hasegawa 2007: https://pubmed.ncbi.nlm.nih.gov/17685722/
- Orendurff 2004: https://pubmed.ncbi.nlm.nih.gov/15685471/
- Gard 2004: https://pubmed.ncbi.nlm.nih.gov/15063043/
- Collins 2009, Arme: https://doi.org/10.1098/rspb.2009.0664
- Collins und Kuo 2013: https://doi.org/10.1371/journal.pone.0073597
- Schwartz 2008: https://doi.org/10.1016/j.jbiomech.2008.03.015
- Bovi 2011: https://doi.org/10.1016/j.gaitpost.2010.08.009
- Bruening 2015: https://doi.org/10.1016/j.gaitpost.2014.12.011
- Troje 2002: https://pubmed.ncbi.nlm.nih.gov/12678652/
- Michalak 2009: https://doi.org/10.1097/PSY.0b013e3181a2515c
- Roether 2009: https://doi.org/10.1167/9.6.15
- IMU-Studie zu Stimmung 2025 (Auszug): https://link.springer.com/article/10.1007/s00221-025-07048-1 oder https://www.mdpi.com/1424-8220/25/19/6222; welche der beiden die Zahl nennt, ist nicht geprüft
- Birrell und Haslam 2009: https://doi.org/10.1080/00140130903003115
- Silder 2013: https://doi.org/10.1016/j.jbiomech.2013.06.020
- Losgehen: https://pmc.ncbi.nlm.nih.gov/articles/PMC3559329/ (Auszug), Übersicht https://pmc.ncbi.nlm.nih.gov/articles/PMC5696609/
- Jaeger 1992: https://pubmed.ncbi.nlm.nih.gov/1400524/
- Hase und Stein 1999: https://pubmed.ncbi.nlm.nih.gov/10368408/
- Taylor 2005: https://pubmed.ncbi.nlm.nih.gov/16129503/
- Glaister 2007: https://pubmed.ncbi.nlm.nih.gov/16730441/
- Patla 1999: https://pubmed.ncbi.nlm.nih.gov/10638436/

**Gleichgewicht, Handlungen, Gesten**

- Hof 2005: https://pubmed.ncbi.nlm.nih.gov/15519333/
- Duarte und Zatsiorsky 1999: https://pubmed.ncbi.nlm.nih.gov/9924098/
- Schwanken im Stand (Auszug): https://pmc.ncbi.nlm.nih.gov/articles/PMC8213484/
- Schenkman 1990: https://pubmed.ncbi.nlm.nih.gov/2217543/
- Kerr 1997: https://pubmed.ncbi.nlm.nih.gov/11415728/
- Aufstehen jung und älter (Auszug): https://doi.org/10.1186/s40945-020-00078-8
- Hsiao und Robinovitch 1998: https://pubmed.ncbi.nlm.nih.gov/9596532/
- Sturzdauer (Auszug): https://doi.org/10.3389/fneur.2018.00986
- Flash und Hogan 1985: https://doi.org/10.1523/JNEUROSCI.05-07-01688.1985
- Jeannerod 1984: https://pubmed.ncbi.nlm.nih.gov/15151851/
- Smeets und Brenner (Auszug): https://personal.fbw.vu.nl/~jsmeets/2009/Grasping_Occam-2009.pdf
- Santello 1998: https://doi.org/10.1523/JNEUROSCI.18-23-10105.1998
- Feix 2014: https://doi.org/10.1109/TOH.2014.2326871
- Feix 2016 (Auszug): https://doi.org/10.1109/THMS.2015.2470657
- Shattuck-Hufnagel 2018: https://pmc.ncbi.nlm.nih.gov/articles/PMC6137092/
- Ter Bekke 2024 (Auszug): https://pure.mpg.de
- Anastasopoulos 2009: https://doi.org/10.1007/s00221-008-1627-y
- Stahl 1999: https://pubmed.ncbi.nlm.nih.gov/10333006/

**Technik**

- Holden 2020: https://www.theorangeduck.com/media/uploads/other_stuff/Learned_Motion_Matching.pdf
- Beispielcode: https://github.com/orangeduck/Motion-Matching
- Bollo, Inertialization: https://gdcvault.com/play/1025165
- Clavet, Motion Matching, GDC 2016: Inhalt nicht geöffnet, nicht geprüft
- DeepMimic: https://arxiv.org/abs/1804.02717, AMP: https://arxiv.org/abs/2104.02180, MDM: https://arxiv.org/abs/2209.14916 (jeweils nur Zusammenfassung gelesen)
- Zusatzmodul für Godot: https://github.com/GuilhermeGSousa/godot-motion-matching
- Godot, Knochenketten: https://godotengine.org/article/inverse-kinematics-returns-to-godot-4-6/ und https://docs.godotengine.org/en/latest/classes/class_ikmodifier3d.html
- Kimodo: https://github.com/nv-tlabs/kimodo
