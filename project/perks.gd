class_name Perks
## Upgrades bought with coins in the main menu. They only count in a Power Run.
## Change numbers here to rebalance. "cost" is the price of each step.

const LIST := {
	"health": {"name": "Tough Skin", "info": "+25 health", "cost": [40, 90, 160, 260, 400]},
	"damage": {"name": "Hot Bullets", "info": "+20% damage", "cost": [50, 110, 200, 320, 480]},
	"rate": {"name": "Quick Trigger", "info": "+10% fire speed", "cost": [50, 110, 200, 320, 480]},
	"reload": {"name": "Fast Hands", "info": "10% faster reload", "cost": [40, 80, 140, 220, 320]},
	"speed": {"name": "Good Shoes", "info": "+4% move speed", "cost": [40, 80, 140, 220, 320]},
	"hearts": {"name": "Lucky Hearts", "info": "More hearts drop", "cost": [40, 90, 160, 260, 400]},
	"start": {"name": "Better Start", "info": "Begin with a better gun", "cost": [80, 160, 280, 450, 700]},
	"life": {"name": "Second Chance", "info": "Get up again once each run", "cost": [600]},
}
const START := ["pistol", "smg", "triple", "shotgun", "rifle", "laser"]
## Coins for each kind of enemy.
const COINS := {"zombie": 1, "runner": 1, "robot": 2, "soldier": 3, "brute": 3, "boss": 25}


static func price(id: String, have: int) -> int:
	var cost: Array = LIST[id]["cost"]
	return cost[have] if have < cost.size() else 0


## For finishing a level.
static func bonus(level: int) -> int:
	return 5 + level * 2
