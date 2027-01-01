extends RefCounted
## All words of the user interface: key -> [German, English].

static var lang := "de"

const W := {
	app = ["Menschenwerkstatt", "Human Workshop"],
	# rail
	person = ["Person", "Person"], body = ["Körper", "Body"], face = ["Gesicht", "Face"], skin = ["Haut", "Skin"], eyes = ["Augen", "Eyes"], hair = ["Haare", "Hair"],
	clothes = ["Kleidung", "Clothes"], motion = ["Bewegung", "Motion"], mimic = ["Mimik", "Expression"], pose = ["Haltung", "Pose"], crowd = ["Gruppe", "Group"], export = ["Export", "Export"],
	# top bar
	new = ["Neu", "New"], open = ["Öffnen", "Open"], save = ["Speichern", "Save"], undo = ["Rückgängig", "Undo"], redo = ["Wiederholen", "Redo"], random = ["Zufall", "Random"],
	saved = ["Gespeichert: %s", "Saved: %s"], not_saved = ["Speichern ging nicht: %s", "Could not save: %s"], not_read = ["Diese Datei kann ich nicht lesen: %s", "Cannot read this file: %s"],
	building = ["Mensch wird gebaut …", "Building the person …"], persons = ["Personen", "People"], motions = ["Bewegungen", "Motions"],
	# views
	view_full = ["Ganz", "Full"], view_half = ["Oberkörper", "Upper body"], view_face = ["Gesicht", "Face"], view_side = ["Seite", "Side"], view_back = ["Rücken", "Back"], view_hands = ["Hände", "Hands"], view_feet = ["Füße", "Feet"],
	quick_view = ["Bild flüssig", "Fast view"], good_view = ["Bild fein", "Fine view"], best_view = ["Bild sehr fein", "Finest view"],
	light = ["Licht", "Light"], studio = ["Studio", "Studio"], sun = ["Sonne", "Sun"], overcast = ["Bedeckt", "Overcast"], evening = ["Abend", "Evening"], follow = ["Mitgehen", "Follow"],
	camera_help = ["Linke Maustaste drehen, rechte schieben, Rad nähert", "Left mouse turns, right moves, wheel zooms"],
	# from pictures
	photo = ["Aus Bildern", "From pictures"], photo_hint = ["Baut den Kopf nach Fotos oder gemalten, fotoähnlichen Bildern nach. Ein Bild genau von vorn genügt, zwei schräge und zwei von der Seite machen es besser. Ein Bogen mit mehreren Ansichten geht auch.", "Rebuilds a head from photos or photo-like pictures. One picture straight from the front is enough, two at an angle and two from the side make it better. A sheet with several views works, too."],
	photo_pick = ["Bilder wählen …", "Choose pictures …"], photo_drop = ["Das sind die gefundenen Gesichter. Falsche mit einem Klick entfernen.", "These are the faces found. Click a wrong one to remove it."], photo_remove = ["Klick entfernt es", "Click to remove"],
	photo_make = ["Kopf bauen", "Make the head"], photo_off = ["Kopf aus Bildern verwerfen", "Drop the head from pictures"], photo_looking = ["Gesichter werden gesucht …", "Looking for faces …"], photo_working = ["Kopf wird gebaut …", "Making the head …"],
	photo_done = ["Kopf aus %d Ansichten gebaut", "Head made from %d views"], photo_doubt = ["Kopf gebaut, aber die Bilder passen schlecht zusammen. Zeigen alle dieselbe Person?", "Head made, but the pictures do not match well. Do all show the same person?"],
	photo_missing = ["Datei nicht lesbar", "cannot read the file"], photo_format = ["Format geht nicht, bitte PNG, JPG oder WebP", "unknown format, please use PNG, JPG or WebP"], photo_no_face = ["kein Gesicht gefunden", "no face found"], photo_no_front = ["Es fehlt ein Bild von vorn", "A picture from the front is missing"],
	photo_chat = ["Bilder mit ChatGPT machen", "Make pictures with ChatGPT"], photo_chat_hint = ["Text kopieren, in ChatGPT einfügen, das Stück in eckigen Klammern anpassen. Danach im selben Gespräch die anderen Richtungen. Die Bilder herunterladen, nicht abfotografieren.", "Copy the text, paste it into ChatGPT and change the part in square brackets. Then ask for the other directions in the same chat. Download the pictures, no screenshots."],
	photo_copy_1 = ["1. Von vorn: Text kopieren", "1. Front: copy text"], photo_copy_2 = ["2. Schräg links", "2. Turned left"], photo_copy_3 = ["3. Schräg rechts", "3. Turned right"], photo_copy_4 = ["4. Profil links", "4. Profile left"], photo_copy_5 = ["5. Profil rechts", "5. Profile right"], copied = ["Text kopiert", "Text copied"],
	photo_who = ["Bitte nur erfundene Personen, dich selbst oder Menschen, die zugestimmt haben. Die Bilder bleiben auf diesem Rechner.", "Please only invented people, yourself or people who agreed. The pictures stay on this computer."], from_picture = ["wie im Bild", "as in the picture"],
	# person
	name = ["Name", "Name"], random_person = ["Neuer Mensch", "New person"], only_face = ["Nur Gesicht", "Face only"], only_clothes = ["Nur Kleidung", "Clothes only"], only_hair = ["Nur Haare", "Hair only"], only_body = ["Nur Körper", "Body only"],
	wishes = ["Vorgaben für den Zufall", "Wishes for chance"], any = ["egal", "any"], woman = ["Frau", "Woman"], man = ["Mann", "Man"], age_from = ["Alter von", "Age from"], age_to = ["Alter bis", "Age to"], origin = ["Herkunft", "Origin"],
	outfit = ["Kleidungsart", "Outfit"], variety = ["Eigenheit", "Variety"], seed = ["Nummer", "Seed"], next = ["Weiter", "Next"],
	casual = ["Alltag", "Casual"], work = ["Arbeit", "Work"], soldier = ["Soldat", "Soldier"], survivor = ["Überlebende", "Survivor"], underwear = ["Unterwäsche", "Underwear"],
	basics = ["Grundform", "Basics"], sex = ["Geschlecht", "Sex"], sex_hint = ["0 Frau, 1 Mann", "0 woman, 1 man"], age = ["Alter", "Age"], height = ["Größe (cm)", "Height (cm)"], muscle = ["Muskeln", "Muscle"], weight = ["Gewicht", "Weight"], proportions = ["Ebenmaß", "Proportions"],
	african = ["Afrikanisch", "African"], asian = ["Asiatisch", "Asian"], bust = ["Brustgröße", "Bust size"], firmness = ["Straffheit", "Firmness"],
	reset = ["Zurücksetzen", "Reset"], reset_group = ["Alles hier zurücksetzen", "Reset all of this"],
	# body groups
	torso = ["Rumpf", "Torso"], hip = ["Hüfte und Taille", "Hips and waist"], stomach = ["Bauch", "Stomach"], buttocks = ["Gesäß", "Buttocks"], pelvis = ["Becken", "Pelvis"], breast = ["Brust", "Breast"], neck = ["Hals", "Neck"], arms = ["Arme", "Arms"], legs = ["Beine", "Legs"], hands = ["Hände", "Hands"], feet = ["Füße", "Feet"], measure = ["Maße", "Measures"], bodyshapes = ["Figurtypen", "Body types"],
	# face groups
	features = ["Gesichtszüge", "Features"], scan = ["Feinform aus Messungen", "Fine shape from scans"], scan_hint = ["Hauptrichtungen, in denen sich echte Gesichter unterscheiden", "Main directions in which real faces differ"], more_scan = ["Alle 100 zeigen", "Show all 100"], new_scan = ["Neu würfeln", "Roll again"],
	head = ["Kopfform", "Head shape"], forehead = ["Stirn", "Forehead"], eyebrows = ["Brauenlage", "Brow position"], nose = ["Nase", "Nose"], mouth = ["Mund", "Mouth"], chin = ["Kinn und Kiefer", "Chin and jaw"], cheek = ["Wangen", "Cheeks"], ears = ["Ohren", "Ears"], asym = ["Ungleiche Seiten", "Asymmetry"], eyes_shape = ["Augenform", "Eye shape"],
	# skin
	melanin = ["Hautton", "Skin tone"], blood = ["Rötung", "Redness"], yellow = ["Gelbton", "Warm tone"], oil = ["Glanz", "Shine"], pores = ["Poren", "Pores"], freckles = ["Sommersprossen", "Freckles"], spots = ["Flecken", "Spots"], wrinkles = ["Falten", "Wrinkles"], by_age = ["nach Alter", "by age"], lips = ["Lippenfarbe", "Lip colour"], lip_tint = ["Lippenstift", "Lipstick"], stubble = ["Bartstoppeln", "Stubble"], dirt = ["Schmutz", "Dirt"], sweat = ["Schweiß", "Sweat"],
	# eyes
	color = ["Farbe", "Colour"], eye_size = ["Größe", "Size"], red = ["Rötung", "Redness"], wet = ["Feuchte", "Wetness"], iris = ["Irismuster %d", "Iris pattern %d"], lashes = ["Wimpern", "Lashes"],
	brown = ["braun", "brown"], darkbrown = ["dunkelbraun", "dark brown"], hazel = ["haselnuss", "hazel"], green = ["grün", "green"], blue = ["blau", "blue"], lightblue = ["hellblau", "light blue"], grey = ["grau", "grey"], amber = ["bernstein", "amber"],
	black = ["schwarz", "black"], lightbrown = ["hellbraun", "light brown"], darkblond = ["dunkelblond", "dark blond"], blond = ["blond", "blond"], lightblond = ["hellblond", "light blond"], auburn = ["kastanienrot", "auburn"], white = ["weiß", "white"], red_hair = ["rot", "red"],
	# hair
	style = ["Frisur", "Hairstyle"], length = ["Länge", "Length"], density = ["Dichte", "Density"], curl = ["Locken", "Curl"], thin = ["Ausgedünnt", "Thinning"], corners = ["Geheimratsecken", "Receding corners"], grey_share = ["Graue Haare", "Grey hair"], brows = ["Brauen", "Brows"], brow_shape = ["Brauenform", "Brow shape"], straight = ["gerade", "straight"], arched = ["geschwungen", "arched"], soft = ["weich", "soft"], beard = ["Bart", "Beard"], beard_length = ["Bartlänge", "Beard length"],
	bald = ["kahl", "bald"], buzz = ["geschoren", "buzz cut"], crop = ["kurz", "short"], side = ["Seitenscheitel", "side part"], back = ["zurückgekämmt", "combed back"], messy = ["zerzaust", "messy"], curls = ["Locken", "curls"], afro = ["Afro", "afro"], short_afro = ["kurzer Afro", "short afro"], bob = ["Bob", "bob"], long = ["lang", "long"], tied = ["Pferdeschwanz", "ponytail"], bun = ["Dutt", "bun"],
	none = ["keiner", "none"], moustache = ["Schnurrbart", "moustache"], goatee = ["Kinnbart", "goatee"], full = ["Vollbart", "full beard"], sides = ["Koteletten", "sideburns"],
	# clothes
	briefs = ["Slip", "Briefs"], bra = ["Bustier", "Bra top"], tanktop = ["Trägerhemd", "Tank top"], tshirt = ["T-Shirt", "T-shirt"], longsleeve = ["Langarmshirt", "Long sleeve"], gloves = ["Handschuhe", "Gloves"], shorts = ["Kurze Hose", "Shorts"], jeans = ["Jeans", "Jeans"], trousers = ["Einsatzhose", "Cargo trousers"], sweater = ["Pullover", "Sweater"], jacket = ["Feldjacke", "Field jacket"], shirt = ["Hemd", "Shirt"], blouson = ["Blouson", "Bomber jacket"], vest = ["Steppweste", "Quilted vest"], chinos = ["Stoffhose", "Chinos"], shoes = ["Schuhe", "Shoes"], boots = ["Stiefel", "Boots"],
	color2 = ["Zweite Farbe", "Second colour"], color3 = ["Dritte Farbe", "Third colour"], pattern = ["Muster", "Pattern"], wear = ["Abgetragen", "Worn"], tucked = ["In die Hose gesteckt", "Tucked in"], wetness = ["Nass", "Wet"], plain = ["einfarbig", "plain"], camo = ["Tarnfleck", "camouflage"], stripes = ["Streifen", "stripes"], check = ["Karo", "check"], digital = ["Pixeltarn", "digital camo"],
	# motion
	library = ["Bibliothek", "Library"], play_this = ["Abspielen", "Play"], append = ["Anhängen", "Append"], as_layer = ["Als Ebene", "As layer"], walker = ["Gang selbst gestalten", "Design a gait"], walker_add = ["Als Gang übernehmen", "Use this gait"],
	idle = ["Stehen", "Standing"], talk = ["Reden und Gesten", "Talking, gestures"], walk = ["Gehen", "Walking"], run = ["Laufen", "Running"], sit = ["Sitzen", "Sitting"], ground = ["Am Boden", "On the ground"], fall = ["Fallen, Treffer", "Falling, hits"], grasp = ["Greifen, Arbeiten", "Grasping, working"], fight = ["Kampf", "Fighting"], other = ["Sonstiges", "Other"],
	own_gait = ["passend zur Person", "suits the person"], energy = ["Lebhaftigkeit", "Energy"], take = ["Vorbild", "Speaker"], any_take = ["passt sich dem Text an", "fits the words"],
	gait_set = ["Gangart", "Gait"], male = ["Mann", "Man"], female = ["Frau", "Woman"], box = ["mit Kiste", "carrying a box"], left = ["nach links", "to the left"], right = ["nach rechts", "to the right"], crouch = ["geduckt", "crouching"],
	speed = ["Tempo (m/s)", "Speed (m/s)"], speed_to = ["Tempo am Ende", "Speed at the end"], turn = ["Kurve (°/s)", "Curve (°/s)"], arms_swing = ["Armschwung", "Arm swing"], stride = ["Schrittlänge", "Stride"], width = ["Spurbreite", "Step width"], lean = ["Vorlage (°)", "Lean (°)"], stoop = ["Rundrücken", "Stoop"], sway = ["Hüftschwung", "Sway"], bounce = ["Federn", "Bounce"], heavy = ["Schwere Last", "Heavy load"], limp = ["Hinken", "Limp"], head_down = ["Kopf gesenkt (°)", "Head down (°)"],
	piece = ["Ausgewähltes Stück", "Selected piece"], nothing_selected = ["Unten in der Zeitleiste ein Stück anklicken", "Click a piece in the timeline below"], start = ["Beginn (s)", "Start (s)"], piece_length = ["Dauer (s)", "Length (s)"], from = ["Ab Stelle (s)", "From (s)"], rate = ["Geschwindigkeit", "Rate"], blend = ["Übergang (s)", "Blend (s)"], mirror = ["Gespiegelt", "Mirrored"], part = ["Wirkt auf", "Acts on"], weight_layer = ["Stärke", "Strength"], delete = ["Löschen", "Delete"],
	all = ["ganzen Körper", "whole body"], upper = ["Oberkörper", "upper body"], left_arm = ["linken Arm", "left arm"], right_arm = ["rechten Arm", "right arm"], head_part = ["Kopf", "head"], arms_part = ["Arme", "arms"],
	life = ["Lebendigkeit", "Liveliness"], blink = ["Blinzeln", "Blinking"], glance = ["Blicke", "Glances"], breath = ["Atmung", "Breathing"], exertion = ["Anstrengung", "Exertion"], look_at = ["Blickt gezielt", "Looks at a place"], look_x = ["Blick zur Seite (°)", "Look sideways (°)"], look_y = ["Blick nach oben (°)", "Look up (°)"], in_place = ["Auf der Stelle", "In place"],
	hand_left = ["Linke Hand", "Left hand"], hand_right = ["Rechte Hand", "Right hand"], from_motion = ["wie in der Bewegung", "from the motion"], grip = ["greift Rundes", "grips something round"], grip_radius = ["Radius (cm)", "Radius (cm)"],
	relaxed = ["locker", "relaxed"], open_hand = ["offen", "open"], flat = ["flach", "flat"], fist = ["Faust", "fist"], point = ["zeigt", "pointing"], pinch = ["Fingerspitzen", "pinch"], trigger = ["Finger am Abzug", "trigger finger"], thumb_up = ["Daumen hoch", "thumb up"], victory = ["Victory", "victory"], count_one = ["zählt eins", "counts one"],
	# pose
	keys = ["Eigene Gelenkstellungen", "Your own joint keys"], keys_hint = ["Gelenk im Bild anklicken, dann am Ring drehen oder Regler ziehen. Jede Änderung wird an der Stelle der Zeitleiste gemerkt.", "Click a joint in the picture, then turn the ring or drag the sliders. Every change is kept at the current time."], joint = ["Gelenk", "Joint"], bend_x = ["Vor und zurück (°)", "Forward and back (°)"], bend_y = ["Drehen (°)", "Twist (°)"], bend_z = ["Seitlich (°)", "Sideways (°)"], drop_key = ["Stellung hier löschen", "Delete key here"], drop_keys = ["Gelenk ganz zurücksetzen", "Reset this joint"], drop_all = ["Alle Stellungen löschen", "Delete all keys"],
	hips_place = ["Becken verschieben", "Move the hips"], hips_x = ["Links (cm)", "Left (cm)"], hips_y = ["Hoch (cm)", "Up (cm)"], hips_z = ["Vor (cm)", "Forward (cm)"],
	reach = ["Hand zu einem Punkt führen", "Bring a hand to a place"], reach_add = ["Griff hier einfügen", "Add reach here"], side_hand = ["Hand", "Hand"], place_x = ["Punkt links (cm)", "Place left (cm)"], place_y = ["Punkt hoch (cm)", "Place up (cm)"], place_z = ["Punkt vor (cm)", "Place forward (cm)"], left_hand = ["linke", "left"], right_hand = ["rechte", "right"],
	# mimic
	moods = ["Stimmungen", "Moods"], mood = ["Stimmung", "Mood"], mood_add = ["An dieser Stelle einfügen", "Add at this place"], strength = ["Stärke", "Strength"], fade = ["Ein- und Ausblenden (s)", "Fade (s)"], speech = ["Sprechen", "Speech"], speech_text = ["Text, den der Mund spricht", "Text spoken by the mouth"], speech_add = ["Sprechen einfügen", "Add speech"], language = ["Sprache", "Language"], german = ["Deutsch", "German"], english = ["Englisch", "English"], single = ["Einzelne Gesichtsmuskeln (Ruheausdruck)", "Single face muscles (resting face)"], both = ["Beide Seiten gleich", "Both sides alike"],
	neutral = ["neutral", "neutral"], joy = ["Freude", "joy"], laugh = ["Lachen", "laughing"], smile = ["Lächeln", "smile"], smirk = ["Schmunzeln", "smirk"], sadness = ["Trauer", "sadness"], anger = ["Ärger", "anger"], rage = ["Wut", "rage"], fear = ["Angst", "fear"], surprise = ["Überraschung", "surprise"], disgust = ["Ekel", "disgust"], contempt = ["Verachtung", "contempt"], pain = ["Schmerz", "pain"], effort = ["Anstrengung", "effort"], tired = ["müde", "tired"], focus = ["konzentriert", "focused"], doubt = ["Zweifel", "doubt"], dead = ["leblos", "lifeless"], think = ["nachdenklich", "thinking"], alert = ["wachsam", "alert"], kiss = ["Kussmund", "kiss"],
	# timeline
	play = ["Abspielen", "Play"], pause = ["Pause", "Pause"], to_start = ["Anfang", "Start"], loop = ["Schleife", "Loop"], motion_new = ["Neue Bewegung", "New motion"], motion_open = ["Bewegung öffnen", "Open motion"], motion_save = ["Bewegung speichern", "Save motion"],
	row_clips = ["Ablauf", "Sequence"], row_layers = ["Ebenen", "Layers"], row_mood = ["Mimik", "Moods"], row_speech = ["Sprache", "Speech"], row_reach = ["Griffe", "Reaches"], row_keys = ["Gelenke", "Joints"],
	# crowd
	count = ["Anzahl", "Number"], crowd_make = ["Gruppe erzeugen", "Make the group"], crowd_hint = ["Lauter verschiedene Menschen nach den Vorgaben auf der Seite „Person“. Einen Namen anklicken, um ihn zu bearbeiten.", "All different, following the wishes on the page “Person”. Click a name to edit that person."], crowd_save = ["Alle speichern …", "Save all …"], crowd_export = ["Alle als GLB ausgeben …", "Export all as GLB …"], crowd_close = ["Gruppe schließen", "Close the group"], busy_of = ["%d von %d", "%d of %d"],
	# export
	export_model = ["Figur für Spiele", "Character for games"], format = ["Format", "Format"], levels = ["Detailstufen", "Detail levels"], tex_size = ["Bildgröße Kleidung", "Texture size clothes"], tex_head = ["Bildgröße Kopf", "Texture size head"], with_face = ["Mimik mitgeben (55 Formen)", "Include expressions (55 shapes)"], with_motions = ["Bewegungen in der Datei", "Motions in the file"], this_motion = ["Aktuelle Bewegung", "Current motion"], small_rig = ["Godot .res, kleines Skelett (54 Knochen)", "Godot .res, small rig (54 bones)"], export_go = ["Figur ausgeben …", "Export character …"], export_motion = ["Nur die Bewegung", "Motion only"], export_bvh = ["Als BVH …", "As BVH …"], export_glb_motion = ["Als GLB …", "As GLB …"], export_picture = ["Bild speichern …", "Save picture …"], picture = ["Bild", "Picture"], bones4 = ["Höchstens 4 Knochen je Punkt", "At most 4 bones per vertex"], fbx_need = ["FBX braucht ein installiertes Blender. Pfad:", "FBX needs an installed Blender. Path:"], choose = ["Auswählen …", "Choose …"],
	working = ["Wird ausgegeben …", "Exporting …"], done_export = ["Fertig: %s (%s Dreiecke, %.1f MB)", "Done: %s (%s triangles, %.1f MB)"], done_file = ["Fertig: %s", "Done: %s"], failed = ["Das ging nicht: %s", "That failed: %s"], no_gpu = ["Ohne Grafikkarte nur einfache Farben", "Plain colours only without a graphics card"],
	search = ["Suchen …", "Search …"], add = ["Hinzufügen", "Add"], cancel = ["Abbrechen", "Cancel"], close = ["Schließen", "Close"],
}

## parts of slider names
const TOKENS := {
	nose = "Nase", nostrils = "Nasenlöcher", hump = "Höcker", point = "Spitze", base = "Ansatz", curve = "Rückenlinie", flaring = "Nasenflügel", greek = "gerader Rücken", septumangle = "Stegwinkel", compression = "Stauchung", volume = "Fülle", width1 = "Breite oben", width2 = "Breite Mitte", width3 = "Breite unten",
	mouth = "Mund", angles = "Mundwinkel", cupidsbow = "Amorbogen", dimples = "Grübchen", laugh = "Lach", lines = "falten", lowerlip = "Unterlippe", upperlip = "Oberlippe", ext = "außen", middle = "Mitte", philtrum = "Lippenrinne", triangle = "Dreieck",
	eye = "Auge", bag = "Tränensack", corner1 = "innerer Winkel", corner2 = "äußerer Winkel", epicanthus = "Lidfalte innen", eyefold = "Lidfalte", height1 = "Öffnung innen", height2 = "Öffnung Mitte", height3 = "Öffnung außen", push1 = "Tiefe innen", push2 = "Tiefe außen",
	ear = "Ohr", flap = "Ohrdeckel", lobe = "Ohrläppchen", rot = "Drehung", wing = "Abstand", shape = "Form", pointed = "spitz", round = "rund", square = "eckig",
	head = "Kopf", age = "Alter", angle = "Winkel", back = "Hinterkopf", diamond = "Raute", invertedtriangular = "Dreieck nach unten", oval = "oval", rectangular = "rechteckig", triangular = "dreieckig", fat = "Fett",
	forehead = "Stirn", nubian = "Wölbung", temple = "Schläfen", eyebrows = "Brauen", cheek = "Wange", bones = "Knochen", inner = "innen", chin = "Kinn", cleft = "Grübchen", jaw = "Kiefer", drop = "Tiefe", prognathism = "Vorbiss", prominent = "Vorsprung",
	neck = "Hals", double = "Doppelkinn", torso = "Rumpf", muscle = "Muskeln", dorsi = "Rücken", pectoral = "Brust", vshape = "V-Form", hip = "Hüfte", waist = "Taille", stomach = "Bauch", navel = "Nabel", pregnant = "schwanger", tone = "Spannung", buttocks = "Gesäß", pelvis = "Becken",
	hand = "Hand", fingers = "Finger", diameter = "Dicke", distance = "Abstand", length = "Länge", foot = "Fuß", leg = "Bein", valgus = "X-Beine", lowerarm = "Unterarm", upperarm = "Oberarm", shoulder = "Schulter", lowerleg = "Unterschenkel", upperleg = "Oberschenkel", lowerlegs = "Unterschenkel", upperlegs = "Oberschenkel",
	scale = "Größe", horiz = "Breite", vert = "Höhe", depth = "Tiefe", trans = "Lage", height = "Höhe", width = "Breite",
	measure = "", ankle = "Knöchel", bust = "Brust", calf = "Wade", frontchest = "Brustkorb vorn", hips = "Hüfte", knee = "Knie", napetowaist = "Nacken bis Taille", thigh = "Oberschenkel", underbust = "Unterbrust", waisttohip = "Taille bis Hüfte", wrist = "Handgelenk", circ = "Umfang", dist = "Abstand",
	bodyshapes = "", elvs = "", fem = "Frau:", man = "Mann:", adrenal = "Stamm betont", apple = "Apfel", full = "volle", hourglass = "Sanduhr", invert = "umgekehrtes", lean = "schlanke", column = "Säule", liver = "Bauch betont", neat = "zarte", ovary = "Hüfte betont", rectangle = "Rechteck", thyroid = "Mitte betont", gonadal = "Hüfte weich", trapezoid = "Trapez",
	asym = "", asymm = "", brown = "Braue", top = "Stirn", trunk = "Rumpf", breast = "Brust", l = "links", r = "rechts",
}
const FEATURES := {
	face_width = ["Gesichtsbreite", "Face width"], jaw_width = ["Kieferbreite", "Jaw width"], chin_width = ["Kinnbreite", "Chin width"], face_length = ["Gesichtslänge", "Face length"], chin_height = ["Kinnhöhe", "Chin height"], chin_forward = ["Kinn vor", "Chin forward"], forehead_height = ["Stirnhöhe", "Forehead height"], forehead_slope = ["Fliehende Stirn", "Sloping forehead"], head_width = ["Kopfbreite", "Head width"], head_depth = ["Kopftiefe", "Head depth"],
	brow_ridge = ["Brauenwulst", "Brow ridge"], brow_height = ["Brauenhöhe", "Brow height"], eye_spacing = ["Augenabstand", "Eye spacing"], eye_width = ["Augenbreite", "Eye width"], eye_opening = ["Augenöffnung", "Eye opening"], eye_tilt = ["Augenneigung", "Eye tilt"], eye_depth = ["Augen vorstehend", "Eyes forward"], nose_length = ["Nasenlänge", "Nose length"], nose_width = ["Nasenbreite", "Nose width"], nose_bridge = ["Nasenrücken hoch", "Nose bridge height"], nose_bridge_width = ["Nasenrücken breit", "Nose bridge width"], nose_tip = ["Nasenspitze", "Nose tip"], nose_upturn = ["Stupsnase", "Upturned nose"], nose_hump = ["Nasenhöcker", "Nose hump"],
	mouth_width = ["Mundbreite", "Mouth width"], upper_lip = ["Oberlippe", "Upper lip"], lower_lip = ["Unterlippe", "Lower lip"], lip_forward = ["Lippen vor", "Lips forward"], philtrum = ["Lippenrinne", "Philtrum"], mouth_corners = ["Mundwinkel", "Mouth corners"], cheekbones = ["Wangenknochen", "Cheekbones"], cheek_fullness = ["Volle Wangen", "Full cheeks"], ear_size = ["Ohrgröße", "Ear size"], ear_out = ["Abstehende Ohren", "Protruding ears"], asymmetry = ["Ungleiche Seiten", "Asymmetry"],
}
const EXPRESSIONS := {
	browDown = "Brauen runter", browInnerUp = "Brauen innen hoch", browOuterUp = "Brauen außen hoch", cheekPuff = "Wangen aufblasen", cheekRaiser = "Wangen anheben", cheekSquint = "Wangen hoch", eyeBlink = "Lid zu", eyeLookDown = "Lid: Blick runter", eyeLookIn = "Lid: Blick innen", eyeLookOut = "Lid: Blick außen", eyeLookUp = "Lid: Blick hoch", eyeSquint = "Augen zukneifen", eyeWide = "Augen aufreißen",
	jawForward = "Kiefer vor", jawLeft = "Kiefer links", jawOpen = "Mund auf", jawRight = "Kiefer rechts", mouthClose = "Lippen schließen", mouthDimple = "Grübchen", mouthFrown = "Mundwinkel runter", mouthFunnel = "Lippen rund", mouthLeft = "Mund links", mouthLowerDown = "Unterlippe runter", mouthPress = "Lippen pressen", mouthPucker = "Kussmund", mouthRight = "Mund rechts", mouthRollLower = "Unterlippe einrollen", mouthRollUpper = "Oberlippe einrollen", mouthShrugLower = "Unterlippe hoch", mouthShrugUpper = "Oberlippe hoch", mouthSmile = "Lächeln", mouthStretch = "Mund breit", mouthUpperUp = "Oberlippe zeigen", noseSneer = "Nase rümpfen",
}
const PACES := {slow = ["langsam", "slow"], easy = ["gemütlich", "easy"], brisk = ["zügig", "brisk"]}
const CLIPS := {
	idle = "Stehen", idle_torch = "Stehen mit Lampe", crouch_idle = "Hocken", stand_up = "Aufstehen", pistol_idle = "Pistole bereit", sword_idle = "Schwert bereit", arms_folded = "Arme verschränkt", lean_rail = "Am Geländer lehnen", zombie_idle = "Zombie steht",
	stand = "Stehen", sway = "Stehen, wiegt sich", look_around = "Umsehen", wait = "Warten", talk = "Reden", sit_talk = "Reden im Sitzen", phone = "Telefonieren", shake_head = "Kopfschütteln", nod = "Nicken", call_out = "Rufen", gestures = "Gesten",
	stand2 = "Stehen 2", stand3 = "Stehen 3", breathe = "Ruhig atmen", look_around2 = "Umsehen 2", scratch_head = "Am Kopf kratzen", touch_face = "Ans Gesicht fassen", touch_hair = "Haare richten", stretch = "Arme strecken", roll_head = "Kopf kreisen",
	talk2 = "Reden 2", talk3 = "Reden 3", talk4 = "Reden 4", talk5 = "Reden 5", talk_relaxed = "Reden, entspannt", talk_excited = "Reden, aufgeregt", talk_nervous = "Reden, nervös", talk_sad = "Reden, traurig", talk_angry = "Reden, wütend", speech = "Erzählen, frei",
	listen = "Zuhören", listen2 = "Zuhören 2", listen_relaxed = "Zuhören, entspannt", agree = "Zustimmen", agree2 = "Zustimmen 2", disagree = "Ablehnen", disagree2 = "Ablehnen 2", shrug = "Schulterzucken", shrug2 = "Schulterzucken 2", think = "Nachdenken", laugh = "Laut lachen",
	wave = "Winken", wave_high = "Winken mit hohem Arm", cheer = "Jubeln", clap = "Klatschen", present_left = "Nach links zeigen", present_right = "Nach rechts zeigen", moderate = "Moderieren", invite_sit = "Platz anbieten",
	sit_relaxed = "Sitzen, entspannt", sit_wait = "Sitzen, wartet", sit_look_around = "Sitzen, sieht sich um", sit_shrug = "Sitzen, Schulterzucken", sit_think = "Sitzen, denkt nach",
	turn_left_90 = "Links umdrehen, 90°", turn_right_90 = "Rechts umdrehen, 90°", turn_left_180 = "Links umdrehen, 180°", turn_right_180 = "Rechts umdrehen, 180°", turn_left_walk = "Links umdrehen, losgehen", turn_right_walk = "Rechts umdrehen, losgehen",
	walk_curve_left = "Linkskurve gehen", walk_curve_right = "Rechtskurve gehen", walk_stand = "Losgehen und anhalten", run_fast = "Schnell laufen", start_sprint = "Lossprinten", stop_sprint = "Sprint stoppen",
	walk = "Gehen", walk_easy = "Gehen, locker", walk_formal = "Gehen, förmlich", crouch_walk = "Geduckt gehen", walk_carry = "Gehen, trägt etwas", zombie_walk = "Zombie geht", walk_back = "Rückwärts gehen", step_left = "Schritt nach links", step_right = "Schritt nach rechts", start_walk = "Losgehen", stop_walk = "Anhalten", walk_turn_left = "Links abbiegen", walk_turn_right = "Rechts abbiegen", walk_turn_around = "Im Gehen umdrehen", walk_box = "Gehen mit Kiste", walk_to_run = "Vom Gehen ins Laufen",
	jog = "Traben", sprint = "Sprinten", run = "Laufen", run_back = "Rückwärts laufen", skip = "Hopserlauf", run_stop = "Laufen und stoppen", start_run = "Loslaufen", stop_run = "Lauf stoppen", run_turn_left = "Laufen, links", run_turn_right = "Laufen, rechts", run_turn_around = "Laufen, umdrehen", run_jump = "Laufen und springen",
	sit_down = "Hinsetzen", sit_down2 = "Hinsetzen 2", sit = "Sitzen", drive = "Fahren", kneel_work = "Kniend arbeiten", roll = "Rolle", get_up = "Aufrappeln", slide_start = "Rutschen, Anfang", slide = "Rutschen", slide_exit = "Rutschen, Ende", crouch = "In die Hocke", lie_down = "Hinlegen", rise = "Vom Boden aufstehen", crawl = "Kriechen", fall_dead = "Umfallen", hit_chest = "Treffer Brust", hit_head = "Treffer Kopf", knocked_back = "Zurückgeworfen",
	walk_hurt = "Humpeln", walk_hurt2 = "Humpeln 2", walk_sneak = "Schleichen", walk_drunk = "Betrunken gehen", walk_drunk2 = "Betrunken gehen 2", back_off = "Zurückweichen", back_off2 = "Zurückweichen 2", hit_stagger = "Treffer Brust, wankt", hit_shoulder = "Treffer Schulter", hit_leg = "Treffer Bein", fall_back = "Nach hinten stürzen", fall_back2 = "Nach hinten stürzen 2", walk_tired = "Erschöpft gehen", walk_tired2 = "Erschöpft gehen 2", take_cover = "In Deckung gehen", take_cover2 = "In Deckung gehen 2", walk_angry = "Wütend gehen", walk_scared = "Ängstlich gehen", dodge_back = "Nach hinten ausweichen", kneel_up = "Aus dem Knien aufstehen", walk_bruised = "Angeschlagen gehen", run_hurt = "Rennen, hält sich den Bauch", sprint2 = "Sprinten 2", avoid = "Ausweichen, Arme vor dem Kopf",
	reach = "Greifen", pick_up_table = "Vom Tisch nehmen", push = "Schieben", eat = "Essen", open_chest = "Truhe öffnen", throw = "Werfen", harvest = "Ernten", plant = "Pflanzen", water_plants = "Gießen", chop = "Hacken", pick_up_box = "Kiste aufheben", lift_box = "Kiste heben",
	pistol_aim = "Pistole zielen", pistol_aim_up = "Zielen, hoch", pistol_aim_down = "Zielen, tief", pistol_shoot = "Schießen", pistol_reload = "Nachladen", jab = "Schlag links", cross = "Schlag rechts", sword_swing = "Schwerthieb", hook = "Haken", zombie_scratch = "Zombie kratzt", ready = "Kampfbereit", kick_front = "Tritt vorn", kick_round = "Rundtritt", punch_jab = "Boxen links", punch_cross = "Boxen rechts", duck = "Ducken",
	jump_start = "Absprung", jump_air = "In der Luft", jump_land = "Landung", dance = "Tanzen", swim = "Schwimmen", tread_water = "Wasser treten", climb_up = "Hochklettern", ladder = "Leiter hoch und runter", ladder2 = "Leiter hoch und runter 2", hop = "Hüpfen", swing_arms = "Arme schwingen", bow = "Verbeugen", victory = "Jubeln",
}
const BONES := {Hips = "Becken", Spine = "Lende", Chest = "Brust", UpperChest = "Obere Brust", Neck = "Hals", Head = "Kopf", Jaw = "Kiefer", Shoulder = "Schulterblatt", UpperArm = "Oberarm", LowerArm = "Unterarm", Hand = "Hand", UpperLeg = "Oberschenkel", LowerLeg = "Unterschenkel", Foot = "Fuß", Toes = "Zehen", Thumb = "Daumen", Index = "Zeigefinger", Middle = "Mittelfinger", Ring = "Ringfinger", Little = "Kleiner Finger"}


static func t(k: String) -> String:
	var w: Variant = W.get(k)
	if w == null:
		return k.capitalize()
	return w[0 if lang == "de" else 1]


static func feature(n: String) -> String:
	return FEATURES[n][0 if lang == "de" else 1] if FEATURES.has(n) else n.capitalize()


static func detail(n: String) -> String:
	var parts := n.get_slice("/", 1).split("-")
	if lang != "de":
		return " ".join(parts).capitalize()
	var o := PackedStringArray()
	for i in parts.size():
		var w: String = TOKENS.get(parts[i], parts[i])
		if w != "" and not (o.size() > 0 and o[-1] == w):
			o.append(w)
	return " ".join(o).replace("Lach falten", "Lachfalten")


static func expression(n: String) -> String:
	var side := ""
	var b := n
	if n.ends_with("_L") or n.ends_with("_R"):
		b = n.left(-2)
		side = (" links" if n.ends_with("_L") else " rechts") if lang == "de" else (" left" if n.ends_with("_L") else " right")
	return (EXPRESSIONS.get(b, b.capitalize()) if lang == "de" else b.capitalize()) + side


static func clip(n: String) -> String:
	if n.begins_with("@"):
		if n == "@talk":
			return "Reden, passt sich dem Text an" if lang == "de" else "Talking, fits the words"
		if n == "@stand":
			return "Stehen, wie es zur Person passt" if lang == "de" else "Standing in the person's own way"
		if n == "@wait":
			return "Warten, wie es zur Person passt" if lang == "de" else "Waiting in the person's own way"
		if n == "@sit":
			return "Sitzen, wie es zur Person passt" if lang == "de" else "Sitting in the person's own way"
		return ("Gang" if lang == "de" else "Gait")
	# name[_who][_pace]: who = m or w with a number for different people
	var b := n
	var tail := ""
	for k: String in PACES:
		if b.ends_with("_" + k):
			b = b.trim_suffix("_" + k)
			tail = ", " + PACES[k][0 if lang == "de" else 1]
	var at := b.rfind("_")
	var who := b.substr(at + 1)
	if at > 0 and who[0] in ["m", "w"] and (who.length() == 1 or who.substr(1).is_valid_int()):
		b = b.left(at)
		var word: String = [["Frau", "woman"], ["Mann", "man"]][1 if who[0] == "m" else 0][0 if lang == "de" else 1]
		tail = " (%s%s%s)" % [word, " " + who.substr(1) if who.length() > 1 else "", tail]
	return (CLIPS.get(b, b.capitalize()) if lang == "de" else b.capitalize()) + tail


static func bone(n: String) -> String:
	if lang != "de":
		return n.capitalize()
	var side := ""
	var b := n
	for s: String in ["Left", "Right"]:
		if n.begins_with(s):
			side = "links" if s == "Left" else "rechts"
			b = n.trim_prefix(s)
	var tail := ""
	for q: Array in [["Metacarpal", 1], ["Proximal", 1], ["Intermediate", 2], ["Distal", 3]]:
		if b.ends_with(q[0]):
			b = b.trim_suffix(q[0])
			tail = " %d" % q[1]
			if b == "Thumb":
				tail = " %d" % ({"Metacarpal": 1, "Proximal": 2, "Distal": 3}[q[0]])
	return (BONES.get(b, b) + tail + " " + side).strip_edges()
