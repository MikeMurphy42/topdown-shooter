class_name SaveData
extends RefCounted
## Best score and settings, kept on the player's own device.

const STICKS := [60.0, 75.0, 95.0]
const STICK_NAMES := ["Small", "Medium", "Large"]

var path := "user://best.cfg"
var best := 0        # Fresh Run
var best_power := 0  # Power Run
var coins := 0
var perks := {}      # Upgrade -> steps bought, see Perks
var volume := 10  # 0 to 10
var muted := false
var shake := true
var stick := 1
var swap := false


func load_all() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	best = int(cfg.get_value("score", "best", 0))
	best_power = int(cfg.get_value("score", "power", 0))
	coins = maxi(0, int(cfg.get_value("shop", "coins", 0)))
	for id: String in Perks.LIST:
		perks[id] = clampi(int(cfg.get_value("shop", id, 0)), 0, Perks.LIST[id]["cost"].size())
	volume = clampi(int(cfg.get_value("settings", "volume", 10)), 0, 10)
	muted = bool(cfg.get_value("settings", "muted", false))
	shake = bool(cfg.get_value("settings", "shake", true))
	stick = clampi(int(cfg.get_value("settings", "stick", 1)), 0, 2)
	swap = bool(cfg.get_value("settings", "swap", false))


func store() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("score", "best", best)
	cfg.set_value("score", "power", best_power)
	cfg.set_value("shop", "coins", coins)
	for id: String in perks:
		cfg.set_value("shop", id, perks[id])
	cfg.set_value("settings", "volume", volume)
	cfg.set_value("settings", "muted", muted)
	cfg.set_value("settings", "shake", shake)
	cfg.set_value("settings", "stick", stick)
	cfg.set_value("settings", "swap", swap)
	cfg.save(path)


## Settings stay as they are.
func reset_progress() -> void:
	best = 0
	best_power = 0
	coins = 0
	perks.clear()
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
