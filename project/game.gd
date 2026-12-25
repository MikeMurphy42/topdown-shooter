extends Node
## Game rules: levels, enemies, bullets, cards and scoring.

enum State { TITLE, PLAY, CLEAR, CARDS, DEAD, PAUSE }

const CELL := 64.0
const COLS := 26
const ROWS := 18
const EMPTY := 0
const WALL := 1
const CRATE := 2
const BARREL := 3
const PLAYER_R := 18.0

# hp, speed, damage, size, points, shoots
const KINDS := {
	"zombie": {"hp": 30.0, "speed": 88.0, "dmg": 10.0, "scale": 1.0, "pts": 10, "tint": Color.WHITE},
	"runner": {"hp": 18.0, "speed": 165.0, "dmg": 8.0, "scale": 0.85, "pts": 15, "tint": Color(1.0, 0.72, 0.6)},
	"brute": {"hp": 150.0, "speed": 62.0, "dmg": 22.0, "scale": 1.55, "pts": 40, "tint": Color(0.75, 0.85, 1.0)},
	"robot": {"hp": 45.0, "speed": 80.0, "dmg": 9.0, "scale": 1.0, "pts": 25, "tint": Color.WHITE},
	"soldier": {"hp": 65.0, "speed": 105.0, "dmg": 8.0, "scale": 1.0, "pts": 35, "tint": Color.WHITE},
	"boss": {"hp": 900.0, "speed": 58.0, "dmg": 25.0, "scale": 2.4, "pts": 500, "tint": Color(1.0, 0.75, 0.75)},
}


class Enemy:
	var kind: String
	var pos: Vector2
	var push: Vector2
	var hp: float
	var max_hp: float
	var speed: float
	var dmg: float
	var r: float
	var rot: float
	var cool: float
	var burst: int
	var flash: float
	var dead: bool


class Bullet:
	var pos: Vector2
	var vel: Vector2
	var dmg: float
	var left: float
	var pierce: int
	var blast: float
	var foe: bool
	var color: Color
	var flame: bool
	var hits: Array = []


class Bit:
	var pos: Vector2
	var vel: Vector2
	var life: float
	var full: float
	var size: float
	var color: Color
	var ring: bool


var state: State = State.TITLE
var level := 1
var score := 0
var new_best := false
var power := false    # A Power Run uses the upgrades. A Fresh Run never does
var earned := 0       # Coins from this run
var coins: Array[Vector2] = []  # On the ground
var coin_worth: Array[int] = []
var max_hp := 100.0
var lives := 0
var god := false      # Dev menu: nothing hurts
var save := SaveData.new()
var paused_from: State = State.PLAY
var paused_t := 0.0
var kills := 0
var grid := PackedByteArray()
var crate_hp := {}
var flow := PackedInt32Array()
var flow_t := 0.0

var pos := Vector2.ZERO
var face := 0.0
var hp := 100.0
var hurt_t := 0.0
var gun := {}
var ammo := 0
var reload_t := 0.0
var fire_t := 0.0
var recoil := 0.0

var enemies: Array[Enemy] = []
var bullets: Array[Bullet] = []
var bits: Array[Bit] = []
var hearts: Array[Vector2] = []
var to_spawn: Array[String] = []
var spawn_t := 0.0
var state_t := 0.0
var shake := 0.0
var cards: Array = []

@onready var world: Node2D = $World
@onready var hud: Node2D = $Layer/Hud
@onready var sfx: Node = $Sfx
@onready var menus: Node = $Menus


func _ready() -> void:
	randomize()
	var testing := "--bot" in OS.get_cmdline_user_args()
	if testing:
		save.path = "user://bot_test.cfg"
	save.load_all()
	get_window().size_changed.connect(_fit)
	_fit()
	gun = Guns.make("pistol", 1)
	build_map()
	if testing and ResourceLoader.exists("res://tests/bot.gd"):
		var bot := Node.new()
		bot.set_script(load("res://tests/bot.gd"))
		add_child(bot)


## Works with the phone held sideways or upright.
func _fit() -> void:
	var w := get_window()
	var want := Vector2i(1136, 640) if w.size.x >= w.size.y else Vector2i(640, 1136)
	if w.content_scale_size != want:
		w.content_scale_size = want
		# Turning the phone lets go of both thumb sticks.
		hud.reset_sticks()


func start() -> void:
	keep_best()
	earned = 0
	max_hp = 100.0 + 25.0 * perk("health")
	lives = perk("life")
	new_best = false
	menus.stack.clear()
	level = 1
	score = 0
	kills = 0
	hp = max_hp
	gun = Guns.make(Perks.START[perk("start")], 1)
	start_level()


## Steps bought of an upgrade. Always 0 in a Fresh Run.
func perk(id: String) -> int:
	return save.has(id) if power else 0


func start_mode(with_power: bool) -> void:
	keep_best()  # The last run still counts for its own mode
	score = 0
	power = with_power
	start()


## Ends the run and shows the main menu.
func to_title() -> void:
	keep_best()
	menus.stack.clear()
	level = 1
	score = 0
	shake = 0.0
	clear_level()
	hud.reset_sticks()
	set_state(State.TITLE)


func keep_best() -> void:
	if score > (save.best_power if power else save.best):
		if power: save.best_power = score
		else: save.best = score
		new_best = true
	save.store()  # Coins too


func add_coins(n: int) -> void:
	save.coins += n
	earned += n


func _drop_coin(p: Vector2, worth: int) -> void:
	coins.append(p + Vector2(randf_range(-14, 14), randf_range(-14, 14)))
	coin_worth.append(worth)


## Coins fly to the player when they are close, or from everywhere when the level is done.
func _coins(dt: float) -> void:
	for i in range(coins.size() - 1, -1, -1):
		var d := coins[i].distance_to(pos)
		if state == State.CLEAR or d < 150.0:
			coins[i] = coins[i].move_toward(pos, (1400.0 if state == State.CLEAR else 520.0) * dt)
		if d < 30.0:
			_take_coin(i)


func _take_coin(i: int) -> void:
	add_coins(coin_worth[i])
	coins.remove_at(i)
	coin_worth.remove_at(i)
	sfx.play("coin")


func clear_level() -> void:
	build_map()
	enemies.clear()
	bullets.clear()
	bits.clear()
	hearts.clear()
	coins.clear()
	coin_worth.clear()
	to_spawn.clear()


func start_level() -> void:
	clear_level()
	ammo = gun["mag"]
	reload_t = 0.0
	fire_t = 0.0
	var pool: Array[String] = ["zombie", "zombie", "zombie"]
	if level >= 2: pool.append("runner")
	if level >= 3: pool.append("robot")
	if level >= 4: pool.append_array(["brute", "runner"])
	if level >= 6: pool.append_array(["soldier", "robot"])
	for i in mini(8 + level * 4, 70):
		to_spawn.append(pool.pick_random())
	if level % 5 == 0:
		to_spawn.push_front("boss")
	spawn_t = 0.6
	flow_t = 0.0
	hud.reset_sticks()
	set_state(State.PLAY)


func set_state(s: State) -> void:
	state = s
	state_t = 0.0


func build_map() -> void:
	while true:
		grid.resize(COLS * ROWS)
		grid.fill(EMPTY)
		crate_hp.clear()
		for x in COLS:
			for y in ROWS:
				if x == 0 or y == 0 or x == COLS - 1 or y == ROWS - 1:
					grid[y * COLS + x] = WALL
		for i in 9:
			var a := Vector2i(randi_range(3, COLS - 5), randi_range(3, ROWS - 5))
			var step := Vector2i.RIGHT if randf() < 0.5 else Vector2i.DOWN
			for k in randi_range(2, 4):
				_put(a + step * k, WALL)
		for i in 14:
			_put(Vector2i(randi_range(2, COLS - 3), randi_range(2, ROWS - 3)), CRATE)
		for i in 7:
			_put(Vector2i(randi_range(2, COLS - 3), randi_range(2, ROWS - 3)), BARREL)
		pos = Vector2(COLS, ROWS) * CELL / 2.0
		make_flow()
		var ok := true
		for i in grid.size():
			if grid[i] == EMPTY and flow[i] < 0:
				ok = false
				break
		if ok:
			break
	world.new_map()


func _put(c: Vector2i, what: int) -> void:
	# Keep the start area and the outer path open.
	if absi(c.x - COLS / 2) <= 2 and absi(c.y - ROWS / 2) <= 2:
		return
	if c.x < 2 or c.y < 2 or c.x > COLS - 3 or c.y > ROWS - 3:
		return
	grid[c.y * COLS + c.x] = what
	if what == CRATE:
		crate_hp[c] = 40.0


func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int(p.x / CELL), 0, COLS - 1), clampi(int(p.y / CELL), 0, ROWS - 1))


func at(c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= COLS or c.y >= ROWS:
		return WALL
	return grid[c.y * COLS + c.x]


## Distance from every open square to the player, so enemies can walk around walls.
func make_flow() -> void:
	flow.resize(COLS * ROWS)
	flow.fill(-1)
	var start_c := cell_of(pos)
	var queue: Array[Vector2i] = [start_c]
	flow[start_c.y * COLS + start_c.x] = 0
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		var d := flow[c.y * COLS + c.x]
		for s: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + s
			if at(n) == EMPTY and flow[n.y * COLS + n.x] < 0:
				flow[n.y * COLS + n.x] = d + 1
				queue.append(n)


func clear_line(a: Vector2, b: Vector2) -> bool:
	var steps := int(a.distance_to(b) / 20.0) + 1
	for i in range(1, steps):
		if at(cell_of(a.lerp(b, float(i) / steps))) != EMPTY:
			return false
	return true


## Pushes a circle out of walls, crates and barrels.
func slide(p: Vector2, r: float) -> Vector2:
	var c := cell_of(p)
	for y in range(c.y - 1, c.y + 2):
		for x in range(c.x - 1, c.x + 2):
			if at(Vector2i(x, y)) == EMPTY:
				continue
			var lo := Vector2(x, y) * CELL
			var near := p.clamp(lo, lo + Vector2(CELL, CELL))
			var d := p - near
			var dist := d.length()
			if dist > 0.001 and dist < r:
				p = near + d / dist * r
			elif dist <= 0.001:
				p += (p - (lo + Vector2(CELL, CELL) / 2.0)).normalized() * 4.0
	return p.clamp(Vector2(CELL + r, CELL + r), Vector2(COLS - 1, ROWS - 1) * CELL - Vector2(r, r))


func nearest_enemy(from: Vector2, reach: float) -> Enemy:
	var found: Enemy = null
	var top := reach
	for e in enemies:
		var d := e.pos.distance_to(from)
		if d < top and clear_line(from, e.pos):
			top = d
			found = e
	return found


func _physics_process(dt: float) -> void:
	state_t += dt
	if state == State.PAUSE:
		return
	shake = maxf(0.0, shake - dt * 30.0)
	_move_bits(dt)
	match state:
		State.PLAY:
			_player(dt)
			_spawn(dt)
			_enemies(dt)
			_bullets(dt)
			_pickups()
			_coins(dt)
			if state == State.PLAY and enemies.is_empty() and to_spawn.is_empty():
				sfx.play("win")
				hp = minf(max_hp, hp + 25.0)
				add_coins(Perks.bonus(level))
				save.store()
				set_state(State.CLEAR)
		State.CLEAR:
			_player(dt)
			_bullets(dt)
			_coins(dt)
			if state_t > 1.3:
				while not coins.is_empty(): _take_coin(0)
				save.store()
				cards = Guns.deal(gun, level + 1)
				hud.reset_sticks()
				set_state(State.CARDS)


func _player(dt: float) -> void:
	hurt_t = maxf(0.0, hurt_t - dt)
	recoil = maxf(0.0, recoil - dt * 40.0)
	pos = slide(pos + hud.move_dir() * 235.0 * (1.0 + 0.04 * perk("speed")) * dt, PLAYER_R)
	var aim: Dictionary = hud.aim(pos)
	if aim["has"]:
		face = aim["angle"]
	fire_t -= dt
	if reload_t > 0.0:
		reload_t -= dt
		if reload_t <= 0.0:
			ammo = gun["mag"]
			sfx.play("reload")
	elif aim["fire"] and fire_t <= 0.0 and state == State.PLAY:
		_shoot()


func reload() -> void:
	if state == State.PLAY and reload_t <= 0.0 and ammo < int(gun["mag"]):
		reload_t = reload_time()


func reload_time() -> float:
	return float(gun["reload"]) * (1.0 - 0.1 * perk("reload"))


func _shoot() -> void:
	fire_t = 1.0 / (float(gun["rate"]) * (1.0 + 0.1 * perk("rate")))
	ammo -= 1
	recoil = 5.0
	var n: int = gun["n"]
	var spread: float = gun["spread"]
	var muzzle := pos + Vector2(30, 10).rotated(face)
	if at(cell_of(muzzle)) != EMPTY:
		muzzle = pos
	for i in n:
		var a := face + randf_range(-spread, spread)
		if n > 1:
			a = face + lerpf(-spread, spread, float(i) / (n - 1)) + randf_range(-0.03, 0.03)
		var b := Bullet.new()
		b.pos = muzzle
		b.vel = Vector2.from_angle(a) * float(gun["speed"]) * randf_range(0.95, 1.05)
		b.dmg = float(gun["dmg"]) * (1.0 + 0.2 * perk("damage"))
		b.left = gun["range"]
		b.pierce = gun["pierce"]
		b.blast = gun["blast"]
		b.color = gun["color"]
		b.flame = gun["id"] == "flamer"
		bullets.append(b)
	match String(gun["id"]):
		"laser": sfx.play("laser")
		"flamer": sfx.play("flame")
		"shotgun", "sniper", "rocket":
			sfx.play("heavy")
			shake = maxf(shake, 5.0)
		_: sfx.play("shot")
	if ammo <= 0:
		reload_t = reload_time()


func _spawn(dt: float) -> void:
	spawn_t -= dt
	if spawn_t > 0.0 or to_spawn.is_empty() or enemies.size() >= 32:
		return
	spawn_t = maxf(0.25, 1.0 - level * 0.05)
	for tries in 30:
		var c := Vector2i(randi_range(1, COLS - 2), 1 if randf() < 0.5 else ROWS - 2)
		if randf() < 0.4:
			c = Vector2i(1 if randf() < 0.5 else COLS - 2, randi_range(1, ROWS - 2))
		var p := (Vector2(c) + Vector2(0.5, 0.5)) * CELL
		if p.distance_to(pos) > 380.0:
			add_enemy(to_spawn.pop_front(), p)
			return


func add_enemy(kind: String, p: Vector2) -> void:
	var k: Dictionary = KINDS[kind]
	var e := Enemy.new()
	e.kind = kind
	e.pos = p
	e.hp = float(k["hp"]) * (1.0 + 0.17 * (level - 1))
	e.max_hp = e.hp
	e.speed = (float(k["speed"]) + minf(level * 2.5, 40.0)) * randf_range(0.9, 1.1)
	e.dmg = float(k["dmg"]) * (1.0 + 0.05 * (level - 1))
	e.r = minf(17.0 * float(k["scale"]), 29.0)
	e.cool = randf_range(0.8, 1.8)
	enemies.append(e)
	puff(p, Color(0.5, 0.9, 0.5), 8, 90.0)


func _enemies(dt: float) -> void:
	flow_t -= dt
	if flow_t <= 0.0:
		flow_t = 0.25
		make_flow()
	for i in enemies.size():
		var e := enemies[i]
		var to := pos - e.pos
		var dist := to.length()
		var sees := dist < 700.0 and clear_line(e.pos, pos)
		var dir := to / maxf(dist, 0.01)
		if not sees:
			dir = _path_dir(e)
		var shooter := e.kind in ["robot", "soldier", "boss"]
		var go := 1.0
		if shooter and sees and e.kind != "boss":
			if dist < 210.0: go = -0.6
			elif dist < 320.0: go = 0.0
		for j in range(i + 1, enemies.size()):
			var o := enemies[j]
			var gap := e.pos - o.pos
			var need := e.r + o.r
			var l2 := gap.length_squared()
			if l2 < need * need and l2 > 0.01:
				var fix := gap.normalized() * (need - sqrt(l2)) * 0.25
				e.pos += fix
				o.pos -= fix
		e.push = e.push.lerp(Vector2.ZERO, minf(1.0, dt * 9.0))
		e.pos = slide(e.pos + (dir * e.speed * go + e.push) * dt, e.r)
		e.rot = lerp_angle(e.rot, (to if sees else dir).angle(), minf(1.0, dt * 9.0))
		e.flash = maxf(0.0, e.flash - dt)
		e.cool -= dt
		if shooter and sees and e.cool <= 0.0:
			_enemy_shoot(e)
		elif e.cool <= 0.0 or e.kind == "boss":
			if dist < e.r + PLAYER_R + 6.0 and hurt_t <= 0.0:
				hurt(e.dmg)
				e.cool = maxf(e.cool, 0.7)
	var alive: Array[Enemy] = []
	for e in enemies:
		if not e.dead:
			alive.append(e)
	enemies = alive


func _path_dir(e: Enemy) -> Vector2:
	var c := cell_of(e.pos)
	var low := flow[c.y * COLS + c.x]
	if low < 0:
		low = 9999
	var target := c
	for s: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var n := c + s
		if at(n) == EMPTY and flow[n.y * COLS + n.x] >= 0 and flow[n.y * COLS + n.x] < low:
			low = flow[n.y * COLS + n.x]
			target = n
	return ((Vector2(target) + Vector2(0.5, 0.5)) * CELL - e.pos).normalized()


func _enemy_shoot(e: Enemy) -> void:
	var a := (pos - e.pos).angle()
	match e.kind:
		"robot":
			_foe_bullet(e, a, 300.0)
			e.cool = 1.9
		"soldier":
			_foe_bullet(e, a + randf_range(-0.08, 0.08), 380.0)
			e.burst += 1
			e.cool = 0.14 if e.burst % 3 != 0 else 2.0
		"boss":
			e.burst += 1
			if e.burst % 4 == 0:
				for k in 14:
					_foe_bullet(e, a + TAU * k / 14.0, 230.0)
				e.cool = 1.6
			else:
				for k in 3:
					_foe_bullet(e, a + (k - 1) * 0.2, 310.0)
				e.cool = 0.75
	sfx.play("laser")


func _foe_bullet(e: Enemy, a: float, speed: float) -> void:
	var b := Bullet.new()
	b.foe = true
	b.pos = e.pos + Vector2.from_angle(a) * e.r
	b.vel = Vector2.from_angle(a) * speed
	b.dmg = 9.0 * (1.0 + 0.05 * (level - 1))
	b.left = 750.0
	b.color = Color("ff4d5e")
	bullets.append(b)


func _bullets(dt: float) -> void:
	var keep: Array[Bullet] = []
	# Explosions can add to other lists but never to this one.
	for b in bullets:
		var travel := b.vel.length() * dt
		var steps := int(travel / 16.0) + 1
		var gone := false
		for s in steps:
			b.pos += b.vel * dt / steps
			var c := cell_of(b.pos)
			if at(c) != EMPTY:
				if not b.foe and b.blast <= 0.0:
					hit_cell(c, b.dmg)
				puff(b.pos, b.color, 3, 80.0)
				gone = true
				break
			if b.foe:
				if b.pos.distance_squared_to(pos) < 400.0:
					if hurt_t <= 0.0:
						hurt(b.dmg)
					gone = true
					break
			elif _hit_enemy(b):
				gone = true
				break
		b.left -= travel
		if not gone and b.left > 0.0:
			keep.append(b)
		elif b.blast > 0.0:
			explode(b.pos, b.blast, b.dmg)
	bullets = keep


## Returns true when the bullet is used up.
func _hit_enemy(b: Bullet) -> bool:
	for e in enemies:
		if e.dead or e in b.hits:
			continue
		var reach := e.r + (10.0 if b.flame else 5.0)
		if e.pos.distance_squared_to(b.pos) < reach * reach:
			if b.blast > 0.0:
				return true
			b.hits.append(e)
			if e.kind != "boss":
				e.push += b.vel.normalized() * minf(b.dmg * 6.0, 260.0)
			damage(e, b.dmg)
			b.pierce -= 1
			return b.pierce < 0
	return false


func damage(e: Enemy, amount: float) -> void:
	if e.dead:
		return
	e.hp -= amount
	e.flash = 0.08
	var robotic := e.kind in ["robot", "boss"]
	puff(e.pos, Color("9fb4c8") if robotic else Color("7ac74f"), 3, 120.0)
	if e.hp > 0.0:
		sfx.play("hit")
		return
	e.dead = true
	kills += 1
	score += int(KINDS[e.kind]["pts"]) * level
	sfx.play("die")
	puff(e.pos, Color("ffb347") if robotic else Color("5fae3a"), 14, 190.0)
	world.stain(e.pos, robotic)
	_drop_coin(e.pos, Perks.COINS[e.kind])
	if e.kind == "boss":
		explode(e.pos, 150.0, 60.0)
		hearts.append(e.pos)
	elif randf() < 0.08 + 0.02 * perk("hearts"):
		hearts.append(e.pos)


func hit_cell(c: Vector2i, amount: float) -> void:
	match at(c):
		CRATE:
			crate_hp[c] = float(crate_hp.get(c, 0.0)) - amount
			if crate_hp[c] <= 0.0:
				grid[c.y * COLS + c.x] = EMPTY
				puff((Vector2(c) + Vector2(0.5, 0.5)) * CELL, Color("b07a3c"), 14, 170.0)
				if randf() < 0.15 + 0.03 * perk("hearts"):
					hearts.append((Vector2(c) + Vector2(0.5, 0.5)) * CELL)
				world.map_changed()
		BARREL:
			grid[c.y * COLS + c.x] = EMPTY
			world.map_changed()
			explode((Vector2(c) + Vector2(0.5, 0.5)) * CELL, 125.0, 70.0 + 14.0 * level)


func explode(p: Vector2, radius: float, dmg: float) -> void:
	sfx.play("boom")
	shake = 14.0
	var ring := Bit.new()
	ring.ring = true
	ring.pos = p
	ring.size = radius
	ring.life = 0.3
	ring.full = 0.3
	ring.color = Color("ffcf5e")
	bits.append(ring)
	puff(p, Color("ff7a2a"), 18, 300.0)
	puff(p, Color("555555"), 10, 160.0)
	for e in enemies:
		var d := e.pos.distance_to(p)
		if d < radius + e.r:
			damage(e, dmg * lerpf(1.0, 0.5, clampf(d / radius, 0.0, 1.0)))
	var lo := cell_of(p - Vector2(radius, radius))
	var hi := cell_of(p + Vector2(radius, radius))
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var c := Vector2i(x, y)
			if at(c) in [CRATE, BARREL] and ((Vector2(c) + Vector2(0.5, 0.5)) * CELL).distance_to(p) < radius:
				hit_cell(c, dmg)


func hurt(amount: float) -> void:
	if state != State.PLAY or god:
		return
	hp -= amount
	hurt_t = 0.35
	shake = maxf(shake, 9.0)
	sfx.play("hurt")
	puff(pos, Color("ff5468"), 8, 150.0)
	if hp <= 0.0 and lives > 0:
		lives -= 1
		hp = max_hp * 0.5
		hurt_t = 2.0
		explode(pos, 220.0, 60.0 + 20.0 * level)
		return
	if hp <= 0.0:
		hp = 0.0
		explode(pos, 60.0, 0.0)
		keep_best()
		set_state(State.DEAD)


func _pickups() -> void:
	for i in range(hearts.size() - 1, -1, -1):
		if hearts[i].distance_to(pos) < 42.0 and hp < max_hp:
			hp = minf(max_hp, hp + 25.0)
			hearts.remove_at(i)
			sfx.play("pick")


func puff(p: Vector2, color: Color, count: int, speed: float) -> void:
	if bits.size() > 220:
		return
	for i in count:
		var b := Bit.new()
		b.pos = p
		b.vel = Vector2.from_angle(randf() * TAU) * speed * randf_range(0.3, 1.0)
		b.full = randf_range(0.2, 0.5)
		b.life = b.full
		b.size = randf_range(2.5, 6.0)
		b.color = color
		bits.append(b)


func _move_bits(dt: float) -> void:
	var keep: Array[Bit] = []
	for b in bits:
		b.life -= dt
		b.pos += b.vel * dt
		b.vel *= 1.0 - minf(1.0, dt * 4.0)
		if b.life > 0.0:
			keep.append(b)
	bits = keep


func pick_card(i: int) -> void:
	# The short wait stops a thumb that is still shooting from picking by accident.
	if state != State.CARDS or state_t < 0.45 or i < 0 or i >= cards.size():
		return
	var card: Dictionary = cards[i]
	if card["kind"] == "gun":
		gun = card["gun"]
	else:
		Guns.upgrade(gun, card["id"])
	sfx.play("pick")
	level += 1
	start_level()


## Dev menu: jumps to a level of the run that is going on.
func jump(to: int) -> void:
	menus.stack.clear()
	level = to
	start_level()


func toggle_pause() -> void:
	if state in [State.PLAY, State.CLEAR, State.CARDS]:
		hud.reset_sticks()
		paused_from = state
		paused_t = state_t
		set_state(State.PAUSE)
	elif state == State.PAUSE:
		menus.stack.clear()
		set_state(paused_from)
		state_t = paused_t
