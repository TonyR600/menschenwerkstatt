# Echte Bewegung: Gesten, Arme, Gehen. Zweite Recherche

Stand: 28. Dezember 2026. Ergänzt und korrigiert [04_bewegung.md](04_bewegung.md).

**Anlass:** Berechnete Arme, kurze Schleifen und einzelne Gesten sahen unecht aus. Gesucht waren Studien, Datensätze und Werkzeuge, auf
denen wir aufbauen dürfen: Weitergabe der Daten **und** Nutzung in verkauften Spielen müssen erlaubt sein.

| Zeichen | Bedeutung |
|---|---|
| [Q] | an der Quelle gelesen |
| [M] | selbst an geladenen Dateien gemessen |
| [Z] | nur Zusammenfassung oder Suchauszug gelesen |
| [E] | eigene Schätzung, keine Quelle |

## Das Wichtigste in Kürze

1. **Kein großes Studio baut Gesten aus Formeln.** Alle, zu denen wir Unterlagen fanden (Naughty Dog, CD Projekt Red, Guerrilla, Epic),
   beginnen mit Aufnahmen echter Menschen und bearbeiten sie nach [Q]. Das machen wir jetzt auch.
2. **Echte Redegesten mit allen Fingern sind inzwischen frei:** Microsoft Rocketbox (MIT) und BEAT (seit 18. November 2026 Apache-2.0) [Q].
3. **Arme von einer Aufnahme auf den Körper einer anderen zu setzen, sieht falsch aus** (Luo und Neff 2012) [Q]. Wer redet, bewegt sich ganz.
4. **73 % aller Gesten kommen in Ketten.** Die Hand fällt nicht nach jeder Geste zurück [M, aus den Daten von GESRes].
5. **Tote Finger sind der schlimmste Fehler,** schlimmer als zufällige Fingerbewegung (Adkins und andere 2023) [Q].
6. **Rutschende Füße fallen ab etwa 2 cm auf** (Pražák und andere 2011) [Z].
7. **Selbst echte Aufnahmen bekommen keine volle Note:** im Vergleich GENEA 2023 im Mittel 71 von 100 [Q].

## 1. Regeln und Zahlen aus Studien

### Gesten beim Reden

| Größe | Wert | Quelle |
|---|---|---|
| Ausholen beginnt vor dem Wort | 0,75 s (Streuung 0,27) | Ter Bekke 2024 [Q] |
| Schlag der Geste beginnt vor dem Wort | 0,23 s (Streuung 0,23) | Ter Bekke 2024 [Q] |
| Halten nach dem Schlag | 0,57 s | Gullberg und Kita 2009 [Q] |
| Zurück in Ruhe | 0,8 s | Neff und andere 2008 [Q] |
| Ganze Geste | mittlerer Wert 1,6 s, meist 0,6 bis 4,7 s | GESRes 2025 [M] |
| Pause zwischen zwei Ketten | mittlerer Wert 1,3 s | GESRes [M] |
| Höhe der Hand | Brust 39 %, Bauch 38 %, Schulter 12 %, Kopf 5 % | GESRes [M] |
| Hände | beide 42 %, rechts 38 %, links 19 %, je Mensch sehr verschieden | GESRes [M] |
| Zu spät wirkt eine Geste | ab etwa 0,4 s | Nirme 2024 [Q] |
| Gewicht verlagern | im Mittel alle 15 s, bei Themenwechsel viel öfter | Cassell 2001 [Q] |

### Gehen

| Größe | Wert | Quelle |
|---|---|---|
| Oberarm gegen den Brustkorb bei 1,27 m/s | 8° nach hinten bis 17° nach vorn | Kahn 2019 [Q] |
| Ellbogen bei 1,27 m/s | im Mittel 12°, von −1° bis 27° | Kahn 2019 [Q] |
| Schwung des Unterarms bei 0,7 / 1,3 / 1,8 m/s | rund 22 / 53 / 87° | Mainka 2023 [Q] |
| Unterschied zwischen linkem und rechtem Arm | 6 bis 20 % | Warmerdam 2020, Mirelman 2015 [Q] |
| Armschwung im Alter | 53° mit 30 bis 40 Jahren, 36° mit 61 bis 77 | Mirelman 2015 [Q] |
| Schrittdauer schwankt um | 1,3 bis 1,9 % | Mainka 2023, Mirelman 2015 [Q] |
| Zehen beugen sich beim Abstoßen | 48° | Fernández 2016 [Q] |
| Kopf | dreht sich nicht mit den Schultern, bleibt fast ruhig | Hirasaki 1999, Pozzo 1990 [Z] |

### Was sofort falsch aussieht

Rutschende Füße, tote Finger, Zittern ab etwa 2°, zu glatte Bewegung, alles hält gleichzeitig an, Geste nach dem Wort, Arme ohne Rumpf.

## 2. Aufnahmen, die wir einbauen dürfen

| Quelle | Lizenz | Inhalt | Finger | Bei uns |
|---|---|---|---|---|
| [Microsoft Rocketbox](https://github.com/microsoft/Microsoft-Rocketbox) | MIT | 471 Clips: Reden, Zuhören, Stehen, Sitzen, Setzen, Drehen, Alltag | ja | **109 Clips** |
| [BEAT](https://github.com/PantoMatrix/BEAT), Fassung als BVH | Apache-2.0 | 76 Stunden Reden, 30 Menschen, 120 Bilder/s | ja | **27 Stücke** |
| [Schreiber und Moissenet 2019](https://doi.org/10.1038/s41597-019-0124-4) | CC BY 4.0 | 50 Menschen gehen in fünf Tempi | nein | **56 Gangarten** |
| [CMU](https://mocap.cs.cmu.edu) | frei; die Daten nicht für sich verkaufen | sehr breit | nein | **21 Clips**, vor allem Laufen |
| [O3DE MotionMatching](https://github.com/o3de/o3de/tree/development/Gems/MotionMatching) | Apache-2.0 oder MIT | Losgehen, Anhalten, Drehen, 60 Bilder/s | nein | **11 Clips** |
| [RoboMoCap](https://huggingface.co/datasets/BitRobot/robomocap) | CC BY 4.0 | 200 Stunden, 14 Menschen, meist Frauen, 120 Bilder/s | nein | Reserve |
| [HOLD](https://github.com/rai-opensource/hold) | CC BY 4.0 | Gehen bis Sprint (gemessen bis 6,3 m/s), ein Mann | nein | Reserve |
| [Adult2Child](https://zenodo.org/records/4079507) | CC BY 4.0 | neun Erwachsene, **acht Kinder** | nein | Reserve |
| CeTI-Age-Kinematics (TU Dresden, [Datei bei figshare, 3,1 GB](https://ndownloader.figshare.com/files/49174882)) | CC BY 4.0 | Alltag, auch 66- bis 75-Jährige | ja, unruhig | Reserve |
| [Sign Language Mocap Archive](https://github.com/StudioGalt/Sign-Language-Mocap-Archive) | CC0 | 2643 Gebärden | ja | Reserve |

**Zwei offene Punkte zur Vorsicht**

- **BEAT** war bis November 2026 nur nicht kommerziell frei. Der Inhaber hat die Lizenz am 18. November 2026 förmlich geändert. Eine kurze
  Bestätigung von ihm, dass damit alle Bewegungsdateien gemeint sind, wäre noch besser.
- **Rocketbox:** Die MIT-Datei macht keine Ausnahme für Bewegungen. Eine Nachfrage dazu (Issue 24) hat Microsoft noch nicht beantwortet.

**BEAT2 nicht nehmen:** gleiche Bewegung, aber nur mit einem Körpermodell lesbar, das nicht kommerziell frei ist.

## 3. Werkzeuge

| Werkzeug | Lizenz | Nutzen |
|---|---|---|
| [Foot locking und Bein-IK von orangeduck](https://theorangeduck.com/page/inverse-kinematics-foot-locking) | MIT | Fuß festhalten, Knie weich strecken; unser eigener Code folgt der Idee |
| [Animation Quality](https://theorangeduck.com/page/animation-quality) | Artikel | mit Kurven statt geraden Stücken zwischen Bildern rechnen; ist eingebaut |
| [NVIDIA MotionBricks](https://github.com/NVlabs/motionbricks) | Code Apache-2.0, Gewichte offen | Übergänge zwischen zwei Haltungen, ohne Text und Anmeldung; später möglich |
| [NVIDIA Kimodo](https://github.com/nv-tlabs/kimodo), [ARDY](https://github.com/nv-tlabs/ardy) | Code Apache-2.0, Gewichte offen | Bewegung aus Vorgaben, **ohne Finger**; nur für Lücken |
| [NVIDIA GEM-X](https://github.com/NVlabs/GEM-X) | Code Apache-2.0, Gewichte offen | Bewegung aus dem eigenen Handyvideo; etwa 8 GB, mit Händen 19 GB |

Für Kimodo gibt es seit dem 31. Dezember 2026 einen Import, geprüft an den Beispielen von NVIDIA ([04_bewegung.md](04_bewegung.md), Abschnitt 3.4).
Alles andere ist weder eingebaut noch ausprobiert, die Angaben stammen aus den Quellen.

## 4. Nicht erlaubt oder unbrauchbar

| Was | Warum |
|---|---|
| Tencent HY-Motion | gilt nicht in der EU, auch Ergebnisse dürfen dort nicht genutzt werden |
| GVHMR, PromptHMR, GENMO, SnapMoGen | nicht kommerziell |
| MDM, MoMask und andere mit HumanML3D | Trainingsdaten (AMASS) nicht kommerziell |
| Talking With Hands, Seamless Interaction, GENEA, Trinity, Embody 3D | nicht kommerziell oder nur Forschung |
| Ready Player Me, Mixamo, Unreal Game Animation Sample | Weitergabe verboten oder an ein Programm gebunden |
| LaFAN1, ZeroEGGS, Bandai Namco und Umrechnungen für Roboter | nicht kommerziell, auch wenn eine Umrechnung etwas anderes behauptet |
| Gesten aus Sprache (EMAGE, GestureLSM, StreamTalk und andere) | brauchen ein gesperrtes Körpermodell oder haben keine Lizenz |

## 5. Was wir daraus gebaut haben

| Früher | Jetzt |
|---|---|
| Gehen aus wenigen Schleifen, Arme berechnet | vierzehn Menschen (acht Männer, sechs Frauen) mit eigenem Gang vom Schlendern bis zum Eilen; jede Schleife enthält mehrere verschiedene Schritte |
| Knie beim Aufsetzen zu stark gebeugt | aufgenommene Beinwinkel bleiben erhalten, das Becken folgt dem tragenden Bein |
| Los und Halt übergeblendet | aufgenommene erste und letzte Schritte |
| Einzelne Gesten auf stehendem Körper | ganze Reden mit Rumpf, Gewicht und Fingern; Schläge der Hände liegen auf betonten Silben |
| Alle bewegen sich gleich | jeder Mensch hat eigenen Gang, eigene Art zu stehen, zu sitzen und zu reden |
| Stillstand zwischen Bewegungen | Atmen, Gewicht verlagern, langsames Wandern von Armen und Fingern |
| Alter nur im Gesicht | Ältere machen kürzere, schnellere Schritte, schwingen die Arme weniger und halten den Rücken runder |

**Beim Aussuchen einer Rede zählt:** Schläge nahe an Betonungen, passende Lebhaftigkeit, Hände zu Beginn unten, keine lange in der Luft
eingefrorene Hand, Gesicht zum Gegenüber.

**Ständige Prüfungen im Testlauf:** Fußrutschen, Sprünge zwischen zwei Bildern, Hände im Körper, Dehnung von Aufnahmen, richtige Personen.

## 6. Quellen der Zahlen

- Ter Bekke und andere 2024, https://pmc.ncbi.nlm.nih.gov/articles/PMC11132552
- Gullberg, Kita 2009, https://pmc.ncbi.nlm.nih.gov/articles/PMC2766498
- Neff, Kipp, Albrecht, Seidel 2008, https://www.cs.ucdavis.edu/~neff/papers/gestureTOG.pdf
- Hensel, Cheng, Marsella 2025 (GESRes), https://doi.org/10.1038/s41597-025-06020-6
- Nirme und andere 2024, https://pmc.ncbi.nlm.nih.gov/articles/PMC11002957
- Adkins und andere 2023, https://www.uni-bamberg.de/fileadmin/cg/publications/adkins23/Adkins23_CommunicationPaper.pdf
- Luo, Neff 2012, https://www.cs.ucdavis.edu/~neff/papers/FinalPDF-MIGLuoNeff.pdf
- Cassell und andere 2001, https://aclanthology.org/P01-1016.pdf
- Kahn und andere 2019, https://pmc.ncbi.nlm.nih.gov/articles/PMC6935151
- Mainka, Lauermann, Ebersbach 2023, https://pmc.ncbi.nlm.nih.gov/articles/PMC10121495
- Warmerdam und andere 2020, https://pmc.ncbi.nlm.nih.gov/articles/PMC7590046
- Mirelman und andere 2015, https://pmc.ncbi.nlm.nih.gov/articles/PMC4549059
- Fernández und andere 2016, https://pmc.ncbi.nlm.nih.gov/articles/PMC4964565
- GENEA 2022, https://arxiv.org/abs/2303.08737 und 2023, https://arxiv.org/abs/2308.12646
- Naughty Dog, Motion Matching in The Last of Us Part II, https://s3.amazonaws.com/nd.images/research/tlou2/motion_matching_in_tlou2_nd_final.pptx
- Epic, Game Animation Sample, https://dev.epicgames.com/documentation/en-us/unreal-engine/game-animation-sample-project-in-unreal-engine
- Guerrilla, https://blog.playstation.com/2024/10/17/horizon-zero-dawn-remastered-a-deep-dive-into-its-enhancements/
- CD Projekt Red, Bericht zum GDC-Vortrag 2016, https://cgworld.jp/feature/1603-gdc2016-02.html
- Nur Zusammenfassung gelesen: Pražák, Hoyet, O'Sullivan 2011; Hirasaki 1999; Pozzo 1990

**Grenzen:** Die Zahlen aus GESRes stammen von neun Menschen, die Englisch sprechen und meist öffentlich auftreten. Vergleichbares für
Deutsch haben wir nicht gefunden. Lizenzen haben wir gelesen, das ersetzt keine Rechtsberatung.
