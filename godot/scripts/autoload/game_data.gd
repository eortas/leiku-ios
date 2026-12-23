extends Node

# Base de datos cargada desde res://data/leiku_data.json
var suspects: Array = []
var rooms: Array = []
var objects: Array = []
var cases: Array = []

var _tex_cache: Dictionary = {}
var _font_cache: Dictionary = {}

# Mapeo exacto de letra de objeto en el binario a sprite o_*.png
const OBJ_SPRITES: Dictionary = {
	"A": "o_terminal.png", "B": "o_servidor.png", "C": "o_planta.png", "D": "o_vending.png",
	"E": "o_mesa.png", "F": "o_caixas.png", "G": "o_sofa.png", "H": "o_capsula.png",
	"I": "o_tapete.png", "J": "o_banco.png", "K": "o_tv.png", "L": "o_candeeiro.png",
	"M": "o_lareira.png", "N": "o_piano.png", "O": "o_estante.png", "P": "o_globo.png",
	"Q": "o_armadura.png", "R": "o_bilhar.png", "S": "o_poltrona.png", "T": "o_malas.png",
	"U": "o_carrinho.png", "V": "o_lavatorio.png", "W": "o_mesagrande.png", "X": "o_vitrina.png",
	"Y": "o_busto.png", "Z": "o_cordao.png",
	"a": "o_cama.png", "b": "o_sofagrande.png", "c": "o_sebe.png", "d": "o_poco.png",
	"e": "o_lampiao.png", "f": "o_relogio.png", "g": "o_cama.png", "h": "o_sofagrande.png",
	"i": "o_leme.png", "j": "o_boia.png", "k": "o_roleta.png", "l": "o_telescopio.png",
	"m": "o_tanque.png", "n": "o_arvore.png", "o": "o_prendas.png", "p": "o_boneco.png",
	"q": "o_treno.png", "r": "o_bola.png", "s": "o_dj.png", "t": "o_tacas.png",
	"u": "o_pufe.png", "v": "o_confeti.png"
}

const LIGHT_OBJS: Dictionary = {"L": true, "M": true, "_": true}

const OUTDOOR_ROOM_IDS: Dictionary = {
	2: true, 6: true, 16: true, 19: true, 25: true, 29: true, 35: true, 39: true,
	41: true, 42: true, 43: true, 44: true, 46: true, 48: true, 49: true, 50: true,
	57: true, 69: true, 75: true, 78: true, 83: true, 88: true
}

const THEMES: Array = [
	{"id": 0, "bg": Color("#0b1020"), "accent": Color("#48e5ff"), "accent2": Color("#ff55c3"), "names": {"fr": "Néon", "es": "Neón", "en": "Neon", "eu": "Neon"}},
	{"id": 1, "bg": Color("#000000"), "accent": Color("#38f9d7"), "accent2": Color("#f857a6"), "names": {"fr": "OLED", "es": "OLED", "en": "OLED", "eu": "OLED"}},
	{"id": 2, "bg": Color("#121215"), "accent": Color("#d4d4d8"), "accent2": Color("#f43f5e"), "names": {"fr": "Noir", "es": "Noir", "en": "Noir", "eu": "Noir"}},
	{"id": 3, "bg": Color("#171126"), "accent": Color("#facc15"), "accent2": Color("#fb7185"), "names": {"fr": "Archives 80", "es": "Archivo 80s", "en": "80s Archive", "eu": "80ko Artxiboa"}},
	{"id": 4, "bg": Color("#1b140f"), "accent": Color("#f59e0b"), "accent2": Color("#ef4444"), "names": {"fr": "Bureau", "es": "Escritorio", "en": "Detective Desk", "eu": "Bulegoa"}},
	{"id": 5, "bg": Color("#111814"), "accent": Color("#4ade80"), "accent2": Color("#f97316"), "names": {"fr": "Abri", "es": "Refugio", "en": "Shelter", "eu": "Bunker"}},
	{"id": 6, "bg": Color("#140b24"), "accent": Color("#22d3ee"), "accent2": Color("#f472b6"), "names": {"fr": "Cyberpunk", "es": "Cyberpunk", "en": "Cyberpunk", "eu": "Cyberpunk"}},
	{"id": 7, "bg": Color("#0d1a24"), "accent": Color("#38bdf8"), "accent2": Color("#fbbf24"), "names": {"fr": "Pirates", "es": "Piratas", "en": "Pirates", "eu": "Piratak"}},
	{"id": 8, "bg": Color("#111b14"), "accent": Color("#86efac"), "accent2": Color("#fde047"), "names": {"fr": "Monde Blocs", "es": "Mundo Bloques", "en": "Block World", "eu": "Bloke Mundua"}},
	{"id": 9, "bg": Color("#21140d"), "accent": Color("#fb923c"), "accent2": Color("#facc15"), "names": {"fr": "Far West", "es": "Salvaje Oeste", "en": "Wild West", "eu": "Mendebalde Basatia"}},
	{"id": 10, "bg": Color("#140f1d"), "accent": Color("#c084fc"), "accent2": Color("#fb7185"), "names": {"fr": "Manoir Hanté", "es": "Mansión Embrujada", "en": "Haunted Mansion", "eu": "Jauregi Sorgindua"}}
]

const UI: Dictionary = {
	"fr": {
		"tap_start": "TOUCHE POUR COMMENCER",
		"choose_lang": "Choisis ta langue",
		"continue": "Continuer",
		"campaign": "Campagne",
		"daily": "Défi du jour",
		"rush": "Rush (10)",
		"themes": "Thèmes",
		"howto": "Tutoriel",
		"settings": "Paramètres",
		"back": "← Retour",
		"chapters_title": "Choisir une affaire",
		"chapters": ["1. Quartier Néon", "2. Le Manoir", "3. Express de Nuit", "4. Le Musée", "5. Jardin d'Hiver", "6. Paquebot Aurora", "7. Base Lunaire", "8. Spéciales", "9. Campagne +"],
		"case_prefix": "Affaire",
		"suspects": "SUSPECTS",
		"clues": "INDICES",
		"victim": "VICTIME",
		"culprit": "COUPABLE",
		"place": "Placer",
		"mark_x": "Marquer X",
		"note": "Note",
		"erase": "Effacer",
		"undo": "Annuler",
		"hint": "Indice",
		"check": "Vérifier",
		"next_case": "Affaire suivante",
		"menu": "Menu",
		"solved_title": "AFFAIRE RÉSOLUE !",
		"paper_header": "LE JOURNAL DE LEIKU",
		"paper_sub": "ÉDITION SPÉCIALE — ENQUÊTE CLÔTURÉE",
		"wrong_tile": "Erreur ! Ce n'est pas sa place.",
		"not_complete": "Place d'abord tous les suspects.",
		"has_errors": "Il y a des erreurs sur le plan.",
		"out_of_lives": "Plus de vies ! On recommence.",
		"no_hints": "Pas d'aide en mode Inspecteur.",
		"language": "Langue",
		"difficulty": "Difficulté",
		"diffs": ["Recrue", "Détective", "Inspecteur"],
		"reset": "Effacer la progression",
		"howto_body": "• Chaque ligne et chaque colonne contient exactement une personne.\n• La victime (bordure rouge) était seule dans une pièce avec le coupable.\n• Touche un suspect à gauche puis sa case sur le plan.\n• Touche un indice à droite pour le barrer.\n• Utilise X pour exclure une case ou Note pour marquer une hypothèse."
	},
	"es": {
		"tap_start": "TOCA PARA EMPEZAR",
		"choose_lang": "Elige el idioma",
		"continue": "Continuar",
		"campaign": "Campaña",
		"daily": "Desafío diario",
		"rush": "Rush (10)",
		"themes": "Temas",
		"howto": "Tutorial",
		"settings": "Ajustes",
		"back": "← Volver",
		"chapters_title": "Elegir caso",
		"chapters": ["1. Distrito Neón", "2. La Mansión", "3. Expreso Nocturno", "4. El Museo", "5. Jardín de Invierno", "6. Crucero Aurora", "7. Base Lunar", "8. Especiales", "9. Campaña +"],
		"case_prefix": "Caso",
		"suspects": "SOSPECHOSOS",
		"clues": "PISTAS",
		"victim": "VÍCTIMA",
		"culprit": "CULPABLE",
		"place": "Colocar",
		"mark_x": "Marcar X",
		"note": "Nota",
		"erase": "Borrar",
		"undo": "Deshacer",
		"hint": "Pista",
		"check": "Comprobar",
		"next_case": "Siguiente caso",
		"menu": "Menú",
		"solved_title": "¡CASO RESUELTO!",
		"paper_header": "EL DIARIO DE LEIKU",
		"paper_sub": "EDICIÓN ESPECIAL — CASO CERRADO",
		"wrong_tile": "¡Error! Ese no es su sitio.",
		"not_complete": "Coloca primero a todos los sospechosos.",
		"has_errors": "Hay errores en el tablero.",
		"out_of_lives": "¡Sin vidas! Volvemos a empezar.",
		"no_hints": "Sin pistas en modo Inspector.",
		"language": "Idioma",
		"difficulty": "Dificultad",
		"diffs": ["Recluta", "Detective", "Inspector"],
		"reset": "Borrar progreso",
		"howto_body": "• En cada fila y en cada columna hay exactamente una persona.\n• La víctima (borde rojo) estaba a solas en una sala con el culpable.\n• Toca un sospechoso a la izquierda y luego su casilla en el plano.\n• Toca cualquier pista a la derecha para tacharla.\n• Usa X para descartar una casilla o Nota para apuntar candidatos."
	},
	"en": {
		"tap_start": "TAP TO START",
		"choose_lang": "Choose your language",
		"continue": "Continue",
		"campaign": "Campaign",
		"daily": "Daily Challenge",
		"rush": "Rush (10)",
		"themes": "Themes",
		"howto": "Tutorial",
		"settings": "Settings",
		"back": "← Back",
		"chapters_title": "Choose a case",
		"chapters": ["1. Neon District", "2. The Manor", "3. Night Express", "4. The Museum", "5. Winter Garden", "6. Aurora Liner", "7. Moon Base", "8. Specials", "9. Campaign +"],
		"case_prefix": "Case",
		"suspects": "SUSPECTS",
		"clues": "CLUES",
		"victim": "VICTIM",
		"culprit": "CULPRIT",
		"place": "Place",
		"mark_x": "Mark X",
		"note": "Note",
		"erase": "Erase",
		"undo": "Undo",
		"hint": "Hint",
		"check": "Check",
		"next_case": "Next case",
		"menu": "Menu",
		"solved_title": "CASE SOLVED!",
		"paper_header": "THE LEIKU CHRONICLE",
		"paper_sub": "SPECIAL EDITION — CASE CLOSED",
		"wrong_tile": "Wrong tile! Try again.",
		"not_complete": "Place all suspects first.",
		"has_errors": "There are mistakes on the board.",
		"out_of_lives": "Out of lives! Restarting case.",
		"no_hints": "No hints in Inspector mode.",
		"language": "Language",
		"difficulty": "Difficulty",
		"diffs": ["Rookie", "Detective", "Inspector"],
		"reset": "Reset progress",
		"howto_body": "• Every row and every column holds exactly one person.\n• The victim (red border) was alone in a room with the culprit.\n• Select a suspect on the left, then tap their tile on the board.\n• Tap any clue on the right to cross it off.\n• Use Mark X to rule out tiles or Note to jot candidates."
	},
	"eu": {
		"tap_start": "UKITU HASTEKO",
		"choose_lang": "Aukeratu hizkuntza",
		"continue": "Jarraitu",
		"campaign": "Kanpaina",
		"daily": "Eguneko erronka",
		"rush": "Rush (10)",
		"themes": "Gaiak",
		"howto": "Tutoriala",
		"settings": "Ezarpenak",
		"back": "← Itzuli",
		"chapters_title": "Aukeratu kasua",
		"chapters": ["1. Neon Barrutia", "2. Jauregia", "3. Gaueko Trena", "4. Museoa", "5. Neguko Lorategia", "6. Aurora Ontzia", "7. Ilargiko Basea", "8. Bereziak", "9. Kanpaina +"],
		"case_prefix": "Kasua",
		"suspects": "SUSMAGARRIAK",
		"clues": "PISTAK",
		"victim": "BIKTIMA",
		"culprit": "ERRUDUNA",
		"place": "Kokatu",
		"mark_x": "X jarri",
		"note": "Oharra",
		"erase": "Ezabatu",
		"undo": "Desegin",
		"hint": "Pista",
		"check": "Egiaztatu",
		"next_case": "Hurrengo kasua",
		"menu": "Menua",
		"solved_title": "KASUA ARGITUTA!",
		"paper_header": "LEIKU EGUNKARIA",
		"paper_sub": "EDIZIO BEREZIA — KASUA ITXITA",
		"wrong_tile": "Akatsa! Ez dago hor.",
		"not_complete": "Kokatu susmagarri guztiak lehenengo.",
		"has_errors": "Akatsak daude taulan.",
		"out_of_lives": "Bizitzarik gabe! Berriro hasiko da.",
		"no_hints": "Ez dago pistarik Inspektore moduan.",
		"language": "Hizkuntza",
		"difficulty": "Zailtasuna",
		"diffs": ["Hasiberria", "Detektibea", "Inspektorea"],
		"reset": "Ezabatu aurrerapena",
		"howto_body": "• Errenkada eta zutabe bakoitzean pertsona bakarra dago.\n• Biktima (ertz gorria) bakarrik zegoen gela batean errudunarekin.\n• Aukeratu susmagarri bat ezkerrean eta ukitu bere laukia taulan.\n• Ukitu edozein pista eskuinean marratzeko.\n• Erabili X laukiak baztertzeko edo Oharra hautagaiak idazteko."
	}
}


func _ready() -> void:
	_load_json_data()


func _load_json_data() -> void:
	var path := "res://data/leiku_data.json"
	if not FileAccess.file_exists(path):
		push_error("No se encontró " + path)
		return
	var txt := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Error al parsear leiku_data.json")
		return
	suspects = parsed.get("suspects", [])
	rooms = parsed.get("rooms", [])
	objects = parsed.get("objects", [])
	cases = parsed.get("cases", [])


func tr_ui(key: String) -> Variant:
	var lang: String = SaveManager.lang
	if not UI.has(lang):
		lang = "fr"
	return UI[lang].get(key, key)


func get_theme_cfg() -> Dictionary:
	var idx: int = clampi(SaveManager.theme_idx, 0, THEMES.size() - 1)
	return THEMES[idx]


func get_img(filename: String) -> Texture2D:
	if filename.is_empty():
		return null
	if _tex_cache.has(filename):
		return _tex_cache[filename]
	var path := "res://assets/img/" + filename
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	_tex_cache[filename] = tex
	return tex


func get_font(filename: String) -> Font:
	if _font_cache.has(filename):
		return _font_cache[filename]
	var path := "res://assets/font/" + filename
	if not ResourceLoader.exists(path):
		return ThemeDB.fallback_font
	var f: Font = load(path)
	_font_cache[filename] = f
	return f


func get_suspect_name(suspect_id: int) -> String:
	if suspect_id < 0 or suspect_id >= suspects.size():
		return "?"
	var names: Dictionary = suspects[suspect_id].get("names", {})
	return str(names.get(SaveManager.lang, names.get("en", "?")))


func get_suspect_quote(suspect_id: int) -> String:
	if suspect_id < 0 or suspect_id >= suspects.size():
		return ""
	var quotes: Dictionary = suspects[suspect_id].get("quotes", {})
	return str(quotes.get(SaveManager.lang, quotes.get("en", "")))


func get_suspect_key(suspect_id: int) -> String:
	if suspect_id < 0 or suspect_id >= suspects.size():
		return ""
	return str(suspects[suspect_id].get("key", ""))


func get_room_name(room_id: int) -> String:
	if room_id < 0 or room_id >= rooms.size():
		return ""
	var names: Dictionary = rooms[room_id].get("names", {})
	return str(names.get(SaveManager.lang, names.get("en", "")))


func get_chapter_cases(chapter_idx: int) -> Array:
	var res: Array = []
	for c in cases:
		if int(c.get("chapter", 0)) == chapter_idx:
			res.append(c)
	return res


func get_daily_case() -> Dictionary:
	if cases.is_empty():
		return {}
	var dt := Time.get_date_dict_from_system()
	var seed_val: int = int(dt["year"]) * 10000 + int(dt["month"]) * 100 + int(dt["day"])
	var idx: int = abs(seed_val * 2654435761) % cases.size()
	return cases[idx]
