# Vorhandene Programme und was wir daraus lernen

Stand: 27.12.2026. Keine Rechtsberatung.

**So ist geprüft worden:** Links ohne Zusatz wurden direkt gelesen. **(Auszug)** heißt: Die Seite ließ sich nicht direkt abrufen, bekannt ist nur der Suchauszug daraus. **nicht geprüft** heißt: keine belastbare Quelle gefunden.

## Das Wichtigste zuerst

1. Als offene Grundlage kommen vor allem die **MakeHuman-Daten (CC0)** infrage. Der Programmcode dazu steht unter GPL oder AGPL und bleibt draußen.
2. Zweiter starker Kandidat ist die Figur **„Vitruvian“ (CC0)** mit über 100 Mimikformen und 4K-Haut.
3. MetaHuman, Character Creator, Daz, Human Generator und Mixamo sind Vorbilder, aber keine Materialquellen: Ihre Dateien dürfen nicht in ein offenes Projekt oder sind dafür zu unklar geregelt.
4. Eine Lücke ist sichtbar: Wir haben kein gepflegtes, frei lizenziertes Godot-Programm gefunden, das Körper, Gesicht **und** Bewegung zusammen abdeckt.

## Überblick

| Programm | Stärke | Lizenz des Programms | Ergebnis im kommerziellen Spiel? | Quelldateien weitergeben? |
|---|---|---|---|---|
| MakeHuman | Körperregler | AGPL-3 | ja | ja, Kerndaten CC0 |
| MPFB2 | MakeHuman in Blender | GPL-3 | ja | ja, Kerndaten CC0 |
| MetaHuman | Gesicht, Mimik | Unreal-EULA | ja, auch andere Engines | für uns ungeklärt |
| Character Creator 5 / iClone | Arbeitsablauf | proprietär | ja, mit passender Lizenz | nein |
| Daz Studio | Inhaltsmenge | proprietär | nur mit Zusatzlizenz je Produkt | nein |
| Human Generator | schnell in Blender | Code GPL | nur kommerzielle Lizenz | nein |
| CharMorph | offene Morph-Technik | GPL-3 | je Figur verschieden | je Figur verschieden |
| Anny | messbare Körperwerte | Apache-2.0 | ja, ohne SMPL-X-Teil | ja, ohne SMPL-X-Teil |
| Cascadeur | Physik beim Animieren | proprietär | ab Indie | Vertrag nicht geprüft |
| Rokoko | Bewegungsaufnahme | proprietär | teils belegt | nicht geprüft |
| Mixamo | Auto-Rig, Clips | Webdienst | ja, eingebaut | nein |
| Rigify / Auto-Rig Pro | Animationsrig | siehe unten | nicht geprüft | nicht geprüft |
| Ready Player Me | einfache Avatare | eingestellt | nicht mehr relevant | nicht geprüft |
| VRoid Studio | Anime-Figuren | proprietär | ja, mit Ausnahmen (Auszug) | je Gegenstand |
| AccuRIG 2 | Auto-Rig | kostenlos, proprietär | eigene Figuren: ja | eigene Figuren |
| Humanizer (Godot) | MakeHuman in Godot | AGPL-3 (Angaben widersprechen sich) | nicht geprüft | Daten getrennt prüfen |

Belege stehen in den Abschnitten.

## Die Programme einzeln

### MakeHuman und MPFB2
- **Können:** Körper über Regler formen, dazu Kleidung, Haare, Posen, Lippenbewegung und Export ([MPFB](https://static.makehumancommunity.org/mpfb.html)).
- **Datenmodell:** Ein gemeinsames Netz plus Morphziele. Eigene Zählung in [base.obj](https://raw.githubusercontent.com/makehumancommunity/mpfb2/master/src/mpfb/data/3dobjs/base.obj): 19.158 Punkte mit Hilfsgeometrie, 13.378 Flächen in der Gruppe „body“. Skelette laut [Rig-Dateien](https://github.com/makehumancommunity/mpfb2/tree/master/src/mpfb/data/rigs/standard): Standard 163 Knochen, Spiele-Rig 53, Mixamo-Rig 52.
- **Mimik:** ARKit-artige Formen gibt es als [Zusatzpaket](https://static.makehumancommunity.org/assets/assetpacks/faceunits01.html).
- **Schwächen:** Hilfsgeometrie und Blender-Materialien stören beim Export; nach dem Festschreiben der Formen lässt sich die Figur nicht weiter bearbeiten ([Export-Hilfe](https://static.makehumancommunity.org/mpfb/docs/exporting.html)).
- **Lizenz:** MakeHuman-Code AGPL, MPFB-Code GPL-3, Kerndaten CC0. Auf exportierte Figuren erhebt das Team keinen Anspruch ([MakeHuman](https://github.com/makehumancommunity/makehuman/blob/master/LICENSE.md), [MPFB2](https://github.com/makehumancommunity/mpfb2/blob/master/LICENSE.md)).
- **Risiko:** Forum und alte Asset-Datenbank sind seit Oktober 2026 offline, Paketseiten und GitHub laufen weiter ([Meldung](https://static.makehumancommunity.org/news/2026-10-21-community-site-shut-down.html)).

### MetaHuman Creator
- **Datenmodell:** Kopf in 8 Detailstufen von 24.000 bis 130 Punkten; Stufe 0 hat 713 Gelenke und 669 Blendshapes, alle anderen Stufen nur Gelenke. Körper: 30.500 bis 1.507 Punkte ([Epic](https://dev.epicgames.com/documentation/en-us/metahuman/platform-support-and-lod-specifications-for-metahumans)).
- **Mimik:** „RigLogic“ übersetzt Hunderte benannter Regler in Gelenkbewegungen und feine Formkorrekturen ([Epic](https://dev.epicgames.com/documentation/metahuman/metahuman-dna-rig-definition-and-rig-operation)).
- **Lizenz heute:** Seit Unreal 5.6 gilt die Unreal-EULA. MetaHumans sind in jeder Engine erlaubt; Figuren gelten als „Non-Engine Products“, ohne Umsatzbeteiligung ([Lizenzseite](https://www.metahuman.com/license), [EULA](https://www.unrealengine.com/eula/unreal), beide Auszug). Ab 1 Mio. USD Umsatz fallen Platzlizenzen an, 2025 waren es 1.850 USD im Jahr; Verkauf auf Fab ist möglich ([Digital Production](https://digitalproduction.com/2025/06/05/metahumans-graduate-ready-for-unity-godot-and-the-fab-cash-register/)).
- **Neu:** Ende Oktober 2026 hat Epic das Verbot gestrichen, MetaHumans zum KI-Training zu nutzen ([Epic](https://www.unrealengine.com/ue-devs-can-now-choose-to-train-ai-models-on-their-projects), Auszug).
- **Vorsicht:** Für die alte Cloud-Fassung bis 5.5 gilt weiter die alte EULA (Auszug, Lizenzseite). Über Epics Shop erworbene MetaHuman-Inhalte können auf Unreal beschränkt sein ([Content-EULA](https://www.unrealengine.com/eula/content), Auszug). Ob man MetaHuman-Netze als Rohmaterial in ein offenes Programm legen darf, ist **nicht geprüft**. Wir lassen es.

### Character Creator 4/5 und iClone
- **Datenmodell:** CC3+-Netz mit 14.046 Polygonen, unterteilt 56.184 und 224.736, Spielfassung 5.610; 100 Knochen, Spielfassung 72 ([Reallusion](https://www.reallusion.com/Character-Creator/cc-avatar.html); Spaltenzuordnung von uns erschlossen). Zahl der Mimikformen: nicht geprüft.
- **Stärken:** Umschaltbare Detailstufen mit eigenen Normal- und Verschiebungskarten ([Reallusion](https://www.reallusion.com/Character-Creator/hd-character-base.html)).
- **Lizenz:** Netz und Rig bleiben Eigentum von Reallusion. Verboten sind die Nutzung in Figurengeneratoren, KI-Training und der Verkauf als Modell auf fremden Marktplätzen ([EULA](https://www.reallusion.com/Content/EULA/AP/EULA_AP.htm)).
- **Widerspruch:** Die [Inhaltsrichtlinie](https://www.reallusion.com/license/content.html) verlangt für Spiele teils eine „Extended“-Lizenz, laut [Jubiläumsseite](https://www.reallusion.com/25-anniversary/default.html) ist sie in „Standard“ aufgegangen.

### Daz Studio
- **Datenmodell:** Genesis 9 hat laut einem Forenbeitrag rund 25.100 Punkte ([Forum](https://forum.daz3d.com/forums/discussion/comment/8080911/), Auszug). Knochenzahl und Mimikrig: nicht geprüft.
- **Schwäche:** Für 3D-Nutzung in Spielen braucht jedes Produkt eine eigene Interactive License, und nicht jedes Produkt bietet sie an ([Daz](https://www.daz3d.com/interactive-license-info)).
- **Lizenz:** Weitergabe der Inhalte nur mit Zustimmung; Eingabe in nachahmende KI-Systeme verboten ([EULA](https://www.daz3d.com/eula)).

### Human Generator (HumGen3D)
Blender-Erweiterung, bei der fertige Menschen schnell angepasst werden. Der Code ist GPL, die Modelle und Texturen nicht. Spiele brauchen die kommerzielle Lizenz; Modelle weiterzugeben ist auch nach eigener Änderung verboten ([Lizenz-FAQ](https://humgen3d.com/docs/faq/license-faq), [Asset-Lizenz](https://humgen3d.com/docs/faq/human-generator-asset-license)). Polygone und Knochen: nicht geprüft.

### CharMorph
- **Können:** Morphs, Echtzeit-Anpassung von Kleidung, Frisuren und Rigify-Anbindung ([Readme](https://github.com/Upliner/CharMorph)).
- **Lizenzfalle:** Der Code ist GPL-3. Die MB-Lab-Figuren sind AGPL, und das vererbt sich auf erzeugte Modelle ([Lizenz](https://github.com/Upliner/CharMorph/blob/master/license.txt)).
- **Ausnahmen:** „Antonia“ ist [CC-BY 3.0](https://github.com/Upliner/CharMorph-Antonia/blob/master/license.txt), „Vitruvian“ ist als [CC0](https://github.com/Upliner/CharMorph-Vitruvian/blob/main/config.yaml) gekennzeichnet.

### Anny (Naver)
- **Datenmodell:** 13.718 Punkte, 163 Knochen. Alter, Geschlecht, Größe, Gewicht, Muskeln und Proportionen mischen Formen stückweise linear; die Verteilungen sind an WHO-Daten angepasst ([Paper](https://arxiv.org/html/2511.03589v2)). Das aktuelle Paket nutzt standardmäßig 104 Knochen ohne Gesicht ([PyPI](https://pypi.org/project/anny/)).
- **Schwächen:** Keine Kleidung; die Formen spiegeln laut Paper Vorannahmen der MakeHuman-Künstler.
- **Lizenz:** Code Apache-2.0, MakeHuman-Daten CC0. Die nachladbare SMPL-X-Topologie ist nur nichtkommerziell nutzbar ([PyPI](https://pypi.org/project/anny/)).

### Cascadeur
- **Können:** [AutoPhysics](https://cascadeur.com/help/tools/physics_tools/autophysics) rechnet aus Schwerpunkt und Stützpunkten eine glaubwürdigere Fassung und zeigt sie als farbigen Geist, den man übernehmen kann. [AutoPosing](https://cascadeur.com/help/tools/animation_tools/autoposing) ergänzt aus wenigen bewegten Punkten die ganze Pose (Auszug).
- **Lizenz:** Gratis nur nichtkommerziell und nur im eigenen Format. Indie erlaubt FBX, DAE, USD und glTF bis 100.000 USD Jahresumsatz, Pro ohne Grenze ([Preise](https://cascadeur.com/plans)).

### Rokoko
Bewegungsaufnahme mit Anzug oder Video. Der Gratisplan exportiert FBX, BVH erst ab „Basic“; Clips der Bewegungsbibliothek sind kommerziell nutzbar ([Preise](https://www.rokoko.com/pricing)). Rechte an eigenen Aufnahmen im Gratisplan: nicht geprüft.

### Mixamo
Auto-Rig und Clips nur für Zweibeiner; kostenlos, auch kommerziell nutzbar ([Adobe-FAQ](https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html), Auszug). Rohdateien weiterzugeben und KI-Training sind laut [Forenbeitrag](https://community.adobe.com/questions-696/mixamo-faq-licensing-royalties-ownership-eula-and-tos-589400) ausgeschlossen. **Mixamo-Clips dürfen deshalb nicht in unser Repo.**

### Rigify und Auto-Rig Pro
- **Rigify** erzeugt aus einem einfachen Vorlagen-Skelett ein Steuerrig ([Handbuch](https://docs.blender.org/manual/en/latest/addons/rigify/basics.html), Auszug). Hilfsknochen eignen sich nicht für den direkten Export ([Blender-Entwicklung](https://projects.blender.org/blender/blender-addons/pulls/104644), Auszug). MPFBs Rigify-Vorlage hat 213 Knochen (eigene Zählung).
- **Auto-Rig Pro** exportiert FBX und glTF für Unity, Unreal und Godot; die Lizenzangaben sind uneinheitlich ([Superhive](https://superhivemarket.com/products/auto-rig-pro), Auszug).

### Ready Player Me
Von Netflix gekauft ([TechCrunch](https://techcrunch.com/2025/12/19/netflix-acquires-gaming-avatar-maker-ready-player-me/), Auszug), Dienst zum 31.01.2026 eingestellt ([PocketGamer](https://www.pocketgamer.biz/netflix-acquires-avatar-creation-platform-ready-player-me), Auszug). Lehre: nicht von einem Onlinedienst abhängen.

### VRoid Studio
Anime-Stil, Export als VRM 1.0, wahlweise mit weniger Polygonen, Materialien und Knochen ([Hilfe](https://vroid.pixiv.help/hc/en-us/articles/15760756822297-I-want-to-learn-more-about-the-VRM-export-feature), Auszug). Kommerzielle Nutzung ist erlaubt, sofern ein Gegenstand keine Sonderklausel hat ([Richtlinien](https://vroid.com/en/studio/guidelines), Auszug).

### AccuRIG 2
Kostenloses Auto-Rig mit 19 Körpergelenken und eigenem Fingerrig, Export nur mit Konto ([CG Channel](https://www.cgchannel.com/2025/07/rig-and-animate-3d-characters-for-free-with-accurig-2-0/), Auszug). Exportiert FBX und USD ([Handbuch](https://manual.reallusion.com/AccuRig-2/2.0/09-add-motions/export.htm)). Eigene Figuren dürfen laut [Mitarbeiter](https://discussions.reallusion.com/t/question-about-accurig-2s-eula/15034) sogar in einen Figurengenerator.

### Godot selbst und Godot-Projekte
- **Skelettprofil:** `SkeletonProfileHumanoid` hat 56 Knochen in vier Gruppen, darunter alle Finger, Kiefer und Augen ([Doku 4.8](https://docs.godotengine.org/en/stable/classes/class_skeletonprofilehumanoid.html)).
- **Modifikatoren:** Umrechnen zwischen Skeletten, Verteilen von Drehungen, Federknochen, Blicksteuerung ([Doku 4.8](https://docs.godotengine.org/en/stable/classes/class_skeletonmodifier3d.html)); seit 4.6 wieder mehrere IK-Verfahren ([Godot](https://godotengine.org/article/inverse-kinematics-returns-to-godot-4-6/)). Gelenkgrenzen gehen, können aber das Erreichen des Ziels verhindern ([Doku](https://docs.godotengine.org/en/stable/classes/class_iterateik3d.html)).
- **Humanizer:** MakeHuman-Figuren in Godot 4.3. Die [Asset Library](https://godotengine.org/asset-library/asset/3699) nennt CC0, das Repo enthält aber die [AGPL-3](https://github.com/NitroxNova/humanizer/blob/master/LICENSE). Wir behandeln es als AGPL.
- **HumanShaders:** Haut, Auge und Tränenfilm für Godot 4.5+, Ordner „HumanShaders“ unter MIT und CC BY 4.0. Die Beispielköpfe haben andere, teils unklare Rechte ([Repo](https://github.com/matmadness/HumanShaders)).
- **VitruvianGodot:** Zeigt die CC0-Figur mit Mimik, Haut und Federhaar in Godot 4.6. Code MIT, Figur CC0 ([Hinweise](https://github.com/ibrews/VitruvianGodot/blob/main/NOTICE.md)). Es liegen aber Mixamo-Dateien bei ([Readme](https://github.com/ibrews/VitruvianGodot)), die wir nicht übernehmen dürfen.

## Was das für unser Programm heißt

Dies sind unsere Schlüsse, keine Quellenaussagen.

1. **Lizenz sauber trennen.** Eigener Code unter MIT oder Apache-2.0, Daten in eigenen Ordnern mit Lizenzdatei. Kein Code aus MakeHuman, MPFB2, CharMorph, Human Generator oder Humanizer, auch nicht umgeschrieben. Anny darf als Codevorlage dienen, mit Hinweis.
2. **Eine Topologie für alle.** Ein Grundnetz mit fester Punktreihenfolge macht Kleidung, Mimik, Detailstufen und Mischen erst einfach. Start mit dem MakeHuman-Netz.
3. **Gesicht früh vergleichen.** MakeHuman-Kopf gegen Vitruvian-Kopf in Godot stellen, bevor Mimik gebaut wird. Beide Netze zu mischen wäre teuer.
4. **Regler in echten Größen.** Wie bei Anny: Alter in Jahren, Größe in cm, Gewicht in kg. Zufallsfiguren aus Verteilungen ziehen, damit sie sich nicht ähneln.
5. **Zwei Skelette.** Exportiert wird ein schlankes Skelett nach Godots 56 Knochen plus Drehknochen. Steuerung und Hilfen bleiben im Programm.
6. **Mimik in zwei Schichten.** Außen ARKit-Namen für den Austausch, innen Formen plus Korrekturen für Kombinationen. Nahaufnahme mit Morphs, Ferne nur mit Gelenken.
7. **Bearbeitbar bleiben.** Das Projekt speichert Reglerwerte, nicht das fertige Netz. Der Export ist eine Einbahnstraße und entfernt Hilfsgeometrie und verdeckte Haut.
8. **Detailstufen von Anfang an.** Vorschlag für den ganzen Körper: etwa 50.000, 15.000, 5.000 und 1.500 Punkte.
9. **Physik als Vorschlag.** Wie bei Cascadeur: Schwerpunkt und Bodenkontakt anzeigen, Verbesserung als Geist einblenden, auf Knopfdruck übernehmen.
10. **Alles offline.** Kein Konto, kein Server. Benötigte Pakete selbst sichern, weil Quellen verschwinden.

## Freies Material

Größen der MakeHuman-Pakete sind am 27.12.2026 vom Server abgefragt, ohne Download; die Lizenz steht auf der jeweiligen Paketseite bei jedem Einzelstück. Alle Pakete: [Übersicht](https://static.makehumancommunity.org/assets/assetpacks.html). Sämtliche CC0-Pakete zusammen sind rund 1,7 GB groß.

| Material | Inhalt | Lizenz | Größe |
|---|---|---|---|
| [makehuman_system_assets](https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html) | Haut nach Alter und Herkunft, Haare, Augen, Zähne, Zunge, Kleidung | CC0 | 267,7 MB |
| [skins01](https://static.makehumancommunity.org/assets/assetpacks/skins01.html) | 23 Hauttexturen, weiblich | CC0 | 99,4 MB |
| [skins02](https://static.makehumancommunity.org/assets/assetpacks/skins02.html) | 13 Hauttexturen, männlich | CC0 | 72,6 MB |
| [hair01](https://static.makehumancommunity.org/assets/assetpacks/hair01.html) | 25 Frisuren | CC0 | 217,2 MB |
| [system_hair_materials01](https://static.makehumancommunity.org/assets/assetpacks/system_hair_materials01.html), [02](https://static.makehumancommunity.org/assets/assetpacks/system_hair_materials02.html) | Haarfarben | CC0 | 82,8 + 73,1 MB |
| [eyebrows01](https://static.makehumancommunity.org/assets/assetpacks/eyebrows01.html), [eyelashes01](https://static.makehumancommunity.org/assets/assetpacks/eyelashes01.html) | 14 Brauen, 5 Wimpern | CC0 | 10,9 + 3,3 MB |
| [system_eye_materials01](https://static.makehumancommunity.org/assets/assetpacks/system_eye_materials01.html), [02](https://static.makehumancommunity.org/assets/assetpacks/system_eye_materials02.html) | Augenfarben | CC0 | 13,6 + 27,1 MB |
| [bodyparts04](https://static.makehumancommunity.org/assets/assetpacks/bodyparts04.html), [05](https://static.makehumancommunity.org/assets/assetpacks/bodyparts05.html) | Fingernägel; Bärte | CC0 | 4,3 + 6,3 MB |
| [faceunits01](https://static.makehumancommunity.org/assets/assetpacks/faceunits01.html), visemes01, visemes02 | Mimik, Mundformen | CC0 (laut Übersicht) | 0,2 + 0,2 + 0,1 MB |
| shirts01, pants01, shoes01 | Alltagskleidung | CC0 | 23,3 + 20,9 + 79,1 MB |
| suits01, suits02, underwear01 | Anzüge, Fantasy und Sci-Fi, Damenunterwäsche | CC0 | 40,6 + 183,6 + 57,8 MB |
| poses01 bis poses05 | 100 Posen | CC0 | zusammen 6,0 MB |
| hair02, hair03 | 35 Frisuren | **CC-BY** | 68,9 + 38,2 MB |
| shirts02/03, pants02/03, shoes02/03 | Kleidung | **CC-BY** | 167,3/68,3, 125,7/46,6, 100,8/48,0 MB |
| dress02/03, suits03/04, skirts02 | Kleidung | **CC-BY** | 146,0/463,9, 100,4/2,1, 53,0 MB |
| bodyparts02/03/06, system_eye_materials03 | Körperteile, Augen | **CC-BY** | 10,3/37,0/12,4, 14,5 MB |
| underwear02/03 | Unterwäsche | **CC-BY** | 100,6/38,1 MB |
| [Vitruvian](https://github.com/Upliner/CharMorph-Vitruvian) | Figur, über 100 Mimikformen, 4K-Haut, Haare | CC0 (nur in `config.yaml`) | rund 730 MB |
| [ICT-FaceKit Light](https://github.com/USC-ICT/ICT-FaceKit) | Kopf, 26.719 Punkte, 100 Gesichtsformen aus Scans, 53 Ausdrücke | MIT | rund 230 MB |
| [Microsoft Rocketbox](https://github.com/microsoft/Microsoft-Rocketbox) | 115 Figuren mit Rig, 417 Animationen | MIT | rund 4 GB |
| [Human Base Meshes](https://www.blender.org/download/demo-files/) (Auszug) | Grundnetze von Blender Studio | CC0 | 49 MB |
| [Universal Animation Library](https://quaternius.com/packs/universalanimationlibrary.html), [2](https://quaternius.com/packs/universalanimationlibrary2.html) | über 120 und über 130 Clips, nur teilweise gratis | CC0 | nicht geprüft |
| [Poly Haven](https://polyhaven.com/license) | HDRIs, Texturen | CC0 | je Datei |
| [ambientCG](https://docs.ambientcg.com/license/) | Materialien, etwa Stoffe | CC0 | je Datei |

**Fallstricke:**
- `underwear02` heißt in der Datei „cc0“, die Paketseite nennt jedes Stück CC-BY. Es gilt vorsichtshalber CC-BY.
- Einige CC0-Stücke tragen Namen bekannter Comicfiguren, etwa in [clothes_materials01](https://static.makehumancommunity.org/assets/assetpacks/clothes_materials01.html) und [skins03](https://static.makehumancommunity.org/assets/assetpacks/skins03.html). CC0 hebt fremde Markenrechte nicht auf: weglassen.
- CC-BY verlangt Namensnennung, auch im fertigen Spiel. Unser Grundpaket sollte darum nur CC0 und MIT enthalten.
- Bei Vitruvian fehlt eine eigene Lizenzdatei. Vor der Übernahme die Urheber um Bestätigung bitten.
- Beim ICT-FaceKit ist nur die Light-Fassung MIT, sie enthält keine Hautfarben. Die Vollversion soll eine andere Lizenz bekommen.
- Eine gescannte Gesichtshaut unter CC0 bei Poly Haven oder ambientCG haben wir nicht gefunden.

## Quellen

Alle Belege sind im Text verlinkt. Die wichtigsten Lizenzquellen:

- [MakeHuman, LICENSE](https://github.com/makehumancommunity/makehuman/blob/master/LICENSE.md)
- [MPFB2, LICENSE](https://github.com/makehumancommunity/mpfb2/blob/master/LICENSE.md)
- [MakeHuman, Asset-Pakete](https://static.makehumancommunity.org/assets/assetpacks.html)
- [Anny, LICENSE](https://github.com/naver/anny/blob/main/LICENSE)
- [CharMorph, Lizenz](https://github.com/Upliner/CharMorph/blob/master/license.txt)
- [MetaHuman, Lizenzseite](https://www.metahuman.com/license) (Auszug)
- [Unreal, EULA-Änderungen](https://www.unrealengine.com/en-US/eula-change-log/unreal) (Auszug)
- [Reallusion, EULA](https://www.reallusion.com/Content/EULA/AP/EULA_AP.htm) und [Inhaltsrichtlinie](https://www.reallusion.com/license/content.html)
- [Daz, EULA](https://www.daz3d.com/eula)
- [Human Generator, Asset-Lizenz](https://humgen3d.com/docs/faq/human-generator-asset-license)
- [ICT-FaceKit, LICENSE](https://github.com/USC-ICT/ICT-FaceKit/blob/master/LICENSE)
- [Rocketbox, LICENSE](https://github.com/microsoft/Microsoft-Rocketbox/blob/master/LICENSE.md)
