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
	"mini": {"hp": 14.0, "speed": 150.0, "dmg": 6.0, "scale": 0.62, "pts": 5, "tint": Color(0.8, 1.0, 0.6)},
	"exploder": {"hp": 26.0, "speed": 150.0, "dmg": 30.0, "scale": 0.95, "pts": 20, "tint": Color(1.0, 0.5, 0.3)},
	"splitter": {"hp": 60.0, "speed": 78.0, "dmg": 12.0, "scale": 1.25, "pts": 25, "tint": Color(0.8, 1.0, 0.6)},
	"shield": {"hp": 55.0, "speed": 82.0, "dmg": 14.0, "scale": 1.05, "pts": 35, "tint": Color(0.75, 0.85, 1.0)},
	"soldier": {"hp": 65.0, "speed": 105.0, "dmg": 8.0, "scale": 1.0, "pts": 35, "tint": Color.WHITE},
	"boss": {"hp": 750.0, "speed": 58.0, "dmg": 22.0, "scale": 2.4, "pts": 500, "tint": Color(1.0, 0.75, 0.75)},
	"giant": {"hp": 950.0, "speed": 70.0, "dmg": 26.0, "scale": 2.7, "pts": 600, "tint": Color(1.0, 0.7, 0.6)},
	"captain": {"hp": 800.0, "speed": 95.0, "dmg": 20.0, "scale": 2.0, "pts": 700, "tint": Color.WHITE},
}
const BOSSES := {"boss": "WAR ROBOT", "giant": "THE GIANT", "captain": "THE CAPTAIN"}  # They take turns
const ROLL_TIME := 0.28
const ROLL_WAIT := 1.1
const HELP_TIME := 2.0  # Seconds next to a friend who is down


class Hero:
	var place := 0
	var pos: Vector2
	var face := 0.0
	var hp := 100.0
	var hurt_t := 0.0
	var gun := {}
	var ammo := 0
	var reload_t := 0.0
	var fire_t := 0.0
	var recoil := 0.0
	var roll_t := 0.0
	var roll_wait := 0.0
	var roll_way := Vector2.RIGHT
	var lives := 0
	var down := false
	var help_t := 0.0


## Something in the air. It hurts where the circle is when it lands.
class Bomb:
	var from: Vector2
	var pos: Vector2
	var t: float
	var full: float
	var r: float
	var dmg: float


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
	var plan: String      # A big attack that is coming
	var wind: float       # Seconds until it comes
	var wind_full: float
	var aim: Vector2
	var dash: float
	var stun: float
	var shield: float
	var num: Bit          # The damage number that is still going up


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
	var text: String
	var worth: float


var state: State = State.TITLE
var level := 1
var score := 0
var new_best := false
var two := false      # Two players on one screen
var power := false    # A Power Run uses the upgrades. A Fresh Run never does
var earned := 0       # Coins from this run
var coins: Array[Vector2] = []  # On the ground
var coin_worth: Array[int] = []
var max_hp := 100.0
var god := false      # Dev menu: nothing hurts
var save := SaveData.new()
var paused_from: State = State.PLAY
var paused_t := 0.0
var kills := 0
var grid := PackedByteArray()
var crate_hp := {}
var flow := PackedInt32Array()
var flow_t := 0.0

var heroes: Array[Hero] = [Hero.new()]
var picker := 0      # Whose turn it is to pick a card
var bombs: Array[Bomb] = []
var births: Array = []  # [kind, place] of enemies that come out of other enemies
var clean := true    # Nobody was hit in this level
var banners: Array = []  # Awards to show: [name, coins]
var banner_t := 0.0

# The first player, by short names.
var pos: Vector2:
	get: return heroes[0].pos
	set(v): heroes[0].pos = v
var hp: float:
	get: return heroes[0].hp
	set(v): heroes[0].hp = v
var gun: Dictionary:
	get: return heroes[0].gun
	set(v): heroes[0].gun = v
var lives: int:
	get: return heroes[0].lives
	set(v): heroes[0].lives = v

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
	heroes.clear()
	for i in 2 if two else 1:
		var h := Hero.new()
		h.place = i
		h.hp = max_hp
		h.lives = perk("life")
		h.gun = tuned(save.first_gun if power else "pistol", 1)
		heroes.append(h)
	new_best = false
	menus.stack.clear()
	level = 1
	score = 0
	kills = 0
	start_level()


## A new gun, with the steps of Tuned Guns already on it.
func tuned(id: String, at_level: int) -> Dictionary:
	var made := Guns.make(id, at_level)
	for i in perk("tuned"): Guns.upgrade(made, Perks.TUNES[i])
	return made


func up_heroes() -> Array[Hero]:
	return heroes.filter(func(h: Hero) -> bool: return not h.down)


func mode_key() -> String:
	return ("power" if power else "fresh") + ("2" if two else "")


## Steps bought of an upgrade. Always 0 in a Fresh Run.
func perk(id: String) -> int:
	return save.has(id) if power else 0


func start_mode(with_power: bool) -> void:
	keep_best()  # The last run still counts for its own mode
	score = 0
	power = with_power
	two = save.two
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
	if score > int(save.tops.get(mode_key(), 0)):
		save.tops[mode_key()] = score
		new_best = true
	save.store()  # Coins too


func add_coins(n: int) -> void:
	save.coins += n
	earned += n
	count("coins", n)


## Counts something and gives the awards that wait for it.
func count(stat: String, n := 1) -> void:
	save.stats[stat] = int(save.stats.get(stat, 0)) + n
	for id: String in Awards.LIST:
		var a: Dictionary = Awards.LIST[id]
		if a.get("stat", "") == stat and save.stats[stat] >= a["need"]: award(id)


func award(id: String) -> void:
	if save.awards.has(id): return
	save.awards[id] = true
	save.coins += Awards.LIST[id]["coins"]
	save.store()
	banners.append([Awards.LIST[id]["name"], Awards.LIST[id]["coins"]])
	sfx.play("win")


func _drop_coin(p: Vector2, worth: int) -> void:
	coins.append(p + Vector2(randf_range(-14, 14), randf_range(-14, 14)))
	coin_worth.append(worth)


## Coins fly to the player when they are close, or from everywhere when the level is done.
func _coins(dt: float) -> void:
	for i in range(coins.size() - 1, -1, -1):
		var h := nearest_hero(coins[i])
		if h == null: return
		var d := coins[i].distance_to(h.pos)
		if state == State.CLEAR or d < 150.0:
			coins[i] = coins[i].move_toward(h.pos, (1400.0 if state == State.CLEAR else 520.0) * dt)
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
	bombs.clear()
	births.clear()


func start_level() -> void:
	clear_level()
	clean = true
	picker = 0
	for h in heroes:
		h.ammo = h.gun["mag"]
		h.reload_t = 0.0
		h.fire_t = 0.0
		h.roll_t = 0.0
		h.roll_wait = 0.0
		h.help_t = 0.0
		if h.down:
			h.down = false
			h.hp = max_hp * 0.5
	var pool: Array[String] = ["zombie", "zombie", "zombie"]
	if level >= 2: pool.append("runner")
	if level >= 3: pool.append_array(["robot", "exploder"])
	if level >= 4: pool.append_array(["brute", "runner", "splitter"])
	if level >= 6: pool.append_array(["soldier", "shield", "exploder"])
	for i in mini(int((8 + level * 4) * (1.5 if two else 1.0)), 90):
		to_spawn.append(pool.pick_random())
	if level % 5 == 0:
		to_spawn.push_front(boss_of(level))
	spawn_t = 0.6
	flow_t = 0.0
	hud.reset_sticks()
	set_state(State.PLAY)


func boss_of(at_level: int) -> String:
	return BOSSES.keys()[(at_level / 5 - 1) % BOSSES.size()]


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
		for h in heroes: h.pos = Vector2(COLS, ROWS) * CELL / 2.0 + Vector2((h.place - 0.5) * 70.0 if heroes.size() > 1 else 0.0, 0)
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
	var queue: Array[Vector2i] = []
	for h in heroes if up_heroes().is_empty() else up_heroes():
		var from := cell_of(h.pos)
		queue.append(from)
		flow[from.y * COLS + from.x] = 0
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


## Nothing between two points. Visits every cell on the way, and does not pass where two walls touch at a corner.
func clear_line(a: Vector2, b: Vector2) -> bool:
	var c := cell_of(a)
	var end := cell_of(b)
	var d := b - a
	var step := Vector2i(1 if d.x > 0.0 else -1, 1 if d.y > 0.0 else -1)
	var gap := Vector2(CELL / maxf(absf(d.x), 0.001), CELL / maxf(absf(d.y), 0.001))
	var next := Vector2(
		((c.x + maxi(step.x, 0)) * CELL - a.x) / (d.x if absf(d.x) > 0.001 else 0.001 * step.x),
		((c.y + maxi(step.y, 0)) * CELL - a.y) / (d.y if absf(d.y) > 0.001 else 0.001 * step.y))
	for i in COLS + ROWS:
		if c == end: return true
		if absf(next.x - next.y) < 0.004 and at(c + Vector2i(step.x, 0)) != EMPTY and at(c + Vector2i(0, step.y)) != EMPTY: return false
		if next.x < next.y:
			if next.x > 1.0: return true
			next.x += gap.x
			c.x += step.x
		else:
			if next.y > 1.0: return true
			next.y += gap.y
			c.y += step.y
		if c != end and at(c) != EMPTY: return false
	return true


## The whole body can walk straight there, not only the eyes.
func _fits(e: Enemy, to: Vector2, dir: Vector2) -> bool:
	var side := dir.orthogonal() * e.r * 0.95
	return clear_line(e.pos + side, to + side) and clear_line(e.pos - side, to - side)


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


func nearest_hero(from: Vector2) -> Hero:
	var found: Hero = null
	for h in heroes:
		if not h.down and (found == null or h.pos.distance_squared_to(from) < found.pos.distance_squared_to(from)): found = h
	return found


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
	if not banners.is_empty():
		banner_t += dt
		if banner_t > 3.0:
			banner_t = 0.0
			banners.pop_front()
	match state:
		State.PLAY:
			for h in heroes: _player(h, dt)
			_spawn(dt)
			_enemies(dt)
			_bullets(dt)
			_bombs(dt)
			_pickups()
			_coins(dt)
			if state == State.PLAY and enemies.is_empty() and to_spawn.is_empty():
				sfx.play("win")
				for h in heroes:
					if h.down:
						h.down = false
						h.hp = 0.0
					h.hp = minf(max_hp, h.hp + 25.0)
				add_coins(Perks.bonus(level))
				bombs.clear()
				if clean and level >= 3: award("clean")
				for n in [5, 10, 15]:
					if level == n: award("level%d" % n)
				if level == 5 and two: award("two")
				if level == 8 and not power: award("fresh10")
				save.store()
				set_state(State.CLEAR)
		State.CLEAR:
			for h in heroes: _player(h, dt)
			_bullets(dt)
			_coins(dt)
			if state_t > 1.3:
				while not coins.is_empty(): _take_coin(0)
				save.store()
				_deal()
				hud.reset_sticks()
				set_state(State.CARDS)


func _deal() -> void:
	cards = Guns.deal(heroes[picker].gun, level + 1)
	for c: Dictionary in cards:
		if c["kind"] == "gun": c["gun"] = tuned(c["id"], level + 1)


func _player(h: Hero, dt: float) -> void:
	h.hurt_t = maxf(0.0, h.hurt_t - dt)
	h.recoil = maxf(0.0, h.recoil - dt * 40.0)
	h.roll_wait = maxf(0.0, h.roll_wait - dt)
	if h.down:
		_help(h, dt)
		return
	if h.roll_t > 0.0:
		h.roll_t -= dt
		h.pos = slide(h.pos + h.roll_way * 640.0 * dt, PLAYER_R)
		return
	h.pos = slide(h.pos + hud.move_dir(h) * 235.0 * (1.0 + 0.04 * perk("speed")) * dt, PLAYER_R)
	var aim: Dictionary = hud.aim(h)
	if aim["has"]:
		h.face = aim["angle"]
	h.fire_t -= dt
	if h.reload_t > 0.0:
		h.reload_t -= dt
		if h.reload_t <= 0.0:
			h.ammo = h.gun["mag"]
			sfx.play("reload")
	elif aim["fire"] and h.fire_t <= 0.0 and state == State.PLAY:
		_shoot(h)


## A friend who stands close gets you up again.
func _help(h: Hero, dt: float) -> void:
	var near := up_heroes().any(func(o: Hero) -> bool: return o.pos.distance_to(h.pos) < 70.0)
	h.help_t = maxf(0.0, h.help_t + (dt if near else -dt))
	if h.help_t >= HELP_TIME:
		h.down = false
		h.help_t = 0.0
		h.hp = max_hp * 0.4
		h.hurt_t = 1.5
		sfx.play("pick")
		count("helped")


## A quick roll. Nothing can hurt you while you roll.
func roll(place := 0) -> void:
	if place >= heroes.size() or state not in [State.PLAY, State.CLEAR]: return
	var h := heroes[place]
	if h.down or h.roll_wait > 0.0: return
	var way: Vector2 = hud.move_dir(h)
	h.roll_way = way.normalized() if way != Vector2.ZERO else Vector2.from_angle(h.face)
	h.roll_t = ROLL_TIME
	h.roll_wait = ROLL_WAIT
	sfx.play("roll")
	puff(h.pos, Color(1, 1, 1, 0.6), 6, 90.0)
	count("rolls")


func reload(place := 0) -> void:
	if place >= heroes.size(): return
	var h := heroes[place]
	if state == State.PLAY and h.reload_t <= 0.0 and h.ammo < int(h.gun["mag"]):
		h.reload_t = reload_time(h)


func reload_time(h := heroes[0]) -> float:
	return float(h.gun["reload"]) * (1.0 - 0.1 * perk("reload"))


func _shoot(h: Hero) -> void:
	var gun_now := h.gun
	h.fire_t = 1.0 / (float(gun_now["rate"]) * (1.0 + 0.1 * perk("rate")))
	h.ammo -= 1
	h.recoil = 5.0
	var n: int = gun_now["n"]
	var spread: float = gun_now["spread"]
	var muzzle := h.pos + Vector2(30, 10).rotated(h.face)
	if at(cell_of(muzzle)) != EMPTY:
		muzzle = h.pos
	for i in n:
		var a := h.face + randf_range(-spread, spread)
		if n > 1:
			a = h.face + lerpf(-spread, spread, float(i) / (n - 1)) + randf_range(-0.03, 0.03)
		var b := Bullet.new()
		b.pos = muzzle
		b.vel = Vector2.from_angle(a) * float(gun_now["speed"]) * randf_range(0.95, 1.05)
		b.dmg = float(gun_now["dmg"]) * (1.0 + 0.2 * perk("damage"))
		b.left = gun_now["range"]
		b.pierce = gun_now["pierce"]
		b.blast = gun_now["blast"]
		b.color = gun_now["color"]
		b.flame = gun_now["id"] == "flamer"
		bullets.append(b)
	match String(gun_now["id"]):
		"laser": sfx.play("laser")
		"flamer": sfx.play("flame")
		"shotgun", "sniper", "rocket":
			sfx.play("heavy")
			shake = maxf(shake, 5.0)
		_: sfx.play("shot")
	if h.ammo <= 0:
		h.reload_t = reload_time(h)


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
		if up_heroes().all(func(h: Hero) -> bool: return p.distance_to(h.pos) > 380.0):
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
	if kind == "shield": e.shield = e.max_hp * 0.8
	enemies.append(e)
	puff(p, Color(0.5, 0.9, 0.5), 8, 90.0)


func _enemies(dt: float) -> void:
	for b: Array in births:
		add_enemy(b[0], slide(b[1], 14.0))
	births.clear()
	flow_t -= dt
	if flow_t <= 0.0:
		flow_t = 0.25
		make_flow()
	for i in enemies.size():
		var e := enemies[i]
		if e.dead: continue
		var h := nearest_hero(e.pos)
		if h == null: return
		var to := h.pos - e.pos
		var dist := to.length()
		var sees := dist < 700.0 and clear_line(e.pos, h.pos)
		var dir := to / maxf(dist, 0.01)
		if not sees or dist > e.r + 60.0 and not _fits(e, h.pos, dir):
			dir = _path_dir(e)
		var big := BOSSES.has(e.kind)
		var shooter := e.kind in ["robot", "soldier"]
		var go := 1.0
		if (shooter or e.kind == "captain") and sees:
			if dist < 210.0: go = -0.6
			elif dist < 320.0: go = 0.0
		if e.wind > 0.0 or e.stun > 0.0: go = 0.0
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
		e.flash = maxf(0.0, e.flash - dt)
		e.stun = maxf(0.0, e.stun - dt)
		if e.dash > 0.0:
			_dash(e, dt)
		else:
			e.pos = slide(e.pos + (dir * e.speed * go + e.push) * dt, e.r)
			var turn := (to if sees else dir).angle()
			if e.kind == "shield": e.rot = rotate_toward(e.rot, turn, 1.5 * dt)  # Slow, so you can get behind it
			elif e.stun <= 0.0: e.rot = lerp_angle(e.rot, turn, minf(1.0, dt * 9.0))
		if e.wind > 0.0:
			e.wind -= dt
			if e.wind <= 0.0: _big_attack(e, h)
			continue
		e.cool -= dt
		if e.kind == "exploder":
			if dist < 62.0 and sees: _warn(e, "burst", 0.55)
			continue
		if e.cool <= 0.0 and e.stun <= 0.0 and e.dash <= 0.0 and (big and (sees or e.kind != "boss") or shooter and sees):
			_enemy_shoot(e, h)
		elif e.cool <= 0.0 or big:
			if dist < e.r + PLAYER_R + 6.0 and h.hurt_t <= 0.0 and h.roll_t <= 0.0:
				hurt(e.dmg, h)
				e.cool = maxf(e.cool, 0.7)
	var alive: Array[Enemy] = []
	for e in enemies:
		if not e.dead:
			alive.append(e)
	enemies = alive


## Shows a big attack before it comes.
func _warn(e: Enemy, plan: String, secs: float) -> void:
	e.plan = plan
	e.wind = secs
	e.wind_full = secs
	sfx.play("warn")


func _big_attack(e: Enemy, h: Hero) -> void:
	match e.plan:
		"burst":
			damage(e, 99999.0)
			_blast_heroes(e.pos, 95.0, e.dmg)
		"ring":
			for k in 14:
				_foe_bullet(e, e.aim.angle() + TAU * k / 14.0, 230.0)
			e.cool = 1.5
			sfx.play("laser")
		"charge":
			e.dash = 0.95
			e.cool = 2.2
		"call":
			for k in 3 + mini(level / 5, 4):
				births.append(["zombie" if k % 3 else "runner", e.pos + Vector2.from_angle(TAU * k / 5.0) * (e.r + 26.0)])
			e.cool = 1.6
		"bombs":
			for k in 4 + mini(level / 10, 4):
				var b := Bomb.new()
				b.from = e.pos
				b.pos = h.pos + (Vector2.ZERO if k == 0 else Vector2.from_angle(randf() * TAU) * randf_range(90.0, 210.0))
				b.full = 1.15 + k * 0.12
				b.t = b.full
				b.r = 88.0
				b.dmg = e.dmg * 1.1
				bombs.append(b)
			e.cool = 1.9
			sfx.play("heavy")
	e.plan = ""


## The giant runs in a straight line. A wall stops it and leaves it dizzy.
func _dash(e: Enemy, dt: float) -> void:
	e.dash -= dt
	var step := e.aim * 560.0 * dt
	var next := slide(e.pos + step, e.r)
	for way: float in [-0.6, 0.0, 0.6]:
		var c := cell_of(e.pos + e.aim.rotated(way) * (e.r + 14.0))
		if at(c) in [CRATE, BARREL]: hit_cell(c, 999.0)
	if next.distance_to(e.pos) < step.length() * 0.4:
		e.dash = 0.0
		e.stun = 1.6
		e.cool = 2.2
		shake = 12.0
		sfx.play("boom")
	e.pos = next


func _blast_heroes(p: Vector2, radius: float, dmg: float) -> void:
	for h in up_heroes():
		if h.pos.distance_to(p) < radius + PLAYER_R * 0.5 and h.roll_t <= 0.0 and h.hurt_t <= 0.0: hurt(dmg, h)


func _bombs(dt: float) -> void:
	for i in range(bombs.size() - 1, -1, -1):
		var b := bombs[i]
		b.t -= dt
		if b.t > 0.0: continue
		bombs.remove_at(i)
		explode(b.pos, b.r, 25.0)
		_blast_heroes(b.pos, b.r, b.dmg)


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


func _enemy_shoot(e: Enemy, h: Hero) -> void:
	var a := (h.pos - e.pos).angle()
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
				e.aim = Vector2.from_angle(a)
				_warn(e, "ring", 0.9)
				return
			for k in 3:
				_foe_bullet(e, a + (k - 1) * 0.2, 290.0)
			e.cool = 0.9
		"giant":
			e.burst += 1
			e.aim = Vector2.from_angle(a)
			if e.burst % 3 == 0: _warn(e, "call", 0.8)
			else: _warn(e, "charge", 0.85)
			return
		"captain":
			e.burst += 1
			if e.burst % 6 == 0:
				_warn(e, "bombs", 0.6)
				return
			_foe_bullet(e, a + randf_range(-0.1, 0.1), 400.0)
			e.cool = 0.16 if e.burst % 6 != 5 else 1.1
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
				for h in heroes:
					if not h.down and h.roll_t <= 0.0 and b.pos.distance_squared_to(h.pos) < 400.0:
						if h.hurt_t <= 0.0: hurt(b.dmg, h)
						gone = true
						break
				if gone: break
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
			if e.shield > 0.0 and absf(angle_difference(e.rot, (-b.vel).angle())) < 1.15:
				e.shield -= b.dmg
				puff(b.pos, Color("cfe4ff"), 3, 140.0)
				if e.shield <= 0.0:
					sfx.play("boom")
					puff(e.pos, Color("9fc6ff"), 16, 220.0)
					count("shields")
				else:
					sfx.play("reload")
				return true
			if not BOSSES.has(e.kind):
				e.push += b.vel.normalized() * minf(b.dmg * 6.0, 260.0)
			damage(e, b.dmg)
			b.pierce -= 1
			return b.pierce < 0
	return false


func damage(e: Enemy, amount: float) -> void:
	if e.dead:
		return
	if e.stun > 0.0: amount *= 1.5  # Dizzy bosses are easy to hit hard
	e.hp -= amount
	e.flash = 0.08
	_number(e, amount)
	var robotic := e.kind in ["robot", "boss"]
	puff(e.pos, Color("9fb4c8") if robotic else Color("7ac74f"), 3, 120.0)
	if e.hp > 0.0:
		sfx.play("hit")
		return
	e.dead = true
	kills += 1
	count("kills")
	score += int(KINDS[e.kind]["pts"]) * level
	sfx.play("die")
	puff(e.pos, Color("ffb347") if robotic else Color("5fae3a"), 14, 190.0)
	world.stain(e.pos, robotic)
	_drop_coin(e.pos, Perks.COINS[e.kind])
	if e.kind == "splitter":
		for side in [-1, 1]: births.append(["mini", e.pos + Vector2(side * 16.0, 0)])
	if e.kind == "exploder":
		explode(e.pos, 95.0, 45.0)
	if BOSSES.has(e.kind):
		explode(e.pos, 150.0, 60.0)
		for i in heroes.size(): hearts.append(e.pos + Vector2(i * 40.0, 0))
		save.stats["beat_" + e.kind] = 1
		count("bosses")
		if BOSSES.keys().all(func(k: String) -> bool: return save.stats.has("beat_" + k)): award("bosses")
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
	var struck := 0
	for e in enemies:
		var d := e.pos.distance_to(p)
		if d < radius + e.r and not e.dead:
			struck += 1
			e.shield -= dmg
			damage(e, dmg * lerpf(1.0, 0.5, clampf(d / radius, 0.0, 1.0)))
	if struck >= 5 and dmg > 0.0: award("bang")
	var lo := cell_of(p - Vector2(radius, radius))
	var hi := cell_of(p + Vector2(radius, radius))
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var c := Vector2i(x, y)
			if at(c) in [CRATE, BARREL] and ((Vector2(c) + Vector2(0.5, 0.5)) * CELL).distance_to(p) < radius:
				hit_cell(c, dmg)


func hurt(amount: float, h := heroes[0]) -> void:
	if state != State.PLAY or god or h.down:
		return
	h.hp -= amount
	h.hurt_t = 0.35
	clean = false
	shake = maxf(shake, 9.0)
	sfx.play("hurt")
	puff(h.pos, Color("ff5468"), 8, 150.0)
	if h.hp > 0.0: return
	if h.lives > 0:
		h.lives -= 1
		h.hp = max_hp * 0.5
		h.hurt_t = 2.0
		explode(h.pos, 220.0, 60.0 + 20.0 * level)
		return
	h.hp = 0.0
	explode(h.pos, 60.0, 0.0)
	h.down = true
	if up_heroes().is_empty():
		keep_best()
		set_state(State.DEAD)


func _pickups() -> void:
	for h in up_heroes():
		for i in range(hearts.size() - 1, -1, -1):
			if hearts[i].distance_to(h.pos) < 42.0 and h.hp < max_hp:
				h.hp = minf(max_hp, h.hp + 25.0)
				hearts.remove_at(i)
				sfx.play("pick")


## Quick hits on the same enemy add up in one number.
func _number(e: Enemy, amount: float) -> void:
	if e.num != null and e.num.life > 0.3:
		e.num.worth += amount
	else:
		e.num = Bit.new()
		e.num.worth = amount
		e.num.vel = Vector2(randf_range(-20, 20), -70)
		bits.append(e.num)
	e.num.pos = e.pos + Vector2(0, -e.r - 8)
	e.num.full = 0.6
	e.num.life = 0.6
	e.num.text = str(maxi(1, roundi(minf(e.num.worth, 9999.0))))
	e.num.color = Color("ffe08a") if e.num.worth < 60.0 else Color("ff9a4a")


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
		heroes[picker].gun = card["gun"]
	else:
		Guns.upgrade(heroes[picker].gun, card["id"])
	sfx.play("pick")
	if picker + 1 < heroes.size():
		picker += 1
		_deal()
		set_state(State.CARDS)
		return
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
