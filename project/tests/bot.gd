extends Node
## Test robot that plays the game and saves pictures. Never part of the web build.
## Run: godot --path project -- --bot --out=C:/some/folder [--levels=6]

var g: Node
var out := ""
var levels := 6
var seen := {}
var t := 0.0
var picks := {"gun": 0, "up": 0}
var cards_ok := true
var stuck := 0.0
var career := 0      # --career=N: N real games in a row with no help, buying upgrades between them
var game_no := 0
var runs := []
var began := 0.0
var secs := 0.0


func _ready() -> void:
	g = get_parent()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		if a.begins_with("--career="): career = int(a.trim_prefix("--career="))
		if a.begins_with("--levels="): levels = int(a.trim_prefix("--levels="))
	if "--menus" in OS.get_cmdline_user_args():
		set_process(false)
		var test: RefCounted = load("res://tests/menu_test.gd").new()
		test.g = g
		test.bot = self
		var bad: int = await test.run()
		print("MENUS ", "PASS" if bad == 0 else "FAIL %d" % bad)
		get_tree().quit(bad)
		return
	if career > 0:
		g.save.reset_progress()
		g.save.two = "--two" in OS.get_cmdline_user_args()
		return
	g.save.two = "--two" in OS.get_cmdline_user_args()
	Engine.time_scale = 3.0
	Engine.max_physics_steps_per_frame = 16


func shot(id: String) -> void:
	if seen.has(id) or out == "":
		return
	seen[id] = true
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + id + ".png")


## Real games: the bot can die, and spends its coins like a player would.
func _career(dt: float) -> void:
	var S: Dictionary = g.State
	match g.state:
		S.TITLE:
			g.start_mode("--power" in OS.get_cmdline_user_args())
			secs = 0.0
		S.PLAY, S.CLEAR:
			secs += dt
			g.hud.bot_fire = true
			_steer()
			if g.state_t > 120.0:
				for e in g.enemies: print("STUCK ", e.kind, " at ", e.pos, " cell ", g.cell_of(e.pos), " what ", g.at(g.cell_of(e.pos)), " flow ", g.flow[g.cell_of(e.pos).y * g.COLS + g.cell_of(e.pos).x], " wind ", e.wind, " cool ", e.cool, " stun ", e.stun, " hp ", e.hp, " shield ", e.shield)
				for h in g.heroes: print("HERO ", h.pos, " down ", h.down, " ammo ", h.ammo, " reload ", h.reload_t, " aim ", g.hud.aim(h), " way ", _way(h), " spawn ", g.to_spawn)
				print("BOT FAIL: level %d never ended, left %d" % [g.level, g.enemies.size() + g.to_spawn.size()])
				get_tree().quit(1)
		S.CARDS:
			secs += dt
			if g.state_t > 0.6:
				g.pick_card(2 if g.heroes[g.picker].gun["id"] != "pistol" else 0)
		S.DEAD:
			if g.state_t < 0.8: return
			game_no += 1
			runs.append(g.level)
			var bought := []
			var more := true
			while more and g.power:
				more = false
				var ids: Array = Perks.LIST.keys()
				ids.sort_custom(func(a: String, b: String) -> bool: return Perks.price(a, g.save.has(a)) < Perks.price(b, g.save.has(b)))
				for id: String in ids:
					if g.save.buy(id):
						bought.append(id)
						more = true
						break
			for id: String in Perks.GUNS:
				if g.power and id not in g.save.guns and g.save.coins >= Perks.GUNS[id] and Perks.GUNS[id] > 0 and game_no % 4 == 0: g.save.take_gun(id)
			print("game %d: level %d, %d kills, %d min %02d s, +%d coins, gun %s +%d, bought %s, left %d" % [game_no, g.level, g.kills, int(secs) / 60, int(secs) % 60, g.earned, g.gun["name"], g.gun["ups"], bought, g.save.coins])
			if game_no >= career:
				print("CAREER levels ", runs, " upgrades ", g.save.perks)
				get_tree().quit()
				return
			g.to_title()


func _process(dt: float) -> void:
	if career > 0:
		_career(dt)
		return
	t += dt
	var S: Dictionary = g.State
	match g.state:
		S.TITLE:
			shot("title")
			if t > 1.0:
				g.start_mode("--power" in OS.get_cmdline_user_args())
		S.PLAY:
			for h in g.heroes: h.hp = maxf(h.hp, 60.0)
			g.hud.bot_fire = true
			_steer()
			if g.state_t > 6.0 and g.enemies.size() > 3:
				shot("level%d" % g.level)
			stuck = g.state_t
			if stuck > 240.0:
				print("BOT FAIL: level %d never ended, left %d" % [g.level, g.enemies.size() + g.to_spawn.size()])
				get_tree().quit(1)
		S.CARDS:
			if g.state_t > 0.2:
				shot("cards%d" % g.level)
			if g.state_t > 0.9:
				var kinds: Array = g.cards.map(func(c: Dictionary) -> String: return c["kind"])
				if kinds != ["gun", "gun", "up"] or g.cards[0]["id"] == g.cards[1]["id"]:
					cards_ok = false
				var before: String = str(g.heroes[g.picker].gun)
				if g.picker + 1 < g.heroes.size():
					g.pick_card(1)
					return
				var i := 2 if g.level % 2 == 0 else 0
				picks[g.cards[i]["kind"]] += 1
				print("level %d cleared, kills %d, coins %d, picking %s" % [g.level, g.kills, g.earned, g.cards[i]["title"]])
				if g.level >= levels:
					g.hp = 1.0
					g.pick_card(i)
					for h in g.heroes:
						h.lives = 0
						g.hurt(9999.0, h)
					return
				g.pick_card(i)
				if str(g.heroes[-1].gun) == before:
					cards_ok = false
		S.DEAD:
			if g.state_t > 0.8:
				await shot("dead")
				var ok: bool = cards_ok and g.level == levels + 1
				print("BOT %s: cards_ok=%s picks=%s score=%d" % ["PASS" if ok else "FAIL", cards_ok, picks, g.score])
				get_tree().quit(0 if ok else 1)


func _steer() -> void:
	for h in g.heroes:
		var way := _way(h)
		if h.place == 0: g.hud.bot_move = way
		else: g.hud.bot_move2 = way
		if way != Vector2.ZERO and not h.down and _danger(h): g.roll(h.place)


## Rolls like a player who sees it coming, but not every time.
func _danger(h: Object) -> bool:
	if randf() < 0.75: return false
	for b in g.bombs:
		if b.t < 0.3 and b.pos.distance_to(h.pos) < b.r + 10.0: return true
	for b in g.bullets:
		if b.foe and b.pos.distance_to(h.pos) < 80.0 and b.vel.dot(h.pos - b.pos) > 0.0: return true
	for e in g.enemies:
		if e.dash > 0.0 and e.pos.distance_to(h.pos) < 170.0: return true
		if e.plan == "burst" and e.wind < 0.3 and e.pos.distance_to(h.pos) < 100.0: return true
		if e.pos.distance_to(h.pos) < e.r + 32.0: return true
	return false


func _way(h: Object) -> Vector2:
	var away := Vector2.ZERO
	for o in g.heroes:
		if o.down and o != h:
			var near: Object = g.nearest_enemy(h.pos, 200.0)
			if near == null: return (o.pos - h.pos).limit_length(1.0) if o.pos.distance_to(h.pos) > 40.0 else Vector2.ZERO
	for b in g.bombs:
		if b.pos.distance_to(h.pos) < b.r + 30.0: away += (h.pos - b.pos + Vector2(1, 0)).normalized() * 200.0
	for e in g.enemies:
		var d: Vector2 = h.pos - e.pos
		if e.wind > 0.0 and e.plan == "charge": away += e.aim.orthogonal() * (200.0 if e.aim.orthogonal().dot(d) > 0.0 else -200.0)
		if d.length() < 230.0:
			away += d.normalized() * (230.0 - d.length())
	var mid: Vector2 = Vector2(g.COLS, g.ROWS) * 32.0
	if away == Vector2.ZERO and g.nearest_enemy(h.pos, 560.0) == null and not g.enemies.is_empty():
		var c: Vector2i = g.cell_of(h.pos)
		away = g.enemies[0].pos - h.pos
		if g.at(c + Vector2i(away.normalized().round())) != g.EMPTY:
			away = away.orthogonal()
	else:
		away += (mid - h.pos) * 0.15
	return away.limit_length(1.0)
