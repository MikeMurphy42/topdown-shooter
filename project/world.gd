extends Node2D
## Draws the map and everything moving in it.

# Art is stored larger than it is drawn, so it stays sharp on phones.
const TILES := preload("res://art/tiles.png")
const HERO := {
	"gun": preload("res://art/hero_gun.png"),
	"machine": preload("res://art/hero_machine.png"),
	"silencer": preload("res://art/hero_silencer.png"),
}
const FOES := {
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
const ZOOM := 1.3  # Bigger number = bigger characters, less map on screen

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
	return get_viewport_rect().size / ZOOM


func _process(dt: float) -> void:
	var v := view()
	var size := Vector2(g.COLS, g.ROWS) * CELL
	var want: Vector2 = g.pos - v / 2.0
	for i in 2:
		want[i] = clampf(want[i], 0.0, size[i] - v[i]) if size[i] > v[i] else (size[i] - v[i]) / 2.0
	cam = want if g.state_t < 0.05 and g.state == g.State.PLAY else cam.lerp(want, minf(1.0, dt * 10.0))
	var jolt: Vector2 = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (g.shake * 0.6 if g.save.shake else 0.0)
	scale = Vector2(ZOOM, ZOOM)
	position = ((jolt - cam) * ZOOM).round()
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
	for e in g.enemies:
		var k: Dictionary = g.KINDS[e.kind]
		var tint: Color = (Color(1.5, 1.3, 1.3) if e.kind == "boss" else Color(3, 3, 3)) if e.flash > 0.0 else k["tint"]
		_body(FOES[e.kind], e.pos, e.rot + sin(t * 8.0 + e.speed) * 0.07, k["scale"], tint)
		if e.hp < e.max_hp and e.kind != "boss":
			var w := 36.0 * float(k["scale"])
			var bar: Vector2 = e.pos + Vector2(-w / 2.0, -30.0 * float(k["scale"]) - 6.0)
			draw_rect(Rect2(bar, Vector2(w, 5)), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(bar, Vector2(w * maxf(0.0, e.hp / e.max_hp), 5)), Color("ff5468"))
	if g.state != g.State.DEAD and g.state != g.State.TITLE:
		var blink: bool = g.hurt_t > 0.0 and int(t * 20.0) % 2 == 0
		var back: Vector2 = Vector2.from_angle(g.face) * -g.recoil
		draw_arc(g.pos, 25.0, 0, TAU, 28, Color(0.95, 0.81, 0.42, 0.55), 2.5)
		_body(HERO[g.gun["pose"]], g.pos + back, g.face, 1.0, Color(1, 0.4, 0.4) if blink else Color.WHITE)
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
		if b.ring:
			draw_circle(b.pos, b.size * (1.0 - f * 0.6), Color(1.0, 0.6, 0.2, f * 0.45))
			draw_arc(b.pos, b.size * (1.0 - f * 0.6), 0, TAU, 40, Color(b.color, f), 7.0 * f + 1.0)
		else:
			draw_circle(b.pos, b.size * f, b.color)
