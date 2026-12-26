extends Node2D

const BOARD_X := 54.0
const BOARD_Y := 390.0
const CELL := 153.0
const TYPES := ["Swordsman", "Archer", "Mage", "Guard", "Mini P.E.K.K.A"]
const COSTS := [2, 2, 3, 2, 4]
const COLORS := [Color("#e9b34c"), Color("#65b9e8"), Color("#b58bea"), Color("#65c88b"), Color("#e47768")]
const NAMES := ["SWORD", "ARCHER", "MAGE", "GUARD", "P.E.K.K.A"]

var coins := 6
var round_no := 1
var wins := 0
var losses := 0
var phase := "prepare"
var selected_type := -1
var player_units: Array[Dictionary] = []
var enemy_units: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var battle_clock := 0.0
var battle_duration := 8.0
var result_text := ""
var shop := [0, 1, 2]
var rng := RandomNumberGenerator.new()
var pulse := 0.0
var last_result := ""

func _ready() -> void:
	rng.randomize()
	_roll_shop()
	queue_redraw()

func _process(delta: float) -> void:
	pulse += delta
	if phase == "battle":
		battle_clock += delta
		_update_battle(delta)
		if battle_clock >= battle_duration:
			_finish_battle()
	queue_redraw()

func _draw() -> void:
	var s := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, s), Color("#101a2b"))
	for i in range(7):
		var x := 60.0 + i * 105.0
		draw_circle(Vector2(x, 260 + sin(pulse + i) * 12), 42, Color(0.24, 0.42, 0.57, 0.07))
	_draw_header()
	_draw_board()
	_draw_shop()
	_draw_footer()
	if phase == "battle":
		_draw_battle_overlay()
	elif phase == "result":
		_draw_result()

func _draw_header() -> void:
	draw_string(ThemeDB.fallback_font, Vector2(34, 58), "ШАЛАШОВКИ", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color("#f8d98b"))
	draw_string(ThemeDB.fallback_font, Vector2(36, 91), "OFFLINE ARENA  •  PROTOTYPE", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#9db2c9"))
	_panel(Rect2(34, 116, 652, 110), Color("#1b2b42"))
	draw_string(ThemeDB.fallback_font, Vector2(56, 154), "ROUND %d" % round_no, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color.WHITE)
	draw_string(ThemeDB.fallback_font, Vector2(56, 190), "Wins %d     Losses %d" % [wins, losses], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#b8c9dc"))
	_panel(Rect2(492, 132, 170, 64), Color("#34465d"))
	draw_string(ThemeDB.fallback_font, Vector2(516, 173), "✦  %d" % coins, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("#ffda70"))

func _draw_board() -> void:
	_panel(Rect2(34, 250, 652, 710), Color("#1a2a3e"))
	draw_string(ThemeDB.fallback_font, Vector2(58, 292), "YOUR ARMY", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("#82d8a2"))
	draw_string(ThemeDB.fallback_font, Vector2(58, 337), "ENEMY", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#e58d83"))
	for row in range(4):
		for col in range(4):
			var rect := Rect2(BOARD_X + col * CELL, BOARD_Y + row * CELL, CELL - 7, CELL - 7)
			var own := row >= 2
			var base := Color("#345b55") if own else Color("#4b4659")
			if phase == "battle":
				base = Color("#40515d")
			draw_rect(rect, base, true, 12)
			draw_rect(rect, Color(1,1,1,0.10), false, 2, true)
			if own and phase == "prepare":
				draw_circle(rect.position + Vector2(15, 15), 3, Color("#b4dfbd", 0.35))
	for u in enemy_units:
		_draw_unit(u, true)
	for u in player_units:
		_draw_unit(u, false)
	if selected_type >= 0 and phase == "prepare":
		draw_string(ThemeDB.fallback_font, Vector2(55, 1000), "Selected: %s — tap an empty green tile" % TYPES[selected_type], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("#ffe39a"))

func _draw_unit(u: Dictionary, enemy: bool) -> void:
	var pos: Vector2 = u.pos
	var color: Color = u.color
	var bob := sin(pulse * 4.0 + float(u.get("seed", 0))) * 3.0
	var center := pos + Vector2(0, bob)
	draw_ellipse(center + Vector2(0, 39), Vector2(45, 14), Color(0,0,0,0.30))
	draw_circle(center + Vector2(0, 8), 36, color.darkened(0.35))
	draw_circle(center + Vector2(0, 1), 32, color)
	draw_circle(center + Vector2(-10, -5), 4, Color("#17202b"))
	draw_circle(center + Vector2(10, -5), 4, Color("#17202b"))
	draw_arc(center + Vector2(0, 3), 10, 0.25, 2.9, 12, Color("#17202b"), 2.5)
	if u.kind == 1:
		draw_line(center + Vector2(22, -18), center + Vector2(37, 18), Color("#e9d7a1"), 5)
	elif u.kind == 2:
		draw_circle(center + Vector2(0, -39), 10, Color("#bdeaff"))
	elif u.kind == 4:
		draw_rect(Rect2(center + Vector2(-22,-45), Vector2(44, 9)), Color("#dce3e8"), true, 4)
	var hp := float(u.hp) / float(u.max_hp)
	draw_rect(Rect2(center + Vector2(-34, -55), Vector2(68, 8)), Color("#202b38"), true, 4)
	draw_rect(Rect2(center + Vector2(-34, -55), Vector2(68 * hp, 8)), Color("#79db86") if hp > 0.35 else Color("#e76b65"), true, 4)
	if enemy:
		draw_circle(center + Vector2(0, 43), 5, Color("#f18a7e"))

func _draw_shop() -> void:
	_panel(Rect2(34, 982, 652, 184), Color("#1b2b42"))
	draw_string(ThemeDB.fallback_font, Vector2(55, 1018), "MINI SHOP", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#f5d78c"))
	for i in range(3):
		var x := 52 + i * 207
		var kind: int = shop[i]
		var rect := Rect2(x, 1034, 190, 112)
		draw_rect(rect, Color("#34465d"), true, 12)
		draw_circle(Vector2(x + 33, 1076), 19, COLORS[kind])
		draw_string(ThemeDB.fallback_font, Vector2(x + 61, 1068), NAMES[kind], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
		draw_string(ThemeDB.fallback_font, Vector2(x + 61, 1095), "Cost %d" % COSTS[kind], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#ffda70"))
		draw_string(ThemeDB.fallback_font, Vector2(x + 15, 1130), "TAP TO SELECT", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#a9bed3"))

func _draw_footer() -> void:
	if phase == "prepare":
		_button(Rect2(34, 1182, 652, 72), "START BATTLE", Color("#d58b42"))
	elif phase == "battle":
		_button(Rect2(34, 1182, 652, 72), "BATTLE IN PROGRESS...", Color("#53677b"))
	else:
		_button(Rect2(34, 1182, 652, 72), "CONTINUE", Color("#4b9d78"))

func _draw_battle_overlay() -> void:
	var t := clampf(battle_clock / battle_duration, 0.0, 1.0)
	draw_rect(Rect2(60, 302, 600, 12), Color("#26394c"), true, 6)
	draw_rect(Rect2(60, 302, 600 * t, 12), Color("#f2c56c"), true, 6)
	draw_string(ThemeDB.fallback_font, Vector2(60, 286), "AUTO BATTLE", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("#ffe1a0"))

func _draw_result() -> void:
	draw_rect(Rect2(48, 475, 624, 245), Color("#101b2c", 0.94), true, 24)
	draw_rect(Rect2(48, 475, 624, 245), Color("#f2d18a"), false, 3, true)
	draw_string(ThemeDB.fallback_font, Vector2(360, 555), result_text, HORIZONTAL_ALIGNMENT_CENTER, -1, 38, Color("#ffe19a"))
	draw_string(ThemeDB.fallback_font, Vector2(360, 605), "Your army is ready for the next round.", HORIZONTAL_ALIGNMENT_CENTER, -1, 17, Color("#c4d2e0"))

func _panel(r: Rect2, c: Color) -> void:
	draw_rect(r, c, true, 18)
	draw_rect(r, Color(1,1,1,0.08), false, 2, true)

func _button(r: Rect2, label: String, c: Color) -> void:
	draw_rect(r, c, true, 18)
	draw_rect(r, Color(1,1,1,0.20), false, 2, true)
	draw_string(ThemeDB.fallback_font, Vector2(r.position.x + r.size.x/2, r.position.y + 45), label, HORIZONTAL_ALIGNMENT_CENTER, -1, 25, Color("#fff8e9"))

func draw_ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
	for i in range(12):
		var a := TAU * float(i) / 12.0
		var b := TAU * float(i+1) / 12.0
		draw_colored_polygon(PackedVector2Array([center, center + Vector2(cos(a)*radii.x, sin(a)*radii.y), center + Vector2(cos(b)*radii.x, sin(b)*radii.y)]), color)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		_handle_tap(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_tap(event.position)

func _handle_tap(p: Vector2) -> void:
	if p.y >= 1180:
		if phase == "prepare":
			_start_battle()
		elif phase == "result":
			_next_round()
		return
	if phase != "prepare":
		return
	if p.y >= 1030 and p.y <= 1165:
		var slot := int((p.x - 45) / 207.0)
		if slot >= 0 and slot < 3:
			var kind: int = shop[slot]
			if coins >= COSTS[kind]:
				selected_type = kind
			return
	if p.y >= BOARD_Y and p.y < BOARD_Y + CELL * 4 and p.x >= BOARD_X and p.x < BOARD_X + CELL * 4:
		var col := int((p.x - BOARD_X) / CELL)
		var row := int((p.y - BOARD_Y) / CELL)
		if row < 2:
			return
		var idx := _unit_at(col, row)
		if idx >= 0:
			var u: Dictionary = player_units[idx]
			coins += int(u.cost)
			player_units.remove_at(idx)
			return
		if selected_type >= 0:
			var kind := selected_type
			var cost: int = COSTS[kind]
			if coins >= cost:
				coins -= cost
				player_units.append(_make_unit(kind, Vector2(BOARD_X + col*CELL + 73, BOARD_Y + row*CELL + 65), false))
				selected_type = -1
				_roll_shop()
				return

func _unit_at(col: int, row: int) -> int:
	var target := Vector2(BOARD_X + col*CELL + 73, BOARD_Y + row*CELL + 65)
	for i in range(player_units.size()):
		if player_units[i].pos.distance_to(target) < 10:
			return i
	return -1

func _make_unit(kind: int, pos: Vector2, enemy: bool) -> Dictionary:
	var hp: int = [85, 58, 52, 110, 125][kind] + round_no * 4
	return {"kind":kind, "pos":pos, "home":pos, "hp":hp, "max_hp":hp, "damage":[18,14,24,12,32][kind], "range": kind == 1 or kind == 2, "cooldown":rng.randf_range(0.2,1.0), "color":COLORS[kind], "cost":COSTS[kind], "seed":rng.randf()}

func _roll_shop() -> void:
	shop.clear()
	for i in range(3):
		shop.append(rng.randi_range(0, TYPES.size()-1))

func _start_battle() -> void:
	if player_units.is_empty():
		player_units.append(_make_unit(0, Vector2(BOARD_X + CELL*1.5, BOARD_Y + CELL*3.5), false))
	coins += 1
	enemy_units.clear()
	var count := mini(2 + round_no, 6)
	for i in range(count):
		var kind := rng.randi_range(0, TYPES.size()-1)
		var col := i % 4
		var row := int(i / 4)
		enemy_units.append(_make_unit(kind, Vector2(BOARD_X + col*CELL + 73, BOARD_Y + row*CELL + 65), true))
	phase = "battle"
	battle_clock = 0.0
	result_text = ""

func _update_battle(delta: float) -> void:
	for side in [player_units, enemy_units]:
		var opponents: Array = enemy_units if side == player_units else player_units
		for u in side:
			if u.hp <= 0 or opponents.is_empty():
				continue
			var target: Dictionary = _nearest(u, opponents)
			if target.is_empty():
				continue
			var distance: float = u.pos.distance_to(target.pos)
			var reach := 115.0 if u.range else 78.0
			if distance > reach:
				var direction: Vector2 = (target.pos - u.pos).normalized()
				u.pos += direction * minf(75.0 * delta, distance - reach)
			else:
				u.cooldown -= delta
				if u.cooldown <= 0:
					target.hp -= u.damage
					u.cooldown = 0.85
					_spawn_hit(target.pos)
	for u in player_units:
		u.hp = maxf(0, u.hp)
	for u in enemy_units:
		u.hp = maxf(0, u.hp)
	player_units = player_units.filter(func(u): return u.hp > 0)
	enemy_units = enemy_units.filter(func(u): return u.hp > 0)
	for p in particles:
		p.life -= delta
	particles = particles.filter(func(p): return p.life > 0)

func _nearest(u: Dictionary, group: Array) -> Dictionary:
	var best: Dictionary = {}
	var best_d := INF
	for other in group:
		var d: float = u.pos.distance_to(other.pos)
		if d < best_d:
			best_d = d
			best = other
	return best

func _spawn_hit(pos: Vector2) -> void:
	particles.append({"pos":pos, "life":0.22})

func _finish_battle() -> void:
	phase = "result"
	var player_score := player_units.size()
	var enemy_score := enemy_units.size()
	if player_score >= enemy_score:
		wins += 1
		coins += 3
		result_text = "VICTORY!"
	else:
		losses += 1
		coins += 2
		result_text = "DEFEAT"
	for u in player_units:
		u.pos = u.home
		u.hp = u.max_hp
	for u in enemy_units:
		u.pos = u.home
		u.hp = u.max_hp

func _next_round() -> void:
	round_no += 1
	coins = mini(coins + 3, 12)
	player_units.clear()
	enemy_units.clear()
	selected_type = -1
	_roll_shop()
	phase = "prepare"
