class_name SaveData
extends RefCounted
## Scores, coins, upgrades, guns, awards and settings, kept on the player's own device.

const STICKS := [60.0, 75.0, 95.0]
const STICK_NAMES := ["Small", "Medium", "Large"]

var path := "user://best.cfg"
var tops := {}       # Best scores: "fresh", "power", "fresh2", "power2" (2 = two players)
var coins := 0
var perks := {}      # Upgrade -> steps bought, see Perks
var guns := ["pistol"]
var first_gun := "pistol"  # Starts a Power Run
var stats := {}      # Counted for awards
var awards := {}     # Awards already earned
var two := false     # Two players were picked last time
var volume := 10  # 0 to 10
var music := 6
var muted := false
var shake := true
var stick := 1
var swap := false

var best: int:
	get: return tops.get("fresh", 0)
	set(v): tops["fresh"] = v
var best_power: int:
	get: return tops.get("power", 0)
	set(v): tops["power"] = v


func load_all() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	best = int(cfg.get_value("score", "best", 0))
	for id in ["power", "fresh2", "power2"]:
		tops[id] = int(cfg.get_value("score", id, 0))
	coins = maxi(0, int(cfg.get_value("shop", "coins", 0)))
	for id: String in Perks.LIST:
		perks[id] = clampi(int(cfg.get_value("shop", id, 0)), 0, Perks.LIST[id]["cost"].size())
	for id: String in Perks.GUNS:
		if id not in guns and bool(cfg.get_value("guns", id, false)): guns.append(id)
	# The old "Better Start" steps become guns.
	for i in clampi(int(cfg.get_value("shop", "start", 0)), 0, 5):
		if Perks.OLD_START[i + 1] not in guns: guns.append(Perks.OLD_START[i + 1])
		first_gun = Perks.OLD_START[i + 1]
	first_gun = str(cfg.get_value("guns", "first", first_gun))
	if first_gun not in guns: first_gun = "pistol"
	for key in cfg.get_section_keys("stats") if cfg.has_section("stats") else []:
		stats[key] = cfg.get_value("stats", key)
	for key in cfg.get_section_keys("awards") if cfg.has_section("awards") else []:
		if Awards.LIST.has(key): awards[key] = true
	two = bool(cfg.get_value("settings", "two", false))
	volume = clampi(int(cfg.get_value("settings", "volume", 10)), 0, 10)
	music = clampi(int(cfg.get_value("settings", "music", 6)), 0, 10)
	muted = bool(cfg.get_value("settings", "muted", false))
	shake = bool(cfg.get_value("settings", "shake", true))
	stick = clampi(int(cfg.get_value("settings", "stick", 1)), 0, 2)
	swap = bool(cfg.get_value("settings", "swap", false))


func store() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("score", "best", best)
	for id in ["power", "fresh2", "power2"]:
		cfg.set_value("score", id, tops.get(id, 0))
	cfg.set_value("shop", "coins", coins)
	for id: String in perks:
		cfg.set_value("shop", id, perks[id])
	for id: String in guns:
		cfg.set_value("guns", id, true)
	cfg.set_value("guns", "first", first_gun)
	for id: String in stats:
		cfg.set_value("stats", id, stats[id])
	for id: String in awards:
		cfg.set_value("awards", id, true)
	for id in ["two", "volume", "music", "muted", "shake", "stick", "swap"]:
		cfg.set_value("settings", id, get(id))
	cfg.save(path)


## Settings stay as they are.
func reset_progress() -> void:
	tops.clear()
	coins = 0
	perks.clear()
	guns = ["pistol"]
	first_gun = "pistol"
	stats.clear()
	awards.clear()
	store()


func has(id: String) -> int:
	return perks.get(id, 0)


## Buys the next step. Returns false when it is full or costs too much.
func buy(id: String) -> bool:
	var cost := Perks.price(id, has(id))
	if cost == 0 or coins < cost:
		return false
	coins -= cost
	perks[id] = has(id) + 1
	store()
	return true


## Buys a gun, or picks one that is owned to start with.
func take_gun(id: String) -> bool:
	if id not in guns:
		if coins < Perks.GUNS[id]:
			return false
		coins -= Perks.GUNS[id]
		guns.append(id)
	first_gun = id
	store()
	return true
