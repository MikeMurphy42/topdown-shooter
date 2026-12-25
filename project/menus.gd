extends Node
## Main menu, pause, game over, settings and "are you sure" screens.
## hud.gd draws them and passes taps here.

const SITE := "https://majikhub.github.io/"

# Screens opened on top of the title, pause or game over screen.
var stack: Array[Dictionary] = []
const CODE := "1313"
var typed := ""
var dev_open := false  # The code is asked once each visit
var _on_back: JavaScriptObject
var _guarded := false
var _leaving := false

@onready var g: Node = get_parent()
@onready var hud: Node2D = get_node("../Layer/Hud")


func _ready() -> void:
	if OS.has_feature("web"):
		_on_back = JavaScriptBridge.create_callback(_browser_back)
		JavaScriptBridge.get_interface("window").addEventListener("popstate", _on_back)


## The browser's Back button closes one screen instead of leaving the game.
func _process(_dt: float) -> void:
	if _on_back == null or _leaving:
		return
	var deep: bool = g.state != g.State.TITLE or not stack.is_empty()
	if deep and not _guarded:
		_guarded = true
		JavaScriptBridge.eval("history.pushState({game: 1}, '')", true)
	elif not deep and _guarded:
		_leaving = true
		JavaScriptBridge.eval("history.back()", true)


func _browser_back(_args: Array) -> void:
	_guarded = false
	if _leaving:
		_leaving = false
	else:
		back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		if not back():
			get_tree().quit()


func is_open() -> bool:
	return not stack.is_empty() or g.state in [g.State.TITLE, g.State.PAUSE, g.State.DEAD]


func screen() -> String:
	if not stack.is_empty():
		return stack.back()["id"]
	match g.state:
		g.State.TITLE: return "title"
		g.State.PAUSE: return "pause"
		g.State.DEAD: return "dead"
	return ""


## Goes back one screen. Returns false on the main menu, where there is nothing to go back to.
func back() -> bool:
	if not stack.is_empty():
		stack.pop_back()
	elif g.state == g.State.TITLE:
		return false
	elif g.state == g.State.DEAD:
		g.to_title()
	else:
		g.toggle_pause()
	return true


func ask(title: String, info: String, yes: String, no: String, action: Callable) -> void:
	stack.append({"id": "ask", "title": title, "info": info, "yes": yes, "no": no, "action": action})


## Every button on the current screen: id, label, box and whether it is the main one.
func buttons() -> Array[Dictionary]:
	var v: Vector2 = hud.view()
	var tall := v.y > v.x
	var out: Array[Dictionary] = []
	var top := v.y / 2.0
	match screen():
		"title":
			top += -100.0 if tall else -98.0
			_column(out, [["play", "PLAY"], ["shop", "UPGRADES"], ["settings", "SETTINGS"], ["more", "MORE GAMES"]], top)
		"mode":
			for i in 2:
				var box := Rect2(v.x / 2.0 - 280, top - 190 + i * 215, 560, 195) if tall else Rect2(v.x / 2.0 - 500 + i * 510, top - 130, 490, 230)
				out.append({"id": ["fresh", "power"][i], "label": ["FRESH RUN", "POWER RUN"][i], "main": i == 1, "mode": i, "box": box})
			out.append({"id": "back", "label": "BACK", "box": Rect2(v.x / 2.0 - 130, top + (260 if tall else 140), 260, 66)})
		"shop":
			var ids: Array = Perks.LIST.keys()
			for i in ids.size():
				var box := Rect2(30, 190 + i * 98, v.x - 60, 88) if tall else Rect2(v.x / 2.0 - 545 + i % 2 * 550, 118 + i / 2 * 103, 540, 93)
				out.append({"id": "buy_" + ids[i], "label": "", "perk": ids[i], "box": box})
			out.append({"id": "back", "label": "BACK", "main": true, "box": Rect2(v.x / 2.0 - 130, v.y - (120 if tall else 92), 260, 66)})
		"pause":
			top += -140.0 if tall else -130.0
			_column(out, [["resume", "RESUME"], ["restart", "RESTART"], ["settings", "SETTINGS"], ["title", "MAIN MENU"]], top)
		"dead":
			_column(out, [["again", "PLAY AGAIN"], ["shop", "UPGRADES"], ["title", "MAIN MENU"]], top + 75.0)
		"ask":
			_column(out, [["no", stack.back()["no"]], ["yes", stack.back()["yes"]]], top + 10.0)
		"settings":
			var y := top - 185.0
			var right := v.x / 2.0 + 270.0
			out.append({"id": "vol-", "label": "-", "box": Rect2(right - 230, y, 66, 62)})
			out.append({"id": "vol+", "label": "+", "box": Rect2(right - 66, y, 66, 62)})
			for row in [["shake", "ON" if g.save.shake else "OFF"], ["stick", g.save.STICK_NAMES[g.save.stick]], ["swap", "ON" if g.save.swap else "OFF"]]:
				y += 78.0
				out.append({"id": row[0], "label": row[1], "box": Rect2(right - 230, y, 230, 62)})
			y += 98.0
			out.append({"id": "back", "label": "BACK", "main": true, "box": Rect2(right - 260, y, 260, 66)})
			out.append({"id": "reset", "label": "RESET PROGRESS", "box": Rect2(right - 540, y, 260, 66)})
			out.append({"id": "dev", "label": "DEV", "box": Rect2(v.x / 2.0 - 60, y + 78, 120, 48)})
		"code":
			for i in 12:
				var label: String = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "BACK", "0", "DEL"][i]
				out.append({"id": "back" if i == 9 else "del" if i == 11 else "key" + label, "label": label, "box": Rect2(v.x / 2.0 - 174 + i % 3 * 120, top - 110 + i / 3 * 88, 108, 76)})
		"dev":
			var rows := [["coins", "+1000 COINS"], ["god", "NO DAMAGE: %s" % ("ON" if g.god else "OFF")]]
			if g.state == g.State.PAUSE: rows.append_array([["next", "NEXT LEVEL"], ["boss", "BOSS LEVEL"]])
			rows.append(["back", "BACK"])
			_column(out, rows, top - 150.0)
	return out


func _column(out: Array[Dictionary], rows: Array, y: float) -> void:
	for i in rows.size():
		out.append({"id": rows[i][0], "label": rows[i][1], "main": i == 0, "box": Rect2(hud.view().x / 2.0 - 160, y + i * 80.0, 320, 68)})


func tap(p: Vector2) -> void:
	for b in buttons():
		if b["box"].grow(4).has_point(p):
			press(b["id"])
			return


func press(id: String) -> void:
	# The short wait stops a thumb that is still shooting from pressing a button.
	if screen() == "dead" and g.state_t < 0.7:
		return
	var s: SaveData = g.save
	match id:
		"play": stack.append({"id": "mode"})
		"again": g.start()
		"fresh": g.start_mode(false)
		"power": g.start_mode(true)
		"shop": stack.append({"id": "shop"})
		"resume": g.toggle_pause()
		"restart": ask("RESTART?", "You will lose this run.", "RESTART", "KEEP PLAYING", g.start)
		"title":
			if g.state == g.State.DEAD:
				g.to_title()
			else:
				ask("LEAVE THIS RUN?", "Your best score and coins are saved.", "LEAVE", "KEEP PLAYING", g.to_title)
		"settings": stack.append({"id": "settings"})
		"more": _more_games()
		"back", "no": back()
		"yes":
			var action: Callable = stack.pop_back()["action"]
			action.call()
		"vol-", "vol+":
			s.volume = clampi(s.volume + (1 if id == "vol+" else -1), 0, 10)
			s.muted = false
			s.store()
		"dev":
			typed = ""
			stack.append({"id": "dev" if dev_open else "code"})
		"del": typed = typed.left(-1)
		"coins":
			s.coins += 1000
			s.store()
		"god": g.god = not g.god
		"next": g.jump(g.level + 1)
		"boss": g.jump((g.level / 5 + 1) * 5)
		"shake":
			s.shake = not s.shake
			s.store()
		"stick":
			s.stick = (s.stick + 1) % 3
			s.store()
		"swap":
			s.swap = not s.swap
			s.store()
		"reset":
			ask("RESET PROGRESS?", "This erases your scores, coins and upgrades.", "RESET", "GO BACK", func() -> void:
				ask("ARE YOU SURE?", "You can't undo this.", "ERASE IT", "GO BACK", s.reset_progress))
	if id.begins_with("key"):
		typed += id.right(1)
		if typed.length() >= CODE.length():
			dev_open = typed == CODE
			typed = ""
			if dev_open: stack[-1] = {"id": "dev"}
	if id.begins_with("buy_"):
		g.sfx.play("win" if s.buy(id.trim_prefix("buy_")) else "hurt")
		return
	g.sfx.play("click")


func _more_games() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.location.href = '%s'" % SITE, true)
	else:
		OS.shell_open(SITE)
