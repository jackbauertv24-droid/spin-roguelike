# DEADSPIN designer notes

## Core pillars & non-negotiables
- **Viral hook first ("builds you can see"):** Every major mechanic must visibly alter the spinning contraption inside a 3-second muted clip—distinct radial weapon silhouettes on 6 sockets, oversized `1.28×` Tier II fusion crowns, colored adjacent synergy bridges, and off-axis lopsided precession wobble.
- **Zero-menu instant loop:** Always drop straight into Wave 1 (`1:30`) at `3,500 RPM` with `1` seeded-random starter weapon in `Socket 0` (`0°`), and keep End Screen restart (`SPIN AGAIN`) instant (`< 50 ms`).
- **Sacred M1 physics & touch rules:** Keep `720×1280` virtual coordinates, `4`-substep `60 Hz` pure circle math (`physics_sim.gd`, zero Godot physics nodes), `24 px` pull lock / `28 px` cancel dead zone, `0.28 s` forward parry + `0.06 s` post-hit grace, and `InputEventScreenTouch`/`Drag`-only input routing (`emulate_touch_from_mouse=true`).
- **Zero code-drawn world art:** Every arena object, projectile, bridge, collar, and burst must be an AI-generated `8-bit RGBA` PNG (`Sprite2D`). Only UI chrome (`hud.gd`) may use `Control` / `StyleBox` / `draw_arc`.

## Conventions & architecture map
- **Specs by milestone:** `docs/design.md` + `docs/assets.md` define M1; `docs/design-m2.md` + `docs/assets-m2.md` layer M2 ("The Build Factory"). All gameplay and UI numbers map 1:1 into `game/scripts/tuning.gd`.
- **Rim mounting contract:** Every `128×128` weapon sprite places its clamp midpoint at **`(64, 108)`** pointing straight **`-Y`** (`offset = Vector2(-64, -108)`, `0.62×` Tier I scale, `0.79×` Tier II scale). Keep a `>= 8 px` `0`-alpha outer margin on all transparent PNGs so all 4 corner pixels pass the automated `png-assets` gate.
- **Tintable shared VFX:** Keep radial bursts (`vfx_synergy_nova.png`) and bridges (`vfx_synergy_arc.png`) bright white-gold (`#FFFFFF` / `#FFE082`) so `Sprite2D.modulate` cleanly renders Cryo, Plague, Magma, and Solar effects without exploding the web PNG byte budget.

## Balance lessons & gotchas
- **Travel friction eats launch damage (T05/T09):** At `3,500 RPM`, an immediate full-pull body hit deals `81` damage, but launching from bowl center `(360, 600)` to the `r = 220 px` initial ring decays to **`52` damage**. Keep Wave 1 Clay Pot HP at **`50 HP`** so the opening center launch always 1-shot shatters and refunds Launch CD.
- **Passive weapon-RPM leak (T07/T09/T11):** Any weapon or synergy that grants flat `+RPM` on passive rim contact or DoT death (`Bone Scythe`, `Mirror Buckler`, `Reaper's Censer`) **must** obey the active launch window (`100%` within `0.75 s` of launch, `20%` outside; only explicit skill triggers like `Spark-Parry` or `Keelhaul` hooked executes bypass it), or idle tops can self-sustain.
- **Test multi-tier bots before locking tuning (T09/T11):** M1's naive nearest-target bot won `9/9` seeds because `240 HP` Saw-Tops and `-190/-240` drain couldn't punish blind face-tanking. Always validate new milestone numbers with a deterministic Node/GDScript balance probe across **`idle` (`0%` wins)**, **`simple` (`< 75%` wins)**, and **`skilled` (`>= 75%` wins)** policies, and check `0`-weapon / `1`-weapon baseline unit-test invariants (`eccentricity = 0` at `|B_local| <= 1.5`).
