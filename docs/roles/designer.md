# DEADSPIN designer notes

## Core pillars & non-negotiables
- **Viral hook first ("builds you can see" + "boss clip moments"):** Every major mechanic must read inside a 3-second muted phone clip—distinct radial weapon silhouettes on 6 sockets, oversized `1.28×` Tier II fusion crowns, colored adjacent synergy bridges, lopsided precession wobble, clutch `+1,200 RPM` Boss Spark-Parries (`"RING BROKEN!"`, `"TETHER SEVERED!"`), and 6-socket contraptions visibly shredding multi-mechanic bosses.
- **Zero-menu instant loop:** Always drop straight into `BOWL 1/3` (`0:24`) at `3,500 RPM` with `1` seeded-random starter weapon in `Socket 0` (`0°`), and keep End Screen restart (`SPIN AGAIN` at `(360, 920)`) instant (`< 50 ms`).
- **Sacred M1 physics & touch rules:** Keep `720×1280` virtual coordinates, `4`-substep `60 Hz` pure circle/segment math (`physics_sim.gd`, zero Godot physics nodes), `24 px` pull lock / `28 px` cancel dead zone, `0.28 s` forward parry + `0.06 s` post-hit grace, and `InputEventScreenTouch`/`Drag`-only input routing (`emulate_touch_from_mouse=true`).
- **Zero code-drawn world art:** Every bowl, floor hazard, boss, minion, projectile, bridge, collar, saw ring, and tether beam must be an AI-generated `8-bit RGBA` PNG (`Sprite2D`). Only UI chrome (`hud.gd`) may use `Control` / `StyleBox` / `draw_arc`.

## Conventions & architecture map
- **Specs by milestone:** `docs/design.md` + `docs/assets.md` define M1; `docs/design-m2.md` + `docs/assets-m2.md` layer M2 ("The Build Factory"); `docs/design-m3.md` + `docs/assets-m3.md` layer M3 ("Arenas & Bosses": 3-Bowl Gauntlet, 4 Hazards, 3 Bosses). All gameplay and UI numbers map 1:1 into `game/scripts/tuning.gd`.
- **Asset & PNG gate contracts:**
  - `weapons/weapon_*.png` (`128×128`): clamp midpoint at **`(64, 108)`** pointing straight **`-Y`** (`offset = Vector2(-64, -108)`, `0.62×` Tier I, `0.79×` Tier II).
  - Circular bowls (`704×704`, inner wall `r = 296 px`), bosses, hazards, and rings must be concentric within `±2 px` of `(W/2, H/2)` so pure `Sprite2D.rotation` never wobbles.
  - **Opaque-exception gotcha:** `world/bg_pedestal.png` is the *only* opaque PNG in the automated `png-assets` gate (`modulate` it per bowl for backdrop mood). Every new PNG must be `8-bit RGBA` (`color_type = 6`) with `>= 8 px` `0`-alpha outer margin so all 4 corner pixels have `alpha == 0`.
- **UI & font hygiene (T14 QA lessons):**
  - Godot's default font lacks `★`, `→`, and `⚡` (renders hex tofu boxes); stick to pure ASCII (`* FUSE -> TIER II`, `+ <SYNERGY>`, `|`) unless a custom font is bundled.
  - Hide top-bar HUD labels (`wave_label`, `timer_label`, `score_label`, boss HP bar) whenever `draft.visible` or `end_screen.visible` is `true`, and keep `END_TITLE` inside `y = 280..360`, `END_BLUEPRINT_CENTER = (360, 706)`, and `RESTART_CENTER = (360, 920)` so stats never clip sockets and automated touch playtests stay aligned.

## Balance lessons & gotchas
- **Opening sightlines & travel friction (T05/T09/T15):** Keep Bowl 1 Clay Pots at **`50 HP`** (`52` post-travel center launch damage) and place floor hazards on **`{330°, 210°, 90°, 0°, 180°}`** (`r >= 146 px`) so bowl center `(360, 600)` and all three `{270°, 30°, 150°}` initial Pot launch rays stay 100% clear.
- **Passive weapon-RPM & hazard leaks (T07/T09/T11/T15):** Gate passive weapon/synergy RPM procs (`0.75 s` post-launch active window, `20%` outside) and never grant positive RPM from non-enemy floor hazards (`Furnace Vent` is blocked by parry/i-frame rather than farmed), so staged late-bowl idlers always topple without reaching Overdrive.
- **True 6-socket contraption DPS vs. Boss HP (T15):** Because bosses have large `46–60 px` radii, all 4–6 rim sockets strike on cooldown (`~800 DPS` in Bowl 1, `~1,800 DPS` in Bowl 2, `~3,000+ DPS` in Bowl 3 Overdrive). Pair substantial Boss HP (`4,800` / `14,000` / `2 × 11,500`) with `0.35 s` boss `body_cd`, `420 px/s` Boss Parry player recoil, and active armor/expose windows (`Furnace Goliath` `0.55×` Armed vs. `1.30×` Ring-Broken) so fights last a dramatic `5–12 s` while punishing blind nearest-target mashing.
