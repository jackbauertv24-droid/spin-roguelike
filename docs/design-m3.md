# DEADSPIN — M3 Design Specification ("Arenas & Bosses")

**Target:** Godot 4.7 (GDScript, GL Compatibility), `720×1280` portrait, mobile browser first + desktop mouse.  
**Baseline:** Builds directly on `docs/design.md` (M1) and `docs/design-m2.md` (M2 "The Build Factory"). **All M1 one-finger controls, gesture dead zones, `0.28 s` parry window + `0.06 s` post-hit grace, `4`-substep `60 Hz` deterministic 2D circle physics, and M2's `6` sockets, `12` weapons, Tier II fusions, `6` Alloy Synergies, and Gyro/Wobble mass rules remain unchanged.**

---

## 1. Scope

M3 turns DEADSPIN's visible Build Factory into **high-drama viral clip moments**—clutch `1,200 RPM` Boss Spark-Parries at low spin, pinball hazard bank-shots, and maxed 6-socket contraptions visibly shredding multi-mechanic bosses:

1. **3 Distinct Arena Bowls (`r = 296 px` Playable Wall Preserved):** *Sunken Ossuary* (`Bowl 1`, M1 basalt & brass), *Slag Foundry* (`Bowl 2`, riveted crucible iron & magma channels), and *Astral Sanctum* (`Bowl 3`, obsidian starstone & gold astrolabe), each pairing its bowl sprite with a subtle runtime backdrop tint and curated hazard layout.
2. **4 Deterministic Floor Hazards:** **Bumper Pillars** (high-restitution pinball posts with enemy wall-slam bonus damage), **Oil Slicks** (low-friction launch skating vs. slow-speed tar spin drag and enemy skid), **Magnetic Drains** (radial pull vortex that clusters enemies for AoE while draining inner-core spin), and **Furnace Vents** (`4.0 s` dormant/telegraph/eruption thermal grates that roast enemies and blast careless tops).
3. **3 Signature Bosses + Summoned Minion:**
   - **Bone Regent** (*Bowl 1 Boss*): Necromantic sovereign top summoning packs of 1-shot **Skull-Tops** (`+240 RPM` & Launch CD refund chains) alongside telegraphed Sovereign Charges.
   - **Furnace Goliath** (*Bowl 2 Boss*): Molten dreadnought armored inside a counter-rotating **Saw Ring** (`r = 92 px`) that shrugs off blind slams until shattered open (`"RING BROKEN!"`, `1.30×` Exposed vulnerability) via **Ring-Break Spark-Parry** or post-charge **Crucible Overheat**.
   - **Gemini Idols** (*Bowl 3 Boss*): Twin synchronized astral idols sweeping a live **Lightning Tether Beam** across the bowl—severable by **Spark-Parry** to overload both Idols at once—before the survivor enters **Soul Unbound** (`1.35×` speed) for the final duel.
4. **3-Bowl Gauntlet Run Structure (`~90–105 s` Active Clear):** Each Bowl runs a `24.0 s` Horde phase (`Mid-Bowl Draft` at `12.0 s`) culminating in its signature Boss (`Post-Boss Draft` after Boss 1 and Boss 2), preserving M2's exact **`6` total weapon acquisitions** (`1` starter + `5` drafts) while making Boss kills—not running out a clock—mandatory to advance and win.
5. **M2 QA Polish & Onboarding Smoothing (`reports/T14-m2-qa.md`):** Fixes missing Unicode glyphs (`tofu` boxes) in Draft badges, hides overlapping top-bar HUD labels while overlays are open, separates the End Screen stats block from the 6-socket ring, raises Draft Bolt Bonus to `+350 RPM`, and smooths Bowl 1 Saw-Top contact (`-550 RPM`) so players reliably reach and fight **Bone Regent** while Bowl 2–3 bosses enforce the mastery ceiling.

---

## 2. Bowls

All three bowls share the exact M1 spatial contract (`C_bowl = (360, 600)`, `704×704` sprite at `z = -5`, playable inner wall radius `R_bowl = 296.0 px`) so wall-bounce math, projectile ricochets, and spawn rings work identically across stages.

Hazard anchors use polar coordinates `C_bowl + Vector2.from_angle(deg_to_rad(deg)) * r` placed on the **`{330°, 210°, 90°, 0°, 180°}` symmetry axes**, leaving bowl center `(360, 600)` (`>= 146 px` clearance) and all three `{270°, 30°, 150°}` initial Clay Pot launch lanes completely unobstructed.

| Bowl # | Stage Name | Bowl Texture (`res://assets/world/...`) | `bg_pedestal.png` Modulate | Symmetrical Floor Hazard Layout (`deg`, `r` from `(360, 600)`) | Stage Boss |
|---:|---|---|---|---|---|
| `1` (`0`) | **Sunken Ossuary** | `arena_bowl.png` *(reused M1 basalt & brass)* | `Color(1.00, 1.00, 1.00)` | **`2` Bumper Pillars** at `(330°, 148 px)` & `(210°, 148 px)` + **`1` Oil Slick** at `(90°, 148 px)` | **Bone Regent** |
| `2` (`1`) | **Slag Foundry** | `arena_bowl_foundry.png` *(crucible iron & slag)* | `Color(1.15, 0.88, 0.80)` | **`2` Furnace Vents** at `(330°, 146 px, offset 0.0 s)` & `(210°, 146 px, offset 2.0 s)` + **`1` Oil Slick** at `(90°, 148 px)` + **`2` Bumper Pillars** at `(0°, 168 px)` & `(180°, 168 px)` | **Furnace Goliath** |
| `3` (`2`) | **Astral Sanctum** | `arena_bowl_sanctum.png` *(starstone & gold)* | `Color(0.82, 0.92, 1.20)` | **`2` Magnetic Drains** at `(330°, 148 px)` & `(210°, 148 px)` + **`1` Furnace Vent** at `(90°, 150 px, offset 1.0 s)` + **`2` Bumper Pillars** at `(0°, 168 px)` & `(180°, 168 px)` | **Gemini Idols** |

---

## 3. Hazards

Floor hazards are node-free data records in `physics_sim.gd` (`sim.hazards`) evaluated deterministically inside each `4`-substep tick (`step(dt)`), rendered as concentric `Sprite2D` nodes in `art.gd` (`z = -3` for flat floor zones; `z = 2` for vertical Bumper Pillars):

| Hazard (`enum Hazard`) | Sprite & World Size | Radius | Exact Player Interaction | Exact Enemy & Projectile Interaction |
|---|---|---:|---|---|
| **Bumper Pillar** (`PILLAR`) | `hazard_bumper_pillar.png` (`60×60 px`, `z = 2`) | `r = 26 px` *(solid)* | Overlap `d < R_player + 26`: push player `100%` out along `n = dir(H, P)`, reflect velocity (`e = 1.15`, min outward kick **`380 px/s`**), **`0 RPM` lost**, emit `impact` spark & pulse pillar `1.18×` (`0.10 s`). | Overlap `d < R_e + 26`: push enemy `100%` out, reflect (`e = 0.95`, min kick **`320 px/s`**). If pre-impact `\|V_e\| >= 300 px/s` and `enemy.pillar_cd == 0`, deal **`round(28 + 0.006 * rpm)` Pinball Slam Damage** (`pillar_cd = 0.25 s`). `Chakram` bounces (`-1` bounce, `e = 0.90`); `Mortar` detonates. |
| **Oil Slick** (`OIL`) | `hazard_oil_slick.png` (`120×120 px`, `z = -3`) | `r = 54 px` *(zone)* | While `d <= 54 + 0.35 * R_player` (`67.3 px`): linear movement friction multiplies by **`0.15×`** (launches hydroplane across at full lethal speed). If lingering slowly (`\|V_player\| < 240 px/s`), tar saps **`-110 RPM/s`**. | While `d <= 54 + 0.35 * R_e`: steering acceleration (`ENEMY_ACCEL`) and excess-speed drag (`ENEMY_EXCESS_DRAG`) multiply by **`0.25×`**, causing lunging Saws and Bosses to skid wildly past their target. |
| **Magnetic Drain** (`MAGNET`) | `hazard_magnetic_drain.png` (`144×144 px`, `z = -3`, spins `-1.8 rad/s`) | `r = 68 px` *(field)*, `r_core = 32 px` | While `4 < d < 68 + R_player` (`106 px`): pulls `V_player` toward `H` at **`210 px/s²`**. Inside inner core (`d < 32 + 0.5 * R_player = 51 px`), induction eddy-currents sap **`-180 RPM/s`**. Rip-Launch breaks free immediately. | While `4 < d < 68 + R_e`: pulls non-boss enemies toward `H` at **`165 px/s²`** (`58 px/s²` on Bosses), clustering fodder into tight packs for Mortar, Frost, Solar, and Plague AoEs. |
| **Furnace Vent** (`VENT`) | `hazard_furnace_vent.png` (`100×100 px`, `z = -3`) | `r = 46 px` *(timed)* | `4.0 s` cycle (`vp = fposmod(sim_time + offset, 4.0)`): `0..2.4 s` Dormant; `2.4..3.2 s` (`0.8 s`) molten orange-red telegraph tint; `3.2..4.0 s` (`0.8 s`) **Eruption** (`nova` + `flame` VFX). Overlapping `d < 46 + 0.6 * R_player` (`68.8 px`) while `parry_active <= 0` and `contact_iframe <= 0` costs **`-320 RPM`**, sets `contact_iframe = 0.45 s`, and blasts player outward at **`420 px/s`**. | During Eruption (`vp >= 3.2 s`), overlapping `d < 46 + 0.6 * R_e` (`enemy.vent_cd == 0`) deals **`round(35 + 0.005 * rpm)`** damage every `0.25 s`, pushes outward at `260 px/s` (`0.35×` on Bosses), and inflicts `1.5 s` Burn (`0.60 * W_base/s`, triggering *Blazing Cyclone* bonus!). |

---

## 4. Bosses

All enemies and bosses live in `sim.enemies` (`enum Enemy { POT, SAW, SKULL, REGENT, GOLIATH, GEMINI }`, with `enemy.is_boss() == (kind >= REGENT)`), inheriting all 12 weapons, status conditions, and 6 Alloy Synergies automatically.

### Universal Boss Combat & Comeback Parry Rules
- **Heavy Boss Mass:** Knockback impulses and `Grapple Hook` pulls against Bosses multiply by **`0.35×` (`BOSS_KNOCKBACK_MULT`)**. Slows against Bosses apply at **`50%` strength** (`lerp(1.0, slow_speed, 0.50)`). Clash separation against a Boss moves the player `75%` and the Boss `25%`, and `enemy.body_cd` on Bosses is **`0.35 s`** (`0.15 s` on regular enemies) so each launch delivers one clean heavy slam. `Keelhaul` Anchor executes deal `1.50 * S_mult×` against `Hooked` Bosses (`2.0 * S_mult×` vs. non-bosses).
- **Boss Spark-Parry ("Comeback Clip Moment"):** Parrying any Boss core clash, **Furnace Goliath's Armed Saw Ring**, or **Gemini Idols' Tether Beam** (including via `0.06 s` retroactive post-hit grace!) triggers:
  - **`0.07 s` heavy hit-stop**, **`+1,200 RPM`** (`BOSS_PARRY_GAIN`, plus `Dynamo Thruster` bonus if owned), **`1.50× ParryDamage`** (`round((45 + 0.010 * rpm) * 1.5)`), `parry_cd = 0.20 s`, `weapon_reward_time = 0.75 s`, and crisp outward player recoil (`max(|V_player| * 0.85, 420 px/s)`).
- **Safe Boss Entrance:** On Boss Arrival, any leftover horde enemies shatter visually (`shattered.emit`, `0` RPM/kill credit) so the arena clears cleanly, `contact_iframe = max(contact_iframe, 0.45 s)`, and the Boss spawns at `(360, 430)` (`y = 760` if `P_player.y < 540`; `x = 245` & `475` for Gemini Idols) with `0.25 s` scale-in grace.

### Boss & Minion Specifications

| Entity (`Enemy` Enum) | Stage | HP | Radius & World Size | Speed / Accel | Contact Loss / Kill RPM | Deterministic Signature Mechanics & Phase Transitions |
|---|---|---:|---|---|---|---|
| **Skull-Top** (`SKULL`) | Bowl 1 Minion | `45 HP` | `r = 24 px` (`56×56`) | `195 px/s` / `380 px/s²` | `-180` / **`+240 RPM`** *(+ Launch CD refund)* | Fast chattering bone-top summoned by Bone Regent. `45 HP` guarantees 1-shot **Shatter-Through** even at low RPM (`>= 2,200 RPM`), feeding multi-dash slingshot chains and `Scythe` / `Reaper` procs. |
| **Bone Regent** (`REGENT`) | **Bowl 1 Boss** *(Ossuary)* | **`4,800 HP`** | `r = 56 px` (`128×128`) | `165 px/s` / `340 px/s²` | `-550` / **`+1,000 RPM`** *(100% full)* | **1. Skull-Top Decree:** `0.6 s` after spawn and every `4.4 s` (`3.4 s` at `<= 50% HP` Enrage), pulses a cyan `nova` (`r = 90 px`) and spawns **`3` Skull-Tops** (`4` Enraged, max `5` active `SKULL`, clamped inside bowl at `r_ring = 86 px` around Regent).<br>**2. Sovereign Charge:** Every `3.2 s` (`2.4 s` Enraged), flashes `0.40 s` red telegraph -> lunges toward player at **`600 px/s`** (`660 px/s` Enraged). |
| **Furnace Goliath** (`GOLIATH`) | **Bowl 2 Boss** *(Foundry)* | **`14,000 HP`** | `r = 60 px` (`136×136`) + `92 px` Saw Ring (`204×204`) | `145 px/s` / `300 px/s²` | `-680` / **`+1,000 RPM`** *(100% full)* | **1. Rotating Saw Ring (`vfx_goliath_saw_ring.png`):** While **Armed (`saw_ring_down == 0`)**, outer clash radius is **`92 px`**, weapon/projectile damage taken is **`0.55×`**, and unparried core clashes bounce the player (`360 px/s`, `0` `BodyDamage`, `-680 RPM`). **Spark-Parrying the Armed Ring** triggers **`"RING BROKEN!"`** popup + Boss Spark-Parry and retracts the ring (`0.55×` scale, `0.35` alpha) for **`3.2 s`**, leaving Goliath **Exposed (`1.30×` damage taken from all sources, `60 px` core)**. (`1` Escort Pot spawns every `4.5 s`, cap `2`.)<br>**2. Crucible Charge & Overheat:** Every `3.8 s` (`3.0 s` at `<= 50% HP`), `0.45 s` telegraph -> `580 px/s` rush; `0.55 s` later vents an `r = 105 px` molten `nova` (`-320 RPM` if unparried inside) and **self-retracts Saw Ring for `1.8 s`**. |
| **Gemini Idols** (`GEMINI` ×2) | **Bowl 3 Boss** *(Sanctum)* | **`11,500 HP` each** *(`23,000` total)* | `r = 46 px` each (`104×104`) | `190 px/s` (`255` Unbound) / `420 px/s²` | `-720` / **`+700 RPM`** *(1st)*, **`+1,000 RPM`** *(2nd)* | **1. Arcane Tether Beam (`vfx_boss_tether.png`):** While both Idols live and `tether_down == 0`, they steer to rotating flank points `P_player ± Vector2.from_angle(0.9 * sim_time) * 130` (clamped inside bowl), sweeping a live `14 px` half-width lightning segment `P_1 ↔ P_2`. Crossing the segment (`seg_dist < R_player + 14` outside core clashes): if `parry_active > 0` (or `0.06 s` grace), **`"TETHER SEVERED!"`** triggers Boss Spark-Parry, hits **both** Idols for `1.5× ParryDamage`, and sets `tether_down = 3.0 s`; else costs **`-480 RPM`** (`0.45 s` i-frame, `320 px/s` perpendicular knockback).<br>**2. Scissor Lunge & Soul Unbound:** Every `3.4 s` (`0.40 s` telegraph), both lunge at `590 px/s`. When Idol 1 dies (`+700 RPM` + Launch refund), Tether ends and Idol 2 enters **Soul Unbound** (`255 px/s` max speed, `2.2 s` lunge period, `r = 105 px` astral `nova` `0.45 s` after each lunge). (`1` Escort Pot every `4.5 s`, cap `2`.) |

---

## 5. Run structure

M3 replaces M2's single-bowl `90 s` survival timer with a **3-Bowl Gauntlet** where **every Bowl culminates in a mandatory Boss kill**, while preserving instant zero-menu drop-in and M2's exact **6-weapon Build Factory progression (`1` starter + `5` Forge Drafts)**:

| Stage Step | Stage Clock (`stage_ticks`) | HUD Top-Left / Center | Event & Transition Rule |
|---|---|---|---|
| **Bowl 1 Start** | `0.0 s` (`0`) | `BOWL 1/3` · `0:24` | Instant drop-in to **Sunken Ossuary** at `(360, 600)`, `3,500 RPM`, **`1` seeded-random Tier I weapon in `Socket 0`**, Bowl 1 hazards, and `3` Clay Pots (`50 HP`) at `r = 220 px`. |
| **Forge Draft 1** | `12.0 s` (`720`) | Modal: `"BOLT A RIM WEAPON"` | Mid-bowl pause (**Pick 2**). Grants **`+350 RPM`** + `0.35 s` grace; resumes Bowl 1 Horde without resetting spawn timers. |
| **Boss 1 Duel** | `24.0 s` (`1440` → kill) | `BOSS 1/3` · `BONE REGENT` + HP Bar | Clear leftover trash; spawn **Bone Regent** (`4,800 HP`). Defeating Regent shatters minions, grants **`+1,000 RPM`**, and opens **Forge Draft 2**. |
| **Forge Draft 2 → Bowl 2** | On Boss 1 Death | Modal: `"BOSS SLAIN - FORGE & DESCEND"` | Post-boss pause (**Pick 3**). Picking a card grants **`+350 RPM`**, swaps arena to **Slag Foundry** (`Bowl 2`), re-centers player at `(360, 600)` (`V = 0`, `0.50 s` grace), spawns `3` Bowl 2 Pots (`75 HP`), and starts `0:24` clock. |
| **Forge Draft 3** | Bowl 2 `12.0 s` (`720`) | Modal: `"BOLT A RIM WEAPON"` | Mid-bowl pause (**Pick 4**). Grants **`+350 RPM`** + `0.35 s` grace; resumes Bowl 2 Horde. |
| **Boss 2 Duel** | Bowl 2 `24.0 s` (`1440` → kill) | `BOSS 2/3` · `FURNACE GOLIATH` + HP Bar | Clear leftover trash; spawn **Furnace Goliath** (`14,000 HP`) + Escort Pot timer (`4.5 s`). Defeating Goliath shatters Pots, grants **`+1,000 RPM`**, and opens **Forge Draft 4**. |
| **Forge Draft 4 → Bowl 3** | On Boss 2 Death | Modal: `"BOSS SLAIN - FORGE & DESCEND"` | Post-boss pause (**Pick 5**). Picking a card grants **`+350 RPM`**, swaps arena to **Astral Sanctum** (`Bowl 3`), re-centers player at `(360, 600)` (`V = 0`, `0.50 s` grace), spawns `3` Bowl 3 Pots (`95 HP`), and starts `0:24` clock. |
| **Forge Draft 5** | Bowl 3 `12.0 s` (`720`) | Modal: `"BOLT A RIM WEAPON"` | Final mid-bowl pause (**Pick 6** — full 6-pick build online!). Grants **`+350 RPM`** + `0.35 s` grace; resumes Bowl 3 Horde. |
| **Boss 3 Climax** | Bowl 3 `24.0 s` (`1440` → kill) | `BOSS 3/3` · `GEMINI IDOLS` + HP Bar | Clear leftover trash; spawn **Gemini Idols** (`2 × 11,500 HP`) + Escort Pot timer (`4.5 s`). Slaying both Idols grants **`+1,000 RPM`**, shatters survivors, sets `won = true`, and opens End Screen (`"GAUNTLET CLEARED!"`). |

### HUD Additions & M2 QA UI Bug Fixes (`reports/T14-m2-qa.md`)
1. **Boss Health Bar (`hud.gd` UI Chrome):** While `sim.boss_active` is `true`, hide `timer_label` and show `boss_label` (`Rect2(190, 20, 340, 28)`, `20 px` Gold—appending `"  [EXPOSED]"` when Goliath's ring is down or `"  [UNBOUND]"` when 1 Gemini Idol remains) above a code-drawn `StyleBoxFlat` Boss HP bar (`Rect2(200, 52, 320, 16)`, `#E0343E` crimson fill over `#2B2230` track, `#FFE082` border, fraction = sum of live Boss `hp` / stage Boss max `hp`).
2. **Fix M2 Bug #1 (Missing Font Glyphs / Tofu Boxes):** Godot's built-in font lacks `★`, `→`, and `⚡`. Use pure ASCII in `hud.gd`: **`"* FUSE -> TIER II"`** for duplicate fusion badges, **`"+ <SYNERGY NAME>"`** for Alloy Synergy badges, and **`"  |  GYRO"` / `"  |  WHIP"`** on mass labels.
3. **Fix M2 Bug #2 (Draft Header Overlap):** Hide top-bar HUD controls (`wave_label`, `timer_label`, `score_label`, `boss_label`, and Boss HP bar) whenever `draft.visible` or `end_screen.visible` is `true`. Keep the bottom RPM gauge (`y = 965..1250`) visible under the modal tint so players can read exact RPM before tapping `REFORGE (-300 RPM)`.
4. **Fix M2 Bug #3 (End Screen 6-Socket Clipping):** Separate vertical zones cleanly while keeping `RESTART_CENTER = (360, 920)` (`420×96 px`):
   - `END_TITLE`: `Rect2(28, 286, 664, 72)` (`50 px`, Gold `"GAUNTLET CLEARED!"` or Red `"TOPPLED!"`).
   - `END_STATS`: `Rect2(110, 366, 500, 180)` (`25 px`, 5 lines: `BOSSES  %d/3`, `TIME  %s`, `PEAK RPM  %d`, `KILLS  %d`, `PARRIES  %d` — bottom at `y <= 546`).
   - `END_BLUEPRINT_CENTER`: `Vector2(360, 706)` (`r = 96 px`, `64×64` slots spanning `y = 578..834` — `32+ px` clear of both `END_STATS` and `SPIN AGAIN`).

---

## 6. Tuning

Keep all gameplay and UI constants in `game/scripts/tuning.gd`. Unlisted M1/M2 constants (gesture pixels, `420–980 px/s` launch speed, weapon multipliers/offsets/cooldowns, Tier II multipliers, Alloy formulas, Gyro/Wobble math) remain identical to `docs/design-m2.md`.

| Group | Parameter | Exact M3 Value | Formula / Rule |
|---|---|---|---|
| **Gauntlet** | Bowls / Horde Duration | `3` bowls × `24.0 s` (`1,440` ticks) | Mid-bowl Draft at `720` ticks (`12.0 s`); Boss spawns at `1,440` ticks (`24.0 s`); Post-Boss Draft on Bowl `0` & `1` Boss kill |
| **Draft** | Bolt Bonus / Reforge | **`+350 RPM`** / `-300 RPM` (`> 600` floor) | Raised from `+250` so reforging (`-300 + 350 = +50 RPM`) never leaves Draft 1 net-negative |
| **Drain** | Bowl `1 / 2 / 3` Horde Drain | **`-135` / `-220` / `-320` RPM/s** | Multiplied by `0.85×` during active Boss duels (`BOSS_DRAIN_MULT`), `0.85×` if `Balanced Gyro`, else `1 + 0.25 * ecc` |
| **Drain** | Overdrive Extra Bleed | `-160` RPM/s | Added while `rpm > 10,000` before Gyro/Eccentricity multiplier |
| **Boss Parry** | Gain / Damage / Hit-stop / Recoil | **`+1,200 RPM`** / `1.5×` / `0.07 s` / `420 px/s` | Applies to Boss core clash, Goliath Armed Saw Ring (`3.2 s` break), and Gemini Tether (`3.0 s` sever) |
| **Boss Rewards** | Regent / Goliath / Gemini (1st, 2nd) | `+1,000` / `+1,000` / `+700, +1,000` RPM | Always `100%` un-gated; every Boss/Idol kill also resets `launch_cd = 0.0 s` |
| **Enemies** | **Clay Pot** (`B1 / B2 / B3`) | `50` / `75` / `95` HP | `r = 28 px`, `+300 RPM` reward, `-220 / -250 / -280 RPM` unparried contact |
| **Enemies** | **Crimson Saw-Top** (`B1 / B2 / B3`) | `220` / `340` / `470` HP | `r = 42 px`, `+640 RPM` reward, **`-550 / -720 / -850 RPM`** contact (smooths Bowl 1 spike!) |
| **Minion** | **Skull-Top** (*Regent summon*) | `45 HP`, `r = 24 px` | `195 px/s`, `+240 RPM` reward, `-180 RPM` contact; max `5` active |
| **Boss 1** | **Bone Regent** | `4,800 HP`, `r = 56 px` | `-550 RPM` contact; `3` (`4` Enraged) Skulls every `4.4 s` (`3.4 s`); `600` (`660`) `px/s` lunge every `3.2 s` (`2.4 s`) |
| **Boss 2** | **Furnace Goliath** | `14,000 HP`, `r = 60 px` (`92 px` Ring) | `-680 RPM` contact; Ring Armed `0.55×` dmg taken, Broken/Overheat `1.30×` dmg taken (`3.2 s` / `1.8 s`); `580 px/s` charge every `3.8 s` (`3.0 s`) |
| **Boss 3** | **Gemini Idols** (`×2`) | `11,500 HP` each (`r = 46 px`) | `-720 RPM` contact; `14 px` Tether (`-480 RPM`); `590 px/s` lunge every `3.4 s` (`2.2 s` & `255 px/s` when Unbound) |
| **Spawns** | Horde Intervals (`B1, B2, B3`) | Pots `1.6, 1.7, 1.35 s`; Saws `8.5, 4.4, 2.9 s` | First Bowl 1 Saw at `9.0 s`; Boss 2 & 3 spawn `1` Escort Pot every `4.5 s` (cap `2` Pots) |
| **Hazards** | Pillar / Oil / Magnet / Vent | `r = 26 / 54 / 68 (32) / 46 px` | Pillar `e = 1.15` (`380` kick); Oil `0.15×` drag & `-110 RPM/s` `< 240 px/s`; Magnet `210 px/s²` & `-180 RPM/s`; Vent `4.0 s` (`-320 RPM`) |

---

## 7. Balance targets

`game/tests/balance_sim.gd` and `game/tests/run_tests.gd` must evaluate **three deterministic bot policies** across **`12` fixed seeds (`SEEDS = [1..12]`)** (cap `max_frames = 240 * HZ` so no simulation can hang) while keeping all M1/M2 unit tests green (`fresh()` clears `sim.hazards` for isolated weapon/gesture/physics tests, and dedicated M3 tests verify all 3 bowls, 4 hazards, and 3 bosses):

1. **`idle` Bot (Zero Combat Input):** Never launches or taps; picks `card 0` into `default_socket`.
   - **Full-Run Target:** **`0 / 12` Gauntlet wins (`0%`)**, **`0 / 12` Boss 1 kills**, and **`0 / 12` Overdrive** (`peak < 10,000 RPM`).
   - **Staged Bowl Idle Target:** Starting at the beginning of **Bowl 2** (`after 2 drafts`) or **Bowl 3** (`after 4 drafts`) at `3,500 RPM` with Bowl hazards active and zero combat input topples in **`>= 10 / 12` seeds** and reaches Overdrive in **`0 / 12` seeds**.
2. **`simple` Bot (Naive Nearest-Target Masher):** Picks `card 0` into `default_socket` (no Reforge), launches at `1.0` strength straight at the nearest non-spawning enemy whenever `launch_cd <= 0` (ignoring floor hazards, Armed Saw Ring, and Tether), and taps only when a Saw-Top or Boss within `185 px` is already lunging at `>= 350 px/s`.
   - **Onboarding + Skill-Wall Target:** Reaches **Boss 1 (Bone Regent)** in **`>= 8 / 12` seeds** (proving Bowl 1 is welcoming enough for casual players to see the first Boss), but clears the **full 3-Bowl Gauntlet in `<= 6 / 12` seeds** (expected `0..4` wins; blind mashing bounces off Furnace Goliath and Gemini Idols).
3. **`skilled` Bot (Build Factory Drafting + Boss Counterplay):**
   - **Draft Policy:** Same as M2 (`Duplicate Fusion` > `Adjacent Alloy Synergy` > `Balanced Gyro` counterweight; `REFORGE` above `4,500 RPM` when priority `0`).
   - **Combat Policy:** Uses `0.06 s` grace and proactive parries against Saw/Boss lunges, Goliath's **Armed Saw Ring** (launching in when `parry_cd` is ready to trigger Ring-Break!), and Gemini's **Tether Beam**; prioritizes clear-runway 1-shot kills on Clay Pots and Skull-Tops; and tangentially grazes Saws/Bosses while weapons work.
   - **Mastery & Pacing Target:** Clears the full **3-Bowl Gauntlet (`won == true`, `bosses_slain == 3`) in `>= 9 / 12` seeds (`>= 75%` win rate)**, beats `simple` by **`skilled_wins >= simple_wins + 4`**, reaches Overdrive in **`>= 6 / 12` seeds**, achieves **`>= 1` Fusion in `>= 8 / 12` seeds** and **`>= 1` Alloy in `>= 8 / 12` seeds**, and averages **`>= 3.5 s` active fight duration per Boss** (confirming bosses neither 1-frame evaporate nor stall).

---

## 8. Out of M3

- Audio, procedural synth hum, and pitch-scaled impact SFX (no audio pipeline yet)
- Daily UTC seeds, `?seed=` challenge URLs, and downloadable/shareable End-Screen PNG result cards (M4)
- Persistent meta-progression, coins, unlockable starter Idol Cores, and endless mode (M5)
- Selling, unbolting, or dragging already-mounted weapons between sockets mid-run

---

## 9. Acceptance

1. **Preserved Instant Loop & M2 Build Factory:** URL opens directly into `BOWL 1/3` (`0:24`) in **Sunken Ossuary** with `1` starter weapon, `3` Clay Pots (`50 HP` 1-shot opening shatter + Launch refund), and crisp pull-launch / tap-parry controls.
2. **Clean M2 QA UI Fixes:** Draft card badges display clean ASCII text (`* FUSE -> TIER II`, `+ <SYNERGY>`) with zero missing-glyph boxes; top-bar HUD labels hide cleanly during Draft and End modals; End Screen stats (`BOSSES`, `TIME`, `PEAK RPM`, `KILLS`, `PARRIES`) never clip into the 6-socket build ring.
3. **3 Visually Distinct Bowls & Zero Code-Drawn World Art:** Advancing through Bowls `1 → 2 → 3` swaps between *Sunken Ossuary*, *Slag Foundry*, and *Astral Sanctum* with distinct AI-generated bowl sprites, backdrop mood tints, and AI-generated hazard/boss/VFX sprites (`zero` code-drawn arena geometry).
4. **4 Interactive Floor Hazards:** Bumper Pillars deliver fast pinball ricochets and enemy slam damage; Oil Slicks hydroplane fast launches while skidding enemies; Magnetic Drains pull tops toward their vortex and cluster enemies; Furnace Vents telegraph (`0.8 s`) and erupt (`0.8 s`) on a `4.0 s` cycle.
5. **Boss 1 — Bone Regent (`24 s` Bowl 1):** Clears leftover trash, displays top `"BONE REGENT"` HP bar, summons packs of 1-shot **Skull-Tops**, executes telegraphed charges, rewards `+1,200 RPM` on Spark-Parry, and opens the `"BOSS SLAIN - FORGE & DESCEND"` Draft on death.
6. **Boss 2 — Furnace Goliath (`24 s` Bowl 2):** Spins an outer **Saw Ring** that blocks unparried slams until **Spark-Parried (`"RING BROKEN!"`)** or **Overheated** after a Crucible Charge, exposing Goliath's core to full contraption shred before advancing to Bowl 3.
7. **Boss 3 — Gemini Idols & Gauntlet Clear (`24 s` Bowl 3):** Spawns twin Idols linked by a live **Lightning Tether** that can be **Spark-Parry severed (`"TETHER SEVERED!"`)**; slaying one triggers **Soul Unbound** on its twin, and slaying both opens **`"GAUNTLET CLEARED!"`** with `< 50 ms` `SPIN AGAIN` restart.
