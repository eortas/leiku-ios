extends Control
class_name BoardView

signal tile_tapped(cell_idx: int)
signal tile_long_pressed(cell_idx: int)
signal tile_hovered(cell_idx: int)

var case_data: Dictionary = {}
var grid_state: Array = [] # cada celda: {"suspect": -1, "mark_x": false, "notes": []}
var hint_idx: int = -1
var hint_timer: float = 0.0
var wrong_idx: int = -1
var wrong_timer: float = 0.0
var hover_idx: int = -1

var _zoom: float = 1.0
var _pan: Vector2 = Vector2.ZERO
var _dragging: bool = false
var _drag_moved: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _pan_start: Vector2 = Vector2.ZERO
var _press_time: float = 0.0
var _long_press_fired: bool = false
var _pressed_cell: int = -1
var _touches: Dictionary = {}
var _pinch_start_dist: float = 0.0
var _pinch_start_zoom: float = 1.0


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


func set_case(c_data: Dictionary, state_arr: Array) -> void:
	case_data = c_data
	grid_state = state_arr
	_zoom = 1.0
	_pan = Vector2.ZERO
	hint_idx = -1
	wrong_idx = -1
	hover_idx = 0
	queue_redraw()


func flash_hint(idx: int) -> void:
	hint_idx = idx
	hint_timer = 1.8
	queue_redraw()


func flash_wrong(idx: int) -> void:
	wrong_idx = idx
	wrong_timer = 0.6
	queue_redraw()


func _process(delta: float) -> void:
	var dirty := false
	if hint_timer > 0.0:
		hint_timer -= delta
		if hint_timer <= 0.0:
			hint_idx = -1
		dirty = true
	if wrong_timer > 0.0:
		wrong_timer -= delta
		if wrong_timer <= 0.0:
			wrong_idx = -1
		dirty = true
	if _dragging and not _drag_moved and not _long_press_fired and _pressed_cell >= 0:
		_press_time += delta
		if _press_time >= 0.40:
			_long_press_fired = true
			tile_long_pressed.emit(_pressed_cell)
	if dirty:
		queue_redraw()


func _board_rect() -> Rect2:
	# Margen exacto para eje ROWS (izquierda) y eje COLUMNS (abajo) como en 03_theme_pirates.jpg
	var margin_l := 44.0
	var margin_t := 14.0
	var margin_r := 16.0
	var margin_b := 42.0
	var avail_w := maxf(120.0, size.x - margin_l - margin_r)
	var avail_h := maxf(120.0, size.y - margin_t - margin_b)
	var base_s := minf(avail_w, avail_h)
	var center := Vector2(margin_l + avail_w * 0.5, margin_t + avail_h * 0.5) + _pan
	var scaled_s := base_s * _zoom
	return Rect2(center - Vector2(scaled_s, scaled_s) * 0.5, Vector2(scaled_s, scaled_s))


func _clamp_pan() -> void:
	_zoom = clampf(_zoom, 1.0, 2.5)
	var base_s := minf(size.x - 60.0, size.y - 56.0)
	var max_pan := maxf(0.0, (base_s * _zoom - base_s) * 0.5)
	_pan.x = clampf(_pan.x, -max_pan, max_pan)
	_pan.y = clampf(_pan.y, -max_pan, max_pan)


func _screen_to_cell(pos: Vector2) -> int:
	if case_data.is_empty():
		return -1
	var n: int = int(case_data.get("n", 4))
	var rect := _board_rect()
	if not rect.has_point(pos):
		return -1
	var rel := pos - rect.position
	var col: int = int(floor(rel.x / (rect.size.x / float(n))))
	var row: int = int(floor(rel.y / (rect.size.y / float(n))))
	if row < 0 or row >= n or col < 0 or col >= n:
		return -1
	return row * n + col


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
			if _touches.size() == 2:
				var pts := _touches.values()
				_pinch_start_dist = maxf(pts[0].distance_to(pts[1]), 1.0)
				_pinch_start_zoom = _zoom
				_drag_moved = true
		else:
			_touches.erase(st.index)
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_touches[sd.index] = sd.position
		if _touches.size() == 2:
			var pts := _touches.values()
			var dist: float = pts[0].distance_to(pts[1])
			_zoom = _pinch_start_zoom * (dist / _pinch_start_dist)
			_clamp_pan()
			queue_redraw()
			return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom *= 1.12
			_clamp_pan()
			queue_redraw()
			return
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom *= 0.89
			_clamp_pan()
			queue_redraw()
			return
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging = true
				_drag_moved = false
				_long_press_fired = false
				_press_time = 0.0
				_press_pos = mb.position
				_pan_start = _pan
				_pressed_cell = _screen_to_cell(mb.position)
				if _pressed_cell >= 0:
					hover_idx = _pressed_cell
					tile_hovered.emit(_pressed_cell)
					queue_redraw()
			else:
				var cell := _screen_to_cell(mb.position)
				if _dragging and not _drag_moved and not _long_press_fired and cell >= 0:
					tile_tapped.emit(cell)
				_dragging = false
				_pressed_cell = -1
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			var cell := _screen_to_cell(mb.position)
			if cell >= 0:
				hover_idx = cell
				tile_long_pressed.emit(cell)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var new_hover := _screen_to_cell(mm.position)
		if new_hover >= 0 and new_hover != hover_idx:
			hover_idx = new_hover
			tile_hovered.emit(new_hover)
			queue_redraw()
		if _dragging and _touches.size() <= 1:
			var delta := mm.position - _press_pos
			if delta.length() > 10.0:
				_drag_moved = true
				if _zoom > 1.02:
					_pan = _pan_start + delta
					_clamp_pan()
					queue_redraw()


func _get_floor_tex(g_room_id: int, room_idx: int, tile_var: int, theme_idx: int) -> Texture2D:
	if theme_idx >= 5:
		var t_tex := GameData.get_img("tf%d_%d_%d.png" % [theme_idx - 5, room_idx % 7, tile_var])
		if t_tex:
			return t_tex
	var chap := g_room_id / 10
	var loc := g_room_id % 10
	if chap == 0:
		var t0 := GameData.get_img("f_%d.png" % loc)
		if t0:
			return t0
	else:
		var tc := GameData.get_img("f_%d_%d.png" % [chap, loc])
		if tc:
			return tc
	return GameData.get_img("f_%d.png" % (g_room_id % 10))


func _wall_colors(theme_idx: int) -> Array[Color]:
	# Identidad Leiku Dossier Burdeos y Crema: caoba vino oscuro con bisel cobre/bronce
	if theme_idx in [4, 7, 9]:
		return [Color("#4a2518"), Color("#d49a62"), Color("#241009")]
	return [Color("#361520"), Color("#c9884a"), Color("#18080e")]


func _draw_thick_wall_h(x1: float, x2: float, y: float, thickness: float, cols: Array[Color]) -> void:
	var half := thickness * 0.5
	var r := Rect2(x1 - half, y - half, (x2 - x1) + thickness, thickness)
	draw_rect(r, cols[0], true)
	draw_line(Vector2(x1 - half, y - half), Vector2(x2 + half, y - half), cols[1], 1.6, true)
	draw_line(Vector2(x1 - half, y + half), Vector2(x2 + half, y + half), cols[2], 1.6, true)


func _draw_thick_wall_v(x: float, y1: float, y2: float, thickness: float, cols: Array[Color]) -> void:
	var half := thickness * 0.5
	var r := Rect2(x - half, y1 - half, thickness, (y2 - y1) + thickness)
	draw_rect(r, cols[0], true)
	draw_line(Vector2(x - half, y1 - half), Vector2(x - half, y2 + half), cols[1], 1.6, true)
	draw_line(Vector2(x + half, y1 - half), Vector2(x + half, y2 + half), cols[2], 1.6, true)


func _draw() -> void:
	if case_data.is_empty():
		return
	var n: int = int(case_data.get("n", 4))
	var rooms_str: String = str(case_data.get("rooms", ""))
	var objs_str: String = str(case_data.get("objs", ""))
	var lit_str: String = str(case_data.get("lit", ""))
	var room_ids: Array = case_data.get("roomIds", [])
	var suspect_ids: Array = case_data.get("suspects", [])
	var victim_idx: int = int(case_data.get("victimIdx", 0))
	var windows: Array = case_data.get("windows", [])
	var theme_idx: int = SaveManager.theme_idx

	var rect := _board_rect()
	var cell_sz: float = rect.size.x / float(n)
	var wall_t: float = clampf(cell_sz * 0.11, 6.0, 10.0)
	var wcols := _wall_colors(theme_idx)

	# Sombra exterior suave del tablero sobre el escenario (ts* / s*)
	draw_rect(rect.grow(wall_t * 0.9), Color(0.0, 0.0, 0.0, 0.52), true)

	# Ejes exactos de 03_theme_pirates.jpg: 1..n a la izquierda (ROWS) y 1..n abajo (COLUMNS)
	var coord_font := GameData.get_font("Inter-Black.otf")
	var active_r := hover_idx / n if hover_idx >= 0 else -1
	var active_c := hover_idx % n if hover_idx >= 0 else -1

	for i in range(n):
		# Fila i+1 a la izquierda
		var ry := rect.position.y + (i + 0.5) * cell_sz
		var rx := rect.position.x - 22.0
		var r_rect := Rect2(rx - 12.0, ry - 12.0, 24.0, 24.0)
		var r_active := (i == active_r)
		var r_sb := StyleBoxFlat.new()
		r_sb.bg_color = Color("#8c213d") if r_active else Color(0.11, 0.08, 0.09, 0.92)
		r_sb.border_color = Color("#e6b173") if r_active else Color(0.79, 0.53, 0.29, 0.55)
		r_sb.set_border_width_all(1)
		r_sb.set_corner_radius_all(5)
		draw_style_box(r_sb, r_rect)
		draw_string(coord_font, Vector2(rx - 4.5, ry + 5.0), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#f7ebd8"))

		# Columna i+1 abajo
		var cx := rect.position.x + (i + 0.5) * cell_sz
		var cy := rect.end.y + 18.0
		var c_rect := Rect2(cx - 12.0, cy - 11.0, 24.0, 22.0)
		var c_active := (i == active_c)
		var c_sb := StyleBoxFlat.new()
		c_sb.bg_color = Color("#8c213d") if c_active else Color(0.11, 0.08, 0.09, 0.92)
		c_sb.border_color = Color("#e6b173") if c_active else Color(0.79, 0.53, 0.29, 0.55)
		c_sb.set_border_width_all(1)
		c_sb.set_corner_radius_all(5)
		draw_style_box(c_sb, c_rect)
		draw_string(coord_font, Vector2(cx - 4.5, cy + 5.0), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#f7ebd8"))

	# Etiqueta COLUMNS debajo de los números
	draw_string(coord_font, Vector2(rect.position.x + rect.size.x * 0.5 - 32.0, rect.end.y + 40.0), "COLUMNS", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#e6b173"))

	# Calculamos iluminación real 3x3 alrededor de L, M, _ dentro de la misma sala
	var lit_mask: PackedByteArray = PackedByteArray()
	lit_mask.resize(n * n)
	var has_light := false
	for r in range(n):
		for c in range(n):
			var idx := r * n + c
			if idx < objs_str.length() and GameData.LIGHT_OBJS.has(objs_str[idx]):
				has_light = true
				var rm := rooms_str[idx]
				for dr in range(-1, 2):
					for dc in range(-1, 2):
						var nr := r + dr
						var nc := c + dc
						if nr >= 0 and nr < n and nc >= 0 and nc < n:
							var nidx := nr * n + nc
							if rooms_str[nidx] == rm:
								lit_mask[nidx] = 1

	# 1. Suelos texturizados exactos + iluminación cálida
	var room_cells: Dictionary = {}
	for r in range(n):
		for c in range(n):
			var idx := r * n + c
			var cell_rect := Rect2(rect.position + Vector2(c * cell_sz, r * cell_sz), Vector2(cell_sz + 0.5, cell_sz + 0.5))
			var room_idx: int = int(rooms_str[idx]) if idx < rooms_str.length() else 0
			if not room_cells.has(room_idx):
				room_cells[room_idx] = []
			room_cells[room_idx].append(Vector2(c, r))

			var g_room_id: int = int(room_ids[room_idx]) if room_idx < room_ids.size() else 0
			var tile_var: int = 1 if (idx < lit_str.length() and lit_str[idx] == "1") else 0
			var f_tex := _get_floor_tex(g_room_id, room_idx, tile_var, theme_idx)
			if f_tex:
				draw_texture_rect(f_tex, cell_rect, false)
			else:
				draw_rect(cell_rect, Color("#1a253d"), true)

			if has_light:
				if lit_mask[idx] == 1:
					draw_rect(cell_rect, Color(1.0, 0.94, 0.68, 0.14), true)
				else:
					draw_rect(cell_rect, Color(0.02, 0.04, 0.10, 0.36), true)

			draw_rect(cell_rect, Color(0.0, 0.0, 0.0, 0.18), false, 1.0)

	# 2. Objetos / muebles (soporte muebles dobles de 2 casillas)
	var drawn_multi: Dictionary = {}
	for r in range(n):
		for c in range(n):
			var idx := r * n + c
			if drawn_multi.has(idx) or idx >= objs_str.length():
				continue
			var ch := objs_str[idx]
			if ch == "." or not GameData.OBJ_SPRITES.has(ch):
				continue
			var o_tex := GameData.get_img(GameData.OBJ_SPRITES[ch])
			if o_tex == null:
				continue
			var span_w := 1
			var span_h := 1
			if ch >= "a" and ch <= "z":
				if c + 1 < n and objs_str[idx + 1] == ch and rooms_str[idx + 1] == rooms_str[idx]:
					span_w = 2
					drawn_multi[idx + 1] = true
				elif r + 1 < n and objs_str[idx + n] == ch and rooms_str[idx + n] == rooms_str[idx]:
					span_h = 2
					drawn_multi[idx + n] = true
			var inset := cell_sz * 0.07
			var o_rect := Rect2(
				rect.position + Vector2(c * cell_sz + inset, r * cell_sz + inset),
				Vector2(cell_sz * span_w - inset * 2.0, cell_sz * span_h - inset * 2.0)
			)
			draw_texture_rect(o_tex, Rect2(o_rect.position + Vector2(2, 4), o_rect.size), false, Color(0, 0, 0, 0.32))
			draw_texture_rect(o_tex, o_rect, false, Color(1, 1, 1, 0.98))

	# 3. Muros gruesos 3D con bisel + puertas + ventanas exteriores
	var doors_drawn: Dictionary = {}
	for r in range(n):
		for c in range(n):
			var idx := r * n + c
			var x := rect.position.x + c * cell_sz
			var y := rect.position.y + r * cell_sz
			var rm := rooms_str[idx]
			if r > 0 and rooms_str[idx - n] != rm:
				_draw_thick_wall_h(x, x + cell_sz, y, wall_t, wcols)
				var pair_key := "%s_%s" % [mini(int(rm), int(rooms_str[idx - n])), maxi(int(rm), int(rooms_str[idx - n]))]
				if not doors_drawn.has(pair_key):
					doors_drawn[pair_key] = true
					var dm := cell_sz * 0.25
					draw_rect(Rect2(x + dm, y - wall_t * 0.42, cell_sz - dm * 2.0, wall_t * 0.84), Color("#c2823a"), true)
					draw_rect(Rect2(x + dm, y - wall_t * 0.42, cell_sz - dm * 2.0, wall_t * 0.84), Color("#f6c97a"), false, 1.2)
			if c > 0 and rooms_str[idx - 1] != rm:
				_draw_thick_wall_v(x, y, y + cell_sz, wall_t, wcols)
				var pair_key := "%s_%s" % [mini(int(rm), int(rooms_str[idx - 1])), maxi(int(rm), int(rooms_str[idx - 1]))]
				if not doors_drawn.has(pair_key):
					doors_drawn[pair_key] = true
					var dm := cell_sz * 0.25
					draw_rect(Rect2(x - wall_t * 0.42, y + dm, wall_t * 0.84, cell_sz - dm * 2.0), Color("#c2823a"), true)
					draw_rect(Rect2(x - wall_t * 0.42, y + dm, wall_t * 0.84, cell_sz - dm * 2.0), Color("#f6c97a"), false, 1.2)

	_draw_thick_wall_h(rect.position.x, rect.end.x, rect.position.y, wall_t, wcols)
	_draw_thick_wall_h(rect.position.x, rect.end.x, rect.end.y, wall_t, wcols)
	_draw_thick_wall_v(rect.position.x, rect.position.y, rect.end.y, wall_t, wcols)
	_draw_thick_wall_v(rect.end.x, rect.position.y, rect.end.y, wall_t, wcols)

	# Ventanas exteriores (codificación exacta del binario: 0=TOP, 1=BOTTOM, 2=LEFT, 3=RIGHT)
	for w in windows:
		if w.size() < 3:
			continue
		var wr: int = int(w[0])
		var wc: int = int(w[1])
		var side: int = int(w[2])
		var x := rect.position.x + wc * cell_sz
		var y := rect.position.y + wr * cell_sz
		var m := cell_sz * 0.14
		var wt := wall_t * 0.84
		var win_fill := Color("#fef3c7") if theme_idx in [4, 7, 9] else Color("#60d5ff")
		if side == 0: # TOP
			var wr_r := Rect2(x + m, y - wt * 0.5, cell_sz - m * 2.0, wt)
			draw_rect(wr_r, win_fill, true)
			draw_rect(wr_r, Color.WHITE, false, 1.4)
			draw_line(Vector2(x + cell_sz * 0.5, wr_r.position.y), Vector2(x + cell_sz * 0.5, wr_r.end.y), wcols[0], 2.0)
		elif side == 1: # BOTTOM
			var wr_r := Rect2(x + m, y + cell_sz - wt * 0.5, cell_sz - m * 2.0, wt)
			draw_rect(wr_r, win_fill, true)
			draw_rect(wr_r, Color.WHITE, false, 1.4)
			draw_line(Vector2(x + cell_sz * 0.5, wr_r.position.y), Vector2(x + cell_sz * 0.5, wr_r.end.y), wcols[0], 2.0)
		elif side == 2: # LEFT
			var wr_r := Rect2(x - wt * 0.5, y + m, wt, cell_sz - m * 2.0)
			draw_rect(wr_r, win_fill, true)
			draw_rect(wr_r, Color.WHITE, false, 1.4)
			draw_line(Vector2(wr_r.position.x, y + cell_sz * 0.5), Vector2(wr_r.end.x, y + cell_sz * 0.5), wcols[0], 2.0)
		elif side == 3: # RIGHT
			var wr_r := Rect2(x + cell_sz - wt * 0.5, y + m, wt, cell_sz - m * 2.0)
			draw_rect(wr_r, win_fill, true)
			draw_rect(wr_r, Color.WHITE, false, 1.4)
			draw_line(Vector2(wr_r.position.x, y + cell_sz * 0.5), Vector2(wr_r.end.x, y + cell_sz * 0.5), wcols[0], 2.0)

	# 4. Sospechosos colocados, X roja, notas y cursor amarillo
	for idx in range(min(grid_state.size(), n * n)):
		var r := idx / n
		var c := idx % n
		var cell_rect := Rect2(rect.position + Vector2(c * cell_sz, r * cell_sz), Vector2(cell_sz, cell_sz))
		var st: Dictionary = grid_state[idx]
		var sus_slot: int = int(st.get("suspect", -1))

		if sus_slot >= 0 and sus_slot < suspect_ids.size():
			var sid: int = int(suspect_ids[sus_slot])
			var key := GameData.get_suspect_key(sid)
			var p_tex := GameData.get_img("p_" + key + ".png")
			var pad := cell_sz * 0.10
			var p_rect := Rect2(cell_rect.position + Vector2(pad, pad), cell_rect.size - Vector2(pad * 2.0, pad * 2.0))
			var is_victim := (sus_slot == victim_idx)
			var frame_col: Color = Color("#ef4444") if is_victim else Color("#1f2937")
			draw_rect(p_rect.grow(2.5), Color("#f8f5ee"), true)
			if p_tex:
				draw_texture_rect(p_tex, p_rect, false)
			draw_rect(p_rect.grow(2.5), frame_col, false, 2.5)
		elif bool(st.get("mark_x", false)):
			var m := cell_sz * 0.30
			var x_col := Color("#dc2626")
			draw_line(cell_rect.position + Vector2(m, m), cell_rect.end - Vector2(m, m), x_col, 4.8, true)
			draw_line(Vector2(cell_rect.end.x - m, cell_rect.position.y + m), Vector2(cell_rect.position.x + m, cell_rect.end.y - m), x_col, 4.8, true)
		else:
			var notes: Array = st.get("notes", [])
			if not notes.is_empty():
				var cols_n := 3
				var pad := cell_sz * 0.06
				var gap := 2.0
				var mini_sz := clampf(cell_sz * 0.26, 12.0, 26.0)
				for ni in range(mini(notes.size(), 9)):
					var n_slot := int(notes[ni])
					if n_slot < 0 or n_slot >= suspect_ids.size():
						continue
					var sid: int = int(suspect_ids[n_slot])
					var n_tex := GameData.get_img("p_" + GameData.get_suspect_key(sid) + ".png")
					var mr := ni / cols_n
					var mc := ni % cols_n
					var m_rect := Rect2(
						cell_rect.position + Vector2(pad + mc * (mini_sz + gap), pad + mr * (mini_sz + gap)),
						Vector2(mini_sz, mini_sz)
					)
					var m_col := Color("#ef4444") if n_slot == victim_idx else Color("#facc15")
					draw_rect(m_rect, Color(0.05, 0.07, 0.12, 0.85), true)
					if n_tex:
						draw_texture_rect(n_tex, m_rect, false, Color(1, 1, 1, 0.94))
					draw_rect(m_rect, m_col, false, 1.2)

		if idx == hover_idx:
			draw_rect(cell_rect.grow(-wall_t * 0.52), Color("#e6b173"), false, 3.2)
		if idx == hint_idx and hint_timer > 0.0:
			draw_rect(cell_rect, Color(0.90, 0.69, 0.45, 0.42), true)
			draw_rect(cell_rect, Color("#e6b173"), false, 4.0)
		if idx == wrong_idx and wrong_timer > 0.0:
			draw_rect(cell_rect, Color(0.75, 0.14, 0.28, 0.48), true)
			draw_rect(cell_rect, Color("#e11d48"), false, 4.0)

	# 5. Pastillas editoriales burdeos-carbón con borde cobre para los nombres de sala
	var pill_font := GameData.get_font("Inter-SemiBold.otf")
	var pill_sz := clampi(int(cell_sz * 0.15), 10, 13)
	for room_idx in room_cells.keys():
		var g_room_id: int = int(room_ids[int(room_idx)]) if int(room_idx) < room_ids.size() else 0
		var r_name := GameData.get_room_name(g_room_id)
		if r_name.is_empty():
			continue
		var cells: Array = room_cells[room_idx]
		var sum_x := 0.0
		var max_y := -1.0
		for cp in cells:
			sum_x += cp.x
			if cp.y > max_y:
				max_y = cp.y
		var avg_x: float = sum_x / float(cells.size())
		var anchor_pt := rect.position + Vector2((avg_x + 0.5) * cell_sz, (max_y + 1.0) * cell_sz - 6.0)
		var text_sz := pill_font.get_string_size(r_name, HORIZONTAL_ALIGNMENT_LEFT, -1, pill_sz)
		var pill_w := text_sz.x + 14.0
		var pill_h := text_sz.y + 5.0
		var pill_rect := Rect2(anchor_pt - Vector2(pill_w * 0.5, pill_h * 0.5), Vector2(pill_w, pill_h))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.13, 0.07, 0.10, 0.94)
		sb.border_color = Color("#c9884a")
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(6)
		draw_style_box(sb, pill_rect)
		draw_string(pill_font, Vector2(pill_rect.position.x + 7.0, pill_rect.end.y - 4.5), r_name, HORIZONTAL_ALIGNMENT_LEFT, -1, pill_sz, Color("#f7ebd8"))
