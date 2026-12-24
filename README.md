# Zombie Gun Run

A MAJIK GAMES top-down shooter made in Godot 4.8. Plays on phones and computers.

- Play: https://mikemurphy42.github.io/topdown-shooter/
- More games: https://majikhub.github.io/

Clear each level, then pick 1 of 3 cards: two new guns or one upgrade for the gun you have. There is a boss every 5 levels.

**Phone:** left thumb moves, right thumb shoots. Hold to aim at the nearest enemy, or drag to aim yourself.
**Computer:** WASD, mouse, R to reload, P to pause, M for sound.

## Changing the game

- `project/guns.gd` has every gun and upgrade.
- `project/game.gd` has the levels, enemies and boss.
- `project/menus.gd` has every menu screen. `project/save.gd` has the settings and best score.
- Test the menus: run the project with `-- --bot --menus`. Test a full game: `-- --bot`.
- After a change, export the Web preset in Godot to `index.html` in this folder, then push. GitHub Pages serves the files in the root.
- `tools/make_art.gd` makes the pictures in `project/art` from the art pack.

Art: [Top-down Shooter pack](https://opengameart.org/content/topdown-shooter) by Kenney (CC0).
