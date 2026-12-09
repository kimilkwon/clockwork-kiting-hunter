# Porting notes: web → Godot 4.7

`web/index.html` is the original single-file game and the source of truth for rules, numbers and Korean text.

| File | Role |
|---|---|
| `scripts/main.gd` | Root. Creates Game and Menu, switches between them. |
| `scripts/data.gd` (`Data`) | Tables shared by hunt and menu: classes, strategy skills, gear, unlock order, UI colours. |
| `scripts/meta.gd` (autoload `Meta`) | Save file `user://save.json`. `Meta.d` mirrors the web `META` object key for key (`META.gold` → `Meta.d.gold`). Helpers keep web names in snake_case: `tl te t_tier t_step t_cost rank_idx bow_tier eq_val roll_item is_open sk_open start_gifts day_key save fmt`; `Meta.best`, `Meta.start_ch`, `Meta.cls_index`. |
| `scripts/art.gd` (`Art`) | `Art.tex("enemies/cog_0_0")` → cached texture from `assets/`. |
| `scripts/game.gd` | The hunt: `start_hunt()`, signal `hunt_closed(open_training: bool)`. Everything from pressing start to leaving the result screen. |
| `scripts/menu.gd` | Menu screens: signal `start_requested`, `open_menu()`, `close_menu()`, `open_training()`. |

## Assets (exported from the web game, 1 file = 1 sprite, outline included, nearest filter)
- `enemies/<key>_<pal>_<frame>.png` (+ `_w` white flash). pal 0 normal, 1 elite; frame 0/1. Bosses: `bossGeneral bossFurnace bossPendulum bossKing`.
- `hero/c<class 0-2>_idle<0-1>|run<0-3>|roll<0-3>.png` (+ `_w`). Sprites face right; flip for left.
- `weapons/bow<tier 0-2>_c|_f.png`, `weapons/weap<class 1-2>_c|_f.png` (c = cocked, f = fired).
- `items/gem0-1 orb0-1 web heart sack chest blade decoy0-1`, `icons/<key>.png`, `bg/stage<0-3>.png` (840×840 arena).
- `assets/sprite_sizes.json`: logical sizes.

## Rendering
The web game draws on a low-res canvas scaled by an integer S = clamp(floor(min(w,h)/150), 2, 4). In Godot the hunt world is drawn in logical pixels into a low-res SubViewport (`scripts/hunt/view.gd`) and shown scaled by S, so rotated things pixelate as on the web canvas. HUD and menus are Control nodes on CanvasLayers, scaled by an integer from the window size, with the Galmuri11 pixel font at 12/24 px.

## Tests
- `godot --headless --path . res://tests/menu_test.tscn -- size=1280x720` — menu, training, gear, quests.
- `godot --path . res://tests/hunt_test.tscn -- ui=1` — hunt buttons and controls (needs a display; options at the top of `tests/hunt_test.gd`).
