class_name Guns
## Gun stats and upgrades. Change numbers here to rebalance the game.

# dmg = damage per bullet, rate = shots per second, mag = bullets before reload,
# reload = seconds, speed = bullet speed, spread = radians, n = bullets per shot,
# pierce = extra enemies a bullet passes through, blast = explosion radius,
# range = how far bullets go, pose = which character picture to use
const LIST := {
	"pistol": {"name": "Pistol", "info": "Small but steady", "dmg": 14.0, "rate": 4.0, "mag": 12, "reload": 0.9, "speed": 800.0, "spread": 0.03, "n": 1, "pierce": 0, "blast": 0.0, "range": 620.0, "pose": "gun", "color": Color("ffe08a")},
	"smg": {"name": "SMG", "info": "Sprays bullets fast", "dmg": 9.0, "rate": 11.0, "mag": 32, "reload": 1.2, "speed": 800.0, "spread": 0.12, "n": 1, "pierce": 0, "blast": 0.0, "range": 560.0, "pose": "machine", "color": Color("ffe08a")},
	"shotgun": {"name": "Shotgun", "info": "Huge hit up close", "dmg": 12.0, "rate": 1.5, "mag": 6, "reload": 1.4, "speed": 760.0, "spread": 0.26, "n": 7, "pierce": 0, "blast": 0.0, "range": 360.0, "pose": "machine", "color": Color("ffb45e")},
	"rifle": {"name": "Assault Rifle", "info": "Good at everything", "dmg": 17.0, "rate": 7.0, "mag": 28, "reload": 1.3, "speed": 950.0, "spread": 0.05, "n": 1, "pierce": 0, "blast": 0.0, "range": 760.0, "pose": "machine", "color": Color("fff0b0")},
	"sniper": {"name": "Sniper", "info": "Shoots through a line of enemies", "dmg": 85.0, "rate": 1.4, "mag": 5, "reload": 1.5, "speed": 1500.0, "spread": 0.0, "n": 1, "pierce": 4, "blast": 0.0, "range": 1200.0, "pose": "silencer", "color": Color("9fe0ff")},
	"rocket": {"name": "Rocket Launcher", "info": "Big explosions", "dmg": 70.0, "rate": 1.1, "mag": 4, "reload": 1.7, "speed": 520.0, "spread": 0.02, "n": 1, "pierce": 0, "blast": 105.0, "range": 900.0, "pose": "machine", "color": Color("ff7a4a")},
	"minigun": {"name": "Minigun", "info": "Bullets forever, slow reload", "dmg": 10.0, "rate": 16.0, "mag": 90, "reload": 2.4, "speed": 850.0, "spread": 0.14, "n": 1, "pierce": 0, "blast": 0.0, "range": 640.0, "pose": "machine", "color": Color("ffd34d")},
	"flamer": {"name": "Flamethrower", "info": "Burns groups up close", "dmg": 5.5, "rate": 17.0, "mag": 70, "reload": 1.6, "speed": 430.0, "spread": 0.2, "n": 1, "pierce": 3, "blast": 0.0, "range": 250.0, "pose": "machine", "color": Color("ff8a2a")},
	"triple": {"name": "Triple Shot", "info": "Three bullets in a fan", "dmg": 12.0, "rate": 4.2, "mag": 18, "reload": 1.1, "speed": 820.0, "spread": 0.2, "n": 3, "pierce": 0, "blast": 0.0, "range": 640.0, "pose": "gun", "color": Color("b8ff8a")},
	"laser": {"name": "Laser Gun", "info": "Fast beams that go through enemies", "dmg": 20.0, "rate": 5.0, "mag": 20, "reload": 1.2, "speed": 1300.0, "spread": 0.0, "n": 1, "pierce": 2, "blast": 0.0, "range": 850.0, "pose": "silencer", "color": Color("ff5ad0")},
}

const UPGRADES := {
	"dmg": {"name": "More Damage", "info": "+40% damage"},
	"rate": {"name": "Faster Shooting", "info": "+30% fire speed"},
	"mag": {"name": "Bigger Magazine", "info": "+60% bullets and a faster reload"},
	"pierce": {"name": "Piercing Bullets", "info": "Go through 1 more enemy"},
	"n": {"name": "Extra Bullet", "info": "+1 bullet every shot"},
	"blast": {"name": "Bigger Boom", "info": "+35% explosion size"},
}


## New guns get stronger on later levels so they stay worth picking.
static func make(id: String, level: int) -> Dictionary:
	var g: Dictionary = LIST[id].duplicate()
	g["id"] = id
	g["ups"] = 0
	g["dmg"] = float(g["dmg"]) * (1.0 + 0.16 * (level - 1))
	return g


static func upgrade(g: Dictionary, up: String) -> void:
	g["ups"] += 1
	match up:
		"dmg": g["dmg"] *= 1.4
		"rate": g["rate"] *= 1.3
		"mag":
			g["mag"] = int(ceil(g["mag"] * 1.6))
			g["reload"] *= 0.7
		"pierce": g["pierce"] += 1
		"n":
			g["n"] += 1
			g["spread"] = maxf(g["spread"], 0.12)
		"blast": g["blast"] *= 1.35


## Three cards: two different new guns and one upgrade for the current gun.
static func deal(g: Dictionary, level: int) -> Array:
	var ids: Array = LIST.keys()
	ids.erase(g["id"])
	ids.erase("pistol")
	ids.shuffle()
	var ups: Array = UPGRADES.keys()
	if g["blast"] <= 0.0:
		ups.erase("blast")
	else:
		ups.erase("pierce")
	var up: String = ups.pick_random()
	return [
		{"kind": "gun", "id": ids[0], "title": LIST[ids[0]]["name"], "info": LIST[ids[0]]["info"], "gun": make(ids[0], level)},
		{"kind": "gun", "id": ids[1], "title": LIST[ids[1]]["name"], "info": LIST[ids[1]]["info"], "gun": make(ids[1], level)},
		{"kind": "up", "id": up, "title": UPGRADES[up]["name"], "info": UPGRADES[up]["info"]},
	]
