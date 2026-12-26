class_name Awards
## Things to be proud of. Each pays coins once. "stat" and "need" ones are counted by game.gd's count().

const LIST := {
	"boss": {"name": "Boss Beater", "info": "Beat a boss", "coins": 50, "stat": "bosses", "need": 1},
	"bosses": {"name": "All Three", "info": "Beat every kind of boss", "coins": 200},
	"kills1": {"name": "Cleaner", "info": "Beat 200 enemies", "coins": 40, "stat": "kills", "need": 200},
	"kills2": {"name": "Zombie Storm", "info": "Beat 2000 enemies", "coins": 250, "stat": "kills", "need": 2000},
	"level5": {"name": "Getting Good", "info": "Finish level 5", "coins": 50},
	"level10": {"name": "Hard to Stop", "info": "Finish level 10", "coins": 150},
	"level15": {"name": "Legend", "info": "Finish level 15", "coins": 400},
	"fresh10": {"name": "Only You", "info": "Finish level 8 in a Fresh Run", "coins": 200},
	"clean": {"name": "Untouched", "info": "Finish level 3 or later without a hit", "coins": 75},
	"bang": {"name": "Big Bang", "info": "Hit 5 enemies with one blast", "coins": 50},
	"roll": {"name": "Slippery", "info": "Roll 100 times", "coins": 40, "stat": "rolls", "need": 100},
	"shield": {"name": "Shield Breaker", "info": "Break 20 shields", "coins": 60, "stat": "shields", "need": 20},
	"rich": {"name": "Collector", "info": "Earn 1000 coins in runs", "coins": 75, "stat": "coins", "need": 1000},
	"guns": {"name": "Gun Rack", "info": "Own 5 guns", "coins": 100},
	"two": {"name": "Best Friends", "info": "Finish level 5 with two players", "coins": 100},
	"help": {"name": "Got You!", "info": "Help a friend get up", "coins": 40, "stat": "helped", "need": 1},
}
