extends Control

# Interfaz nativa de Leiku con identidad visual propia: Dossier Burdeos y Crema

const PIN_COLORS: Array[Color] = [
	Color("#8c213d"), Color("#c9884a"), Color("#5c4738"), Color("#6b2d42"),
	Color("#a3552a"), Color("#4a3b40"), Color("#7c5c32"), Color("#991b3a")
]

const CARD_ANGLES: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]

var _root_margin: MarginContainer
var _bg_rect: TextureRect
var _bg_left: TextureRect
var _bg_right: TextureRect
var _bg_dim: ColorRect
var _screen_host: Control
var _toast_label: Label
var _toast_timer: float = 0.0

var _current_case: Dictionary = {}
var _current_mode: String = "campaign" # campaign | daily | rush
var _rush_cases: Array = []
var _rush_idx: int = 0
var _selected_chapter: int = 0
var _selected_suspect: int = 0
var _tool: String = "place" # place | x | note
var _grid_state: Array = []
var _history: Array = []
var _crossed_clues: Dictionary = {}
var _lives: int = 3
var _elapsed: float = 0.0
var _playing: bool = false

var _board_view: BoardView = null
var _polaroid_refs: Array = [] # Array[Dictionary] con referencias a los elementos de cada polaroid
var _status_label: Label = null
var _tool_buttons: Dictionary = {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_shell()
	_apply_safe_area()
	if SaveManager.lang_chosen:
		_show_menu()
	else:
		_show_title()


func _process(delta: float) -> void:
	if _playing:
		_elapsed += delta
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_label:
			_toast_label.visible = false


func _build_shell() -> void:
	_bg_rect = TextureRect.new()
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(_bg_rect)

	# Fondo dividido 2 columnas para la pantalla de juego (tl*.jpg izquierda + ts*.jpg derecha)
	_bg_left = TextureRect.new()
	_bg_left.anchor_left = 0.0
	_bg_left.anchor_right = 0.49
	_bg_left.anchor_top = 0.0
	_bg_left.anchor_bottom = 1.0
	_bg_left.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_left.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_left.visible = false
	add_child(_bg_left)

	_bg_right = TextureRect.new()
	_bg_right.anchor_left = 0.49
	_bg_right.anchor_right = 1.0
	_bg_right.anchor_top = 0.0
	_bg_right.anchor_bottom = 1.0
	_bg_right.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_right.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_right.visible = false
	add_child(_bg_right)

	_bg_dim = ColorRect.new()
	_bg_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_dim.color = Color(0.03, 0.04, 0.09, 0.25)
	add_child(_bg_dim)

	_root_margin = MarginContainer.new()
	_root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root_margin)

	_screen_host = Control.new()
	_screen_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_screen_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root_margin.add_child(_screen_host)

	_toast_label = Label.new()
	_toast_label.visible = false
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_toast_label.offset_top = -62
	_toast_label.offset_bottom = -16
	_toast_label.add_theme_font_override("font", GameData.get_font("Inter-SemiBold.otf"))
	_toast_label.add_theme_font_size_override("font_size", 19)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.16, 0.95)
	sb.border_color = Color("#facc15")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(10)
	_toast_label.add_theme_stylebox_override("normal", sb)
	add_child(_toast_label)


func _apply_safe_area() -> void:
	var pad_l := 14
	var pad_r := 14
	var pad_t := 10
	var pad_b := 10
	if OS.has_feature("mobile"):
		var safe := DisplayServer.get_display_safe_area()
		var win := DisplayServer.window_get_size()
		if win.x > 0 and win.y > 0 and safe.size.x > 0:
			var sx := 1280.0 / float(win.x)
			var sy := 720.0 / float(win.y)
			pad_l = maxi(pad_l, int(safe.position.x * sx))
			pad_t = maxi(pad_t, int(safe.position.y * sy))
			pad_r = maxi(pad_r, int((win.x - safe.end.x) * sx))
			pad_b = maxi(pad_b, int((win.y - safe.end.y) * sy))
	_root_margin.add_theme_constant_override("margin_left", pad_l)
	_root_margin.add_theme_constant_override("margin_right", pad_r)
	_root_margin.add_theme_constant_override("margin_top", pad_t)
	_root_margin.add_theme_constant_override("margin_bottom", pad_b)


func _clear_screen() -> void:
	_playing = false
	_board_view = null
	_polaroid_refs.clear()
	_status_label = null
	_tool_buttons.clear()
	_bg_left.visible = false
	_bg_right.visible = false
	_bg_rect.visible = true
	_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	for child in _screen_host.get_children():
		child.queue_free()


func _show_toast(msg: String) -> void:
	_toast_label.text = msg
	_toast_label.visible = true
	_toast_timer = 2.2


func _make_pill_btn(text: String, bg: Color, border: Color, min_size := Vector2(140, 42), font_sz := 16) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = min_size
	btn.add_theme_font_override("font", GameData.get_font("Inter-SemiBold.otf"))
	btn.add_theme_font_size_override("font_size", font_sz)
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = border
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(11)
	normal.set_content_margin_all(8)
	var hover := normal.duplicate()
	hover.bg_color = bg.lightened(0.14)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_color_override("font_color", Color.WHITE)
	return btn


func _make_icon_btn(icon_file: String, tooltip: String, callback: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(50, 50)
	b.tooltip_text = tooltip
	b.icon = GameData.get_img(icon_file)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.11, 0.20, 0.86)
	sb.border_color = Color(0.45, 0.56, 0.74, 0.65)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(10)
	var hv := sb.duplicate()
	hv.bg_color = Color(0.16, 0.22, 0.36, 0.95)
	hv.border_color = Color("#facc15")
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", hv)
	b.pressed.connect(callback)
	return b


func _set_menu_background() -> void:
	var t_idx := SaveManager.theme_idx
	if t_idx >= 5:
		var tb := GameData.get_img("tb%d.jpg" % (t_idx - 5))
		_bg_rect.texture = tb if tb else GameData.get_img("bg_menu.png")
	else:
		_bg_rect.texture = GameData.get_img("bg_menu.png")
	_bg_dim.color = Color(0.03, 0.04, 0.09, 0.32)


# ============================================================================
# 1. PANTALLA DE PORTADA (bg_title.png)
# ============================================================================
func _show_title() -> void:
	_clear_screen()
	_bg_rect.texture = GameData.get_img("bg_title.png")
	_bg_dim.color = Color(0.02, 0.03, 0.07, 0.18)

	var title_box := VBoxContainer.new()
	title_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title_box.offset_top = 48
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_screen_host.add_child(title_box)

	var logo := Label.new()
	logo.text = "LEIKU"
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_font_override("font", GameData.get_font("Anton.ttf"))
	logo.add_theme_font_size_override("font_size", 112)
	logo.add_theme_color_override("font_color", Color("#fff8e7"))
	logo.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	logo.add_theme_constant_override("shadow_offset_x", 5)
	logo.add_theme_constant_override("shadow_offset_y", 6)
	title_box.add_child(logo)

	var bottom := VBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -175
	bottom.offset_bottom = -20
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 16)
	_screen_host.add_child(bottom)

	var start_wrap := HBoxContainer.new()
	start_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_child(start_wrap)

	var start_btn := _make_pill_btn(str(GameData.tr_ui("tap_start")), Color("#c9186b"), Color("#ffd166"), Vector2(360, 58), 24)
	start_btn.add_theme_font_override("font", GameData.get_font("Anton.ttf"))
	start_btn.pressed.connect(func():
		SaveManager.lang_chosen = true
		SaveManager.write_save()
		_show_menu()
	)
	start_wrap.add_child(start_btn)

	var lang_row := HBoxContainer.new()
	lang_row.alignment = BoxContainer.ALIGNMENT_CENTER
	lang_row.add_theme_constant_override("separation", 10)
	bottom.add_child(lang_row)

	for item in [["fr", "FR"], ["es", "ES"], ["en", "EN"], ["eu", "EU"]]:
		var code: String = item[0]
		var active := SaveManager.lang == code
		var b := _make_pill_btn(
			item[1],
			Color("#1c2640") if active else Color(0.06, 0.08, 0.14, 0.78),
			Color("#facc15") if active else Color(0.45, 0.55, 0.72, 0.5),
			Vector2(74, 38),
			15
		)
		b.pressed.connect(func():
			SaveManager.lang = code
			SaveManager.lang_chosen = true
			SaveManager.write_save()
			_show_title()
		)
		lang_row.add_child(b)


# ============================================================================
# 2. MENÚ PRINCIPAL ESTILO SWITCH (4 paneles inclinados mn_p0..3 + mn_a0..3)
# ============================================================================
func _make_slanted_card(panel_img: String, art_img: String, title_txt: String, sub_txt: String, day_badge: String, callback: Callable) -> Control:
	var wrap := Control.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wrap.custom_minimum_size = Vector2(240, 420)

	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.texture = GameData.get_img(panel_img)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	wrap.add_child(bg)

	var art := TextureRect.new()
	art.texture = GameData.get_img(art_img)
	art.set_anchors_preset(Control.PRESET_CENTER_TOP)
	art.offset_left = -95
	art.offset_right = 95
	art.offset_top = 48
	art.offset_bottom = 260
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	wrap.add_child(art)

	if not day_badge.is_empty():
		var day_l := Label.new()
		day_l.text = day_badge
		day_l.set_anchors_preset(Control.PRESET_FULL_RECT)
		day_l.offset_top = 46
		day_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		day_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		day_l.add_theme_font_override("font", GameData.get_font("Anton.ttf"))
		day_l.add_theme_font_size_override("font_size", 68)
		day_l.add_theme_color_override("font_color", Color("#111827"))
		art.add_child(day_l)

	var txt_v := VBoxContainer.new()
	txt_v.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	txt_v.offset_top = -145
	txt_v.offset_bottom = -32
	txt_v.offset_left = 18
	txt_v.offset_right = -26
	txt_v.alignment = BoxContainer.ALIGNMENT_CENTER
	txt_v.add_theme_constant_override("separation", 4)
	wrap.add_child(txt_v)

	var t_lbl := Label.new()
	t_lbl.text = title_txt.to_upper()
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t_lbl.add_theme_font_override("font", GameData.get_font("Anton.ttf"))
	t_lbl.add_theme_font_size_override("font_size", 32)
	t_lbl.add_theme_color_override("font_color", Color.WHITE)
	t_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	t_lbl.add_theme_constant_override("shadow_offset_x", 2)
	t_lbl.add_theme_constant_override("shadow_offset_y", 3)
	txt_v.add_child(t_lbl)

	var s_lbl := Label.new()
	s_lbl.text = sub_txt
	s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_lbl.add_theme_font_override("font", GameData.get_font("Inter-SemiBold.otf"))
	s_lbl.add_theme_font_size_override("font_size", 15)
	s_lbl.add_theme_color_override("font_color", Color(1, 1, 1, 0.92))
	txt_v.add_child(s_lbl)

	var hit := Button.new()
	hit.set_anchors_preset(Control.PRESET_FULL_RECT)
	hit.flat = true
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit.pressed.connect(callback)
	hit.mouse_entered.connect(func():
		var tw := create_tween()
		tw.tween_property(wrap, "position:y", -10.0, 0.12)
	)
	hit.mouse_exited.connect(func():
		var tw := create_tween()
		tw.tween_property(wrap, "position:y", 0.0, 0.12)
	)
	wrap.add_child(hit)
	return wrap


func _show_menu() -> void:
	_clear_screen()
	_set_menu_background()

	var root_v := VBoxContainer.new()
	root_v.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_v.add_theme_constant_override("separation", 12)
	_screen_host.add_child(root_v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	root_v.add_child(top)

	var title_lbl := Label.new()
	title_lbl.text = "LEIKU"
	title_lbl.add_theme_font_override("font", GameData.get_font("Anton.ttf"))
	title_lbl.add_theme_font_size_override("font_size", 46)
	title_lbl.add_theme_color_override("font_color", Color("#fff8e7"))
	title_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	title_lbl.add_theme_constant_override("shadow_offset_x", 3)
	title_lbl.add_theme_constant_override("shadow_offset_y", 3)
	top.add_child(title_lbl)

	var badge := Label.new()
	badge.text = "   %d / %d  ·  %d XP" % [SaveManager.solved.size(), GameData.cases.size(), SaveManager.xp]
	badge.add_theme_font_override("font", GameData.get_font("Inter-Black.otf"))
	badge.add_theme_font_size_override("font_size", 18)
	badge.add_theme_color_override("font_color", Color("#facc15"))
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(badge)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	var cont_b := _make_pill_btn("▶ " + str(GameData.tr_ui("continue")), Color("#1a243d"), Color("#facc15"), Vector2(170, 48), 17)
	cont_b.pressed.connect(func(): _start_campaign_case(SaveManager.last_case_id))
	top.add_child(cont_b)

	top.add_child(_make_icon_btn("mn_i0.png", str(GameData.tr_ui("themes")), _show_themes))
	top.add_child(_make_icon_btn("mn_i1.png", str(GameData.tr_ui("howto")), _show_howto))
	top.add_child(_make_icon_btn("mn_i2.png", str(GameData.tr_ui("settings")), _show_settings))

	var cards_row := HBoxContainer.new()
	cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cards_row.add_theme_constant_override("separation", 6)
	root_v.add_child(cards_row)

	var today_day := str(Time.get_date_dict_from_system()["day"])
	cards_row.add_child(_make_slanted_card("mn_p0.png", "mn_a0.png", str(GameData.tr_ui("campaign")), "%d / %d" % [SaveManager.solved.size(), GameData.cases.size()], "", _show_chapters))
	cards_row.add_child(_make_slanted_card("mn_p1.png", "mn_a1.png", str(GameData.tr_ui("rush")), "10 casos", "", _start_rush))
	cards_row.add_child(_make_slanted_card("mn_p2.png", "mn_a2.png", str(GameData.tr_ui("daily")), "#%d" % (int(GameData.get_daily_case().get("id", 0)) + 1), today_day, _start_daily))
	cards_row.add_child(_make_slanted_card("mn_p3.png", "mn_a3.png", str(GameData.tr_ui("themes")), "11 estilos", "", _show_themes))


# ============================================================================
# 3. SELECTOR DE CAPÍTULOS Y CASOS
# ============================================================================
func _show_chapters() -> void:
	_clear_screen()
	_set_menu_background()

	var root_v := VBoxContainer.new()
	root_v.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_v.add_theme_constant_override("separation", 12)
	_screen_host.add_child(root_v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	root_v.add_child(top)
	var back_btn := _make_pill_btn(str(GameData.tr_ui("back")), Color("#141c30"), Color("#94a3b8"), Vector2(130, 44), 16)
	back_btn.pressed.connect(_show_menu)
	top.add_child(back_btn)

	var h := Label.new()
	h.text = str(GameData.tr_ui("chapters_title")).to_upper()
	h.add_theme_font_override("font", GameData.get_font("Anton.ttf"))
	h.add_theme_font_size_override("font_size", 34)
	top.add_child(h)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 16)
	root_v.add_child(split)

	var ch_scroll := ScrollContainer.new()
	ch_scroll.custom_minimum_size = Vector2(310, 0)
	ch_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(ch_scroll)

	var ch_list := VBoxContainer.new()
	ch_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch_list.add_theme_constant_override("separation", 8)
	ch_scroll.add_child(ch_list)

	var ch_names: Array = GameData.tr_ui("chapters")
	for i in range(9):
		var c_list := GameData.get_chapter_cases(i)
		var solved_cnt := 0
		for c in c_list:
			if SaveManager.is_case_solved(int(c["id"])):
				solved_cnt += 1
		var active := i == _selected_chapter
		var b := _make_pill_btn(
			"%s  (%d/%d)" % [ch_names[i], solved_cnt, c_list.size()],
			Color("#1f2c4d") if active else Color(0.08, 0.11, 0.19, 0.88),
			Color("#facc15") if active else Color(0.35, 0.45, 0.62, 0.55),
			Vector2(290, 52),
			15
		)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var idx := i
		b.pressed.connect(func():
			_selected_chapter = idx
			_show_chapters()
		)
		ch_list.add_child(b)

	var right_v := VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 12)
	split.add_child(right_v)

	var banner := TextureRect.new()
	banner.texture = GameData.get_img("ch_%d.png" % _selected_chapter)
	banner.custom_minimum_size = Vector2(0, 155)
	banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	banner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	right_v.add_child(banner)

	var case_scroll := ScrollContainer.new()
	case_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_v.add_child(case_scroll)

	var case_grid := GridContainer.new()
	case_grid.columns = 5
	case_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	case_grid.add_theme_constant_override("h_separation", 10)
	case_grid.add_theme_constant_override("v_separation", 10)
	case_scroll.add_child(case_grid)

	for c in GameData.get_chapter_cases(_selected_chapter):
		var cid: int = int(c["id"])
		var solved := SaveManager.is_case_solved(cid)
		var lbl := "%s %d\n%dx%d%s" % [GameData.tr_ui("case_prefix"), cid + 1, int(c["n"]), int(c["n"]), " ✓" if solved else ""]
		var cb := _make_pill_btn(
			lbl,
			Color("#153226") if solved else Color("#121a2d"),
			Color("#4ade80") if solved else Color("#4a6188"),
			Vector2(120, 74),
			15
		)
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.pressed.connect(func(): _start_campaign_case(cid))
		case_grid.add_child(cb)


# ============================================================================
# 4. PANTALLA DE JUEGO 1:1 A 03_theme_pirates.jpg (2 COLUMNAS + POLAROIDS)
# ============================================================================
func _start_campaign_case(case_id: int) -> void:
	if GameData.cases.is_empty():
		return
	_current_mode = "campaign"
	_open_case(GameData.cases[clampi(case_id, 0, GameData.cases.size() - 1)])


func _start_daily() -> void:
	var c := GameData.get_daily_case()
	if not c.is_empty():
		_current_mode = "daily"
		_open_case(c)


func _start_rush() -> void:
	if GameData.cases.is_empty():
		return
	_rush_cases = GameData.cases.duplicate()
	_rush_cases.shuffle()
	_rush_cases = _rush_cases.slice(0, min(10, _rush_cases.size()))
	_rush_idx = 0
	_current_mode = "rush"
	_open_case(_rush_cases[0])


func _build_polaroid_card(slot: int, suspect_id: int, is_victim: bool, clue_text: String) -> Control:
	# Ficha de Expediente (Dossier Burdeos y Crema): tarjeta recta con pestaña superior de archivo,
	# marco carbón/bronce y nota en papel marfil (identidad propia de Leiku, distinta a Polaroids de MurdoSX)
	var card := Control.new()
	card.custom_minimum_size = Vector2(142, 246)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var stack := VBoxContainer.new()
	stack.set_anchors_preset(Control.PRESET_FULL_RECT)
	stack.add_theme_constant_override("separation", 0)
	card.add_child(stack)

	# Pestaña superior de expediente (#01 Nombre)
	var tab_panel := PanelContainer.new()
	var tab_sb := StyleBoxFlat.new()
	tab_sb.bg_color = Color("#7a1c34") if is_victim else Color("#2a1c22")
	tab_sb.border_color = Color("#e6b173")
	tab_sb.border_width_top = 2
	tab_sb.border_width_left = 2
	tab_sb.border_width_right = 2
	tab_sb.corner_radius_top_left = 8
	tab_sb.corner_radius_top_right = 8
	tab_sb.content_margin_left = 6
	tab_sb.content_margin_right = 6
	tab_sb.content_margin_top = 3
	tab_sb.content_margin_bottom = 3
	tab_panel.add_theme_stylebox_override("panel", tab_sb)
	stack.add_child(tab_panel)

	var nm_lbl := Label.new()
	nm_lbl.text = "#%02d · %s" % [slot + 1, GameData.get_suspect_name(suspect_id)]
	nm_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm_lbl.clip_text = true
	nm_lbl.add_theme_font_override("font", GameData.get_font("Inter-Black.otf"))
	nm_lbl.add_theme_font_size_override("font_size", 12)
	nm_lbl.add_theme_color_override("font_color", Color("#f7ebd8"))
	tab_panel.add_child(nm_lbl)

	# Cuerpo del retrato enmarcado en carbón cálido y cobre
	var photo_panel := PanelContainer.new()
	var p_sb := StyleBoxFlat.new()
	p_sb.bg_color = Color("#1b1417")
	p_sb.border_color = Color("#b2294b") if is_victim else Color("#c9884a")
	p_sb.set_border_width_all(3 if is_victim else 2)
	p_sb.set_content_margin_all(5)
	p_sb.shadow_color = Color(0, 0, 0, 0.45)
	p_sb.shadow_size = 5
	p_sb.shadow_offset = Vector2(0, 3)
	photo_panel.add_theme_stylebox_override("panel", p_sb)
	stack.add_child(photo_panel)

	var img_box := Control.new()
	img_box.custom_minimum_size = Vector2(0, 94)
	img_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	photo_panel.add_child(img_box)

	var portrait := TextureRect.new()
	portrait.set_anchors_preset(Control.PRESET_FULL_RECT)
	portrait.texture = GameData.get_img("p_" + GameData.get_suspect_key(suspect_id) + ".png")
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	img_box.add_child(portrait)

	var check_bg := PanelContainer.new()
	check_bg.visible = false
	check_bg.set_anchors_preset(Control.PRESET_CENTER)
	check_bg.offset_left = -26
	check_bg.offset_right = 26
	check_bg.offset_top = -20
	check_bg.offset_bottom = 20
	var chk_sb := StyleBoxFlat.new()
	chk_sb.bg_color = Color("#166534")
	chk_sb.border_color = Color("#f4ead8")
	chk_sb.set_border_width_all(2)
	chk_sb.set_corner_radius_all(6)
	check_bg.add_theme_stylebox_override("panel", chk_sb)
	img_box.add_child(check_bg)

	var check_lbl := Label.new()
	check_lbl.text = "✓"
	check_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	check_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	check_lbl.add_theme_font_override("font", GameData.get_font("Inter-Black.otf"))
	check_lbl.add_theme_font_size_override("font_size", 24)
	check_lbl.add_theme_color_override("font_color", Color("#f4ead8"))
	check_bg.add_child(check_lbl)

	# Nota de pista en papel marfil cálido con borde cobre
	var note_panel := PanelContainer.new()
	note_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var n_sb := StyleBoxFlat.new()
	n_sb.bg_color = Color("#f4ead8")
	n_sb.border_color = Color("#c9884a")
	n_sb.border_width_left = 2
	n_sb.border_width_right = 2
	n_sb.border_width_bottom = 2
	n_sb.corner_radius_bottom_left = 8
	n_sb.corner_radius_bottom_right = 8
	n_sb.set_content_margin_all(6)
	note_panel.add_theme_stylebox_override("panel", n_sb)
	stack.add_child(note_panel)

	var clue_lbl := RichTextLabel.new()
	clue_lbl.bbcode_enabled = true
	clue_lbl.scroll_active = false
	clue_lbl.fit_content = true
	clue_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clue_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clue_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	clue_lbl.add_theme_font_override("normal_font", GameData.get_font("Inter-Medium.otf"))
	clue_lbl.add_theme_font_override("bold_font", GameData.get_font("Inter-Black.otf"))
	clue_lbl.add_theme_font_size_override("normal_font_size", 12)
	clue_lbl.add_theme_font_size_override("bold_font_size", 12)
	clue_lbl.add_theme_color_override("default_color", Color("#24191c"))
	clue_lbl.text = "[center]" + _format_clue_bbcode(clue_text) + "[/center]"
	note_panel.add_child(clue_lbl)

	var hit := Button.new()
	hit.set_anchors_preset(Control.PRESET_FULL_RECT)
	hit.flat = true
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit.pressed.connect(func():
		_selected_suspect = slot
		if _tool == "erase" or _tool == "x":
			_tool = "place"
		_refresh_polaroids()
		_refresh_tool_buttons()
	)
	card.add_child(hit)

	_polaroid_refs.append({
		"slot": slot,
		"is_victim": is_victim,
		"card": card,
		"photo_panel": photo_panel,
		"photo_sb": p_sb,
		"tab_sb": tab_sb,
		"tab_panel": tab_panel,
		"portrait": portrait,
		"check_bg": check_bg,
		"note_sb": n_sb,
		"clue_lbl": clue_lbl
	})
	return card


func _open_case(c_data: Dictionary) -> void:
	_clear_screen()
	var chapter: int = int(c_data.get("chapter", 0))
	var t_idx := SaveManager.theme_idx

	# Fondo escénico 2 columnas exacto a 03_theme_pirates.jpg (tl* izquierda + ts* derecha)
	_bg_rect.visible = false
	_bg_left.visible = true
	_bg_right.visible = true
	if t_idx >= 5:
		var tid := t_idx - 5
		_bg_left.texture = GameData.get_img("tl%d.jpg" % tid)
		_bg_left.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_bg_right.texture = GameData.get_img("ts%d.jpg" % tid)
		_bg_right.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_bg_dim.color = Color(0, 0, 0, 0.06)
	else:
		_bg_left.texture = GameData.get_img("sf_%d.png" % (chapter % 9))
		_bg_left.stretch_mode = TextureRect.STRETCH_TILE
		_bg_right.texture = GameData.get_img("s_%d.png" % (chapter % 9))
		_bg_right.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_bg_dim.color = Color(0.03, 0.04, 0.09, 0.22)

	_current_case = c_data
	_selected_suspect = 0
	_tool = "place"
	_crossed_clues.clear()
	_history.clear()
	_lives = 3
	_elapsed = 0.0
	_playing = true

	var n: int = int(c_data["n"])
	_grid_state.clear()
	for _i in range(n * n):
		_grid_state.append({"suspect": -1, "mark_x": false, "notes": []})

	# División exacta 2 columnas: 49% Izquierda (Polaroids) | 51% Derecha (Tablero)
	var main_split := HBoxContainer.new()
	main_split.set_anchors_preset(Control.PRESET_FULL_RECT)
	main_split.add_theme_constant_override("separation", 14)
	_screen_host.add_child(main_split)

	# ==================== COLUMNA IZQUIERDA (POLAROIDS + CABECERA) ====================
	var left_v := VBoxContainer.new()
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_v.size_flags_stretch_ratio = 0.49
	left_v.add_theme_constant_override("separation", 8)
	main_split.add_child(left_v)

	# Cabecera: [Case 42 · Winter Garden]  [Detective]
	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 10)
	left_v.add_child(hdr_row)

	var case_pill := PanelContainer.new()
	var cp_sb := StyleBoxFlat.new()
	cp_sb.bg_color = Color(0.09, 0.11, 0.17, 0.94)
	cp_sb.border_color = Color("#f59e0b")
	cp_sb.set_border_width_all(2)
	cp_sb.set_corner_radius_all(12)
	cp_sb.content_margin_left = 14
	cp_sb.content_margin_right = 14
	cp_sb.content_margin_top = 5
	cp_sb.content_margin_bottom = 5
	case_pill.add_theme_stylebox_override("panel", cp_sb)
	hdr_row.add_child(case_pill)

	var ch_names: Array = GameData.tr_ui("chapters")
	var ch_clean := str(ch_names[chapter % ch_names.size()])
	if ch_clean.find(". ") != -1:
		ch_clean = ch_clean.substr(ch_clean.find(". ") + 2)

	var pill_h := HBoxContainer.new()
	pill_h.add_theme_constant_override("separation", 8)
	case_pill.add_child(pill_h)

	var num_l := Label.new()
	num_l.text = "%s %d" % [GameData.tr_ui("case_prefix"), int(c_data["id"]) + 1]
	num_l.add_theme_font_override("font", GameData.get_font("Inter-Black.otf"))
	num_l.add_theme_font_size_override("font_size", 21)
	num_l.add_theme_color_override("font_color", Color("#f87171"))
	pill_h.add_child(num_l)

	var ch_l := Label.new()
	ch_l.text = "· " + ch_clean
	ch_l.add_theme_font_override("font", GameData.get_font("Inter-Black.otf"))
	ch_l.add_theme_font_size_override("font_size", 21)
	ch_l.add_theme_color_override("font_color", Color("#fef3c7"))
	pill_h.add_child(ch_l)

	var diffs: Array = GameData.tr_ui("diffs")
	var diff_pill := _make_pill_btn(str(diffs[clampi(SaveManager.diff, 0, diffs.size() - 1)]), Color("#78350f"), Color("#f59e0b"), Vector2(82, 34), 13)
	diff_pill.disabled = true
	hdr_row.add_child(diff_pill)

	# Subtítulo de la víctima (igual que "Someone murdered the Chef...")
	var s_ids: Array = c_data.get("suspects", [])
	var v_idx: int = int(c_data.get("victimIdx", 0))
	var v_name := GameData.get_suspect_name(int(s_ids[v_idx]))
	var prompt_panel := PanelContainer.new()
	var pr_sb := StyleBoxFlat.new()
	pr_sb.bg_color = Color(0.08, 0.10, 0.16, 0.90)
	pr_sb.border_color = Color(0.60, 0.55, 0.45, 0.55)
	pr_sb.set_border_width_all(1)
	pr_sb.set_corner_radius_all(8)
	pr_sb.content_margin_left = 12
	pr_sb.content_margin_right = 12
	pr_sb.content_margin_top = 6
	pr_sb.content_margin_bottom = 6
	prompt_panel.add_theme_stylebox_override("panel", pr_sb)
	left_v.add_child(prompt_panel)

	var prompt_l := Label.new()
	prompt_l.text = "📋  %s: %s · %s" % [GameData.tr_ui("victim"), v_name, GameData.tr_ui("culprit")]
	prompt_l.add_theme_font_override("font", GameData.get_font("Inter-SemiBold.otf"))
	prompt_l.add_theme_font_size_override("font_size", 14)
	prompt_l.add_theme_color_override("font_color", Color("#fef08a"))
	prompt_panel.add_child(prompt_l)

	# Tablón de Polaroids (hasta 4 columnas x 2 filas)
	var board_scroll := ScrollContainer.new()
	board_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_v.add_child(board_scroll)

	var polaroid_grid := GridContainer.new()
	polaroid_grid.columns = 4 if s_ids.size() >= 6 else mini(4, s_ids.size())
	polaroid_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	polaroid_grid.add_theme_constant_override("h_separation", 10)
	polaroid_grid.add_theme_constant_override("v_separation", 16)
	board_scroll.add_child(polaroid_grid)

	var clues_dict: Dictionary = c_data.get("clues", {})
	var clue_arr: Array = clues_dict.get(SaveManager.lang, clues_dict.get("en", []))
	for i in range(s_ids.size()):
		var c_txt := str(clue_arr[i]) if i < clue_arr.size() else ""
		polaroid_grid.add_child(_build_polaroid_card(i, int(s_ids[i]), i == v_idx, c_txt))

	# Barra inferior izquierda de estado de casilla (exacta a "Empty square · Rose Garden · outdoors")
	var status_panel := PanelContainer.new()
	status_panel.add_theme_stylebox_override("panel", cp_sb.duplicate())
	left_v.add_child(status_panel)

	_status_label = Label.new()
	_status_label.text = "..."
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_override("font", GameData.get_font("Inter-SemiBold.otf"))
	_status_label.add_theme_font_size_override("font_size", 14)
	_status_label.add_theme_color_override("font_color", Color("#fef3c7"))
	status_panel.add_child(_status_label)

	# ==================== COLUMNA DERECHA (3 BOTONES + TABLERO) ====================
	var right_v := VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.size_flags_stretch_ratio = 0.51
	right_v.add_theme_constant_override("separation", 6)
	main_split.add_child(right_v)

	# Top bar derecha exacta a 03_theme_pirates.jpg: [💡 Hint] [↩ Undo] [☰ Menu]
	var top_r := HBoxContainer.new()
	top_r.add_theme_constant_override("separation", 10)
	right_v.add_child(top_r)

	var hint_b := _make_pill_btn("💡 " + str(GameData.tr_ui("hint")), Color(0.10, 0.12, 0.19, 0.94), Color("#60a5fa"), Vector2(130, 42), 16)
	hint_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_b.pressed.connect(_give_hint)
	top_r.add_child(hint_b)

	var undo_b := _make_pill_btn("↩ " + str(GameData.tr_ui("undo")), Color(0.10, 0.12, 0.19, 0.94), Color("#64748b"), Vector2(130, 42), 16)
	undo_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	undo_b.pressed.connect(_undo)
	top_r.add_child(undo_b)

	var menu_b := _make_pill_btn("☰ " + str(GameData.tr_ui("menu")), Color(0.10, 0.12, 0.19, 0.94), Color("#f59e0b"), Vector2(130, 42), 16)
	menu_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_b.pressed.connect(func():
		if _current_mode == "campaign":
			_show_chapters()
		else:
			_show_menu()
	)
	top_r.add_child(menu_b)

	# Tablero 2D grande
	_board_view = BoardView.new()
	_board_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board_view.set_case(c_data, _grid_state)
	_board_view.tile_tapped.connect(_on_tile_tap)
	_board_view.tile_long_pressed.connect(_on_tile_long_press)
	_board_view.tile_hovered.connect(_update_status_bar)
	right_v.add_child(_board_view)

	# Barra compacta de herramientas debajo del tablero: Colocar | Marcar X | Nota | Borrar
	var tool_row := HBoxContainer.new()
	tool_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tool_row.add_theme_constant_override("separation", 8)
	right_v.add_child(tool_row)

	var tools_cfg := [
		["place", "👤 " + str(GameData.tr_ui("place")), Color("#38bdf8")],
		["x", "✕ " + str(GameData.tr_ui("mark_x")), Color("#ef4444")],
		["note", "✎ " + str(GameData.tr_ui("note")), Color("#facc15")],
		["erase", "⌫ " + str(GameData.tr_ui("erase")), Color("#94a3b8")]
	]
	for t_cfg in tools_cfg:
		var t_id: String = t_cfg[0]
		var tb := _make_pill_btn(t_cfg[1], Color(0.09, 0.11, 0.17, 0.94), t_cfg[2], Vector2(120, 36), 14)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.pressed.connect(func():
			_tool = t_id
			_refresh_tool_buttons()
		)
		tool_row.add_child(tb)
		_tool_buttons[t_id] = tb

	_refresh_polaroids()
	_refresh_tool_buttons()
	_update_status_bar(0)


func _update_status_bar(cell_idx: int) -> void:
	if _status_label == null or _current_case.is_empty():
		return
	var rooms_str: String = str(_current_case.get("rooms", ""))
	var room_ids: Array = _current_case.get("roomIds", [])
	if cell_idx < 0 or cell_idx >= rooms_str.length():
		return
	var r_idx := int(rooms_str[cell_idx])
	var g_id: int = int(room_ids[r_idx]) if r_idx < room_ids.size() else 0
	var r_name := GameData.get_room_name(g_id)
	var out_tag := " · exterior" if GameData.OUTDOOR_ROOM_IDS.has(g_id) else ""
	var st: Dictionary = _grid_state[cell_idx]
	var who := ""
	if int(st["suspect"]) >= 0:
		var sid: int = int(_current_case["suspects"][int(st["suspect"])])
		who = GameData.get_suspect_name(sid) + " · "
	_status_label.text = "%s%s%s" % [who, r_name, out_tag]


func _refresh_tool_buttons() -> void:
	for k in _tool_buttons.keys():
		var b: Button = _tool_buttons[k]
		if k == _tool:
			b.modulate = Color(1.30, 1.25, 0.95, 1.0)
		else:
			b.modulate = Color(0.75, 0.80, 0.88, 0.82)


func _format_clue_bbcode(raw: String) -> String:
	# Convertimos *palabra* en [b]palabra[/b] para mostrar negritas limpias en las fichas
	var parts := raw.split("*")
	var out := ""
	for i in range(parts.size()):
		if i % 2 == 1:
			out += "[b]" + parts[i] + "[/b]"
		else:
			out += parts[i]
	return out


func _refresh_polaroids() -> void:
	var placed: Dictionary = {}
	for st in _grid_state:
		if int(st["suspect"]) >= 0:
			placed[int(st["suspect"])] = true

	for ref in _polaroid_refs:
		var slot: int = int(ref["slot"])
		var is_victim: bool = bool(ref["is_victim"])
		var is_placed := placed.has(slot)
		var is_sel := (slot == _selected_suspect)

		var p_sb: StyleBoxFlat = ref["photo_sb"]
		var tab_sb: StyleBoxFlat = ref["tab_sb"]
		var n_sb: StyleBoxFlat = ref["note_sb"]
		var portrait: TextureRect = ref["portrait"]
		var check_bg: Control = ref["check_bg"]
		var clue_lbl: RichTextLabel = ref["clue_lbl"]

		check_bg.visible = is_placed
		portrait.modulate = Color(0.55, 0.52, 0.50, 1.0) if is_placed else Color.WHITE

		if is_sel:
			p_sb.border_color = Color("#e6b173")
			p_sb.set_border_width_all(4)
			tab_sb.bg_color = Color("#a85528")
		elif is_victim:
			p_sb.border_color = Color("#b2294b")
			p_sb.set_border_width_all(3)
			tab_sb.bg_color = Color("#7a1c34")
		else:
			p_sb.border_color = Color("#7c6858") if is_placed else Color("#c9884a")
			p_sb.set_border_width_all(2)
			tab_sb.bg_color = Color("#2a1c22")

		n_sb.bg_color = Color("#c8bea9") if is_placed else Color("#f4ead8")
		clue_lbl.add_theme_color_override("default_color", Color("#4a3d38") if is_placed else Color("#24191c"))
		ref["photo_panel"].queue_redraw()
		ref["tab_panel"].queue_redraw()


func _push_history() -> void:
	var snap: Array = []
	for st in _grid_state:
		snap.append({"suspect": st["suspect"], "mark_x": st["mark_x"], "notes": st["notes"].duplicate()})
	_history.append(snap)
	if _history.size() > 50:
		_history.pop_front()


func _undo() -> void:
	if _history.is_empty():
		return
	_grid_state = _history.pop_back()
	_board_view.grid_state = _grid_state
	_board_view.queue_redraw()
	_refresh_polaroids()


func _on_tile_tap(cell_idx: int) -> void:
	if not _playing or cell_idx < 0 or cell_idx >= _grid_state.size():
		return
	_push_history()
	var st: Dictionary = _grid_state[cell_idx]

	if _tool == "erase":
		st["suspect"] = -1
		st["mark_x"] = false
		st["notes"].clear()
	elif _tool == "x":
		st["suspect"] = -1
		st["notes"].clear()
		st["mark_x"] = not bool(st["mark_x"])
	elif _tool == "note":
		if int(st["suspect"]) >= 0:
			return
		st["mark_x"] = false
		var notes: Array = st["notes"]
		if notes.has(_selected_suspect):
			notes.erase(_selected_suspect)
		else:
			notes.append(_selected_suspect)
	else:
		if int(st["suspect"]) == _selected_suspect:
			st["suspect"] = -1
		else:
			var n: int = int(_current_case["n"])
			var sol_r: Array = _current_case["solR"]
			var sol_c: Array = _current_case["solC"]
			var expected_idx := int(sol_r[_selected_suspect]) * n + int(sol_c[_selected_suspect])
			if SaveManager.diff == 1 and cell_idx != expected_idx:
				_lives -= 1
				_board_view.flash_wrong(cell_idx)
				_show_toast(str(GameData.tr_ui("wrong_tile")))
				if _lives <= 0:
					_show_toast(str(GameData.tr_ui("out_of_lives")))
					_open_case(_current_case)
				return
			for other in _grid_state:
				if int(other["suspect"]) == _selected_suspect:
					other["suspect"] = -1
			st["suspect"] = _selected_suspect
			st["mark_x"] = false
			st["notes"].clear()

	_board_view.queue_redraw()
	_refresh_polaroids()
	_update_status_bar(cell_idx)
	_try_auto_win()


func _on_tile_long_press(cell_idx: int) -> void:
	if not _playing or cell_idx < 0 or cell_idx >= _grid_state.size():
		return
	_push_history()
	var st: Dictionary = _grid_state[cell_idx]
	if int(st["suspect"]) >= 0:
		st["suspect"] = -1
	else:
		st["mark_x"] = not bool(st["mark_x"])
		st["notes"].clear()
	_board_view.queue_redraw()
	_refresh_polaroids()
	_update_status_bar(cell_idx)


func _give_hint() -> void:
	if SaveManager.diff == 2:
		_show_toast(str(GameData.tr_ui("no_hints")))
		return
	var n: int = int(_current_case["n"])
	var sol_r: Array = _current_case["solR"]
	var sol_c: Array = _current_case["solC"]
	var target := int(sol_r[_selected_suspect]) * n + int(sol_c[_selected_suspect])
	_board_view.flash_hint(target)


func _try_auto_win() -> void:
	var n: int = int(_current_case["n"])
	var sol_r: Array = _current_case["solR"]
	var sol_c: Array = _current_case["solC"]
	for i in range(n):
		var expected := int(sol_r[i]) * n + int(sol_c[i])
		if int(_grid_state[expected]["suspect"]) != i:
			return
	_on_case_solved()


# ============================================================================
# 5. VICTORIA PERIÓDICO (np_paper.png + pn_*.png + Frak / Playfair / OldBold)
# ============================================================================
func _on_case_solved() -> void:
	_playing = false
	var secs := int(_elapsed)
	var cid: int = int(_current_case["id"])
	var gained := SaveManager.mark_case_solved(cid, secs, _current_mode == "daily")

	if _current_mode == "rush" and _rush_idx + 1 < _rush_cases.size():
		_rush_idx += 1
		_open_case(_rush_cases[_rush_idx])
		return

	var overlay := ColorRect.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.02, 0.03, 0.08, 0.82)
	_screen_host.add_child(overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)

	var paper := TextureRect.new()
	paper.texture = GameData.get_img("np_paper.png")
	paper.custom_minimum_size = Vector2(740, 520)
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.stretch_mode = TextureRect.STRETCH_SCALE
	center.add_child(paper)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	paper.add_child(margin)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	margin.add_child(v)

	var hdr := Label.new()
	hdr.text = str(GameData.tr_ui("paper_header"))
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_override("font", GameData.get_font("Frak.ttf"))
	hdr.add_theme_font_size_override("font_size", 42)
	hdr.add_theme_color_override("font_color", Color("#1a1410"))
	v.add_child(hdr)

	var sub := Label.new()
	sub.text = str(GameData.tr_ui("paper_sub"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_override("font", GameData.get_font("OldBold.ttf"))
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", Color("#4a3828"))
	v.add_child(sub)

	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 24)
	v.add_child(mid)

	var culprit_slot: int = int(_current_case.get("culpritIdx", 0))
	var s_ids: Array = _current_case.get("suspects", [])
	var culprit_id: int = int(s_ids[culprit_slot])
	var culprit_key := GameData.get_suspect_key(culprit_id)

	var portrait := TextureRect.new()
	portrait.texture = GameData.get_img("pn_" + culprit_key + ".png")
	portrait.custom_minimum_size = Vector2(215, 215)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mid.add_child(portrait)

	var info_v := VBoxContainer.new()
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.alignment = BoxContainer.ALIGNMENT_CENTER
	info_v.add_theme_constant_override("separation", 10)
	mid.add_child(info_v)

	var badge := Label.new()
	badge.text = str(GameData.tr_ui("culprit")) + ": " + GameData.get_suspect_name(culprit_id)
	badge.add_theme_font_override("font", GameData.get_font("Playfair.ttf"))
	badge.add_theme_font_size_override("font_size", 28)
	badge.add_theme_color_override("font_color", Color("#8b1e24"))
	info_v.add_child(badge)

	var quote := Label.new()
	quote.text = "«" + GameData.get_suspect_quote(culprit_id) + "»"
	quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quote.add_theme_font_override("font", GameData.get_font("OldItalic.ttf"))
	quote.add_theme_font_size_override("font_size", 19)
	quote.add_theme_color_override("font_color", Color("#2a221c"))
	info_v.add_child(quote)

	var st_lbl := Label.new()
	st_lbl.text = "%02d:%02d  ·  +%d XP" % [secs / 60, secs % 60, gained]
	st_lbl.add_theme_font_override("font", GameData.get_font("Inter-Black.otf"))
	st_lbl.add_theme_font_size_override("font_size", 18)
	st_lbl.add_theme_color_override("font_color", Color("#1a1410"))
	info_v.add_child(st_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	v.add_child(btn_row)

	var menu_b := _make_pill_btn(str(GameData.tr_ui("menu")), Color("#1e293b"), Color("#64748b"), Vector2(180, 46), 17)
	menu_b.pressed.connect(_show_menu)
	btn_row.add_child(menu_b)

	if _current_mode == "campaign" and cid + 1 < GameData.cases.size():
		var nxt_b := _make_pill_btn(str(GameData.tr_ui("next_case")), Color("#8b1e24"), Color("#facc15"), Vector2(220, 46), 17)
		nxt_b.pressed.connect(func(): _start_campaign_case(cid + 1))
		btn_row.add_child(nxt_b)


# ============================================================================
# 6. TEMAS (11 temas tc0..tc10.jpg), TUTORIAL Y AJUSTES
# ============================================================================
func _show_themes() -> void:
	_clear_screen()
	_set_menu_background()

	var root_v := VBoxContainer.new()
	root_v.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_v.add_theme_constant_override("separation", 14)
	_screen_host.add_child(root_v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	root_v.add_child(top)
	var back_b := _make_pill_btn(str(GameData.tr_ui("back")), Color("#141c30"), Color("#94a3b8"), Vector2(130, 44), 16)
	back_b.pressed.connect(_show_menu)
	top.add_child(back_b)
	var h := Label.new()
	h.text = str(GameData.tr_ui("themes")).to_upper() + " (11)"
	h.add_theme_font_override("font", GameData.get_font("Anton.ttf"))
	h.add_theme_font_size_override("font_size", 32)
	top.add_child(h)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(grid)

	for i in range(GameData.THEMES.size()):
		var t: Dictionary = GameData.THEMES[i]
		var t_name: String = str(t["names"].get(SaveManager.lang, t["names"]["en"]))
		var active := i == SaveManager.theme_idx
		var card := _make_pill_btn(
			t_name + (" ✓" if active else ""),
			Color("#1b2742") if active else Color("#101727"),
			Color("#facc15") if active else Color("#475569"),
			Vector2(240, 155),
			17
		)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var preview := GameData.get_img("tc%d.jpg" % i)
		if preview:
			card.icon = preview
			card.expand_icon = true
			card.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			card.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		var idx := i
		card.pressed.connect(func():
			SaveManager.theme_idx = idx
			SaveManager.write_save()
			_show_themes()
		)
		grid.add_child(card)


func _show_howto() -> void:
	_clear_screen()
	_set_menu_background()

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 20)
	_screen_host.add_child(v)

	var back_b := _make_pill_btn(str(GameData.tr_ui("back")), Color("#141c30"), Color("#94a3b8"), Vector2(130, 44), 16)
	back_b.pressed.connect(_show_menu)
	v.add_child(back_b)

	var lbl := Label.new()
	lbl.text = str(GameData.tr_ui("howto_body"))
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_override("font", GameData.get_font("Inter-Medium.otf"))
	lbl.add_theme_font_size_override("font_size", 24)
	v.add_child(lbl)


func _show_settings() -> void:
	_clear_screen()
	_set_menu_background()

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 20)
	_screen_host.add_child(v)

	var back_b := _make_pill_btn(str(GameData.tr_ui("back")), Color("#141c30"), Color("#94a3b8"), Vector2(130, 44), 16)
	back_b.pressed.connect(_show_menu)
	v.add_child(back_b)

	var l_hdr := Label.new()
	l_hdr.text = str(GameData.tr_ui("language")).to_upper()
	l_hdr.add_theme_font_override("font", GameData.get_font("Anton.ttf"))
	l_hdr.add_theme_font_size_override("font_size", 28)
	v.add_child(l_hdr)

	var l_row := HBoxContainer.new()
	l_row.add_theme_constant_override("separation", 12)
	v.add_child(l_row)
	for pair in [["fr", "Français"], ["es", "Castellano"], ["en", "English"], ["eu", "Euskara"]]:
		var code: String = pair[0]
		var active := SaveManager.lang == code
		var b := _make_pill_btn(pair[1], Color("#1f2c4d") if active else Color("#101727"), Color("#facc15") if active else Color("#475569"), Vector2(160, 46), 16)
		b.pressed.connect(func():
			SaveManager.lang = code
			SaveManager.write_save()
			_show_settings()
		)
		l_row.add_child(b)

	var d_hdr := Label.new()
	d_hdr.text = str(GameData.tr_ui("difficulty")).to_upper()
	d_hdr.add_theme_font_override("font", GameData.get_font("Anton.ttf"))
	d_hdr.add_theme_font_size_override("font_size", 28)
	v.add_child(d_hdr)

	var d_row := HBoxContainer.new()
	d_row.add_theme_constant_override("separation", 12)
	v.add_child(d_row)
	var diffs: Array = GameData.tr_ui("diffs")
	for i in range(diffs.size()):
		var active := SaveManager.diff == i
		var b := _make_pill_btn(str(diffs[i]), Color("#1f2c4d") if active else Color("#101727"), Color("#facc15") if active else Color("#475569"), Vector2(180, 46), 16)
		var di := i
		b.pressed.connect(func():
			SaveManager.diff = di
			SaveManager.write_save()
			_show_settings()
		)
		d_row.add_child(b)

	var reset_b := _make_pill_btn(str(GameData.tr_ui("reset")), Color("#450a0a"), Color("#ef4444"), Vector2(260, 48), 16)
	reset_b.pressed.connect(func():
		SaveManager.reset_progress()
		_show_toast("OK")
	)
	v.add_child(reset_b)
