class_name Perks
## Upgrades bought with coins in the main menu. They only count in a Power Run.
## Change numbers here to rebalance. "cost" is the price of each step.

const LIST := {
	"health": {"name": "Tough Skin", "info": "+25 health", "cost": [40, 90, 160, 260, 400, 600, 850, 1150]},
	"damage": {"name": "Hot Bullets", "info": "+20% damage", "cost": [50, 110, 200, 320, 480, 700, 950, 1250]},
	"rate": {"name": "Quick Trigger", "info": "+10% fire speed", "cost": [50, 110, 200, 320, 480, 700]},
	"reload": {"name": "Fast Hands", "info": "10% faster reload", "cost": [40, 80, 140, 220, 320]},
	"speed": {"name": "Good Shoes", "info": "+4% move speed", "cost": [40, 80, 140, 220, 320]},
	"hearts": {"name": "Lucky Hearts", "info": "More hearts drop", "cost": [40, 90, 160, 260, 400]},
	"tuned": {"name": "Tuned Guns", "info": "Every gun comes with +1 upgrade", "cost": [350, 800, 1500]},
	"life": {"name": "Second Chance", "info": "Get up again, once more each run", "cost": [600, 1500]},
}
## Which upgrade each step of Tuned Guns gives.
const TUNES := ["dmg", "rate", "mag"]
## What a gun costs. Bought guns can be picked to start a Power Run with. Every gun is on the cards anyway.
const GUNS := {"pistol": 0, "smg": 80, "triple": 150, "shotgun": 150, "rifle": 300, "flamer": 300, "sniper": 450, "minigun": 500, "laser": 700, "rocket": 800}
## The old "Better Start" upgrade gave these, so nobody loses what they paid for.
const OLD_START := ["pistol", "smg", "triple", "shotgun", "rifle", "laser"]
## Coins for each kind of enemy.
const COINS := {"zombie": 1, "mini": 1, "runner": 1, "exploder": 2, "robot": 2, "splitter": 2, "soldier": 3, "shield": 3, "brute": 3, "boss": 30, "giant": 40, "captain": 50}


static func price(id: String, have: int) -> int:
	var cost: Array = LIST[id]["cost"]
	return cost[have] if have < cost.size() else 0


## For finishing a level.
static func bonus(level: int) -> int:
	return 5 + level * 2
