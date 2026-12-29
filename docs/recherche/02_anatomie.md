# Körper: Maße, Massen, Gelenke, Muskeln und Haut

Stand: 27.12.2026. Keine Rechtsberatung.

**So ist geprüft worden:** Zahlen ohne Zusatz standen in einer Quelle, die wir geöffnet haben. Weitere Kennzeichen:

- **Zusammenfassung:** Vom Fachartikel haben wir nur die Zusammenfassung gelesen.
- **Zweitquelle:** Die Zahl steht in einer Tabelle, die ein anderes Werk wiedergibt.
- **berechnet:** Selbst aus geprüften Daten gerechnet.
- **Startwert:** Von uns gesetzt, keine Messung. Muss am Bild abgestimmt werden.
- **nicht geprüft:** In keiner geöffneten Quelle bestätigt.

Alle Werte zum Einlesen stehen in [daten/koerper.json](daten/koerper.json). Dort trägt jeder Block die Felder `quelle` und `pruefung`. Die Schreibweise 415,7 ± 19,2 bedeutet Mittelwert ± Standardabweichung (etwa zwei Drittel der Gruppe liegen in diesem Bereich). M = Männer, F = Frauen.

## Das Wichtigste zuerst

1. **Körpermaße:** Der Datensatz ANSUR II (6.068 Personen, 93 Maße) ist zur unbegrenzten Veröffentlichung freigegeben. Daraus haben wir Formeln berechnet, die aus Größe und Gewicht alle Maße liefern.
2. **Körper zufällig bauen, aber stimmig:** Länge und Umfang sind fast unabhängig. Die Größe bestimmt die Knochen, das Gewicht die Umfänge. Eine Tabelle der Zusammenhänge liegt bei.
3. **Schwerpunkt:** Die Tabelle von de Leva reicht aus. Der Rumpf trägt rund 43 % der Masse, ein Bein rund 20 %.
4. **Gelenke bewegen sich nicht allein:** Schulterblatt, Unterarm, Wirbelsäule und Finger brauchen feste Kopplungen. Ohne sie sehen auch richtige Winkel falsch aus.
5. **Verformung:** glTF kennt nur die einfache Knochenverformung. Die Lösung sind Drehknochen, Hilfsknochen und Korrekturformen, die wir beim Export fest einrechnen.
6. **Haut:** Rotes Licht streut etwa 1,8 mm weit, grünes 1,0 mm, blaues 0,65 mm. In Godot gehört der Wert `specular` auf etwa 0,42.

## 1. Körperproportionen

### 1.1 Anteile an der Körpergröße

Klassische Tabelle nach Drillis & Contini. Penn State weist darauf hin, dass die Herkunft der Zahlen nie sauber belegt wurde. Sie eignet sich als Startskelett, nicht als Wahrheit.

| Höhe über dem Boden | Anteil | | Länge oder Breite | Anteil |
|---|---|---|---|---|
| Schulter | 0,818 | | Oberarm | 0,186 |
| Ellbogen | 0,630 | | Unterarm | 0,146 |
| Hüfte | 0,530 | | Hand | 0,108 |
| Handgelenk | 0,485 | | Oberschenkel (abgeleitet) | 0,245 |
| Fingerspitze | 0,377 | | Unterschenkel (abgeleitet) | 0,246 |
| Knie | 0,285 | | Schulterbreite | 0,259 |
| Knöchel | 0,039 | | Hüftbreite | 0,191 |

Nicht geprüft: Fußlänge 0,152, Fußbreite 0,055, Kinnhöhe 0,870, Augenhöhe 0,936.

### 1.2 Gemessene Maße: ANSUR II

US-Armee, Erhebung 2012, 4.082 Männer und 1.986 Frauen von 17 bis 58 Jahren. Die Werte sind aus den Rohdaten berechnet, in Millimetern.

| Maß | Männer | Frauen |
|---|---|---|
| Körpergröße | 1756,2 ± 68,6 | 1628,5 ± 64,2 |
| Gewicht (kg) | 85,5 ± 14,2 | 67,8 ± 11,0 |
| Sitzhöhe | 918,3 ± 35,7 | 856,6 ± 33,1 |
| Schritthöhe | 845,9 | 782,3 |
| Knöcherne Schulterbreite | 415,7 ± 19,2 | 365,3 ± 18,3 |
| Schulterbreite über den Muskeln | 510,4 ± 32,5 | 450,3 ± 28,7 |
| Hüftbreite | 345,7 ± 24,2 | 353,8 ± 26,7 |
| Brustumfang | 1058,7 ± 87,4 | 946,9 ± 82,7 |
| Taillenumfang (am Nabel) | 940,6 ± 111,7 | 860,9 ± 99,9 |
| Hüftumfang | 1019,5 ± 76,7 | 1021,2 ± 75,9 |
| Halsumfang | 397,6 ± 25,8 | 329,8 ± 19,2 |
| Oberarmumfang, gebeugt | 358,1 ± 34,6 | 305,6 ± 30,8 |
| Oberschenkelumfang | 625,1 | 616,1 |
| Wadenumfang | 392,3 | 373,3 |
| Oberarmlänge | 335,2 ± 17,5 | 311,2 ± 17,2 |
| Unterarmlänge | 267,9 ± 15,4 | 241,3 ± 15,2 |
| Handlänge | 193,3 ± 9,9 | 181,1 ± 10,1 |
| Handbreite | 88,3 | 78,2 |
| Fußlänge | 271,2 ± 13,1 | 246,3 ± 12,4 |
| Fußbreite | 101,9 | 92,7 |
| Kopflänge | 199,5 ± 7,0 | 189,8 ± 7,4 |
| Kopfbreite | 154,3 ± 5,5 | 147,8 ± 5,2 |
| Kopfumfang | 574,4 ± 16,0 | 561,1 ± 19,4 |
| Spannweite der Arme | 1814,2 ± 84,6 | 1660,3 ± 83,0 |

**Freigabe:** Ein Armee-Memo vom 14.04.2017 gibt die Datenbank zur unbegrenzten Veröffentlichung frei. Werke der US-Regierung sind in den USA nach 17 U.S.C. § 105 nicht urheberrechtlich geschützt. Ein ausdrücklicher Lizenztext steht auf der Downloadseite nicht. Dass der Datensatz damit gemeinfrei ist, ist unsere Schlussfolgerung. Die 3D-Scans sind nicht öffentlich.

**Grenze:** Soldatinnen und Soldaten sind jünger und trainierter als die Bevölkerung. Alte, sehr dicke und sehr kleine Menschen fehlen.

### 1.3 Formeln aus Größe und Gewicht

Berechnet durch Ausgleichsrechnung über die Rohdaten: Maß in mm = c0 + c1 · Größe (m) + c2 · Gewicht (kg), dazu eine zufällige Abweichung mit der angegebenen Streuung.

| Maß | M: c0 / c1 / c2 | Streuung | F: c0 / c1 / c2 | Streuung |
|---|---|---|---|---|
| Sitzhöhe | 216,7 / 393,3 / 0,128 | 22,3 | 215,3 / 394,0 / −0,006 | 21,3 |
| Schritthöhe | −209,6 / 620,0 / −0,390 | 23,4 | −205,3 / 619,9 / −0,324 | 23,4 |
| Schulterbreite, knöchern | 204,6 / 91,7 / 0,586 | 14,5 | 132,0 / 128,3 / 0,361 | 14,7 |
| Brustumfang | 1036,4 / −290,9 / 6,235 | 32,3 | 990,3 / −329,2 / 7,269 | 42,6 |
| Taillenumfang | 1024,9 / −435,8 / 7,962 | 44,0 | 1014,1 / −471,7 / 9,076 | 48,5 |
| Hüftumfang | 808,4 / −140,1 / 5,346 | 26,3 | 846,9 / −178,4 / 6,861 | 29,5 |
| Oberschenkelumfang | 594,7 / −183,6 / 4,125 | 22,6 | 584,0 / −194,2 / 5,142 | 22,8 |
| Halsumfang | 407,8 / −85,1 / 1,629 | 14,9 | 305,8 / −46,9 / 1,480 | 12,2 |
| Oberarmlänge | −14,6 / 195,5 / 0,075 | 10,6 | −18,5 / 194,5 / 0,191 | 10,3 |
| Handlänge | 30,0 / 88,3 / 0,097 | 7,3 | 30,8 / 84,7 / 0,181 | 7,5 |
| Fußlänge | 44,9 / 120,4 / 0,173 | 8,9 | 37,9 / 118,0 / 0,239 | 8,3 |

Die Formeln für alle Maße stehen in der JSON-Datei. Beispiel für die Zusammenhänge bei Männern (1 = fest gekoppelt, 0 = unabhängig): Größe zu Schritthöhe 0,86, Größe zu Taillenumfang 0,21, Gewicht zu Taillenumfang 0,89, Größe zu Kopfbreite 0,08. Große Menschen haben also kaum breitere Köpfe.

### 1.4 Kopfhöhen und Wachstum

Eine Quelle von 1912 nennt vier Kopfhöhen bei der Geburt, sechs mit fünf Jahren und siebeneinhalb bei Erwachsenen. Aus ANSUR II abgeleitet ergeben sich etwa 7,4 (M) und 7,3 (F). Acht Kopfhöhen sind ein Zeichenideal, kein Durchschnitt. Zwischenwerte nicht geprüft: etwa 4 bis 4,5 mit einem Jahr, 6 bis 6,5 mit acht, 6,5 bis 7 mit zwölf.

| Alter | Größe Jungen (cm) | Größe Mädchen (cm) | Sitzhöhe zu Größe |
|---|---|---|---|
| Geburt | 50,0 (liegend) | 49,3 (liegend) | 0,67 (0 bis 3 Monate) |
| 2 Jahre | 86,5 | 85,0 | 0,61 |
| 3 Jahre | 95,3 | 94,2 | 0,58 |
| 5 Jahre | 109,2 | 108,0 | 0,55 |
| 8 Jahre | 128,1 | 127,8 | 0,53 |
| 10 Jahre | 138,8 | 138,2 | 0,53 |
| 12 Jahre | 149,3 | 151,5 | 0,52 |
| 14 Jahre | 164,1 | 160,5 | keine Daten |
| 16 Jahre | 173,6 | 162,6 | keine Daten |
| 20 Jahre | 176,8 | 163,3 | 0,52 / 0,53 (ANSUR II) |

Die Größen sind Mediane der US-Gesundheitsbehörde CDC. Die Sitzhöhen haben wir aus Tabellen der Erhebung von 1975 berechnet (beide Geschlechter zusammen; der Wert gilt für das Jahr, das mit dem genannten Alter endet). Der Kopfumfang wächst von 35,8 cm bei der Geburt auf 49,7 cm mit drei Jahren (Jungen). Danach fehlen nur noch rund 8 cm bis zum Erwachsenen.

### 1.5 Körpergröße in der Welt

19-Jährige im Jahr 2019, in cm, nach NCD-RisC.

| Land | M | F | | Land | M | F |
|---|---|---|---|---|---|---|
| Niederlande | 183,8 | 170,4 | | Ägypten | 174,6 | 160,9 |
| Montenegro | 183,3 | 170,0 | | Japan | 172,1 | 158,5 |
| Deutschland | 180,3 | 166,2 | | Nigeria | 171,6 | 158,1 |
| USA | 176,9 | 163,3 | | Mexiko | 170,3 | 157,9 |
| Brasilien | 175,7 | 162,4 | | Indien | 166,5 | 155,2 |
| China | 175,7 | 163,5 | | Guatemala | 164,4 | 150,9 |
| Südkorea | 175,5 | 163,2 | | Timor-Leste | 160,1 | 152,7 |

Der Datensatz trägt den Vermerk „All Rights Reserved“. Wir nennen nur Einzelwerte und legen ihn nicht bei.

### 1.6 Unterschiede zwischen den Geschlechtern

| Merkmal | Männer | Frauen | Prüfung |
|---|---|---|---|
| Knöcherne Schulter- zu Hüftbreite | 1,21 ± 0,08 | 1,04 ± 0,08 | berechnet |
| Schulterbreite über Muskeln zu Hüftbreite | 1,48 ± 0,07 | 1,28 ± 0,07 | berechnet |
| Taillen- zu Hüftumfang | 0,92 ± 0,06 | 0,84 ± 0,06 | berechnet |
| Q-Winkel (Oberschenkel zu Kniesehne) | 11,2° ± 3,0 | 15,8° ± 4,5 | Zusammenfassung |
| Armwinkel (Unterarm nach außen) | 11,0° ± 4,3 | 15,1° ± 5,0 | Zusammenfassung |
| Schambeinwinkel | 65,9° ± 7,2 | 82,6° ± 7,7 | Zusammenfassung |
| Muskelmasse | 33,0 kg (38 %) | 21,0 kg (31 %) | Zusammenfassung |

Die Bereiche überlappen stark. Bei der Hüftbreite liegen die Frauen trotz 13 cm weniger Größe absolut gleichauf oder etwas darüber. Die Muskelmasse unterscheidet sich am Oberkörper stärker (40 %) als an den Beinen (33 %).

### 1.7 Altern

| Veränderung | Zahl | Prüfung |
|---|---|---|
| Größenverlust seit 30, mit 70 Jahren | etwa 3 cm (M), 5 cm (F) | Zusammenfassung |
| Größenverlust seit 30, mit 80 Jahren | 5 cm (M), 8 cm (F) | Zusammenfassung |
| Rundung der Brustwirbelsäule, F | 27° unter 40, 30° von 40 bis 60, 34° darüber | geprüft |
| Rundung der Brustwirbelsäule, M | 26°, 32°, 32° | geprüft |
| Wechseljahre | Taille +4,6 cm, Hüfte +2,0 cm, Rumpffett mehr, Beinfett weniger | Zusammenfassung |
| Zehn Jahre ab etwa 60 | Unterhautfett −17 %, Gesamtfett +7 % | Zusammenfassung |
| Muskeln | Rückgang deutlich ab etwa 50, vor allem an den Beinen | Zusammenfassung |
| Gesichtsknochen bis zum 7. Lebensjahrzehnt | Augenhöhlen 15 bis 20 % größer, Kieferwinkel 3 bis 7° offener | Zusammenfassung |
| Taillenumfang in ANSUR II, 17 bis 24 gegen 45 bis 58 Jahre | M 889 zu 1006 mm, F 829 zu 920 mm | berechnet |
| Ohrlänge, gleiche Gruppen | M 62,7 zu 67,1 mm, F 58,6 zu 61,5 mm | berechnet |

Die beiden letzten Zeilen vergleichen verschiedene Menschen, nicht dieselben über die Zeit.

### Schluss für unser Programm

- Regler für Größe, Gewicht und Geschlecht steuern die Formeln. Einzelmaße kommen als Abweichung in Standardabweichungen dazu (Bereich −2,5 bis +2,5).
- Der Zufallsknopf benutzt die Tabelle der Zusammenhänge. Unabhängig gewürfelte Maße ergeben unmögliche Körper.
- Das Geschlecht ist ein stufenloser Regler zwischen zwei Mittelwerten. Die Streuung innerhalb jeder Gruppe bleibt erhalten.
- Kinder sind keine verkleinerten Erwachsenen. Kopfanteil und Sitzhöhe folgen der Alterstabelle.
- Alter braucht einen eigenen Regler für Haltung, Fettverteilung und dünnere Beine, nicht nur Falten.

## 2. Massen, Schwerpunkte und Trägheit

Werte nach de Leva 1996. Wir haben sie mit der Originalseite verglichen. Vergleichskörper: M 73,0 kg und 1,741 m, F 61,9 kg und 1,735 m. Arme und Beine gelten **für eine Seite**. Der Schwerpunkt ist der Anteil der Strecke ab dem ersten Messpunkt.

| Abschnitt (von, bis) | Masse % M / F | Schwerpunkt % M / F |
|---|---|---|
| Kopf (Scheitel, Kieferwinkel) | 6,94 / 6,68 | 59,76 / 58,94 |
| Rumpf gesamt (Brustbein oben, Hüftmitte) | 43,46 / 42,57 | 44,86 / 41,51 |
| davon oben (bis Schwertfortsatz) | 15,96 / 15,45 | 29,99 / 20,77 |
| davon Mitte (bis Nabel) | 16,33 / 14,65 | 45,02 / 45,12 |
| davon unten (bis Hüftmitte) | 11,17 / 12,47 | 61,15 / 49,20 |
| Oberarm (Schulter, Ellbogen) | 2,71 / 2,55 | 57,72 / 57,54 |
| Unterarm (Ellbogen, Handgelenk) | 1,62 / 1,38 | 45,74 / 45,59 |
| Hand (Handgelenk, Mittelfingerknöchel) | 0,61 / 0,56 | 79,00 / 74,74 |
| Oberschenkel (Hüfte, Knie) | 14,16 / 14,78 | 40,95 / 36,12 |
| Unterschenkel (Knie, Außenknöchel) | 4,33 / 4,81 | 44,59 / 44,16 |
| Fuß (Ferse, Zehenspitze) | 1,37 / 1,29 | 44,15 / 40,14 |

Kontrolle: Kopf, Rumpf und beide Seiten ergeben 100,0 % (M) und 99,99 % (F).

Trägheitsradien in Prozent der Abschnittslänge:

| Abschnitt | Seitneigung M / F | Beugung M / F | Längsdrehung M / F |
|---|---|---|---|
| Kopf | 36,2 / 33,0 | 37,6 / 35,9 | 31,2 / 31,8 |
| Rumpf gesamt | 37,2 / 35,7 | 34,7 / 33,9 | 19,1 / 17,1 |
| Rumpf oben | 71,6 / 74,6 | 45,4 / 50,2 | 65,9 / 71,8 |
| Rumpf Mitte | 48,2 / 43,3 | 38,3 / 35,4 | 46,8 / 41,5 |
| Rumpf unten | 61,5 / 43,3 | 55,1 / 40,2 | 58,7 / 44,4 |
| Oberarm | 28,5 / 27,8 | 26,9 / 26,0 | 15,8 / 14,8 |
| Unterarm | 27,6 / 26,1 | 26,5 / 25,7 | 12,1 / 9,4 |
| Hand | 62,8 / 53,1 | 51,3 / 45,4 | 40,1 / 33,5 |
| Oberschenkel | 32,9 / 36,9 | 32,9 / 36,4 | 14,9 / 16,2 |
| Unterschenkel | 25,5 / 27,1 | 24,9 / 26,7 | 10,3 / 9,3 |
| Fuß | 25,7 / 29,9 | 24,5 / 27,9 | 12,4 / 13,9 |

Rechenweg:

```
P_i  = von + (bis - von) * schwerpunkt_prozent / 100
S    = Summe(masse_i * P_i) / Summe(masse_i)
I_i  = masse_i * (laenge_i * traegheitsradius_prozent / 100)^2
```

Weitere Messpunkte, zum Beispiel ab dem Halswirbel C7, stehen in der JSON-Datei.

### Schluss für unser Programm

- Der Schwerpunkt wird in jedem Bild aus diesen Abschnitten berechnet. Eine Haltung steht sicher, wenn er über der Fläche zwischen den Füßen liegt.
- Rumpf in drei Teilen rechnen, sonst stimmt der Schwerpunkt beim Bücken nicht.
- Für dicke oder sehr muskulöse Figuren zählt das Volumen des Netzes mehr als die Tabelle. Vorschlag: Prozentwerte nach dem Volumen der Abschnitte verschieben (Startwert).
- Die Trägheitswerte reichen für Schwünge, Stürze und Ragdolls.

## 3. Gelenke

### 3.1 Bewegungsgrenzen Erwachsener

Mittelwerte in Grad. Ein einzelner Wert gilt für beide Geschlechter oder wurde nur an Männern gemessen (Roaas).

| Gelenk | Richtung | M | F | Quelle |
|---|---|---|---|---|
| Hals | Beugen / Strecken | 40 / 61 | 40 / 61 | Zárate-Tejero, sitzend |
| Hals | Seitneigen / Drehen | 45 / 80 | 45 / 80 | Zweitquelle WikEM |
| Lende | Beugen / Strecken | 72 / 29 | 72 / 29 | Troke, jung, Zusammenfassung |
| Lende | Seitneigen / Drehen | 29 / 7 | 29 / 7 | Troke, Zusammenfassung |
| Brustwirbelsäule | Seitneigen / Drehen | 16 / 25 | 16 / 25 | Fujimori, Zusammenfassung |
| Schulter | Heben nach vorn, passiv | 169 | 172 | Soucie/CDC |
| Schulter | Heben nach vorn, aktiv | 162 | 159 | Gill |
| Schulter | Heben zur Seite, aktiv | 152 | 150 | Gill |
| Schulter | Außendrehen, aktiv | 57 | 61 | Gill |
| Schulter | nach hinten / quer vor den Körper | 50 / 50 | 50 / 50 | Zweitquelle WikEM |
| Schulter | Innen- / Außendrehen, Arm abgespreizt | 90 / 90 | 90 / 90 | Zweitquelle WikEM |
| Ellbogen | Beugen / Überstrecken | 145 / 1 | 150 / 5 | Soucie/CDC |
| Unterarm | Pronation / Supination | 77 / 85 | 82 / 91 | Soucie/CDC |
| Handgelenk | Beugen / Strecken | 60 / 60 | 60 / 60 | Zweitquelle WikEM |
| Handgelenk | zum Daumen / zum kleinen Finger | 20 / 30 | 20 / 30 | Zweitquelle WikEM |
| Hüfte | Beugen / Strecken | 130 / 17 | 134 / 18 | Soucie/CDC |
| Hüfte | Abspreizen / Heranziehen | 39 / 31 | | Roaas |
| Hüfte | Innen- / Außendrehen | 33 / 34 | | Roaas |
| Knie | Beugen / Überstrecken | 138 / 1 | 142 / 2 | Soucie/CDC |
| Sprunggelenk | Fuß heben / senken | 13 / 55 | 14 / 62 | Soucie/CDC |
| Fuß | Innen- / Außenkante heben | 28 / 28 | | Roaas |
| Großzehe | Strecken / Beugen | 70 / 45 | 70 / 45 | nicht geprüft |

Die Quellen messen verschieden. Beim Hüftstrecken nennt Roaas 9°, Boone & Azen 12° und die alte AAOS-Tabelle 28°. Im Alltag genügen am Handgelenk meist 40° Beugen und 40° Strecken.

### 3.2 Alter

| Bewegung | 2–8 J. M / F | 20–44 J. M / F | 45–69 J. M / F |
|---|---|---|---|
| Hüfte strecken | 28 / 26 | 17 / 18 | 14 / 17 |
| Hüfte beugen | 131 / 141 | 130 / 134 | 127 / 131 |
| Knie beugen | 148 / 153 | 138 / 142 | 133 / 138 |
| Fuß heben | 23 / 25 | 13 / 14 | 12 / 12 |
| Fuß senken | 56 / 67 | 55 / 62 | 49 / 57 |
| Schulter heben | 178 / 179 | 169 / 172 | 164 / 168 |

Im hohen Alter fällt mehr weg: Schulter aktiv nach vorn mit 80 bis 84 Jahren 140° (M) und 134° (F). Der Hals verliert je Jahrzehnt etwa 2° beim Beugen und 3° beim Strecken. Die Lende beugt statt 72° nur noch 40° und streckt statt 29° nur noch 6°.

### 3.3 Finger

Aktive Bewegung in Grad, 195 Personen aus Indien.

| Finger | Grundgelenk Beugen / Strecken | Mittelgelenk Beugen | Endgelenk Beugen |
|---|---|---|---|
| Zeigefinger | 86 / 26 | 97 | 82 |
| Mittelfinger | 87 / 25 | 96 | 85 |
| Ringfinger | 84 / 22 | 96 | 82 |
| Kleiner Finger | 85 / 26 | 92 | 85 |

Daumen (Übersichtsarbeit): Sattelgelenk 49, Grundgelenk 61, Endgelenk 81.

**Kopplung:** Das Endgelenk folgt dem Mittelgelenk mit dem Faktor 0,77 (Zeigefinger), 0,75 (Mittel- und Ringfinger) und 0,57 (kleiner Finger). Eine Faust dauert 0,5 bis 1,0 Sekunden (Zusammenfassung).

**Greifen eines Zylinders** (Endgelenk / Mittelgelenk / Grundgelenk):

| Durchmesser | Zeigefinger | Mittelfinger | Ringfinger | Kleiner Finger |
|---|---|---|---|---|
| 10 mm | 48 / 106 / 66 | 65 / 105 / 76 | 57 / 111 / 77 | 66 / 93 / 64 |
| 60 mm | 35 / 48 / 40 | 35 / 48 / 46 | 27 / 49 / 39 | 30 / 33 / 35 |
| 120 mm | 19 / 24 / 32 | 20 / 26 / 23 | 16 / 25 / 15 | 12 / 15 / 13 |

### 3.4 Gelenke, die sich gemeinsam bewegen

**Schulter.** Beim Armheben übernimmt das Schulterblatt 28,5 % (nach vorn) bis 30,2 % (zur Seite) des Winkels. Eine andere Messung fand ein Verhältnis von 3,4 zu 1. Die bekannte Regel 2 zu 1 haben wir im Original nicht geprüft. Das Schlüsselbein dreht sich dabei um rund 31° nach hinten, das Schulterblatt kippt um rund 19°. (alles Zusammenfassungen)

**Unterarm.** Beim Drehen der Hand wandert die Speiche um die Elle. Am Ellbogen dreht sich die Haut kaum, am Handgelenk voll. Eine Messung der Verteilung haben wir nicht gefunden. Startwert: linear von 0 % am Ellbogen bis 100 % am Handgelenk.

**Knie.** Beim Strecken dreht sich der Unterschenkel nach außen, vor allem auf den letzten 20°. Modelle rechnen mit bis zu 15° über 90° Beugung (Zusammenfassung). Startwert: 8°.

**Vorbeugen.** Bei 111° Vorbeugen kommen 41,6° aus der Lende und 69,4° aus der Hüfte. Zuerst arbeitet die Lende: Verhältnis Lende zu Hüfte 1,9 (0 bis 30°), 0,9 (30 bis 60°), 0,4 (60 bis 90°). (Zusammenfassung)

**Wirbelsäule.** Anteile für drei Rumpfknochen, aus den Messungen je Wirbel berechnet:

| Bewegung | Lende | Brust unten (T7 bis L1) | Brust oben (T1 bis T7) | Prüfung |
|---|---|---|---|---|
| Drehen | 0,22 | 0,43 | 0,35 | berechnet |
| Seitneigen | 0,65 | 0,21 | 0,14 | berechnet |
| Beugen | 0,75 | 0,15 | 0,10 | Startwert |

Der Mensch dreht sich also vor allem im Brustkorb und beugt sich in der Lende. Beim Kopfdrehen leisten allein die beiden obersten Halswirbel rund 36° je Seite. Werte je Wirbel stehen in der JSON-Datei.

### 3.5 Was davon im Programm steckt

| Regel | Wert | Quelle |
|---|---|---|
| Schulterhöhe | Oberkante auf 0,820 der Körperhöhe (M und F), Handgelenk 0,483 / 0,488, Hüfte 0,513 / 0,519 | ANSUR II, 4082 Männer und 1986 Frauen, selbst ausgewertet |
| Schlüsselbein beim Armheben | 0,109° nach oben je Grad, dazu nach hinten beim Heben zur Seite und nach vorn beim Heben nach vorn | Robert-Lachaine u. a. 2013, dazu eigene Auswertung der Aufnahmen |
| Schulterblatt beim Armheben | 0,337° Drehung je Grad | Robert-Lachaine u. a. 2013 |
| Ellbogen und Knie | Scharniere. Was eine Aufnahme daneben zeigt, wird als Drehung des Oberarms oder Oberschenkels gelesen | Tabelle 3.1 |
| Kniescheibe | schaut etwa 7° weiter nach innen als der Fuß | Startwert |
| Rumpf | Drehen vor allem im Brustkorb, Lende höchstens 7° | Tabellen 3.1 und 3.4 |
| Stand | Schwerpunkt 4 bis 6 cm vor den Knöcheln, Standbein fast gestreckt | [Di Giulio und Baltzopoulos 2019](https://doi.org/10.3389/fphys.2019.00625): 47 bis 58 mm |
| Standbein | Wer das Gewicht auf einem Bein hat, steht auf dem gestreckten. Das Becken ist dort bis 22 mm höher | eigene Auswertung der besten Aufnahmen |
| Erster Schritt | kürzer als die folgenden, das Becken sinkt höchstens 40 mm unter die Höhe im Stand | eigene Auswertung der Aufnahmen |
| Schwerpunkt | Anteile der Körperteile: Rumpf 43,5 %, Kopf 6,9 %, je Oberschenkel 14,2 % und so weiter | de Leva 1996 |
| Winken | Der Unterarm schwingt, der Rumpf hält still | Tabelle 3.6 |
| Arm und Hand beim Gehen | Der Ellbogen öffnet und schließt sich, die Hand hängt locker nach, die Finger bleiben halb geschlossen | Tabelle 3.7 |
| Rumpf beim Laufen | Der ganze Rücken neigt sich, die Lende macht kein Hohlkreuz | Tabelle 3.8 |

`pipeline/joint_check.py` misst alle Bewegungen an diesen Grenzen. Die Tests `hinges`, `shoulder_rhythm`, `standing_like_people`, `wave_body_still`, `waving_hand`, `walking_arms` und `running_back` halten sie fest.

### 3.6 Winken

Zum Winken gibt es kaum Messungen an Menschen. Die besten Zahlen kommen aus einer Aufnahme, die wir selbst ausgewertet haben (CMU 141_16, jemand grüßt im Vorbeigehen).

| Größe | Wert | Quelle |
|---|---|---|
| Unterarm zur Seite | 40° von Ende zu Ende | eigene Auswertung |
| Oberarm auf und ab | 10° | eigene Auswertung |
| Brustkorb und Becken | je 2° oder weniger, obwohl die Person dabei geht | eigene Auswertung |
| Tempo | 1,5 bis 3 Schläge je Sekunde | [Panteris u. a. 2020](https://arxiv.org/abs/2003.02348), 15 Vorführungen für einen Roboter |
| Masse von Unterarm und Hand | rund 2,2 % des Körpers | de Leva 1996 |
| Verschiebung des Schwerpunkts je Schlag | rund 1 mm | berechnet |

**Folge:** Beim Heben des Arms lehnt sich der Körper einmal um 1 bis 2° dagegen und hält dann still. Vorher schwang der Rumpf bei jedem Schlag um mehrere Grad mit, der Kopf um 15°. Das war falsch. Jetzt schwingt der Unterarm um 38 bis 40° und der Oberarm um 8 bis 9°, also wie in der Aufnahme. Brustkorb und Becken bewegen sich dabei um weniger als 1°, denn hier steht die Person.

**Warum die Hand trotzdem starr wirkte:** Zwei Prüfer nannten sie ein Paddel. Für Handgelenk und Finger beim Winken fanden wir keine veröffentlichten Messungen. Deshalb haben wir weitere Aufnahmen ausgewertet: vier Personen, die winken (CMU 141_16, 143_25, 111_37, 113_27), und 18 Stellen aus den Reden (BEAT), an denen ein erhobener Unterarm mindestens zweieinhalbmal hin und her schwingt. Bei CMU sind Handgelenk und Finger nicht einzeln erfasst, bei BEAT winkt niemand. Die Finger beim Winken sind also übertragen, nicht direkt gemessen.

| Größe, Spanne von Ende zu Ende | Aufnahmen | vorher | jetzt |
|---|---|---|---|
| Drehung der Handfläche nach innen und außen | 34 bis 99°, viermal CMU | 45°, kaum Bezug zum Schwung (r = −0,4) | 24 und 37° |
| Wohin die Handfläche schaut, wenn der Unterarm nach außen schwingt | nach innen (r = −0,7 bis −0,8 bei drei von vier) | eher nach außen | nach innen (r = −0,8 und −0,9) |
| Handgelenk vor und zurück | meist 7 bis 27°, BEAT | 4° | 9° |
| Handgelenk zur Seite | meist 3 bis 17°, BEAT; 22° bei Rocketbox | 21° | 22 bis 25° |
| Grundgelenke der Finger | meist 2 bis 18°, BEAT | 6°, alle gleich | 8 bis 12°, jeder Finger etwas anders |
| Nachbarfinger bewegen sich gemeinsam | r = 0,97 zwischen Mittel- und Ringfinger, 0,9 zwischen Zeige- und Mittelfinger (Median) | immer gleich | Zeigefinger am eigenständigsten |
| Schlüsselbein | 0,5 bis 2,6°, BEAT | 0,2° | 1,6° |
| Handgelenk, wenn der sinkende Unterarm waagerecht steht | −16 bis +5°, neun sinkende Arme bei Rocketbox | +10°, die Hand hing herab | −8° |
| Oberarm auf und ab | 4 bis 14°, CMU | 5° | 8 bis 9° |
| Richtung des waagerechten Unterarms beim Senken, von vorn gemessen | Median 34°, bei vier von dreizehn Armen unter 10° | 21 und 28°, fast der gleiche Weg wie hinauf | 8 bis 10°, ein anderer Weg als hinauf (15 und 23°) |

**Folge:** Auf dem Weg nach außen dreht sich die Handfläche zur Mitte und die Hand ist offen, auf dem Weg nach innen dreht sie sich nach außen und die Finger geben nach. Die Finger folgen der Hand um etwa eine Zehntelsekunde, zum Ende hin werden sie etwas müder, die Schläge kleiner und langsamer. Beim Heben geht das Gewicht einmal um rund 4 cm auf das andere Bein, der Kopf nickt einmal und der hängende Arm pendelt kurz mit. Der Brustkorb bewegt sich weiter um weniger als 1°. Die beiden Aufnahmen winken verschieden: eine mehr aus dem Arm, die andere schneller, tiefer und mehr aus dem Unterarm. Der Test `waving_hand` hält das fest.

### 3.7 Arm und Hand beim Gehen

| Größe | Wert | Quelle |
|---|---|---|
| Schulter nach vorn / nach hinten | 16,7 ± 6,3° / 7,7 ± 4,2° bei 1,27 m/s | [Kahn u. a. 2019](https://doi.org/10.1186/s12984-019-0637-2), 36 Personen |
| Ellbogen, Spanne je Doppelschritt | 28,1 ± 9,1° | Kahn u. a. 2019 |
| | 29,7 ± 10,2° | [Kang u. a. 2023](https://doi.org/10.5397/cise.2023.00101) |
| | 14,3 ± 6,7° bei 1,17 m/s | [Kim u. a. 2025](https://doi.org/10.3390/app15126593) |
| Unterarm | 17,4 ± 13,7° einwärts gedreht, Spanne 12,9° | Kahn u. a. 2019 |
| Handgelenk | 5,6 ± 6,4° gestreckt, Spanne 8,5 ± 3,2° | Kahn u. a. 2019 |
| Finger in Ruhe, Grundgelenke | 22 bis 32° | [Lee und Jung 2010](https://doi.org/10.5143/JESK.2010.29.5.727), 40 Personen |
| Finger in Ruhe, Mittelgelenke | 25 bis 36°, zum kleinen Finger hin mehr | Lee und Jung 2010 |
| Finger in Ruhe, Endgelenke | 8 bis 12° | Lee und Jung 2010 |

**Vorbehalt:** Die Finger wurden in drei Haltungen des Unterarms gemessen. Ob der Arm dabei hing, geht aus der Arbeit nicht sicher hervor. Der kurze Verzug der Hand (0,055 s) ist ein Startwert.

**Tempo:** Der Unterarm schwingt langsam viel weniger als schnell, bei 0,7 / 1,3 / 1,8 m/s um rund 22 / 53 / 87° (Mainka u. a. 2023, siehe `05_echte_bewegung.md`). Im Programm waren es 41 / 63 / 80°. Ein Versuch mit 28 / 55 / 83° lag näher daran, gefiel zwei Prüfern im Film aber etwas weniger. Jetzt sind es 34 / 58 / 80°, gemessen an zwölf Personen.

**Folge:** Vorher öffnete sich die Hand hinter dem Körper ganz und stand flach da. Die Ellbogen bewegten sich um nur 6 bis 18°, das Handgelenk fast gar nicht.

### 3.8 Rumpf beim Laufen

| Größe | Wert | Quelle |
|---|---|---|
| Neigung des Rumpfs nach vorn | 7,3 ± 3,6° bei 3,4 m/s, frei gewählt | [Teng und Powers 2014](https://pubmed.ncbi.nlm.nih.gov/25155651/), 24 Personen, Zusammenfassung |
| Dieselbe Neigung, absichtlich aufgerichtet | 4,0 ± 3,9° | Teng und Powers 2014, Zusammenfassung |
| Unterschied zwischen Läufern | rund 20° | [Folland u. a. 2017](https://doi.org/10.1249/MSS.0000000000001245), 97 Personen |
| Hohlkreuz | im Stehen am größten, beim Laufen kleiner, beim Gehen am kleinsten | [Levine u. a. 2007](https://pmc.ncbi.nlm.nih.gov/articles/PMC1896074), 20 Frauen |
| Ellbogen | im Mittel 92° | [Yegian u. a. 2019](https://doi.org/10.1242/jeb.197228), 8 Personen |

**Nicht gefunden:** gemessene Winkel zwischen Brustkorb und Becken beim Laufen.

**Folge:** In allen sechs Laufaufnahmen lag die Neigung nur in der Lende (13 bis 18°), der Brustkorb stand mit 3 bis 7° fast senkrecht darüber. Das sah nach herausgestreckter Brust aus. Jetzt neigt sich der ganze Rücken gleichmäßig. Die Gesamtneigung und der Blick bleiben, wie sie waren.

### 3.9 Stehen: jeder auf seine Art

| Größe | Wert | Quelle |
|---|---|---|
| Abstand der Fersen | 17 cm, 14° zwischen den Füßen, von Mensch zu Mensch sehr verschieden | [McIlroy und Maki 1997](https://doi.org/10.1016/s0268-0033(96)00040-x), 262 Personen, Zusammenfassung |
| | 17,7 ± 4,7 cm, von 10 bis 28 cm, bei Großen mehr | [Schmidle u. a. 2022](https://doi.org/10.1007/s00415-022-11144-5), 24 ältere Personen |
| Bleibt die Fußstellung gleich? | ja, über drei Tage (Übereinstimmung 0,84) | [Daffin u. a. 2024](https://doi.org/10.1016/j.msksp.2023.102896), 150 Personen, Zusammenfassung |
| Last auf den Beinen, frei stehend | Frauen im Mittel 66 zu 34, Männer 58 zu 42; meist fast gleich oder rund 90 zu 10, keine Seite bevorzugt | [Prado-Rico und Duarte 2019](https://doi.org/10.1123/mc.2018-0081), 41 Personen |
| Bleibende Verlagerung zur Seite | alle 199 ± 148 s | [Duarte und Zatsiorsky 1999](https://doi.org/10.1123/mcj.3.1.12), 10 Personen |
| Kurzes Hin und Her | alle 49 ± 16 s | Duarte und Zatsiorsky 1999 |
| Ältere | viermal seltener große Verlagerungen | [Prado u. a. 2011](https://doi.org/10.1016/j.gaitpost.2010.10.003), 38 Personen, Zusammenfassung |
| Schiefstand des Beckens | 3,5 ± 1,7° | [Davidson u. a. 2025](https://doi.org/10.1177/00187208241249423), 21 Personen, Zusammenfassung |
| Ellbogen am hängenden Arm | 15,5° (Mitte der Hälfte: 13 bis 18°) | [Yoshida u. a. 2022](https://doi.org/10.1186/s13018-022-03113-5), 158 Arme, Handflächen am Schenkel |
| Arm vom Körper weg | 4,5° | Yoshida u. a. 2022 |

**Nicht gefunden:** Drehung jedes einzelnen Fußes, Unterschied zwischen links und rechts, wie oft ein Fuß vorn steht, Beugung des freien Knies. Dafür stehen im Programm Startwerte nach Augenmaß.

**Folge:** Vorher standen alle fast gleich, denn es gibt nur wenige Aufnahmen, und die eigene Abweichung betrug nur wenige Zentimeter. Jetzt hat jede Person ihre Fußstellung, ihr tragendes Bein, ihre Haltung von Becken, Rücken und Kopf und ihre Armhaltung. Sie sind in jeder Szene gleich, auch beim Reden. Bei 40 Zufallspersonen stehen die Füße 19 ± 5 cm auseinander und einer bis zu 17 cm vor dem anderen. Das Gewicht wechselt seltener als früher, aber öfter als gemessen: In einer Szene von zehn Sekunden sähe man sonst nichts.

Beim Nachmessen fielen Fehler auf, die behoben sind: In drei Redeaufnahmen stand oder lag ein Fuß auf der Kante, weil der Sensor verrutscht war. Beim Losgehen und Anhalten drehte sich der Fuß erst nach dem Aufsetzen und rutschte dabei bis zu 3,6 cm, jetzt höchstens 1,5 cm. Beim Wechsel vom Anhalten ins Reden wurde ein Fuß manchmal über den Boden gezogen (bis zu 9 cm), jetzt macht er einen kleinen Schritt. Später kam ein vierter dazu, den keine Prüfung genannt hatte: Von 271 kleinen Schritten beim Reden und Warten schleiften 116 über den Boden. Jetzt hebt jeder Fuß dabei ein bis drei Zentimeter ab (Startwert nach Augenmaß).

Die Ziele der kleinen Schritte waren aus der Aufnahme gerechnet und nicht daraus, wo die Person wirklich steht. Nach einem Winken oder beim Warten standen manche darum minutenlang mit den Knöcheln nur 4 bis 8 cm auseinander, fast auf einer Linie. Jetzt rechnet jeder Schritt von den echten Füßen aus. Bei 16 Personen in drei Szenen (Stehen, Winken, Warten) blieb niemand mehr so stehen, nur im Vorbeigehen kreuzen sich die Füße noch. War der Fuß in der Aufnahme schon in der Luft, hob ihn das Programm noch einmal zusätzlich an, zusammen bis zu 8 cm. Das sah aus wie Marschieren. Jetzt hebt sich der Knöchel bei kleinen Schritten um rund 3 bis 5 cm.

**Warten.** Wer wartet, steht nicht nur. Gemessen an sechs Aufnahmen der CMU-Sammlung (je 11 bis 51 s, die Leute sollten Warten vorspielen):

| Aufnahme | Gewichtswechsel je Minute | Schritte je Minute |
|---|---|---|
| Auf den Bus warten (40_10, 40_11) | 45 und 47 | 43 und 47 |
| Warten (137_28) | 35 | 43 |
| Stehen (111_28, 113_21) | 11 und 26 | 4 und 0 |
| Unsere Standclips bisher | 0 bis 21 | 0 bis 5 |

Gezählt ist ein Wechsel, wenn das Becken um mehr als 18 % der Standbreite zur anderen Seite geht. Das ist strenger als „bleibend" bei Duarte und darum nicht mit den 199 s oben vergleichbar. Vorgespieltes Warten ist lebhafter als echtes. Darum laufen die Aufnahmen etwas langsamer, und dazwischen steht die Person ruhig. Wie oft Menschen an einer Haltestelle wirklich auf die Uhr sehen oder auf und ab gehen, habe ich in keiner Studie gefunden.

**Folge:** `@wait` legt für jede Person eine eigene Reihe aus solchen Stücken an: Uhr, Ausschau, ein Schritt zur Seite, Hände in die Hüfte, ruhiges Stehen. Wie unruhig jemand ist, hängt von Person, Alter und `energy` ab.

Das Auf-und-ab-Gehen der Aufnahmen ist weggelassen. Dort gingen die Leute in einer Studioecke mit gebeugten Knien, und bis zu 7 % der Zeit schwebten beide Sohlen über dem Boden (bis 5 cm). Zwei unabhängige Prüfer nannten das den schlimmsten Fehler. Außerdem hing der Rumpf in den Aufnahmen 40_10 und 40_11 im Mittel 4 bis 6° zur rechten Seite, vermutlich weil die Marker schief saßen. Das ist herausgedreht.

### 3.10 Hände, die gerade nichts tun

| Größe | Wert | Quelle |
|---|---|---|
| Häufigste Handhaltung im Stehen beim Gespräch | hängende Arme, danach Hände vor dem Körper oder am eigenen Körper | [Hládek und Seeber 2025](https://arxiv.org/abs/2512.03636), 8 Personen |
| Eine oder zwei Hände | 56 zu 44 % | [Çatak u. a. 2018](https://doi.org/10.1177/1747021817750110), 52 Personen, sitzend |
| | 47 zu 53 % | [Casasanto und Jasmin 2010](https://doi.org/10.1371/journal.pone.0011805), 4 Politiker |
| Halten nach dem Schlag | bei 39 % der Gesten, im Mittel 1,4 s | [Beattie 2018](https://www.gresham.ac.uk/sites/default/files/2018-04-04_GeoffreyBeattie_SpontaneousGestures-T.pdf), Vortrag, wohl nur rund 30 Gesten |
| Zurücknehmen | bei 68 %, 0,46 s | Beattie 2018 |
| Eigener Stil | Häufigkeit und Größe der Gesten bleiben bei einer Person ähnlich (r = 0,76 und 0,62) | [Chu u. a. 2014](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC3970852/), 122 Personen |

**Nicht gefunden:** was die andere Hand tut, während eine gestikuliert.

**Folge:** Eine Hand bleibt nur oben, wenn sie selbst einen Schlag macht oder die andere Hand, die Hüfte oder den Kopf berührt. Sonst hängt sie. Vorher schwebte sie in 5,5 % der Redezeit halb erhoben, während die andere sprach, jetzt in 1,8 %. Von den Gesten sind 61 % einhändig, vorher waren es 42 %. Manche Personen falten im Stehen die Hände oder stützen eine auf die Hüfte. Wie oft das vorkommt, ist geschätzt.

Zwei Prüfer bemängelten danach noch Hände, die lange seitlich am Handgelenk abgeknickt stehen. Mit dem Schlag darf eine Hand weiter abknicken. Was länger dauert, geht zurück in Richtung Unterarm: Mehr als 25° über 0,7 s kommen noch in 0,4 % der Redezeit vor, vorher in 4,3 %. Außerdem läuft eine ruhende Hand jetzt früher und weicher in die nächste Geste, statt in einer Viertelsekunde hochzuschnellen.

**Gefaltete Hände** kamen früher beide zugleich vor den Bauch, das letzte Stück in 0,15 s mit bis zu 1,6 m/s. Jetzt kommt erst die untere Hand, rund 0,3 s später die obere, jede in etwa 1,2 s und mit höchstens rund 1,1 m/s. Beim Lösen geht eine nach der anderen, und die Arme schwingen kurz aus. Wer winken will, löst nur die Hände, statt erst beide Arme fallen zu lassen. Diese Zeiten sind Startwerte nach den eigenen Aufnahmen, eine Studie dazu habe ich nicht gefunden.

### Schluss für unser Programm

- Grenzen als weiche Schranke bauen: Widerstand ab etwa 85 % des Werts, harte Grenze bei etwa 110 % (Startwert). Mittelwerte sind keine festen Anschläge.
- Passive Werte für Stürze und Ragdolls, aktive Werte für eigene Bewegungen.
- Die Kopplungen gehören fest ins Skelett. Ein Regler „Arm heben“ bewegt automatisch Schlüsselbein und Schulterblatt mit.
- Jede Hand braucht wenige Regler: Faust, Spreizen, Daumen, dazu Griffweite aus der Zylindertabelle.
- Ein Altersregler senkt Schulter, Hals, Lende und Hüftstreckung stärker als Ellbogen und Knie.

## 4. Muskeln, Weichteile und Verformung

### 4.1 Muskeln, die man sieht

Die Auswahl beruht auf allgemeinem Anatomiewissen und ist nicht mit einer Quelle geprüft.

| Bereich | Muskeln | Wann sichtbar |
|---|---|---|
| Hals, Nacken | Kopfwender, Trapezmuskel | Kopf drehen, Schultern heben |
| Schulter | Deltamuskel in drei Teilen | Arm heben: kürzer und höher |
| Brust | großer Brustmuskel | Arm nach vorn; bildet die vordere Achselfalte |
| Rücken | breiter Rückenmuskel, Rückenstrecker | Arm heben zieht die hintere Achselfalte lang |
| Seite, Bauch | Sägemuskel, gerader und schräger Bauchmuskel | Drehen und Beugen des Rumpfs |
| Oberarm | Bizeps, Brachialis, Trizeps | Ellbogen beugen und strecken |
| Unterarm | Oberarmspeichenmuskel, Strecker, Beuger | Zugreifen, Hand drehen |
| Gesäß | großer und mittlerer Gesäßmuskel | Hüftbeugung macht ihn flach und breit |
| Oberschenkel | vierköpfiger Strecker, hintere Gruppe | Kniestreckung, Tropfenform innen über dem Knie |
| Unterschenkel | Wadenmuskel, Schollenmuskel, vorderer Schienbeinmuskel | Zehenstand, Fuß heben |

**Wie stark wölbt sich ein Muskel?** Muskeln behalten beim Anspannen ihr Volumen. Daraus folgt für die Dicke: Faktor = 1 / √(Länge / Ruhelänge). Ein Muskel, der sich auf 80 % verkürzt, wird etwa 12 % dicker (berechnet). Gemessen wurde das am vorderen Schienbeinmuskel: Bei halber Kraft und unbewegtem Fuß wurde er 2,5 ± 0,8 mm dicker, aber kaum breiter. Für den Bizeps fanden wir keine geprüfte Zahl.

### 4.2 Fehler der einfachen Knochenverformung

Die übliche Verformung mischt die Bewegungen der Knochen linear.

| Fehler | Ursache | Abhilfe |
|---|---|---|
| Bonbonpapier: Unterarm schnürt sich ein | Bei 180° Drehung fällt der Querschnitt auf eine Linie zusammen. Gewichte allein beheben das nicht. | Drehknochen, die die Drehung verteilen |
| Ellbogen und Knie verlieren Volumen | Punkte rutschen auf der geraden Verbindung nach innen | Hilfsknochen außen und innen, Korrekturform |
| Schulter sackt ein, Achsel reißt | Drehen und Heben gleichzeitig, großer Winkel | Schlüsselbein und Schulterblatt mitbewegen, Drehknochen, Korrekturformen |
| Gesäß und Leiste knicken | Hüftbeugung über 90° | Hilfsknochen am Gesäß, Korrekturform |

### 4.3 Verfahren im Vergleich

| Verfahren | Was es tut | In glTF und Godot nutzbar? |
|---|---|---|
| Lineare Verformung | Standard | ja, als einziges Verfahren in glTF |
| Drehknochen | verteilen die Längsdrehung | ja, als normale Knochen |
| Hilfsknochen | schieben Volumen nach | ja, als normale Knochen |
| Korrekturformen je Haltung | Form wird bei bestimmtem Winkel eingeblendet | ja, als Morph-Ziele. Die Steuerung ist nicht Teil von glTF. |
| Duale Quaternionen | kein Bonbonpapier, aber Beulen an Beugungen | nein. In Godot nur mit eigenem Shader. |
| Delta Mush, Direct Delta Mush | glättet und stellt Einzelheiten wieder her | nein, aber gut als Vorlage beim Erstellen |
| SSDR (freies Werkzeug: Dem Bones, BSD-3) | rechnet eine gute Verformung in wenige Knochen um | das Ergebnis ja |

- glTF 2.0 erlaubt vier Knochen je Punkt und Satz, weitere Sätze sind möglich. Programme sollen mindestens acht Morph-Attribute unterstützen.
- Godot kann vier oder acht Knochen je Punkt.
- In glTF lassen sich nur Knochen und Morph-Gewichte animieren. Regeln wie „bei 90° einblenden“ müssen als Kurve eingerechnet oder im Spiel nachgebaut werden.
- MetaHuman von Epic arbeitet ebenso: Drehgelenke, Hilfsgelenke etwa für Brust- und Rückenmuskel und eine Steuerung der Korrekturformen aus Beispielhaltungen.
- Der Grundartikel zu Korrekturformen je Haltung (Lewis 2000) war nicht zugänglich und ist nicht geprüft.

### 4.4 Vorschlag für das Skelett (Startwerte)

| Stelle | Zusatzknochen je Seite | Anteile der Drehung |
|---|---|---|
| Unterarm | 3 | 0,25 / 0,50 / 0,75, Hand 1,0 |
| Oberarm | 2 | 0,33 / 0,67 der Schulterdrehung |
| Oberschenkel | 2 | 0,33 / 0,67 der Hüftdrehung |
| Unterschenkel | 1 | 0,5 der Fußdrehung |
| Ellbogen, Knie | je 1 bis 2 | Verschiebung nach Beugewinkel |
| Schulter, Brust, breiter Rückenmuskel | je 1 | folgt Armrichtung |
| Gesäß | 1 | folgt Hüftbeugung |

Korrekturformen, wichtigste zuerst: Arm seitlich 90° und 160°, Arm vorn 90°, Ellbogen 90° und 140°, Hüfte vorn 90° und 120°, Knie 90° und 135°, Arm nach hinten 45°, Handgelenk ±60°.

### Schluss für unser Programm

- Standardweg: lineare Verformung mit Dreh- und Hilfsknochen, darüber wenige Korrekturformen.
- Beim Export rechnen wir Hilfsknochen und Morph-Gewichte als Kurven in jede Animation ein. So sieht die Figur in jeder glTF-Software richtig aus.
- Zusätzlich eine kleine Godot-Erweiterung, die die Regeln im Spiel ausführt. Sie ist nötig, sobald Haltungen im Spiel entstehen, zum Beispiel beim Greifen.
- Zwei Exportstufen: „einfach“ mit vier Knochen je Punkt, „fein“ mit acht.
- Muskelwölbung über die Volumenregel steuern, nicht nach Gefühl. Ein Regler „Muskeln“ verstärkt sie.

## 5. Haut

### 5.1 Woher die Farbe kommt

Zwei Stoffe bestimmen die Hautfarbe: Melanin in der Oberhaut und Hämoglobin im Blut der Lederhaut. Das Modell von Donner & Jensen (2006) kommt mit vier Reglern aus: Melaninmenge, Melaninart, Blutmenge, Hautfett.

Absorption je mm, l = Wellenlänge in nm:

```
eumelanin   = 6.6e10 * l^-3.33
phaeomelanin= 2.9e14 * l^-4.75
grund       = 0.0244 + 8.53 * exp(-(l - 154) / 66.2)
oberhaut    = Cm * (bm * eumelanin + (1 - bm) * phaeomelanin) + (1 - Cm) * grund
lederhaut   = Ch * (0.75 * oxy + 0.25 * deoxy) + (1 - Ch) * grund
streuung    = 14.74 * l^-0.22 + 2.2e11 * l^-4      (Lederhaut mal 0.5)
```

`oxy` und `deoxy` sind Tabellen der Blutabsorption, die wir noch getrennt beschaffen müssen. Beispiele aus dem Artikel: helle Haut Cm 0,5 %, Ch 0,5 %; asiatische Haut Cm 15 %, Ch 1 %; afrikanische Haut Cm 50 %, Ch 5 %. Jacques (1998) nennt als Melaninanteil 1,3 bis 6,3 % (hell), 11 bis 16 % (mittel) und 18 bis 43 % (dunkel).

### 5.2 Gemessene Hautfarben

Farbraum CIELAB: L* Helligkeit, a* Rot, b* Gelb. Der Farbcode und ITA sind berechnet. ITA ist ein Winkel für die Helligkeit der Haut: ITA = atan((L* − 50) / b*) · 180 / π.

| Gruppe (Bezeichnung der Studie) | Stelle | L* | a* | b* | ITA | Farbcode |
|---|---|---|---|---|---|---|
| Kaukasisch | Stirn | 59,2 ± 5,1 | 11,6 | 15,1 | 31 | #ac8775 |
| Kaukasisch | Wange | 59,6 ± 5,5 | 11,8 | 14,6 | 33 | #ad8877 |
| Chinesisch | Stirn | 56,4 ± 3,2 | 11,7 | 16,3 | 21 | #a57f6c |
| Chinesisch | Wange | 58,9 ± 3,1 | 11,4 | 14,2 | 32 | #aa8675 |
| Kurdisch | Stirn | 56,1 ± 4,5 | 11,3 | 16,4 | 20 | #a47f6b |
| Kurdisch | Wange | 58,0 ± 4,4 | 11,7 | 15,8 | 27 | #a98370 |
| Thailändisch | Stirn | 56,8 ± 4,1 | 11,6 | 17,7 | 21 | #a7806a |
| Thailändisch | Wange | 60,7 ± 4,0 | 10,5 | 17,2 | 32 | #af8b75 |
| Weiß, USA, Frauen | Unterarm außen | 65,0 ± 4,5 | 7,1 | 17,4 | 41 | #b6987f |
| Asiatisch, USA, Frauen | Unterarm außen | 59,5 ± 7,3 | 8,6 | 19,6 | 26 | #aa896d |
| Schwarz, USA, Frauen | Unterarm außen | 47,3 ± 7,7 | 9,4 | 20,1 | −8 | #8a6a4f |

- Der dunkelste gemessene Unterarm lag bei L* 36,7, der hellste bei 66,4 (nur 15 Personen).
- Handflächen schwanken wenig (L* 52 bis 68). Bei dunkler Haut bleiben sie deutlich heller.
- Der Innenarm ist heller und weniger rot als das Gesicht.
- ITA-Klassen, nicht geprüft: über 55 sehr hell, über 41 hell, über 28 mittel, über 10 gebräunt, über −30 braun, darunter dunkel.
- Für sehr dunkle Gesichter haben wir keine Gesichtsmessung in einer geöffneten Quelle. Das ist eine Lücke.

### 5.3 Farbzonen im Gesicht

Gemessen an 178 Frauen in Peking:

| Zone | L* | a* (Rot) | b* (Gelb) | Talg (µg/cm²) |
|---|---|---|---|---|
| Stirn | 63,6 | 9,9 | 15,0 | 38,7 |
| Wange | 63,8 | 11,2 | 13,6 | 29,8 |
| Kinn | 59,7 | 10,8 | 14,2 | 42,1 |

Die Malerregel sagt: Stirn gelblich, Mitte rötlich, unten bläulich oder grünlich. Die Messung stützt eine gelbere Stirn und rötere Wangen. Das Kinn ist dunkler, nicht blau. Der blaue Ton kommt laut einem Malerblog vom Bartschatten; eine Messung dazu haben wir nicht (nicht geprüft).

### 5.4 Licht unter der Haut

Weyrich (2006) hat 149 Gesichter gemessen. Mittlere Streuweite in mm:

| | Rot | Grün | Blau |
|---|---|---|---|
| Mittelwert (berechnet als Kehrwert) | 1,82 | 1,02 | 0,65 |
| kleinster Wert | 1,09 | 0,64 | 0,60 |
| größter Wert | 2,81 | 1,26 | 0,66 |

Das bekannte Profil aus GPU Gems 3 besteht aus sechs Glockenkurven:

| Varianz (mm²) | Rot | Grün | Blau |
|---|---|---|---|
| 0,0064 | 0,233 | 0,455 | 0,649 |
| 0,0484 | 0,100 | 0,336 | 0,344 |
| 0,187 | 0,118 | 0,198 | 0 |
| 0,567 | 0,113 | 0,007 | 0,007 |
| 1,99 | 0,358 | 0,004 | 0 |
| 7,41 | 0,078 | 0 | 0 |

### 5.5 Glanz

Üblich ist eine Brechzahl von 1,4. Daraus folgt eine Spiegelung von 2,8 % bei senkrechtem Blick (F0 = 0,028). Eine Messung an der Wange ergab 1,51 bis 1,53, also F0 0,041 bis 0,044 (Zusammenfassung, F0 berechnet). Godot rechnet F0 = 0,16 · specular². Für 0,028 ergibt das `specular` = 0,42, für 0,042 etwa 0,51. Nachgesehen im Quelltext von Godot 4.4, nicht in 4.8.

Glanz nach Region: abgelesen aus einem Diagramm bei Weyrich, also ungefähr. Die Rauheit für Godot ist unsere Näherung √m.

| Region | m | Stärke ρs | Rauheit |
|---|---|---|---|
| Nase | 0,23 | 0,30 | 0,48 |
| Augenlider | 0,26 | 0,29 | 0,51 |
| Stirn | 0,27 | 0,27 | 0,52 |
| Wangen | 0,27 | 0,23 | 0,52 |
| Lippen | 0,29 | 0,29 | 0,53 |
| Kinn | 0,29 | 0,23 | 0,54 |
| Oberlippe, Bartzone | 0,30 | 0,25 | 0,55 |

### 5.6 Poren und Oberfläche

- Poren auf der Wange, Frauen von 18 bis 29 Jahren mit sichtbaren Poren: 21 (China) bis 91 (Brasilien) je cm², Fläche 0,06 bis 0,23 mm².
- Die Hornschicht ist 11 bis 18 µm dick, die lebende Oberhaut 57 bis 82 µm (Zusammenfassung, Unterarm, Schulter, Gesäß).

### Schluss für unser Programm

- Hautfarbe über zwei Regler: Melanin und Blut. Eine Farbtabelle wird einmal vorberechnet. Frei gewählte RGB-Farben wirken schnell unecht.
- Die Tabelle prüfen wir gegen die gemessenen Werte in 5.2.
- Farbzonen als weiche Masken: Stirn mehr Gelb, Wangen, Nase und Ohren mehr Blut, Bartzone nach Bartdichte dunkler und kühler.
- Handflächen und Fußsohlen bekommen weniger Melanin (die Fußsohle ist hier eine Annahme).
- In Godot: `specular` 0,42, Rauheit nach der Tabelle als Textur, Streuung im Hautmodus. Die Streuung gibt es nur im Renderer Forward+. Für andere Renderer brauchen wir einen Ersatz, zum Beispiel weichere, rötliche Schattenkanten.
- Streuweite an die echte Größe koppeln. Bei Kindern und kleinen Figuren sonst wachsartig.

## Lücken und Vorbehalte

| Offen | Folge |
|---|---|
| Keine Messung der Hautdrehung am Unterarm | lineare Verteilung ist ein Startwert |
| Keine Zahl für die Bizepswölbung | Volumenregel verwenden, am Bild prüfen |
| ANSUR II enthält keine Alten und kaum sehr schwere Menschen | Formeln außerhalb von etwa 45 bis 130 kg nur grob |
| Hüftseitwerte, Hüftdrehung und Fußkanten nur an Männern gemessen | für Frauen derselbe Wert |
| Mehrere Schulter-, Hand- und Halswerte nur aus einer Zweitquelle | bei Zweifel später nachprüfen |
| Sehr dunkle Gesichter, Tabellen der Blutabsorption, ITA-Klassen | vor dem Bau des Hautreglers beschaffen |

## Quellen

**Maße und Proportionen**

- ANSUR II, Daten und Hinweise: <https://www.openlab.psu.edu/ansur2/>
- Freigabe-Memo der Armee: <https://tools.openlab.psu.edu/publicData/ANSURII-MFR.pdf>
- US-Recht zu Regierungswerken: <https://www.law.cornell.edu/uscode/text/17/105>
- Drillis & Contini bei Penn State: <https://www.openlab.psu.edu/?p=641>
- CDC-Wachstumskurven: <https://www.cdc.gov/growthcharts/>
- NIST AnthroKids, Erhebung 1975: <https://math.nist.gov/~SRessler/anthrokids/>
- Kopfhöhen nach Alter (Dunlop 1912): <https://etc.usf.edu/clipart/52100/52139/52139_head.htm>
- NCD-RisC, Körpergröße: <https://www.ncdrisc.org/data-downloads-height.html>
- Q-Winkel: <https://pubmed.ncbi.nlm.nih.gov/2813517/>
- Armwinkel: <https://pubmed.ncbi.nlm.nih.gov/14648036/>
- Schambeinwinkel: <https://pubmed.ncbi.nlm.nih.gov/24237808/>
- Muskelmasse: <https://pubmed.ncbi.nlm.nih.gov/10904038/>
- Größenverlust: <https://pubmed.ncbi.nlm.nih.gov/10547143/>
- Brustkyphose: <https://pmc.ncbi.nlm.nih.gov/articles/PMC8268398/>
- Wechseljahre und Fett: <https://pubmed.ncbi.nlm.nih.gov/31034807/>
- Zehn-Jahres-Verlauf: <https://pubmed.ncbi.nlm.nih.gov/15277173/>
- Gesichtsknochen im Alter: <https://pmc.ncbi.nlm.nih.gov/articles/PMC12914125/>

**Massen**

- de Leva 1996: <https://doi.org/10.1016/0021-9290(95)00178-6>
- Tabellen als Text: <https://github.com/BMClab/BMC>

**Gelenke**

- CDC Joint ROM (Soucie): <https://archive.cdc.gov/www_cdc_gov/ncbddd/jointrom/index.html>
- Roaas & Andersson 1982: <https://actaorthop.org/actao/article/view/28654>
- Schulter aktiv (Gill 2020): <https://pmc.ncbi.nlm.nih.gov/articles/PMC7549223/>
- WikEM-Tabelle: <https://wikem.org/wiki/Joint_ROM_(Table)>
- Handgelenk im Alltag: <https://pubmed.ncbi.nlm.nih.gov/1861019/>
- Hals: <https://pmc.ncbi.nlm.nih.gov/articles/PMC9967952/>
- Obere Halswirbel: <https://pubmed.ncbi.nlm.nih.gov/15087810/> und <https://pubmed.ncbi.nlm.nih.gov/23375147/>
- Lende: <https://pubmed.ncbi.nlm.nih.gov/11518438/>, je Wirbel <https://pmc.ncbi.nlm.nih.gov/articles/PMC3699246/> und <https://pubmed.ncbi.nlm.nih.gov/17549527/>
- Brustwirbel, Drehen: <https://pubmed.ncbi.nlm.nih.gov/22772578/>, Seitneigen: <https://pubmed.ncbi.nlm.nih.gov/24333460/>
- Vorbeugen: <https://pubmed.ncbi.nlm.nih.gov/9122766/>
- Finger: <https://pmc.ncbi.nlm.nih.gov/articles/PMC11436331/> und <https://pmc.ncbi.nlm.nih.gov/articles/PMC4372184/>
- Daumensattelgelenk: <https://pubmed.ncbi.nlm.nih.gov/19762264/>, Finger im Alltag: <https://pubmed.ncbi.nlm.nih.gov/2324451/>
- Fingerkopplung: <https://pubmed.ncbi.nlm.nih.gov/21452110/>, Greifen: <https://pmc.ncbi.nlm.nih.gov/articles/PMC6339738/>
- Schulterrhythmus: <https://pubmed.ncbi.nlm.nih.gov/32882516/>, <https://pubmed.ncbi.nlm.nih.gov/36731626/>, <https://pubmed.ncbi.nlm.nih.gov/19181982/>
- Knie-Schlussrotation: <https://pubmed.ncbi.nlm.nih.gov/33554884/> und <https://pubmed.ncbi.nlm.nih.gov/10828334/>

**Muskeln und Verformung**

- Muskelwölbung: <https://pmc.ncbi.nlm.nih.gov/articles/PMC4974924/>
- Kurs zu Verformungsverfahren: <https://skinning.org/direct-methods.pdf>
- Duale Quaternionen: <https://www.cs.utah.edu/~ladislav/kavan08geometric/kavan08geometric.pdf>
- glTF 2.0: <https://registry.khronos.org/glTF/specs/2.0/glTF-2.0.html>
- Godot, Klasse Mesh: <https://docs.godotengine.org/en/stable/classes/class_mesh.html>
- Direct Delta Mush: <https://media.contentapi.ea.com/content/dam/ea/seed/presentations/le2019-siggraph2019-direct-delta-mush-skinning-and-variants.pdf>
- SSDR: <https://graphics.cs.uh.edu/wp-content/uploads/papers/2012/2012_SA_SSDR_preprint.pdf>
- Dem Bones: <https://github.com/electronicarts/dem-bones>
- MetaHuman-Skelett: <https://dev.epicgames.com/documentation/en-us/metahuman/metahuman-asset-changes>

**Haut**

- Donner & Jensen 2006: <https://cseweb.ucsd.edu/~henrik/papers/skin_bssrdf/>
- Jacques 1998: <https://omlc.org/news/jan98/skinoptics.html>
- Jensen 2001: <https://graphics.stanford.edu/papers/bssrdf/bssrdf.pdf>
- Weyrich 2006: <https://www.merl.com/publications/docs/TR2006-071.pdf>
- GPU Gems 3, Kapitel 14: <https://developer.nvidia.com/gpugems/gpugems3/part-iii-rendering/chapter-14-advanced-techniques-realistic-real-time-skin>
- Brechzahl der Wange: <https://pubmed.ncbi.nlm.nih.gov/23455964/>
- Hautfarbe, vier Gruppen: <https://eprints.whiterose.ac.uk/id/eprint/100718/>
- Hautfarbe, USA: <https://pmc.ncbi.nlm.nih.gov/articles/PMC3465481/>
- Dunkle Haut und Handflächen: <https://pmc.ncbi.nlm.nih.gov/articles/PMC8942554/>
- Gesichtszonen, Peking: <https://pmc.ncbi.nlm.nih.gov/articles/PMC7732761/>
- Farbzonen, Malerregel: <https://gurneyjourney.blogspot.com/2008/05/color-zones-of-face.html>
- Poren: <https://pmc.ncbi.nlm.nih.gov/articles/PMC4337418/>
- Dicke der Oberhaut: <https://pubmed.ncbi.nlm.nih.gov/14690333/>
- Godot, Spiegelung im Quelltext: <https://github.com/godotengine/godot/blob/4.4-stable/servers/rendering/renderer_rd/shaders/scene_forward_lights_inc.glsl>
- Godot, Standardmaterial: <https://docs.godotengine.org/en/stable/tutorials/3d/standard_material_3d.html>
