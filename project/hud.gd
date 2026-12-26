extends Node2D
## Touch sticks, keyboard and mouse, and everything drawn on top of the game.

const GOLD := Color("f2cf6b")
const NAVY := Color("0e1430")
const RED := Color("ff5468")
const BLUE := Color("5db7ff")
const INK := Color("eef2ff")
const DIM := Color("b4bfe4")

var touch := false
var move_id := -1
var move_from := Vector2.ZERO
var move_at := Vector2.ZERO
var aim_id := -1
var aim_from := Vector2.ZERO
var aim_at := Vector2.ZERO
var mouse_fire := false
var bot_move := Vector2.ZERO
var bot_move2 := Vector2.ZERO
var bot_fire := false
var pad_used := false    # Show which button a controller is on
var _pad_rest := true    # The stick went back to the middle
var _screen := ""
var font: Font

@onready var g: Node = get_node("../..")

var stick_r: float:
	get: return g.save.STICKS[g.save.stick]


func _ready() -> void:
	font = ThemeDB.fallback_font
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _process(_dt: float) -> void:
	queue_redraw()
	var now: String = g.menus.screen() + str(g.state) + str(g.picker)
	if now != _screen:
		_screen = now
		g.menus.focus = 0


func view() -> Vector2:
	return get_viewport_rect().size


func reset_sticks() -> void:
	move_id = -1
	aim_id = -1
	mouse_fire = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		reset_sticks()
		if g.state in [g.State.PLAY, g.State.CLEAR] and not OS.has_feature("editor"):
			g.toggle_pause()


# --- Controls ---

func _input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		touch = true
		if ev.pressed and not ev.canceled:
			if _tap(ev.position):
				return
			if g.state != g.State.PLAY and g.state != g.State.CLEAR:
				return
			if (ev.position.x < view().x / 2.0) != (g.save.swap and not shared()):
				if move_id < 0:
					move_id = ev.index
					move_from = ev.position
					move_at = ev.position
			elif aim_id < 0:
				aim_id = ev.index
				aim_from = ev.position
				aim_at = ev.position
		elif ev.index == move_id:
			move_id = -1
		elif ev.index == aim_id:
			aim_id = -1
	elif ev is InputEventScreenDrag:
		if ev.index == move_id:
			move_at = ev.position
			# The stick follows a thumb that goes too far.
			if move_at.distance_to(move_from) > stick_r:
				move_from = move_at + (move_from - move_at).normalized() * stick_r
		elif ev.index == aim_id:
			aim_at = ev.position
			if aim_at.distance_to(aim_from) > stick_r:
				aim_from = aim_at + (aim_from - aim_at).normalized() * stick_r
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			touch = false
			mouse_fire = not _tap(ev.position)
		else:
			mouse_fire = false
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed: g.roll(0)
	elif ev is InputEventJoypadButton and ev.pressed: _pad_button(ev)
	elif ev is InputEventJoypadMotion: _pad_stick(ev)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_1, KEY_2, KEY_3: g.pick_card(ev.keycode - KEY_1)
			KEY_ESCAPE: g.menus.back()
			KEY_P: g.toggle_pause()
			KEY_M: _toggle_sound()
			KEY_R: g.reload()
			KEY_SHIFT:
				g.roll(1 if ev.location == KEY_LOCATION_RIGHT else 0)
			KEY_CTRL:
				g.roll(1)
			KEY_ENTER, KEY_SPACE:
				if not g.menus.is_open(): g.roll(1 if ev.keycode == KEY_ENTER else 0)
				elif g.menus.screen() == "title": g.menus.press("play")
				elif g.menus.screen() == "mode": g.menus.press("power" if g.power else "fresh")
				elif g.menus.screen() == "dead": g.menus.press("again")


func _toggle_sound() -> void:
	g.save.muted = not g.save.muted
	g.save.store()


## Handles buttons. Returns true if the tap was used.
func _tap(p: Vector2) -> bool:
	if _sound_box().grow(8).has_point(p):
		_toggle_sound()
		return true
	if g.menus.is_open():
		g.menus.tap(p)
		return true
	if _pause_box().grow(12).has_point(p):
		g.toggle_pause()
		return true
	for i in g.heroes.size():
		if g.state in [g.State.PLAY, g.State.CLEAR] and has_roll_button(i) and p.distance_to(_roll_at(i)) < 58.0:
			g.roll(i)
			return true
	match g.state:
		g.State.CARDS:
			for i in 3:
				if _card_box(i).has_point(p):
					g.pick_card(i)
			return true
		g.State.PLAY:
			for i in g.heroes.size():
				if _gun_box(i).has_point(p):
					g.reload(i)
					return true
	return false


## Which controller a player holds, or -1. With one controller and two players, the second player has it.
func pad_of(place: int) -> int:
	var pads := Input.get_connected_joypads()
	if g.heroes.size() == 1: return pads[0] if not pads.is_empty() else -1
	if pads.size() >= 2: return pads[place]
	return pads[0] if place == 1 and pads.size() == 1 else -1


## Two players on one touch screen: one thumb each, and the guns aim by themselves.
func shared() -> bool:
	return touch and g.heroes.size() == 2 and pad_of(1) < 0


func _pad_vec(pad: int, x: JoyAxis, y: JoyAxis) -> Vector2:
	if pad < 0: return Vector2.ZERO
	var v := Vector2(Input.get_joy_axis(pad, x), Input.get_joy_axis(pad, y))
	return Vector2.ZERO if v.length() < 0.25 else v.limit_length(1.0)


func _pad_button(ev: InputEventJoypadButton) -> void:
	pad_used = true
	if ev.button_index == JOY_BUTTON_START:
		if g.state == g.State.TITLE and g.menus.stack.is_empty(): g.menus.press("play")
		else: g.toggle_pause()
	elif g.menus.is_open() or g.state == g.State.CARDS:
		match ev.button_index:
			JOY_BUTTON_DPAD_UP: g.menus.move_focus(Vector2.UP)
			JOY_BUTTON_DPAD_DOWN: g.menus.move_focus(Vector2.DOWN)
			JOY_BUTTON_DPAD_LEFT: g.menus.move_focus(Vector2.LEFT)
			JOY_BUTTON_DPAD_RIGHT: g.menus.move_focus(Vector2.RIGHT)
			JOY_BUTTON_B: if g.menus.is_open(): g.menus.back()
			JOY_BUTTON_A:
				var boxes := focus_boxes()
				if g.menus.focus < boxes.size():
					if g.menus.is_open(): g.menus.tap(boxes[g.menus.focus].get_center())
					else: g.pick_card(g.menus.focus)
	else:
		var place := 1 if g.heroes.size() > 1 and ev.device == pad_of(1) else 0
		match ev.button_index:
			JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_LEFT_SHOULDER: g.roll(place)
			JOY_BUTTON_X: g.reload(place)


## The left stick moves between buttons too, one at a time.
func _pad_stick(ev: InputEventJoypadMotion) -> void:
	if ev.axis > JOY_AXIS_LEFT_Y or not (g.menus.is_open() or g.state == g.State.CARDS): return
	if absf(ev.axis_value) < 0.3: _pad_rest = true
	elif absf(ev.axis_value) > 0.6 and _pad_rest:
		_pad_rest = false
		pad_used = true
		g.menus.move_focus((Vector2.RIGHT if ev.axis == JOY_AXIS_LEFT_X else Vector2.DOWN) * signf(ev.axis_value))


func focus_boxes() -> Array:
	if g.menus.is_open(): return g.menus.buttons().map(func(b: Dictionary) -> Rect2: return b["box"])
	return [_card_box(0), _card_box(1), _card_box(2)] if g.state == g.State.CARDS else []


func _stick_dir(id: int, from: Vector2, at: Vector2) -> Vector2:
	if id < 0: return Vector2.ZERO
	var d := (at - from) / stick_r
	return Vector2.ZERO if d.length() < 0.15 else d.limit_length(1.0)


func move_dir(h: Object) -> Vector2:
	if bot_fire: return bot_move if h.place == 0 else bot_move2
	var pad := _pad_vec(pad_of(h.place), JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
	if pad != Vector2.ZERO: return pad
	if h.place == 0 and move_id >= 0: return _stick_dir(move_id, move_from, move_at)
	if h.place == 1 and shared(): return _stick_dir(aim_id, aim_from, aim_at)
	var k := Vector2.ZERO
	if h.place == 0: k += _keys(KEY_A, KEY_D, KEY_W, KEY_S)
	if h.place == 1 or g.heroes.size() == 1: k += _keys(KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN)
	return k.normalized()


func _keys(left: Key, right: Key, up: Key, down: Key) -> Vector2:
	return Vector2(int(Input.is_physical_key_pressed(right)) - int(Input.is_physical_key_pressed(left)), int(Input.is_physical_key_pressed(down)) - int(Input.is_physical_key_pressed(up)))


## Where a player aims and if they shoot. Holding the right side without dragging aims at the nearest enemy.
func aim(h: Object) -> Dictionary:
	var pad := pad_of(h.place)
	var right := _pad_vec(pad, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	if right.length() > 0.4: return {"has": true, "angle": right.angle(), "fire": true}
	if pad >= 0 and Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT) > 0.4 or pad >= 0 and Input.is_joy_button_pressed(pad, JOY_BUTTON_RIGHT_SHOULDER):
		return _auto_aim(h, 620.0)
	if bot_fire or shared() or h.place == 1 and pad < 0:
		return _auto_aim(h, 560.0)
	if h.place == 1 or pad_used and pad >= 0 and not touch and not mouse_fire:
		return _look(h)
	if touch:
		if aim_id < 0: return _look(h)
		var d := aim_at - aim_from
		if d.length() > 16.0: return {"has": true, "angle": d.angle(), "fire": true}
		return _auto_aim(h, 560.0)
	var to: Vector2 = (get_viewport().get_mouse_position() - g.world.position) / g.world.zoom - h.pos
	return {"has": true, "angle": to.angle(), "fire": mouse_fire}


## No shooting: look where you walk.
func _look(h: Object) -> Dictionary:
	var way := move_dir(h)
	return {"has": way != Vector2.ZERO, "angle": way.angle(), "fire": false}


func _auto_aim(h: Object, reach: float) -> Dictionary:
	var e: Object = g.nearest_enemy(h.pos, reach)
	if e == null: return _look(h)
	return {"has": true, "angle": (e.pos - h.pos).angle(), "fire": true}


# --- Drawing ---

func _pause_box() -> Rect2:
	return Rect2(view().x - 76, 16, 56, 56)


func _sound_box() -> Rect2:
	return Rect2(view().x - 144, 16, 56, 56)


func _gun_box(i := 0) -> Rect2:
	if g.heroes.size() > 1:
		return Rect2(view().x / 2.0 - 205 + i * 210, view().y - 70, 200, 56)
	return Rect2(view().x / 2.0 - 130, view().y - 78, 260, 60)


func has_roll_button(i: int) -> bool:
	return (touch or DisplayServer.is_touchscreen_available()) and (i == 0 or shared())


func _roll_at(i: int) -> Vector2:
	if shared(): return Vector2(74.0 if i == 0 else view().x - 74.0, view().y - 290.0)
	return Vector2(74.0 if g.save.swap else view().x - 74.0, view().y - 290.0)


func _card_box(i: int) -> Rect2:
	var v := view()
	if v.x > v.y:
		var w := minf(330.0, (v.x - 100.0) / 3.0)
		var left := (v.x - w * 3.0 - 40.0) / 2.0
		return Rect2(left + i * (w + 20.0), 165, w, 345)
	var h := minf(270.0, (v.y - 300.0) / 3.0)
	return Rect2(40, 210 + i * (h + 20.0), v.x - 80.0, h)


func _text(s: String, y: float, size: int, color: Color, x := 0.0, w := -1.0, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	if w < 0.0:
		x = 24.0
		w = view().x - 48.0
	while size > 12 and font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w - 8.0:
		size -= 2
	draw_string_outline(font, Vector2(x, y), s, align, w, size, maxi(4, size / 5), Color(0.02, 0.03, 0.08, 0.9))
	draw_string(font, Vector2(x, y), s, align, w, size, color)


func _panel(r: Rect2, fill: Color, edge: Color, line := 3) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(line)
	s.set_corner_radius_all(14)
	draw_style_box(s, r)


func _dim(a: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, view()), Color(0.02, 0.03, 0.08, a))


func _draw() -> void:
	# Pausing keeps the game or the cards in view behind the menu.
	var under: int = g.paused_from if g.state == g.State.PAUSE else g.state
	match under:
		g.State.CARDS: _draw_cards()
		g.State.PLAY, g.State.CLEAR: _draw_play()
	if g.menus.is_open():
		_draw_menu()
	_draw_sound()
	if pad_used:
		var boxes := focus_boxes()
		if g.menus.focus < boxes.size(): _panel(boxes[g.menus.focus].grow(5), Color(1, 1, 1, 0.07), Color.WHITE, 5)
	if not g.banners.is_empty():
		var w := minf(520.0, view().x - 40.0)
		var slide := clampf(minf(g.banner_t, 3.0 - g.banner_t) * 5.0, 0.0, 1.0)
		var r := Rect2((view().x - w) / 2.0, lerpf(-90.0, 90.0, slide), w, 76)
		_panel(r, Color("2a1f52"), GOLD, 4)
		_text("AWARD: %s" % g.banners[0][0], r.position.y + 33, 27, INK, r.position.x, w)
		_text("+%d coins" % g.banners[0][1], r.position.y + 62, 23, GOLD, r.position.x, w)


func _draw_menu() -> void:
	var v := view()
	var y := v.y / 2.0
	var tall := v.y > v.x
	match g.menus.screen():
		"title":
			_dim(0.6)
			_text("ZOMBIE GUN RUN", y - (210 if tall else 165), 78, GOLD)
			_text("Clear each level. Pick a new gun or an upgrade.", y - (150 if tall else 110), 28, INK)
			var low := y + (255 if tall else 236)
			if DisplayServer.is_touchscreen_available():
				var side := ["Right", "left"] if g.save.swap else ["Left", "right"]
				_text("%s thumb: move.  Hold %s thumb to shoot, drag to aim." % side, low + 14, 25, DIM)
			else:
				_text("WASD: move.  Mouse: aim and shoot.  Space: roll.  R: reload.  Controllers work too.", low + 14, 25, DIM)
			_text("Best: Fresh %d     Power %d" % [g.save.best, g.save.best_power], low + 48, 26, GOLD)
			_draw_coins()
		"mode":
			_dim(0.9)
			_text("PICK A MODE", y - (235 if tall else 175), 56, GOLD)
			if g.save.two:
				var pads := Input.get_connected_joypads().size()
				var how := "Two controllers: one each."
				if pads == 1: how = "Player 2 has the controller."
				elif pads == 0 and DisplayServer.is_touchscreen_available(): how = "One thumb each, left and right. Guns aim alone."
				elif pads == 0: how = "Player 2: arrow keys, Enter to roll. Their gun aims by itself."
				_text(how, y + (365 if tall else 232), 25, INK)
				_text("Stand next to a friend who is down to help them up.", y + (400 if tall else 266), 23, DIM)
			_draw_coins()
		"shop":
			_dim(0.94)
			_text("UPGRADES", 122 if tall else 62, 50, GOLD)
			_text("They work in a Power Run. Earn coins in every run.", 162 if tall else 100, 24, DIM)
			_draw_coins()
		"pause":
			_dim(0.8)
			_text("PAUSED", y - (185 if tall else 170), 64, GOLD)
			_text("Level %d     Score %d" % [g.level, g.score], y + 220, 26, DIM)
		"dead":
			_dim(0.7)
			_text("GAME OVER", y - 145, 68, RED)
			_text("You reached level %d in a %s Run" % [g.level, "Power" if g.power else "Fresh"], y - 85, 32, INK)
			_text("Score %d     Kills %d" % [g.score, g.kills], y - 40, 32, GOLD)
			_text("+%d coins     You have %d" % [g.earned, g.save.coins], y + 3, 28, GOLD)
			_text("NEW BEST!" if g.new_best else "Best %d" % g.save.tops.get(g.mode_key(), 0), y + 44, 28, DIM)
		"ask":
			_dim(0.9)
			_text(g.menus.stack.back()["title"], y - 90, 56, GOLD)
			_text(g.menus.stack.back()["info"], y - 35, 30, INK)
		"guns":
			_dim(0.94)
			_text("GUNS", 122 if tall else 62, 50, GOLD)
			_text("Pick the gun a Power Run starts with.", 160 if tall else 100, 24, DIM)
			_draw_coins()
		"awards":
			_dim(0.94)
			_text("AWARDS  %d / %d" % [g.save.awards.size(), Awards.LIST.size()], 122 if tall else 62, 50, GOLD)
			_text("Each one pays coins.", 160 if tall else 100, 24, DIM)
			_draw_coins()
			for i in 8: _draw_award(Awards.LIST.keys()[g.menus.page * 8 + i], Rect2(30, 190 + i * 98, v.x - 60, 88) if tall else Rect2(v.x / 2.0 - 545 + i % 2 * 550, 118 + i / 2 * 103, 540, 93))
		"code":
			_dim(0.94)
			_text("DEV CODE", y - 185, 48, GOLD)
			_text("*".repeat(g.menus.typed.length()) if g.menus.typed != "" else "Type the code", y - 135, 30, INK)
		"dev":
			_dim(0.94)
			_text("DEV MENU", y - 185, 48, GOLD)
			_draw_coins()
		"settings":
			_dim(0.92)
			_text("SETTINGS", y - 252, 48, GOLD)
			var left := v.x / 2.0 - 270.0
			var names := ["Sound", "Music", "Screen shake", "Thumb stick size", "Swap thumbs"]
			for i in names.size():
				_text(names[i], y - 232 + i * 74 + 41, 30, INK, left, 300, HORIZONTAL_ALIGNMENT_LEFT)
			var level: String = "OFF" if g.save.muted or g.save.volume == 0 else "%d" % g.save.volume
			_text(level, y - 232 + 42, 32, GOLD, v.x / 2.0 + 106, 98)
			_text("OFF" if g.save.muted or g.save.music == 0 else "%d" % g.save.music, y - 158 + 42, 32, GOLD, v.x / 2.0 + 106, 98)
	for b in g.menus.buttons():
		if b.has("perk"): _draw_perk(b["perk"], b["box"])
		elif b.has("mode"): _draw_mode(b)
		elif b.has("gun"): _draw_gun(b["gun"], b["box"])
		else: _button(b["label"], b["box"], b.get("main", false))


func _coin(p: Vector2, r: float) -> void:
	draw_circle(p, r, Color("8a5a12"))
	draw_circle(p, r * 0.84, GOLD)
	draw_circle(p, r * 0.5, Color("d9a53a"))


func _draw_coins() -> void:
	_coin(Vector2(38, 44), 16)
	_text("%d" % g.save.coins, 54, 30, GOLD, 62, 220, HORIZONTAL_ALIGNMENT_LEFT)


func _draw_mode(b: Dictionary) -> void:
	var r: Rect2 = b["box"]
	var strong: bool = b["mode"] == 1
	_panel(r, Color("4a1024") if strong else NAVY, RED if strong else BLUE, 4)
	var x := r.position.x + 12
	var w := r.size.x - 24
	_text(b["label"], r.position.y + 56, 42, GOLD if strong else INK, x, w)
	_text("Your upgrades are on." if strong else "Everything starts from zero.", r.position.y + 98, 26, INK, x, w)
	_text("Go further every time." if strong else "No upgrades. Only you.", r.position.y + 130, 26, DIM, x, w)
	_text("Best %d" % g.save.tops.get(("power" if strong else "fresh") + ("2" if g.save.two else ""), 0), r.position.y + 170, 26, GOLD, x, w)


func _draw_gun(id: String, r: Rect2) -> void:
	var own: bool = id in g.save.guns
	var first: bool = id == g.save.first_gun
	var can: bool = own or g.save.coins >= Perks.GUNS[id]
	_panel(r, Color("12301f") if first else NAVY, GOLD if first else Color("4fd66b") if can else Color(BLUE, 0.45))
	var x := r.position.x + 16
	var y := r.position.y + (r.size.y - 72.0) / 2.0
	_text(Guns.LIST[id]["name"], y + 32, 27, INK, x, r.size.x - 180, HORIZONTAL_ALIGNMENT_LEFT)
	_text(Guns.LIST[id]["info"], y + 58, 21, DIM, x, r.size.x - 180, HORIZONTAL_ALIGNMENT_LEFT)
	if first: _text("STARTING", y + 45, 26, GOLD, r.end.x - 160, 150)
	elif own: _text("OWNED", y + 45, 26, INK, r.end.x - 160, 150)
	else:
		_coin(Vector2(r.end.x - 122, y + 36), 14)
		_text("%d" % Perks.GUNS[id], y + 47, 30, GOLD if can else DIM, r.end.x - 102, 92, HORIZONTAL_ALIGNMENT_LEFT)


func _draw_award(id: String, r: Rect2) -> void:
	var a: Dictionary = Awards.LIST[id]
	var got: bool = g.save.awards.has(id)
	_panel(r, Color("12301f") if got else NAVY, GOLD if got else Color(BLUE, 0.45))
	var x := r.position.x + 16
	var y := r.position.y
	_text(a["name"], y + 32, 27, GOLD if got else INK, x, r.size.x - 180, HORIZONTAL_ALIGNMENT_LEFT)
	_text(a["info"], y + 59, 21, DIM, x, r.size.x - 180, HORIZONTAL_ALIGNMENT_LEFT)
	if a.has("stat") and not got:
		var f := clampf(float(g.save.stats.get(a["stat"], 0)) / a["need"], 0.0, 1.0)
		draw_rect(Rect2(x, y + 70, 260, 8), Color(INK, 0.2))
		draw_rect(Rect2(x, y + 70, 260 * f, 8), GOLD)
	if got: _text("DONE", y + r.size.y / 2.0 + 10, 28, GOLD, r.end.x - 150, 140)
	else:
		_coin(Vector2(r.end.x - 122, y + r.size.y / 2.0), 14)
		_text("%d" % a["coins"], y + r.size.y / 2.0 + 11, 30, GOLD, r.end.x - 102, 92, HORIZONTAL_ALIGNMENT_LEFT)


## One upgrade: what it does, how far it is and what the next step costs.
func _draw_perk(id: String, r: Rect2) -> void:
	var p: Dictionary = Perks.LIST[id]
	var have: int = g.save.has(id)
	var steps: int = p["cost"].size()
	var cost := Perks.price(id, have)
	var can: bool = cost > 0 and g.save.coins >= cost
	var edge := Color("4fd66b") if can else GOLD if cost == 0 else Color(BLUE, 0.45)
	_panel(r, NAVY, edge)
	var x := r.position.x + 16
	var y := r.position.y
	var w := r.size.x - 180
	_text(p["name"], y + 32, 27, INK, x, w, HORIZONTAL_ALIGNMENT_LEFT)
	var info: String = p["info"]
	_text(info, y + 57, 21, DIM, x, w, HORIZONTAL_ALIGNMENT_LEFT)
	for i in steps:
		draw_rect(Rect2(x + i * 34, y + 68, 28, 9), GOLD if i < have else Color(INK, 0.2))
	if cost == 0:
		_text("FULL", y + r.size.y / 2.0 + 10, 28, GOLD, r.end.x - 150, 140)
	else:
		_coin(Vector2(r.end.x - 122, y + r.size.y / 2.0), 14)
		_text("%d" % cost, y + r.size.y / 2.0 + 11, 30, GOLD if can else DIM, r.end.x - 102, 92, HORIZONTAL_ALIGNMENT_LEFT)


func _button(s: String, r: Rect2, main: bool) -> void:
	_panel(r, Color("c91f3a") if main else NAVY, Color("ffb3bd") if main else BLUE)
	_text(s, r.get_center().y + 11, 31, Color.WHITE, r.position.x, r.size.x)


func _draw_play() -> void:
	var v := view()
	var tall := v.y > v.x
	var two: bool = g.heroes.size() > 1
	for h in g.heroes:
		var hy: float = 18.0 + h.place * 38.0
		_panel(Rect2(20, hy, 240, 34), Color(0, 0, 0, 0.6), Color(g.world.RINGS[h.place], 1.0) if two else INK)
		var f: float = clampf(h.hp / g.max_hp, 0.0, 1.0)
		if f > 0.0:
			draw_rect(Rect2(25, hy + 5, 230 * f, 24), Color("4fd66b") if f > 0.35 else RED)
		_text("DOWN" if h.down else "%d" % ceili(h.hp), hy + 25, 22, Color.WHITE, 20, 240)
	var drop := 38.0 if two else 0.0
	var left: int = g.enemies.size() + g.to_spawn.size()
	_text("Score %d" % g.score, 82 + drop, 26, GOLD, 22, 300, HORIZONTAL_ALIGNMENT_LEFT)
	if tall:
		_text("Level %d   Enemies %d" % [g.level, left], 114 + drop, 26, INK, 22, 400, HORIZONTAL_ALIGNMENT_LEFT)
	else:
		_text("LEVEL %d" % g.level, 46, 32, INK, v.x / 2.0 - 150, 300)
		_text("%d enemies left" % left, 78, 24, DIM, v.x / 2.0 - 150, 300)
	_coin(Vector2(35, (138 if tall else 108) + drop), 11)
	_text("%d%s" % [g.save.coins, "     POWER RUN" if g.power else ""], (147 if tall else 117) + drop, 24, GOLD, 54, 300, HORIZONTAL_ALIGNMENT_LEFT)
	_draw_pause()

	for e in g.enemies:
		if g.BOSSES.has(e.kind):
			var w := minf(520.0, v.x - 80.0)
			var r := Rect2((v.x - w) / 2.0, 165 + drop if tall else 100, w, 28)
			_panel(r, Color(0, 0, 0, 0.7), RED)
			draw_rect(Rect2(r.position + Vector2(4, 4), Vector2((w - 8) * maxf(0.0, e.hp / e.max_hp), 20)), RED)
			_text(g.BOSSES[e.kind] + ("  DIZZY! SHOOT!" if e.stun > 0.0 else ""), r.position.y + 22, 20, Color.WHITE)
			break

	for h in g.heroes:
		var gb := _gun_box(h.place)
		_panel(gb, Color(NAVY, 0.8), Color(g.world.RINGS[h.place], 0.9) if two else Color(GOLD, 0.8), 2)
		_text(h.gun["name"] + (" +%d" % h.gun["ups"] if h.gun["ups"] > 0 else ""), gb.position.y + 25, 22, GOLD, gb.position.x, gb.size.x)
		if h.reload_t > 0.0:
			var done: float = 1.0 - h.reload_t / g.reload_time(h)
			draw_rect(Rect2(gb.position + Vector2(20, 36), Vector2((gb.size.x - 40) * clampf(done, 0, 1), 10)), BLUE)
		else:
			_text("%d / %d" % [h.ammo, h.gun["mag"]], gb.position.y + 49, 22, INK, gb.position.x, gb.size.x)
		if has_roll_button(h.place): _draw_roll(h)

	if touch or DisplayServer.is_touchscreen_available():
		var flip: bool = g.save.swap and not shared()
		_draw_stick(move_id >= 0, move_from, move_at, Vector2(v.x - 140 if flip else 140.0, v.y - 150), GOLD if shared() else BLUE)
		_draw_stick(aim_id >= 0, aim_from, aim_at, Vector2(140.0 if flip else v.x - 140, v.y - 150), BLUE if shared() else RED)
	_draw_arrows()

	if g.state == g.State.CLEAR:
		_text("LEVEL CLEAR!", v.y / 2.0 - 60, 66, GOLD)
	elif g.state == g.State.PLAY and g.state_t < 1.8:
		_text(g.BOSSES[g.boss_of(g.level)] if g.level % 5 == 0 else "LEVEL %d" % g.level, v.y / 2.0 - 90, 62, RED if g.level % 5 == 0 else GOLD)


## The roll button fills up again after a roll.
func _draw_roll(h: Object) -> void:
	var at := _roll_at(h.place)
	var ready: float = 1.0 - h.roll_wait / g.ROLL_WAIT
	draw_circle(at, 44.0, Color(NAVY, 0.75))
	draw_arc(at, 44.0, -PI / 2.0, -PI / 2.0 + TAU * ready, 40, GOLD if ready >= 1.0 else DIM, 5.0)
	_text("ROLL", at.y + 9, 24, INK if ready >= 1.0 else DIM, at.x - 44, 88)


## Small arrows at the edge point to the last few enemies.
func _draw_arrows() -> void:
	if g.enemies.size() > 5:
		return
	var v := view()
	var inner := Rect2(Vector2.ZERO, v).grow(-26)
	for e in g.enemies:
		var p: Vector2 = e.pos * g.world.zoom + g.world.position
		if inner.has_point(p):
			continue
		var at := p.clamp(inner.position, inner.end)
		var d := (p - at).normalized()
		draw_colored_polygon(PackedVector2Array([at + d * 18, at + d.orthogonal() * 12, at - d.orthogonal() * 12]), RED)


func _draw_stick(on: bool, from: Vector2, at: Vector2, rest: Vector2, color: Color) -> void:
	var c := from if on else rest
	draw_circle(c, stick_r, Color(color, 0.16 if on else 0.08))
	draw_arc(c, stick_r, 0, TAU, 40, Color(color, 0.7 if on else 0.35), 3.0)
	draw_circle(at if on else rest, 32.0, Color(color, 0.7 if on else 0.3))


func _draw_pause() -> void:
	var r := _pause_box()
	_panel(r, Color(NAVY, 0.8), Color(INK, 0.6), 2)
	draw_rect(Rect2(r.position + Vector2(17, 15), Vector2(8, 26)), INK)
	draw_rect(Rect2(r.position + Vector2(31, 15), Vector2(8, 26)), INK)


func _draw_sound() -> void:
	var r := _sound_box()
	_panel(r, Color(NAVY, 0.8), Color(INK, 0.6), 2)
	var o := r.position
	draw_colored_polygon(PackedVector2Array([o + Vector2(12, 22), o + Vector2(20, 22), o + Vector2(30, 13), o + Vector2(30, 43), o + Vector2(20, 34), o + Vector2(12, 34)]), INK)
	if g.save.muted:
		draw_line(o + Vector2(35, 21), o + Vector2(47, 35), RED, 4.0)
		draw_line(o + Vector2(47, 21), o + Vector2(35, 35), RED, 4.0)
	else:
		draw_arc(o + Vector2(31, 28), 8, -0.9, 0.9, 10, INK, 3.0)
		draw_arc(o + Vector2(31, 28), 15, -0.9, 0.9, 12, INK, 3.0)


func _draw_cards() -> void:
	_dim(0.8)
	_draw_pause()
	var v := view()
	var tall := v.y > v.x
	var mine: Dictionary = g.heroes[g.picker].gun
	_text("PICK ONE" if g.heroes.size() == 1 else "PLAYER %d, PICK ONE" % (g.picker + 1), 130 if tall else 72, 52, GOLD if g.picker == 0 else BLUE)
	_text("You have: %s" % mine["name"], 175 if tall else 118, 27, DIM)
	for i in g.cards.size():
		var c: Dictionary = g.cards[i]
		var r := _card_box(i)
		var up: bool = c["kind"] == "up"
		var edge := Color("4fd66b") if up else GOLD
		_panel(r, NAVY, edge, 4)
		var x := r.position.x + 14
		var w := r.size.x - 28
		var y := r.position.y
		var gun: Dictionary = mine if up else c["gun"]
		var pic_at := Vector2(r.position.x + 90, y + r.size.y / 2.0) if tall else Vector2(r.get_center().x, y + 105)
		if tall:
			x = r.position.x + 175
			w = r.size.x - 190
		draw_circle(pic_at, 50.0, Color(edge, 0.18))
		var tex: Texture2D = (g.world.HERO if g.picker == 0 else g.world.FRIEND)[gun["pose"]]
		draw_texture_rect(tex, Rect2(pic_at - Vector2(50, 60), Vector2(120, 120)), false)
		_text("UPGRADE YOUR GUN" if up else "NEW GUN", y + 36, 21, edge, x, w)
		var ty := y + (82.0 if tall else 195.0)
		_text(c["title"], ty, 33, INK, x, w)
		draw_multiline_string(font, Vector2(x, ty + 36), c["info"], HORIZONTAL_ALIGNMENT_CENTER, w, 23, 2, DIM)
		if up:
			_text("Keep your %s" % mine["name"], ty + 108, 22, edge, x, w)
		else:
			var hit: float = float(gun["dmg"]) * int(gun["n"])
			_text("Damage %d   Speed %.1f" % [roundi(hit), gun["rate"]], ty + 108, 22, edge, x, w)
