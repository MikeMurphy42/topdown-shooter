extends Node2D
## Draws the map and everything moving in it.

# Art is stored larger than it is drawn, so it stays sharp on phones.
const TILES := preload("res://art/tiles.png")
const HERO := {
	"gun": preload("res://art/hero_gun.png"),
	"machine": preload("res://art/hero_machine.png"),
	"silencer": preload("res://art/hero_silencer.png"),
}
const FRIEND := {
	"gun": preload("res://art/friend_gun.png"),
	"machine": preload("res://art/friend_machine.png"),
	"silencer": preload("res://art/friend_silencer.png"),
}
const RINGS := [Color(0.95, 0.81, 0.42, 0.55), Color(0.45, 0.85, 1.0, 0.7)]
const FOES := {
	"mini": preload("res://art/zombie.png"),
	"exploder": preload("res://art/zombie.png"),
	"splitter": preload("res://art/zombie.png"),
	"shield": preload("res://art/soldier.png"),
	"giant": preload("res://art/zombie.png"),
	"captain": preload("res://art/captain.png"),
	"zombie": preload("res://art/zombie.png"),
	"runner": preload("res://art/zombie.png"),
	"brute": preload("res://art/zombie.png"),
	"robot": preload("res://art/robot.png"),
	"soldier": preload("res://art/soldier.png"),
	"boss": preload("res://art/boss.png"),
}
# Each look is some floor tiles plus one wall tile (positions in tiles.png).
const LOOKS := [
	{"floor": [Vector2(0, 0), Vector2(64, 0), Vector2(128, 0), Vector2(192, 0)], "wall": Vector2(384, 448)},
	{"floor": [Vector2(384, 0), Vector2(448, 0)], "wall": Vector2(960, 832)},
	{"floor": [Vector2(256, 0), Vector2(320, 0)], "wall": Vector2(960, 448)},
	{"floor": [Vector2(896, 0), Vector2(960, 0)], "wall": Vector2(384, 832)},
]
const CRATE_AT := Vector2(1280, 256)
const BARREL_AT := Vector2(1152, 704)
const CELL := 64.0
const NEAR := 1.3  # Bigger number = bigger characters, less map on screen
const FAR := 0.42  # Two players far apart

var zoom := NEAR
var cam := Vector2.ZERO
var stains: Array = []
var _floor: Node2D

@onready var g: Node = get_parent()


func _enter_tree() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_floor = Node2D.new()
	_floor.show_behind_parent = true
	_floor.draw.connect(_draw_map)
	add_child(_floor)


func new_map() -> void:
	stains.clear()
	_floor.queue_redraw()


func map_changed() -> void:
	_floor.queue_redraw()


func stain(p: Vector2, oil: bool) -> void:
	stains.append([p, oil, randf_range(14, 24)])
	if stains.size() > 60:
		stains.pop_front()
	_floor.queue_redraw()


func view() -> Vector2:
	return get_viewport_rect().size / zoom


func _process(dt: float) -> void:
	var size := Vector2(g.COLS, g.ROWS) * CELL
	var up: Array = g.up_heroes()
	if up.is_empty(): up = g.heroes
	var box := Rect2(up[0].pos, Vector2.ZERO)
	for h in up: box = box.expand(h.pos)
	var room := get_viewport_rect().size / (box.size + Vector2(330, 330))
	var near := NEAR if g.heroes.size() == 1 else clampf(minf(room.x, room.y), FAR, NEAR)
	zoom = near if g.state_t < 0.05 else lerpf(zoom, near, minf(1.0, dt * 4.0))
	var v := view()
	var want: Vector2 = box.get_center() - v / 2.0
	for i in 2:
		want[i] = clampf(want[i], 0.0, size[i] - v[i]) if size[i] > v[i] else (size[i] - v[i]) / 2.0
	cam = want if g.state_t < 0.05 and g.state == g.State.PLAY else cam.lerp(want, minf(1.0, dt * 10.0))
	var jolt: Vector2 = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (g.shake * 0.6 if g.save.shake else 0.0)
	scale = Vector2(zoom, zoom)
	position = ((jolt - cam) * zoom).round()
	queue_redraw()


func _draw_map() -> void:
	var look: Dictionary = LOOKS[(g.level - 1) % LOOKS.size()]
	var floors: Array = look["floor"]
	for y in g.ROWS:
		for x in g.COLS:
			var at := Vector2(x, y) * CELL
			_tile(floors[(x * 7 + y * 13 + x * y) % floors.size()], at)
	for s in stains:
		_floor.draw_circle(s[0], s[2], Color(0.1, 0.1, 0.12, 0.35) if s[1] else Color(0.25, 0.5, 0.12, 0.4))
	for y in g.ROWS:
		for x in g.COLS:
			var what: int = g.grid[y * g.COLS + x]
			if what == g.EMPTY:
				continue
			var at := Vector2(x, y) * CELL
			if what == g.WALL:
				_floor.draw_rect(Rect2(at + Vector2(5, 7), Vector2(CELL, CELL)), Color(0, 0, 0, 0.18))
				_tile(look["wall"], at)
			else:
				_floor.draw_circle(at + Vector2(35, 37), 27.0, Color(0, 0, 0, 0.2))
				if what == g.CRATE:
					_tile(CRATE_AT, at)
				else:
					var r := Rect2((BARREL_AT + Vector2(14, 14)) * 2.0, Vector2(72, 72))
					_floor.draw_texture_rect_region(TILES, Rect2(at + Vector2(7, 7), Vector2(50, 50)), r)


func _tile(from: Vector2, to: Vector2) -> void:
	# Trimmed by half a pixel so neighbouring pictures never show at the edges.
	_floor.draw_texture_rect_region(TILES, Rect2(to, Vector2(CELL, CELL)), Rect2(from * 2.0 + Vector2(1, 1), Vector2(126, 126)))


func _body(tex: Texture2D, p: Vector2, rot: float, size: float, tint: Color) -> void:
	draw_circle(p + Vector2(3, 5), 17.0 * size, Color(0, 0, 0, 0.25))
	draw_set_transform(p, rot, Vector2(size, size))
	# Characters stand left of the middle of every picture, so turn around that point.
	draw_texture_rect(tex, Rect2(-18, -30, 60, 60), false, tint)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for h: Vector2 in g.hearts:
		var s := 1.0 + sin(t * 5.0) * 0.1
		draw_circle(h, 19.0 * s, Color(1, 1, 1, 0.95))
		draw_rect(Rect2(h - Vector2(12, 4) * s, Vector2(24, 8) * s), Color("ff3b52"))
		draw_rect(Rect2(h - Vector2(4, 12) * s, Vector2(8, 24) * s), Color("ff3b52"))
	for c: Vector2 in g.coins:
		var wide := 0.35 + 0.65 * absf(sin(t * 4.0 + c.x))
		draw_set_transform(c, 0.0, Vector2(wide, 1.0))
		draw_circle(Vector2.ZERO, 10.0, Color("7a4d0c"))
		draw_circle(Vector2.ZERO, 8.2, Color("ffd75e"))
		draw_circle(Vector2.ZERO, 4.5, Color("d9a53a"))
	draw_set_transform(Vector2.ZERO)
	for b in g.bombs:
		var f: float = 1.0 - b.t / b.full
		draw_circle(b.pos, b.r, Color(1, 0.15, 0.15, 0.16))
		draw_circle(b.pos, b.r * f, Color(1, 0.2, 0.15, 0.28))
		draw_arc(b.pos, b.r, 0, TAU, 40, Color(1, 0.3, 0.25, 0.9), 3.0)
		var fly: Vector2 = b.from.lerp(b.pos, f) - Vector2(0, sin(f * PI) * 120.0)
		draw_circle(fly, 9.0, Color("2c3a2a"))
		draw_circle(fly, 5.0, Color("ff5a3a"))
	for e in g.enemies:
		if e.wind > 0.0: _warning(e)
		var k: Dictionary = g.KINDS[e.kind]
		var tint: Color = (Color(1.5, 1.3, 1.3) if g.BOSSES.has(e.kind) else Color(3, 3, 3)) if e.flash > 0.0 else k["tint"]
		_body(FOES[e.kind], e.pos, e.rot + sin(t * 8.0 + e.speed) * 0.07, k["scale"], tint)
		if e.kind == "exploder":
			draw_circle(e.pos, 7.0, Color("ffd23a") if int(t * (14.0 if e.wind > 0.0 else 4.0)) % 2 == 0 else Color("d8321e"))
		if e.shield > 0.0:
			var side := Vector2.from_angle(e.rot)
			draw_arc(e.pos + side * 4.0, 27.0, e.rot - 1.0, e.rot + 1.0, 14, Color("22365c"), 11.0)
			draw_arc(e.pos + side * 4.0, 27.0, e.rot - 0.95, e.rot + 0.95, 14, Color("8fc3ff"), 6.0)
		if e.stun > 0.0:
			for i in 3: draw_circle(e.pos + Vector2(cos(t * 5.0 + i * TAU / 3.0) * 34.0, sin(t * 5.0 + i * TAU / 3.0) * 12.0 - 46.0), 6.0, Color("ffe25a"))
		if e.hp < e.max_hp and not g.BOSSES.has(e.kind):
			var w := 36.0 * float(k["scale"])
			var bar: Vector2 = e.pos + Vector2(-w / 2.0, -30.0 * float(k["scale"]) - 6.0)
			draw_rect(Rect2(bar, Vector2(w, 5)), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(bar, Vector2(w * maxf(0.0, e.hp / e.max_hp), 5)), Color("ff5468"))
	if g.state != g.State.DEAD and g.state != g.State.TITLE:
		for h in g.heroes: _hero(h, t)
	for b in g.bullets:
		if b.flame:
			draw_circle(b.pos, lerpf(16.0, 6.0, clampf(b.left / 250.0, 0.0, 1.0)), Color(b.color, 0.55))
		elif b.foe:
			draw_circle(b.pos, 8.0, Color(1, 1, 1, 0.9))
			draw_circle(b.pos, 6.0, b.color)
		else:
			var dir: Vector2 = b.vel.normalized()
			draw_line(b.pos - dir * (14.0 if b.blast > 0.0 else 20.0), b.pos, b.color, 9.0 if b.blast > 0.0 else 4.0)
	for b in g.bits:
		var f: float = b.life / b.full
		if b.text != "":
			var big := 17 if b.worth < 60.0 else 23
			var from: Vector2 = b.pos - Vector2(30, 0)
			draw_string_outline(ThemeDB.fallback_font, from, b.text, HORIZONTAL_ALIGNMENT_CENTER, 60, big, 5, Color(0.05, 0.05, 0.1, minf(1.0, f * 2.0)))
			draw_string(ThemeDB.fallback_font, from, b.text, HORIZONTAL_ALIGNMENT_CENTER, 60, big, Color(b.color, minf(1.0, f * 2.0)))
		elif b.ring:
			draw_circle(b.pos, b.size * (1.0 - f * 0.6), Color(1.0, 0.6, 0.2, f * 0.45))
			draw_arc(b.pos, b.size * (1.0 - f * 0.6), 0, TAU, 40, Color(b.color, f), 7.0 * f + 1.0)
		else:
			draw_circle(b.pos, b.size * f, b.color)


func _hero(h: Object, t: float) -> void:
	var looks: Dictionary = HERO if h.place == 0 else FRIEND
	var tex: Texture2D = looks[h.gun["pose"]]
	var ring: Color = RINGS[h.place]
	if h.down:
		_body(tex, h.pos, h.face, 0.95, Color(0.5, 0.5, 0.55, 0.8))
		draw_arc(h.pos, 34.0, 0, TAU, 32, Color(1, 1, 1, 0.3), 5.0)
		draw_arc(h.pos, 34.0, -PI / 2.0, -PI / 2.0 + TAU * h.help_t / g.HELP_TIME, 32, Color("5ff08a"), 6.0)
		draw_string_outline(ThemeDB.fallback_font, h.pos + Vector2(-60, -44), "HELP!", HORIZONTAL_ALIGNMENT_CENTER, 120, 20, 5, Color(0.05, 0.05, 0.1))
		draw_string(ThemeDB.fallback_font, h.pos + Vector2(-60, -44), "HELP!", HORIZONTAL_ALIGNMENT_CENTER, 120, 20, ring)
		return
	draw_arc(h.pos, 25.0, 0, TAU, 28, ring, 2.5)
	if h.roll_t > 0.0:
		var f: float = 1.0 - h.roll_t / g.ROLL_TIME
		for i in 3: draw_circle(h.pos - h.roll_way * (16.0 + i * 15.0), 14.0 - i * 4.0, Color(1, 1, 1, 0.25 - i * 0.07))
		_body(tex, h.pos, h.roll_way.angle() + f * TAU, 0.85, Color(1, 1, 1, 0.85))
		return
	var blink: bool = h.hurt_t > 0.0 and int(t * 20.0) % 2 == 0
	_body(tex, h.pos + Vector2.from_angle(h.face) * -h.recoil, h.face, 1.0, Color(1, 0.4, 0.4) if blink else Color.WHITE)
	if h.recoil > 3.2 and h.gun["id"] != "flamer":
		var tip: Vector2 = h.pos + Vector2(40, 10).rotated(h.face)
		draw_circle(tip, 10.0, Color(h.gun["color"], 0.55))
		draw_circle(tip, 5.0, Color(1, 1, 1, 0.95))


## Red shapes show where a big attack will go.
func _warning(e: Object) -> void:
	var f: float = 1.0 - e.wind / e.wind_full
	var red := Color(1, 0.2, 0.15, 0.25 + 0.35 * f)
	match e.plan:
		"charge":
			var side: Vector2 = e.aim.orthogonal() * e.r
			var to: Vector2 = e.pos + e.aim * 530.0
			draw_colored_polygon(PackedVector2Array([e.pos + side, to + side, to - side, e.pos - side]), Color(red, 0.18))
			var part: Vector2 = e.pos + e.aim * 530.0 * f
			draw_colored_polygon(PackedVector2Array([e.pos + side, part + side, part - side, e.pos - side]), red)
		"ring":
			for k in 14:
				var way := Vector2.from_angle(e.aim.angle() + TAU * k / 14.0)
				draw_line(e.pos + way * 40.0, e.pos + way * (40.0 + 230.0 * f), red, 5.0)
			draw_arc(e.pos, 56.0, 0, TAU, 40, red, 6.0)
		"burst":
			draw_circle(e.pos, 95.0, Color(red, 0.2))
			draw_circle(e.pos, 95.0 * f, red)
		"call", "bombs":
			draw_arc(e.pos, 50.0 + 60.0 * f, 0, TAU, 40, Color(red, 0.8 * (1.0 - f) + 0.2), 7.0)
