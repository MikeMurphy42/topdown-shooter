extends RefCounted
## Taps through every menu with simulated touches. Run by bot.gd with --menus.

var g: Node
var bot: Node
var fails := 0


func check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		fails += 1


func touch(p: Vector2, down := true, index := 0) -> void:
	var ev := InputEventScreenTouch.new()
	ev.position = p
	ev.pressed = down
	ev.index = index
	g.get_viewport().push_input(ev, true)


func tap(p: Vector2) -> void:
	touch(p)
	touch(p, false)


func press(id: String) -> void:
	for b in g.menus.buttons():
		if b["id"] == id:
			tap(b["box"].get_center())
			return
	check(false, "button '%s' is missing on '%s'" % [id, g.menus.screen()])


func wait(secs: float) -> void:
	await g.get_tree().create_timer(secs).timeout


func layout(name: String) -> void:
	var v: Vector2 = g.hud.view()
	var all: Array = g.menus.buttons()
	var good := not all.is_empty()
	for i in all.size():
		if not Rect2(Vector2.ZERO, v).encloses(all[i]["box"]):
			good = false
		for j in range(i + 1, all.size()):
			if all[i]["box"].grow(4).intersects(all[j]["box"]):
				good = false
	check(good, "%s buttons fit and don't overlap" % name)
	await wait(0.1)
	await bot.shot("%s_%s" % [name, "tall" if v.y > v.x else "wide"])


func run() -> int:
	var S: Dictionary = g.State
	var s: SaveData = g.save
	s.reset_progress()
	for size: Vector2i in [Vector2i(1136, 640), Vector2i(540, 960)]:
		g.get_window().size = size
		await wait(0.3)
		print("Window ", size, " view ", g.hud.view())
		g.save.two = false  # An earlier two-player run may have left it on
		check(g.menus.screen() == "title", "starts on the main menu")
		await layout("title")
		check(not g.menus.back(), "Back does nothing on the main menu")
		tap(Vector2(5, g.hud.view().y - 5))
		check(g.state == S.TITLE, "tapping empty space does not start the game")

		press("settings")
		await layout("settings")
		var v0 := s.volume
		press("vol-")
		check(s.volume == v0 - 1, "volume goes down")
		press("vol+")
		check(s.volume == v0, "volume goes up")
		press("mus-")
		check(s.music == 5, "music has its own volume")
		press("mus+")
		for id in ["shake", "swap"]:
			var was: bool = s.get(id)
			press(id)
			check(s.get(id) != was, id + " switches")
			var again := SaveData.new()
			again.path = s.path
			again.load_all()
			check(again.get(id) != was, id + " is saved")
			press(id)
		press("stick")
		check(g.hud.stick_r == 95.0, "bigger sticks")
		press("stick")
		press("stick")
		s.best = 50
		press("reset")
		await layout("ask")
		press("no")
		check(s.best == 50 and g.menus.screen() == "settings", "saying no keeps progress")
		press("reset")
		press("yes")
		check(s.best == 50 and g.menus.screen() == "ask", "asks twice")
		press("yes")
		check(s.best == 0 and g.menus.screen() == "settings", "progress is erased")
		press("back")
		check(g.menus.screen() == "title", "back to the main menu")

		press("play")
		await layout("mode")
		g.menus.back()
		check(g.menus.screen() == "title", "Back leaves the mode screen")
		s.reset_progress()
		for id in ["guns", "awards"]:
			press(id)
			await layout(id)
			if id == "awards": press("page")
			g.menus.back()
		press("shop")
		press("buy_health")
		check(s.has("health") == 0 and s.coins == 0, "no coins, no upgrade")
		s.coins = 5000
		await layout("shop")
		press("buy_health")
		check(s.has("health") == 1 and s.coins == 4960, "an upgrade is bought")
		for i in 12:
			s.coins = 5000
			press("buy_health")
		check(s.has("health") == 8 and s.coins == 5000, "it stops when full")
		for id: String in Perks.LIST:
			s.coins = 9999
			for i in 9:
				s.coins = 9999
				press("buy_" + id)
		s.store()
		var kept := SaveData.new()
		kept.path = s.path
		kept.load_all()
		check(kept.has("life") == 2 and kept.has("tuned") == 3 and kept.coins == s.coins, "upgrades and coins are saved")
		press("back")
		press("guns")
		s.coins = 100
		press("gun_laser")
		check("laser" not in s.guns and s.first_gun == "pistol", "a gun that costs too much")
		s.coins = 5000
		press("gun_laser")
		check("laser" in s.guns and s.first_gun == "laser" and s.coins == 4300, "a gun is bought and starts the run")
		press("gun_pistol")
		check(s.first_gun == "pistol" and s.coins == 4300, "owned guns can be picked for free")
		for id in ["smg", "triple", "rifle", "laser"]: press("gun_" + id)
		check(s.awards.has("guns") and s.coins == 4300 - 530 + 100, "five guns pay an award")
		press("back")

		press("play")
		press("power")
		check(g.power and g.max_hp == 300.0 and g.hp == 300.0 and g.gun["id"] == "laser" and g.gun["ups"] == 3 and g.lives == 2, "a Power Run uses the upgrades")
		check(g.reload_time() < float(g.gun["reload"]), "and reloads faster")
		s.stats["coins"] = 0
		s.awards = {"rich": true, "kills1": true}
		var had := s.coins
		g.add_enemy("brute", g.pos + Vector2(60, 0))
		g.damage(g.enemies[0], 99999.0)
		check(g.coins.size() == 1, "enemies drop coins")
		await wait(0.6)
		check(g.coins.is_empty() and s.coins == had + 3 and g.earned == 3, "coins fly to you")
		await bot.shot("power_%d" % size.x)
		g.hurt(9999.0)
		check(g.state == S.PLAY and g.hp == 150.0 and g.lives == 1, "Second Chance works")
		g.hurt(9999.0)
		check(g.state == S.PLAY and g.lives == 0, "and once more with the second step")
		g.score = 77
		g.hurt(9999.0)
		check(g.state == S.DEAD and s.best_power == 77 and s.best == 0, "a Power Run has its own best score (state %d, score %d, best %d, down %s, hp %d, god %s)" % [g.state, g.score, s.best_power, g.heroes[0].down, g.hp, g.god])
		await wait(0.8)
		press("title")

		await rules()

		press("play")
		press("fresh")
		check(g.state == S.PLAY and not g.menus.is_open(), "FRESH RUN starts the game")
		check(g.max_hp == 100.0 and g.gun["id"] == "pistol" and g.lives == 0 and is_equal_approx(g.reload_time(), g.gun["reload"]), "a Fresh Run has no upgrades")
		await wait(0.3)
		tap(g.hud._pause_box().get_center())
		check(g.state == S.PAUSE, "pause button works")
		await layout("pause")
		tap(Vector2(5, g.hud.view().y / 2))
		check(g.state == S.PAUSE, "tapping empty space stays paused")
		press("settings")
		g.menus.back()
		check(g.menus.screen() == "pause", "settings returns to pause")
		press("resume")
		check(g.state == S.PLAY, "RESUME works")
		g.menus.back()
		check(g.state == S.PAUSE, "Back pauses")
		g.menus.dev_open = false
		press("settings")
		press("dev")
		await layout("code")
		for k in "1234": press("key" + k)
		check(g.menus.screen() == "code", "a wrong code opens nothing")
		for k in "1313": press("key" + k)
		check(g.menus.screen() == "dev", "the right code opens the dev menu")
		await layout("dev")
		var rich := s.coins
		press("coins")
		check(s.coins == rich + 1000, "dev coins")
		press("god")
		press("boss")
		check(g.state == S.PLAY and g.level == 5 and g.to_spawn[0] == "boss", "jump to a boss")
		g.hurt(9999.0)
		check(g.state == S.PLAY and g.hp == g.max_hp, "nothing hurts")
		g.god = false
		g.menus.back()
		press("restart")
		press("no")
		check(g.menus.screen() == "pause", "keep playing goes back to pause")
		g.level = 3
		press("restart")
		press("yes")
		check(g.state == S.PLAY and g.level == 1, "RESTART works")

		s.swap = true
		touch(Vector2(100, g.hud.view().y - 100), true, 3)
		check(g.hud.aim_id == 3 and g.hud.move_id < 0, "swapped: left side aims")
		touch(Vector2(100, g.hud.view().y - 100), false, 3)
		s.swap = false
		touch(Vector2(100, g.hud.view().y - 100), true, 3)
		check(g.hud.move_id == 3 and g.hud.aim_id < 0, "normal: left side moves")
		touch(Vector2(100, g.hud.view().y - 100), false, 3)

		g.cards = Guns.deal(g.gun, 2)
		g.set_state(S.CARDS)
		await wait(0.6)
		await bot.shot("cards_%d" % size.x)
		tap(g.hud._pause_box().get_center())
		check(g.state == S.PAUSE, "pause works on the cards")
		await wait(0.1)
		await bot.shot("cards_paused_%d" % size.x)
		press("resume")
		check(g.state == S.CARDS and g.cards.size() == 3, "cards are still there")
		tap(g.hud._card_box(0).get_center())
		check(g.state == S.PLAY and g.level == 2, "a card can be picked")

		g.score = 123
		tap(g.hud._pause_box().get_center())
		press("title")
		press("yes")
		check(g.state == S.TITLE and g.enemies.is_empty(), "MAIN MENU leaves the game")
		check(s.best == 123, "best score is kept when leaving")

		press("play")
		press("fresh")
		g.score = 200
		g.hurt(9999.0)
		check(g.state == S.DEAD and g.new_best, "game over with a new best")
		press("again")
		check(g.state == S.DEAD, "no accidental tap right after dying")
		await wait(0.8)
		await layout("dead")
		press("again")
		check(g.state == S.PLAY and g.score == 0, "PLAY AGAIN works")
		g.hurt(9999.0)
		check(not g.new_best, "a low score is not a new best")
		await wait(0.8)
		press("title")
		check(g.state == S.TITLE, "game over to main menu")
	return fails


## An empty field with one enemy, and nothing else coming.
func alone(kind: String, off: Vector2) -> Object:
	g.enemies.clear()
	g.births.clear()
	g.bullets.clear()
	g.bombs.clear()
	g.coins.clear()
	g.coin_worth.clear()
	g.to_spawn.assign(["zombie"])
	g.spawn_t = 9999.0
	g.grid.fill(g.EMPTY)
	for h in g.heroes:
		h.down = false
		h.hp = g.max_hp
		h.hurt_t = 0.0
		h.roll_t = 0.0
		h.roll_wait = 0.0
	g.add_enemy(kind, g.pos + off)
	return g.enemies[0]


## Bosses, new enemies, rolling and two players.
func rules() -> void:
	var S: Dictionary = g.State
	var s: SaveData = g.save
	s.two = false
	press("play")
	press("fresh")
	print(" Enemies and bosses")
	check([5, 10, 15, 20].map(func(l: int) -> String: return g.boss_of(l)) == ["boss", "giant", "captain", "boss"], "bosses take turns")
	var e := alone("exploder", Vector2(50, 0))
	await wait(0.25)
	check(e.wind > 0.0 and g.hp == 100.0, "an exploder warns first")
	await wait(0.6)
	check(e.dead and g.hp < 100.0, "then it blows up")
	e = alone("exploder", Vector2(300, 0))
	g.damage(e, 999.0)
	await wait(0.1)
	check(g.hp == 100.0, "shot far away it hurts nobody")
	e = alone("splitter", Vector2(300, 0))
	g.damage(e, 999.0)
	await wait(0.1)
	check(g.enemies.size() == 2 and g.enemies[0].kind == "mini", "a splitter becomes two")
	e = alone("shield", Vector2(300, 0))
	e.rot = PI
	var b := g.Bullet.new() as Object
	b.pos = e.pos - Vector2(20, 0)
	b.vel = Vector2(800, 0)
	b.dmg = 10.0
	check(g._hit_enemy(b) and e.hp == e.max_hp and e.shield < e.max_hp * 0.8, "a shield stops bullets from the front")
	b = g.Bullet.new()
	b.pos = e.pos + Vector2(20, 0)
	b.vel = Vector2(-800, 0)
	b.dmg = 10.0
	g._hit_enemy(b)
	check(e.hp < e.max_hp, "but not from behind")
	e = alone("giant", Vector2(260, 0))
	e.cool = 0.0
	await wait(0.2)
	check(e.plan == "charge" and e.wind > 0.0, "the giant shows its charge")
	await bot.shot("giant_%d" % g.get_window().size.x)
	g.heroes[0].pos += Vector2(0, 170)
	await wait(1.9)
	check(e.stun > 0.0 or e.dash <= 0.0, "it runs past and stops")
	check(g.hp == 100.0, "stepping aside is enough")
	e = alone("giant", Vector2(260, 0))
	e.burst = 2
	e.cool = 0.0
	await wait(1.3)
	check(g.enemies.size() >= 4, "it calls zombies")
	e = alone("captain", Vector2(260, 0))
	e.burst = 5
	e.cool = 0.0
	await wait(1.0)
	check(g.bombs.size() >= 4, "the captain throws grenades")
	await bot.shot("captain_%d" % g.get_window().size.x)
	e = alone("boss", Vector2(260, 0))
	e.burst = 3
	e.cool = 0.0
	await wait(0.4)
	check(e.plan == "ring" and g.bullets.is_empty(), "the robot warns before its big shot")
	await wait(0.8)
	check(g.bullets.size() >= 10, "and then shoots all around")
	alone("zombie", Vector2(500, 0))
	g.damage(g.enemies[0], 5.0)
	g.damage(g.enemies[0], 6.0)
	check(g.bits.any(func(o: Object) -> bool: return o.text == "11"), "damage numbers add up")

	e = alone("zombie", Vector2(500, 0))
	var c: Vector2i = g.cell_of(g.pos) + Vector2i(3, 3)
	for o in [Vector2i(-1, 0), Vector2i(0, -1)]:
		g.grid[(c.y + o.y) * g.COLS + c.x + o.x] = g.WALL
	e.pos = Vector2(c) * 64.0 + Vector2(17, 17)
	g.heroes[0].pos = Vector2(c) * 64.0 - Vector2(180, 180)
	g.flow_t = 0.0
	await wait(8.0)
	check(e.pos.distance_to(g.pos) < 120.0, "a zombie walks around a corner it can see past (%d away)" % e.pos.distance_to(g.pos))

	alone("zombie", Vector2(500, 0))
	var ok := 0
	for i in 400:
		g.grid.fill(g.EMPTY)
		for k in 60: g.grid[randi() % g.grid.size()] = g.WALL
		var a := Vector2(randf() * g.COLS, randf() * g.ROWS) * 64.0
		var z := Vector2(randf() * g.COLS, randf() * g.ROWS) * 64.0
		var free := true
		for k in range(1, 3000):
			var cell: Vector2i = g.cell_of(a.lerp(z, k / 3000.0))
			if cell != g.cell_of(a) and cell != g.cell_of(z) and g.at(cell) != g.EMPTY: free = false
		if g.clear_line(a, z) == free: ok += 1
	check(ok >= 392, "sight lines are right (%d of 400)" % ok)
	g.grid.fill(g.EMPTY)

	print(" Rolling")
	alone("zombie", Vector2(600, 0))
	var from: Vector2 = g.pos
	g.heroes[0].face = 0.0
	g.roll()
	check(g.heroes[0].roll_t > 0.0, "rolls")
	await wait(0.1)
	g._blast_heroes(g.pos, 100.0, 50.0)
	check(g.hp == 100.0, "nothing hurts while rolling")
	await wait(0.4)
	check(g.pos.distance_to(from) > 120.0, "and it goes far")
	g.roll()
	check(g.heroes[0].roll_t <= 0.0, "not twice in a row")

	print(" Two players")
	g.menus.stack.clear()
	g.to_title()
	press("play")
	press("players")
	await layout("mode_two")
	press("fresh")
	check(g.heroes.size() == 2 and g.two, "two players start")
	alone("zombie", Vector2(600, 0))
	g.hud.touch = true
	var v: Vector2 = g.hud.view()
	touch(Vector2(100, v.y - 100), true, 1)
	touch(Vector2(v.x - 100, v.y - 100), true, 2)
	var drag := InputEventScreenDrag.new()
	drag.index = 2
	drag.position = Vector2(v.x - 100, v.y - 160)
	g.get_viewport().push_input(drag, true)
	check(g.hud.shared() and g.hud.move_dir(g.heroes[1]).y < -0.5 and g.hud.move_dir(g.heroes[0]) == Vector2.ZERO, "one thumb each")
	touch(Vector2(100, v.y - 100), false, 1)
	touch(Vector2(v.x - 100, v.y - 100), false, 2)
	tap(g.hud._roll_at(1))
	check(g.heroes[1].roll_t > 0.0 and g.heroes[0].roll_t <= 0.0, "each has a roll button")
	await wait(0.4)
	await bot.shot("two_%d" % g.get_window().size.x)
	g.heroes[1].pos = g.pos + Vector2(400, 0)
	g.hurt(9999.0, g.heroes[1])
	check(g.state == S.PLAY and g.heroes[1].down, "one down, the other goes on")
	await wait(0.1)
	g.heroes[1].pos = g.pos + Vector2(40, 0)
	await wait(2.3)
	check(not g.heroes[1].down and g.heroes[1].hp > 0.0, "a friend helps them up")
	g._deal()
	g.set_state(S.CARDS)
	await wait(0.6)
	g.pick_card(0)
	check(g.state == S.CARDS and g.picker == 1, "the second player picks too")
	await wait(0.6)
	g.pick_card(0)
	check(g.state == S.PLAY and g.level == 2, "then the next level starts")
	g.score = 60
	for h in g.heroes: g.hurt(9999.0, h)
	check(g.state == S.DEAD and s.tops.get("fresh2") == 60 and s.best != 60, "both down ends it, with its own best score")
	await wait(0.8)
	press("title")
	s.two = false
