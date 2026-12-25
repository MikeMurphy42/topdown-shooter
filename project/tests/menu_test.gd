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
		press("shop")
		press("buy_health")
		check(s.has("health") == 0 and s.coins == 0, "no coins, no upgrade")
		s.coins = 5000
		await layout("shop")
		press("buy_health")
		check(s.has("health") == 1 and s.coins == 4960, "an upgrade is bought")
		for i in 9: press("buy_health")
		check(s.has("health") == 5 and s.coins == 5000 - 950, "it stops when full")
		for id: String in Perks.LIST:
			s.coins = 9999
			for i in 6: press("buy_" + id)
		var kept := SaveData.new()
		kept.path = s.path
		kept.load_all()
		check(kept.has("life") == 1 and kept.has("start") == 5 and kept.coins == s.coins, "upgrades and coins are saved")
		press("back")

		press("play")
		press("power")
		check(g.power and g.max_hp == 225.0 and g.hp == 225.0 and g.gun["id"] == "laser" and g.lives == 1, "a Power Run uses the upgrades")
		check(g.reload_time() < float(g.gun["reload"]), "and reloads faster")
		var had := s.coins
		g.add_enemy("brute", g.pos + Vector2(60, 0))
		g.damage(g.enemies[0], 99999.0)
		check(g.coins.size() == 1, "enemies drop coins")
		await wait(0.6)
		check(g.coins.is_empty() and s.coins == had + 3 and g.earned == 3, "coins fly to you")
		await bot.shot("power_%d" % size.x)
		g.hurt(9999.0)
		check(g.state == S.PLAY and g.hp == 112.5 and g.lives == 0, "Second Chance works once")
		g.score = 77
		g.hurt(9999.0)
		check(g.state == S.DEAD and s.best_power == 77 and s.best == 0, "a Power Run has its own best score")
		await wait(0.8)
		press("title")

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
