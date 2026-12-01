# DEADSPIN — M1 Design Specification ("Hook Playable")

**Target:** Godot 4.7 (GDScript, GL Compatibility), `720×1280` portrait, mobile browser first + desktop mouse.  
**M1 Goal:** Prove the viral hook in one `90 s` playable run: slingshot launch with kill-refund chains, touch-friendly tap-parry, RPM as life/speed/damage, 3 visible rim weapons, 2 enemy types, and instant zero-menu restarts.

---

## 1. Core Loop & 90-Second Run Structure

You pilot a spinning brass war-top inside a sunken stone bowl. **RPM is simultaneously health, movement speed, and damage.**

- **Bleed & Topple:** RPM drains continuously; **`0 RPM`** topples your top (instant defeat).
- **Rip-Launch:** Pull and release anywhere to slingshot across the bowl (`0.75 s` cooldown, **instantly refunded on any kill**).
- **Spark-Parry:** Tap to raise a cyan parry ring (`0.28 s` active + `0.06 s` post-hit grace) for a `50 ms` hit-stop, **`+900 RPM`** steal, and heavy counter-knockback.
- **Drafts & Victory:** Survive `90.0 s` across 3 waves (`30 s` each), bolting on Rim Weapons at `0 s` (random starter), `30 s`, and `60 s`.

| Elapsed | HUD Timer | Milestone Event |
|---|---|---|
| `0.0 s` | `1:30` | **Wave 1.** Spawn player at `(360, 600)` with `3,500 RPM` and **1 random Rim Weapon** in Socket 0 (`0°`). Pre-spawn `3` Clay Demon-Pots at `r = 220 px` (`120°` apart). |
| `30.0 s` | `1:00` | **Draft 1 (Modal Pause).** Offer all 3 Rim Weapons (duplicates allowed). Tap 1 card to bolt into Socket 2 (`120°`), gain `+500 RPM`, and start Wave 2 (`0.35 s` contact grace). |
| `60.0 s` | `0:30` | **Draft 2 (Modal Pause).** Offer all 3 Rim Weapons. Tap 1 card to bolt into Socket 4 (`240°`), gain `+500 RPM`, and start Wave 3 (`0.35 s` contact grace). |
| `90.0 s` | `0:00` | **Victory (`"BOWL CLEARED!"`).** Shatter remaining enemies; open End Screen. |
| `RPM <= 0` | Current | **Defeat (`"TOPPLED!"`).** `0.35 s` topple squash tween; open End Screen. |

---

## 2. One-Finger Input & Mouse Rules

Gameplay input works **anywhere inside `720×1280`** (no fixed joystick). Modal overlays (Weapon Draft, End Screen) consume input first when open. Track only the primary pointer (`active_touch_id`); ignore extra fingers until release. Distances use `720×1280` virtual pixels from press `P0` (`t0`) to current `P` (`t`).

### Pull vs. Tap & Dead Zones

| State / Event | Exact Condition | Behavior |
|---|---|---|
| **Press Down** | Pointer down at `P0`, `t0` | Store `P0`, `t0`, `max_dist = 0`. Trigger nothing yet. |
| **Candidate Tap** | Held, `max_dist < 24 px` | Hide aim markers; remains Tap-eligible on release. |
| **Pull Mode Lock** | Dragged to `max_dist >= 24 px` | Locks permanently into **Pull Mode** (cannot revert to Tap). |
| **Cancel Dead Zone** | Pull Mode, current `\|P - P0\| < 28 px` | Hide chevrons. Releasing `< 28 px` **cancels launch** (`0` CD, `0` RPM cost). |
| **Active Aim** | Pull Mode, current `\|P - P0\| >= 28 px` | `dir = -(P - P0).normalized()`, `pull = clamp((\|P - P0\| - 28.0) / 152.0, 0.0, 1.0)` (max pull `180 px`). Show `4` `vfx_aim_chevron` sprites `34 px` apart starting `52 px` ahead along `dir` (`100%` alpha if ready, `35%` if `launch_cooldown > 0`). |
| **Release: Launch** | Pull Mode, `\|P - P0\| >= 28 px` | If `launch_cooldown <= 0`: set `V_player = dir * launch_speed`, `launch_cooldown = 0.75 s`. Else flash chevrons red `0.12 s` (`0` RPM cost). |
| **Release: Valid Tap** | `max_dist < 24 px` AND `(t - t0) <= 0.25 s` | Trigger **Spark-Parry** attempt below. |
| **Release: Dead Hold** | `max_dist < 24 px` AND `(t - t0) > 0.25 s` | Ignored (`0` action, `0` penalty). |

### Spark-Parry Window (`>= 0.25 s`) & Tap Outside Window

To absorb mobile browser touch latency, Spark-Parry pairs a **`0.28 s` forward active window** with **`0.06 s` post-hit release grace** (`0.34 s` total effective window):

| Case | Condition | Outcome |
|---|---|---|
| **Activate** | Valid Tap while `parry_cooldown <= 0` | Set `parry_active_timer = 0.28 s`, `parry_cooldown = 0.65 s`; show `vfx_parry_ring`. |
| **Post-Hit Grace** | Valid Tap (`parry_cooldown <= 0`) within `0.06 s` after an unparried clash | Retroactively convert that clash to **Parry Success**: refund lost contact RPM + apply Parry Success rewards. |
| **Parry Success** | Enemy core collides while `parry_active_timer > 0` (or via `0.06 s` grace) | Clear `parry_active_timer = 0`, trigger **`0.05 s` hit-stop**, add **`+900 RPM`**, deal `ParryDamage`, blast enemy at `620 px/s`, cut `parry_cooldown` to **`0.20 s`**, burst `vfx_parry_ring` (`1.65×`). |
| **Whiff (Outside Window)** | `parry_active_timer` reaches `0.0 s` with **zero** clashes | Deduct **`-200 RPM`** whiff cost on expiry; fizzle ring gray; finish remaining `0.37 s` cooldown. |
| **Tap on Cooldown** | Valid Tap while `parry_cooldown > 0` | Ignored (`0` RPM cost, dim HUD flash). |

### Mouse Equivalents

Left-click press/drag/release maps 1:1 to touch down/drag/up (ignore right/middle clicks). **Godot 4.7 rule:** `game/project.godot` enables `pointing/emulate_touch_from_mouse=true`; handle **only** `InputEventScreenTouch` and `InputEventScreenDrag` in `_unhandled_input` so mouse clicks never double-fire.

---

## 3. Master Tuning Table

Keep all M1 numbers in one `tuning.gd` script.

| Group | Parameter | Exact M1 Value | Formula / Rule |
|---|---|---|---|
| **RPM** | Start / Max / Topple | `3,500` / `15,000` / `0` | Clamp `[0, 15000]`; `<= 0` ends run |
| **RPM** | Danger / Overdrive | `< 1,500` / `>= 10,000` | `< 1,500`: wobble + red HUD; `>= 10,000`: `vfx_overdrive_aura` + `"OVERDRIVE!"` |
| **Drain** | Wave 1 / 2 / 3 Base Drain | `-140` / `-190` / `-240` RPM/s | Paused during Draft modals and Hit-stop |
| **Drain** | Overdrive Extra Bleed | `-120` RPM/s | Applied in addition to wave drain while `rpm > 10,000` |
| **Events** | Kill Clay Pot / Saw-Top (T09) | `+350` / `+650` RPM | Body and parry kills always grant full RPM. Weapon kills grant full RPM within `0.90 s` of a successful launch and `20%` otherwise. All kills refund launch cooldown. |
| **Events** | Bone Scythe Kill Bonus (T09) | `+120` RPM | Add to the base reward before applying the weapon-kill multiplier. |
| **Events** | Parry Success / Whiff | `+900` / `-200` RPM | Whiff deducted only if `0.28 s` active window expires unused |
| **Events** | Unparried Hit: Pot / Saw-Top | `-220` / `-650` RPM | `0 RPM` lost on Shatter-Through kills; `0.38 s` player contact i-frame |
| **Events** | Wall Bounce / Launch / Draft | `0` / `0` / `+500` RPM | Launches & bank shots are free; each Draft pick grants `+500 RPM` |
| **Motion** | RPM Speed Mult (`M_spd`) | `0.75 + 0.65 * (rpm / 15000.0)` | `0.90×` at `3,500 RPM`; `1.40×` at `15,000 RPM` |
| **Motion** | Launch Base Speed | `420`–`980` px/s | `launch_speed = lerp(420.0, 980.0, pull) * M_spd` |
| **Motion** | Launch CD & Kill Refund | `0.75 s` -> `0.0 s` on kill | **Any enemy kill** (body, weapon, parry) while `launch_cooldown > 0` resets CD to `0.0 s` |
| **Motion** | Visual Spin (`omega`) | `lerp(3.5, 26.0, rpm / 15000.0)` rad/s | `< 25°/frame` at 60 Hz (avoids wagon-wheel aliasing) |
| **Damage** | Core Slam (`BodyDamage`) | `round((18.0 + 0.008 * rpm) * clamp(rel_spd / 500.0, 0.4, 2.0))` | `rel_spd = \|V_player - V_enemy\|`; `0.15 s` body-hit CD per enemy |
| **Damage** | Parry Counter (`ParryDamage`) | `round(45.0 + 0.010 * rpm)` | Applied instantly on Parry Success |
| **Damage** | Weapon Base (`W_base`) | `16.0 + 0.007 * rpm` | `40.5` at `3,500 RPM`; `86.0` at `10,000 RPM`; `121.0` at `15,000 RPM` |
| **Weapon 1** | **Bone Scythe** | `1.00 * W_base` | Circle `r = 24 px` at `68 px` offset; `0.18 s` hit CD/enemy; `240 px/s` knockback; `+120 RPM`/kill |
| **Weapon 2** | **Magma Cleaver** | `1.85 * W_base` | Circle `r = 26 px` at `64 px` offset; `0.25 s` hit CD/enemy; `440 px/s` knockback |
| **Weapon 3** | **Tesla Coil** | `0.85 * W_base` | Tip at `66 px` offset; zaps nearest foe `<= 190 px` every `clamp(0.65 - rpm / 30000.0, 0.22, 0.65) s`; `0.20 s` `40%` slow |
| **Enemy 1** | **Clay Demon-Pot** (T09) | `50 HP`, `r = 28 px` | Accel `260 px/s²`, max `135 px/s`; a full starting-RPM launch from center into an initial Pot deals `52` damage after travel. |
| **Enemy 2** | **Crimson Saw-Top** | `240 HP`, `r = 42 px` | Accel `520 px/s²`, max `250 px/s`; every `2.8 s`, `0.30 s` red flash telegraph -> `560 px/s` lunge |
| **Spawns** | Cap & Spawn Ring (T09) | Max `14` (`<= 4` Saw-Tops) | Ring `r = 256 px` for Pots and `254 px` for Saw-Tops so the full enemy circle fits. Spawn `>= 140 px` from player with `0.25 s` scale-in grace. |
| **Spawns** | Wave 1 (`0–30 s`) | Pot `1.6 s` (`×2` every 3rd); Saw `8.0 s` (from `10 s`) | Plus `3` initial Pots at `0.0 s` |
| **Spawns** | Wave 2 (`30–60 s`) | Pot `×2` / `1.8 s`; Saw `1` / `5.0 s` | Resumes after `30 s` Draft |
| **Spawns** | Wave 3 (`60–90 s`) | Pot `×2` / `1.3 s`; Saw `1` / `3.2 s` | Final horde until `90.0 s` |

---

## 4. Deterministic 2D Circle Physics

Use pure GDScript circle math inside `_physics_process(delta)` (`60 Hz`) with **`4` substeps** (`sub_dt = delta / 4.0`)—no Godot physics bodies or areas. Bowl center `C_bowl = (360.0, 600.0)`, inner wall `R_bowl = 296.0 px`, player core `R_player = 38.0 px`. While `hitstop_timer > 0`, decrement by `delta` and skip simulation.

1. **Move & Friction:** Steer enemies toward `P_player` up to `max_speed` (`×0.6` while Tesla-slowed). Integrate `P += V * sub_dt`. Damp player speed via `V_player *= exp(-lerp(2.8, 1.5, rpm / 15000.0) * sub_dt)` and enemy knockback excess (`\|V_e\| > max_speed`) via `exp(-3.5 * sub_dt)`.
2. **Spin & Rim Blades:** Advance `spin_angle += omega * sub_dt`. Socket `k` (`0, 2, 4`) sits at `theta = spin_angle + k * PI / 3.0`. Check blade circle overlaps (`\|C_w - P_e\| < R_w + R_e`) for Scythe/Cleaver.
3. **Player–Enemy Clash (`\|P_e - P_player\| < R_player + R_e`):** Normal `n = (P_e - P_player).normalized()` (fallback `(0, -1)`). Separate overlap (`40%` player, `60%` enemy).
   - If `parry_active_timer > 0`: trigger **Parry Success**, `V_e = n * 620.0`, `V_player = -n * max(V_player.length() * 0.85, 260.0)`.
   - Else apply `BodyDamage`:
     - **Shatter-Through (`enemy.hp <= 0`):** `0 RPM` lost, `V_player *= 0.78`, grant Kill RPM + Launch Refund.
     - **Bounce (`enemy.hp > 0`):** Reflect normal velocity (`e = 0.75`) with min separation kick (`220 px/s` player `-n`, `280 px/s` enemy `+n`). If `contact_iframe <= 0`, apply contact RPM loss, set `contact_iframe = 0.38 s`, and timestamp clash for `0.06 s` parry grace.
4. **Enemy–Enemy Push:** Separate overlapping enemy pairs `50% / 50%` along their center normal.
5. **Bowl Rim Bounce:** If `d = \|P - C_bowl\| > R_bowl - R`, let `n_in = (C_bowl - P) / d`, clamp `P = C_bowl - n_in * (R_bowl - R)`, and if `v_out = -V.dot(n_in) > 0`, set `V += (1.0 + e_wall) * v_out * n_in` (`e_wall = 0.82` player, `0.70` enemy; spawn `vfx_spark_burst` if player `v_out > 180`).

---

## 5. `720×1280` Screen Layout: World Art vs. UI Chrome

**World Art** uses only AI-generated sprites (`Sprite2D`); **zero** code-drawn shapes or gradients in the arena. **UI Chrome** (`Control`, `StyleBoxFlat`, arc gauges, labels, buttons) may be code-drawn.

| Zone | Element | Type | Placement & Behavior |
|---|---|---|---|
| `0..1280` | `bg_pedestal.png` | **World Art** | `720×1280` backdrop (`z = -10`). |
| `y = 0..220` | Wave, Timer, Kills, Peak RPM | **UI Chrome** | `(28, 28)` `WAVE 1/3`; `(360, 22)` `1:30` (`44 px`, pulses `< 10 s`); `(692, 28)` `KILLS` & `PEAK`. |
| `y = 248..952` | `arena_bowl.png`, Tops, Weapons, VFX | **World Art** | `704×704` bowl at `(360, 600)` (`z = -5`). Weapons (`z = 4`) sit under `player_core` (`z = 5`). |
| Arena | Damage Popups | **UI Chrome** | `0.45 s` rising `Label`s (gold in Overdrive). |
| `y = 965..1250` | RPM Gauge + Launch/Parry Pills | **UI Chrome** | `(360, 1085)` `240°` radial arc (`r = 86 px`, Red `< 1,500` / Cyan / Gold `>= 10,000`), numeric RPM, `"OVERDRIVE!"`, and two cooldown bars. |
| `y = 1254` | Build Stamp (`res://version.txt`) | **UI Chrome** | `(706, 1254)`, `12 px` at `40%` alpha (preserves T01 stamp). |
| Modal | 3-Card Weapon Draft (`30 s`, `60 s`) | **UI + Icons** | `rgba(0,0,0,0.72)` overlay, `"BOLT A RIM WEAPON"`, 3 cards (`208×290 px`, `y = 460..750`) showing weapon sprite, name, and 1-line stat. |
| Modal | End Screen & Instant Restart | **UI + Icons** | `"TOPPLED!"` or `"BOWL CLEARED!"`, Time, Peak RPM, Kills, Parries, weapon icons, and **`SPIN AGAIN`** button (`420×96 px` at `(360, 920)`). `0.35 s` open guard; 1 tap resets run in-place (`< 50 ms`). |

---

## 6. Explicitly Out of M1

- Bosses (*Bone Regent*, *Furnace Goliath*, *Gemini Idols*)
- Socket drag-editor, duplicate fusion, Alloy Synergies, lopsided wobble-mass
- Weapons beyond the first 3; enemies beyond the first 2
- Floor hazards/bumpers (pillars, oil, magnets, vents) and extra bowls
- Coins, meta-progression, unlockable Idol Cores
- Daily seeds, `?seed=` URLs, downloadable PNG share card
- Audio / pitch-scaled SFX

---

## 7. Phone Acceptance Checklist

1. **Instant Drop-In:** URL opens directly into Wave 1 (`1:30`) with a spinning armed war-top and `3` Clay Pots—no title menu.
2. **World Art Compliance:** Every arena object, weapon, chevron, shard, spark, aura, and lightning bolt is an AI sprite; zero code-drawn world geometry.
3. **Slingshot & Cancel:** Dragging `>= 28 px` shows cyan chevrons opposite the drag and launches on release; returning `< 28 px` cancels cleanly.
4. **Kill Refund:** Launching into a Clay Pot at `3,500 RPM` shatters it in 1 hit, spawns shards, adds `+350 RPM`, and immediately resets Launch cooldown.
5. **Tap-Parry & Whiff:** Tapping into a Saw-Top lunge triggers `50 ms` hit-stop, `+900 RPM`, and big knockback; tapping empty space costs `-200 RPM` after `0.28 s`.
6. **RPM Scaling:** `< 1,500 RPM` visibly wobbles and hits softly; `>= 10,000 RPM` ignites golden Overdrive aura, faster launches, and heavy damage.
7. **30 s & 60 s Drafts:** Both pauses present all 3 Rim Weapons; each pick visibly bolts onto the next `120°` socket and functions immediately.
8. **End & `< 50 ms` Restart:** `0 RPM` (`"TOPPLED!"`) and `90 s` (`"BOWL CLEARED!"`) show run stats, and tapping **`SPIN AGAIN`** restarts instantly.
