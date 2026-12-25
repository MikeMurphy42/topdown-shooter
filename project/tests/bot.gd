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
		return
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
			if g.state_t > 400.0:
				print("BOT FAIL: level %d never ended, left %d" % [g.level, g.enemies.size() + g.to_spawn.size()])
				get_tree().quit(1)
		S.CARDS:
			secs += dt
			if g.state_t > 0.6:
				g.pick_card(2 if g.gun["id"] != "pistol" else 0)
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
			g.hp = maxf(g.hp, 60.0)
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
				var before: String = str(g.gun)
				var i := 2 if g.level % 2 == 0 else 0
				picks[g.cards[i]["kind"]] += 1
				print("level %d cleared, kills %d, coins %d, picking %s" % [g.level, g.kills, g.earned, g.cards[i]["title"]])
				if g.level >= levels:
					g.hp = 1.0
					g.pick_card(i)
					g.hurt(999.0)
					return
				g.pick_card(i)
				if str(g.gun) == before:
					cards_ok = false
		S.DEAD:
			if g.state_t > 0.8:
				await shot("dead")
				var ok: bool = cards_ok and g.level == levels + 1
				print("BOT %s: cards_ok=%s picks=%s score=%d" % ["PASS" if ok else "FAIL", cards_ok, picks, g.score])
				get_tree().quit(0 if ok else 1)


func _steer() -> void:
	var away := Vector2.ZERO
	for e in g.enemies:
		var d: Vector2 = g.pos - e.pos
		if d.length() < 230.0:
			away += d.normalized() * (230.0 - d.length())
	var mid: Vector2 = Vector2(g.COLS, g.ROWS) * 32.0
	if away == Vector2.ZERO and g.nearest_enemy(g.pos, 560.0) == null and not g.enemies.is_empty():
		var c: Vector2i = g.cell_of(g.pos)
		away = g.enemies[0].pos - g.pos
		if g.at(c + Vector2i(away.normalized().round())) != g.EMPTY:
			away = away.orthogonal()
	else:
		away += (mid - g.pos) * 0.15
	g.hud.bot_move = away.limit_length(1.0)
