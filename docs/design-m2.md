# DEADSPIN — M2 Design Specification ("The Build Factory")

**Target:** Godot 4.7 (GDScript, GL Compatibility), `720×1280` portrait, mobile browser first + desktop mouse.  
**Baseline:** Builds directly on `docs/design.md` (M1 + T09 tuning). **All M1 one-finger controls, gesture dead zones, parry windows, and 4-substep deterministic 2D circle physics remain unchanged.**

---

## 1. Scope

M2 turns the spinning war-top into a **visible, lopsided contraption factory**—the core viral hook where any viewer watching a 3-second muted clip can read what your absurd machine does just from the hardware bolted around its rim:

1. **All 6 Rim Sockets Usable (`Sockets 0..5` every `60°`):** Replaces M1's fixed `3`-socket subset (`0, 2, 4`) with all `6` sockets on `player_core.png`.
2. **12 Rim Weapons (`3` M1 + `9` New):** Spanning 4 compact deterministic archetypes—contact blades/shields, timed emitters, bowl-bouncing/explosive projectiles, and launch/parry thrusters.
3. **Duplicate Fusion (`Tier I → Tier II`):** Picking a second copy of any owned Tier I weapon fuses it **in-place** into a `1.28×` oversized, gold-collared **Tier II** weapon (`1.65×` damage, `0.80×` cooldown, upgraded secondary effect) without consuming a new socket, then retires that weapon from future drafts.
4. **6 Named Alloy Synergies (`6 × 2` Disjoint Pairs):** Bolting two partner weapons into **adjacent sockets** (`(s ± 1) mod 6`) bridges them with a glowing rim conduit and unlocks a signature combo mechanic (`1.50×` potency when both partners are Tier II).
5. **5 Mid-Run Forge Drafts (`15 s, 30 s, 45 s, 60 s, 75 s`):** Together with the `0.0 s` random starter in `Socket 0`, a `90 s` run grants **6 total weapon picks**—enough to fill all `6` sockets or forge multi-synergy Tier II rigs, with **1-tap default or 2-tap custom socket placement**, **`REFORGE (-300 RPM)`**, and **Lopsided Whip vs. Balanced Gyro** mass physics.
6. **Skill-Separating Wave Scaling:** Escalates Wave 2–3 enemy toughness, Saw-Top clash punishment, and passive drain to match 6-socket firepower so blind nearest-target mashing no longer clears every seed.

---

## 2. Weapons

Every weapon scales off the global **Weapon Base Damage** formula:

`W_base = (16.0 + 0.007 * rpm) * (1.0 + 0.35 * eccentricity)`

All weapon RPM gains (kill rewards, `Bone Scythe` harvest bonus, `Mirror Buckler` block gain, and `Reaper's Censer` soul burst) follow the **T09 Active Window Rule**: **`100%` reward** while `weapon_reward_time > 0` (`0.75 s` after a successful Rip-Launch, or on `Keelhaul` hooked executes) and **`20%` (`0.20×`)** otherwise. Body-slam and Spark-Parry kills always grant `100%` RPM, and **every kill from any source refunds `launch_cooldown` to `0.0 s`**.

| ID | Weapon Name | Origin | Mass | Role & Archetype | Tier I Numbers (`× W_base`, Offsets, Cooldowns, Effects) | Visual Silhouette (`128×128`, Clamp `(64, 108)`) |
|---:|---|---|---:|---|---|---|
| `0` | **Bone Scythe** | M1 | `1.0` | **Harvester Blade** *(Contact)* | `1.00×` dmg; `r = 24 px` at `68 px` offset; `0.18 s` hit CD/enemy; `240 px/s` knockback; **`+120 RPM`** kill bonus (`+200` Tier II). | Curved pale-ivory reaper blade sweeping clockwise. |
| `1` | **Magma Cleaver** | M1 | `2.0` | **Heavy Slam** *(Contact)* | `1.85×` dmg; `r = 26 px` at `64 px` offset; `0.25 s` hit CD/enemy; **`440 px/s`** knockback (`560 px/s` Tier II). | Squared black-iron butcher cleaver glowing with lava cracks. |
| `2` | **Tesla Coil** | M1 | `1.0` | **Auto-Zap & Slow** *(Emitter)* | `0.85×` dmg; tip at `66 px`; zaps nearest foe `<= 190 px` every `clamp(0.65 - rpm / 30000.0, 0.22, 0.65) s`; `0.20 s` `40%` slow (`2` targets & `0.30 s` slow at Tier II). | Copper-wound arcane rod crowned with a cyan-white orb. |
| `3` | **Iron Anchor** | M2 | `2.2` | **Momentum Flail** *(Contact)* | `(1.45 + 0.75 * clamp(\|V_player\| / 700.0, 0.0, 1.0))×` dmg; `r = 26 px` at **`82 px`** offset (`90 px` Tier II); `0.34 s` hit CD; **`540 px/s`** knockback (`660 px/s` Tier II). | Twin-fluke blackened iron ship anchor on a short heavy chain-shank. |
| `4` | **Grapple Hook** | M2 | `1.5` | **Catcher Claw** *(Contact)* | `0.95×` dmg; `r = 24 px` at **`80 px`** offset; `0.32 s` hit CD; **pulls enemy inward** toward player center (`V_e = dir_to_player * 320 px/s`; `420 px/s` + `0.25 s` `40%` slow at Tier II) to feed full-RPM body kills. | Three-pronged barbed steel-and-brass harpoon claw. |
| `5` | **Mirror Buckler** | M2 | `1.5` | **Rim Shield** *(Contact)* | `0.90×` dmg; wide `r = 30 px` at tight **`54 px`** offset; `0.30 s` hit CD; `480 px/s` deflect kick; each rim hit grants **`+90 RPM`** (`+160` Tier II, subject to active window) and cuts `parry_cooldown` by **`-0.15 s`** (`-0.25 s` Tier II). | Curved polished gold-and-cyan runic mirror targe hugging the rim. |
| `6` | **Frost Obelisk** | M2 | `1.0` | **Cryo Pulse AoE** *(Emitter)* | `0.95×` dmg; tip at `64 px`; every `clamp(0.85 - rpm / 28000.0, 0.32, 0.85) s` (fires only when `>= 1` foe in range), bursts `r = 95 px` around tip and inflicts **`55%` Cryo Slow (`×0.45` speed) for `0.65 s`** (`65%` slow for `0.95 s` at Tier II). | Jagged faceted ice-cyan crystal spire clamped in dark bronze. |
| `7` | **Plague Censer** | M2 | `1.0` | **Acid DoT & Hex** *(Contact)* | `0.55×` hit dmg; `r = 32 px` at `68 px` offset; `0.28 s` hit CD; `180 px/s` knockback; inflicts **Corrosion** for `2.5 s`: **`1.20× W_base/s`** DoT (`1.85×` Tier II) and **`+20%` damage vulnerability** (`+30%` Tier II) from all sources. | Perforated bronze skull-censer swinging green toxic incense fumes. |
| `8` | **Inferno Nozzle** | M2 | `1.5` | **Flame Jet** *(Emitter)* | `0.52×` dmg per tick; fires every `0.16 s` along socket ray across `2` overlap circles (`68 px` & `112 px` offsets, `r = 26 px`, max 1 hit/enemy/pulse; `3` circles `68, 108, 144 px` at Tier II) with `90 px/s` outward push. | Blackened-brass dragon-snout flamethrower spout with glowing pilot vent. |
| `9` | **Saw Chakram** | M2 | `1.0` | **Ricochet Slinger** *(Launcher)* | `1.10×` dmg; tip at `64 px`; every `clamp(0.95 - rpm / 25000.0, 0.35, 0.95) s`, flings a disc along `(tangent * 0.85 + radial * 0.52).normalized()` at `540 px/s` (`r = 18 px`, `ttl = 1.10 s`, **`1` wall bounce** `e = 0.90`, pierces **`2` foes**; `2` bounces & `4` pierce at Tier II). | Slotted brass launch rail cradling a serrated steel ring-blade. |
| `10` | **Hellfire Mortar** | M2 | `2.0` | **Siege AoE Cannon** *(Launcher)* | `2.10×` AoE dmg; tip at `68 px`; every `clamp(1.25 - rpm / 25000.0, 0.48, 1.25) s`, fires a shell radially at `420 px/s` (`r = 16 px`, `ttl = 0.75 s`); detonates on first enemy or inner wall in an **`r = 72 px` blast** (`92 px` Tier II) with `380 px/s` radial knockback. | Stubby iron-banded siege bombard barrel with lit ember fuse. |
| `11` | **Dynamo Thruster** | M2 | `1.5` | **Skill Afterburner** *(Contact + Trigger)* | `0.70×` bump dmg (`r = 24 px` at `60 px`, `0.24 s` CD, `200 px/s` kick). Passive **`+18%` Launch Speed** (`+28%` Tier II); **on Rip-Launch**, blasts `r = 76 px` at `pos - launch_dir * 44 px` for `1.60×` dmg; **on Parry Success**, grants **`+250 bonus RPM`** (`+450` Tier II, always `100%`). | Twin-vented brass arcane jet turbine glowing with cyan plasma exhaust. |

*(Knockback vectors on contact weapons other than `Grapple Hook` push outward along `normal_between(player, enemy) * kick * (1.0 + 0.25 * eccentricity)`.)*

---

## 3. Fusion

Duplicate fusion turns duplicate draft rolls into an instant visual and mechanical power spike without requiring separate per-weapon art files:

- **Trigger:** If the player currently owns weapon `kind` at **Tier I** in socket `s_existing` and selects `kind` in a Draft, the new copy **automatically fuses in-place** into `s_existing` (`socket_tier[s_existing] = 2`), resetting `socket_cd[s_existing] = 0.0`.
- **Socket Preservation & Pool Retirement:** In-place fusion leaves all other empty sockets open and keeps `s_existing`'s exact rim position (preserving any active adjacent Alloy Synergies). Once `kind` reaches **Tier II (Max Tier)**, `kind` is **excluded from all subsequent Draft hands** for the rest of that run, guaranteeing at most one socket holds any given weapon `kind`.
- **Universal Tier II Multipliers (applied on top of Tier I stats & bespoke upgrades in §2):**
  - **Damage:** `× 1.65` (`WEAPON_TIER2_DMG`) — applies to direct hits, AoE blasts, and DoT DPS (`Plague Censer` uses its explicit `1.85×` Tier II DoT scalar).
  - **Attack / Emit Cadence:** `× 0.80` cooldown / fire period (`WEAPON_TIER2_CD`, `25%` faster rate; does not alter `0.75 s` player Launch CD).
  - **Hitbox / Blast / Zap Range:** `× 1.15` radius and range (`WEAPON_TIER2_RANGE`; `Hellfire Mortar` blast uses explicit `92 px`).
  - **Rim Mass:** `× 1.50` (`WEAPON_TIER2_MASS`), amplifying counterweight or lopsided whip!
- **Visual Read on Rim (`art.gd`):** Tier II weapons render at **`1.28×` scale** (`0.79×` sprite scale vs `0.62×` Tier I), mount a `vfx_fusion_collar.png` gilded overdrive bracket beneath their clamp (`z = 4`), carry a warm gold highlight (`Color(1.12, 1.06, 0.92)`), and fire a `1.5×` golden `vfx_spark_burst` on resume.

---

## 4. Synergies

The 12 weapons form **6 disjoint Alloy Synergy pairs** (`1` iconic partner per weapon). An Alloy Synergy activates whenever its two partner weapons occupy **adjacent rim sockets** (`s` and `(s + 1) mod 6`, so `Socket 5` wraps to `Socket 0`):

- **Masterwork Scaling:** If **both** adjacent partner weapons are fused to **Tier II**, that Alloy Synergy upgrades to **Masterwork (`1.50×` synergy bonus multiplier `S_mult`)**; otherwise `S_mult = 1.00`.
- **Visual Read on Rim:** Active adjacent pairs connect their socket mounts with `vfx_synergy_arc.png` (`z = 4`, tinted to the synergy's signature hex) and display a brief `"ALLOY: <NAME>!"` popup when forged.

| # | Alloy Synergy Name | Adjacent Weapon Pair | Color Hex | Exact Deterministic Effect (`S_mult = 1.0` base, `1.5` if both Tier II) |
|---:|---|---|---|---|
| `1` | **Reaper's Censer** | `Bone Scythe` (`0`) + `Plague Censer` (`7`) | `#4AF576` *(Toxic Jade)* | Whenever a **Corroded** enemy dies from any source, it erupts in an **`r = 85 px` Plague Nova** dealing `1.40 * S_mult * W_base` damage, spreading `2.5 s` Corrosion (`1.20× W_base/s`, `+20%` vuln; non-recursive within the same frame), and granting **`+100 * S_mult` RPM** (scaled by active window). |
| `2` | **Volcanic Barrage** | `Magma Cleaver` (`1`) + `Hellfire Mortar` (`10`) | `#FF5722` *(Molten Slag)* | Every `Magma Cleaver` hit shaves **`-0.30 s`** off `Hellfire Mortar`'s active cooldown, and `Hellfire Mortar` fires a **Twin-Shell Volley** (`2` shells per shot at `±14°` / `±0.24 rad` around the socket ray; `1.0 + 0.25 * (S_mult - 1.0)` blast dmg). |
| `3` | **Superconductor** | `Tesla Coil` (`2`) + `Frost Obelisk` (`6`) | `#7CF6FF` *(Cryo-Volt)* | `Tesla Coil` range increases to `210 px`, deals **`1.35 * S_mult×`** zap damage, and chains simultaneously to **up to `3` additional Slowed enemies** in range (`4` total). Hitting an already-Slowed enemy with either weapon deals **`+0.80 * S_mult * W_base`** shatter burst and refreshes `0.65 s` `55%` slow. |
| `4` | **Keelhaul** | `Iron Anchor` (`3`) + `Grapple Hook` (`4`) | `#E8B243` *(Dread Gold)* | `Grapple Hook` reach extends by **`+12 px`** (`92 px`) and marks pulled enemies **`Hooked` (`1.5 s`)**. `Iron Anchor` hits against `Hooked` foes deal **`2.0 * S_mult×` total damage** and **guarantee `100%` full Kill RPM** even outside the `0.75 s` launch window. |
| `5` | **Solar Aegis** | `Mirror Buckler` (`5`) + `Dynamo Thruster` (`11`) | `#FFE082` *(Solar Gold)* | Every **Spark-Parry Success** AND every **`Mirror Buckler` rim hit** triggers an **`r = 145 px` Solar Shockwave** around the player (`1.80 * S_mult * W_base` damage + `460 px/s` radial knockback) and **instantly resets `launch_cooldown = 0.0 s`**. |
| `6` | **Blazing Cyclone** | `Inferno Nozzle` (`8`) + `Saw Chakram` (`9`) | `#FF9E1B` *(Firestorm)* | `Saw Chakram` fire period multiplies by **`0.70×`** (`43%` faster) and fires **Ignited Chakrams** (`1.35 * S_mult×` hit damage, **`+1` extra wall bounce**, inflicts **`1.00 * S_mult * W_base/s` Burn for `2.0 s`**). `Inferno Nozzle` deals **`+(40 * S_mult)%`** damage to Burning foes. |

---

## 5. Draft

### Cadence & Wave Continuity
To let players assemble a visible 4–6 socket contraption with fusions and synergies inside a fast **`90.0 s`** (`5,400`-tick) run:

- **`0.0 s` (`Tick 0`, Wave 1 Start):** Instant drop-in (no menu). Player spawns at `(360, 600)` with `3,500 RPM`, **`1` seeded-random Tier I weapon in `Socket 0` (`0°`)**, and `3` initial Clay Demon-Pots at `r = 220 px`.
- **5 Modal Forge Drafts (`15.0 s, 30.0 s, 45.0 s, 60.0 s, 75.0 s` — Ticks `900, 1800, 2700, 3600, 4500`):**
  - Simulation and passive drain pause during `Phase.DRAFT`.
  - **Mid-wave drafts (`15 s, 45 s, 75 s`):** Picking a card resumes the **current** wave without resetting spawn timers.
  - **Wave-boundary drafts (`30 s, 60 s`):** Picking a card advances `wave` (`0 → 1` at `30 s`, `1 → 2` at `60 s`) and schedules the new wave's spawn intervals (surviving enemies carry over).
  - **Total Picks:** `1` starter + `5` drafts = **`6` total weapons**, guaranteeing an empty socket is always available whenever a non-duplicate weapon is chosen (zero sell/discard UI needed).
  - **Draft Bolt Bonus:** Every draft pick grants **`+250 RPM`** and `0.35 s` player contact grace (`DRAFT_GRACE`).

### Offer Generation, Socket Placement & Reforge (`720×1280` Modal)
1. **3-Card Offer Hand:** Sample `3` **distinct** weapons without replacement from all `0..11` weapons whose current equipped tier is `< 2` (Tier II maxed weapons are excluded).
2. **6-Socket Blueprint Ring (`y = 118..398`, centered at `(360, 258)`, `r = 96 px`):**
   - Displays `player_core` surrounded by `6` circular `64×64 px` socket targets at `s * 60°`.
   - **Default `target_socket`:** Automatically selects the lowest-index empty socket (`0 → 1 → 2 → 3 → 4 → 5`).
   - **Custom Placement (Optional Tap):** Tapping any empty socket on the Blueprint Ring moves `target_socket` to that socket (`0` cost) and live-updates card Synergy / Gyro previews. **1-tap fast play** (tapping a weapon card directly) immediately bolts into `target_socket` (or fuses in-place if the card is an owned Tier I duplicate).
3. **Card Badges (`208×320 px` at `x = 28, 256, 484`, `y = 430`):** Each card displays weapon icon, name, 2-line stat, mass badge, `"Alloy: + <Partner>"` footer, and a highlighted header pill if picking it triggers **`"★ FUSE → TIER II"`** or **`"⚡ <SYNERGY NAME>"`** at `target_socket`.
4. **`REFORGE (-300 RPM)` Button (`340×68 px` at `(360, 834)`):** Usable **once per Draft** (`not draft_rerolled`) while `rpm > 600.0`. Deducts **`-300 RPM`** immediately and rolls a fresh 3-card hand (re-sampling up to `8` times so the hand changes whenever `> 3` eligible weapons exist).

### Lopsided Wobble vs. Balanced Gyro
Let each socket `s` contribute mass `m_s = WEAPON_MASS[w] * (1.5 if tier == 2 else 1.0)` (`0.0` if empty), forming the local rim imbalance vector:

`B_local = sum_{s=0..5} m_s * Vector2.from_angle(s * PI / 3.0)`

- **Single-Weapon Baseline:** `eccentricity = clamp((B_local.length() - 1.5) / 3.5, 0.0, 1.0)` (so `0` weapons or `1` Light/Medium starter weapon has `0.0` penalty, preserving crisp M1 Wave 1 feel).
- **Balanced Gyro (`filled_sockets >= 2` AND `B_local.length() <= 0.50`):** Symmetrical counterweighting across opposite sockets grants **`-15%` passive RPM drain** (`× 0.85`, shown as cyan `"BALANCED GYRO"` on the Blueprint Ring).
- **Lopsided Whip (`eccentricity > 0.0`):** Stacking heavy/synergized weapons on one side pulls the spinning top off-axis along `heavy_dir = B_local.rotated(angle).normalized()`:
  - **Precession Shudder:** `velocity += heavy_dir * (110.0 * eccentricity) * sub_dt`, plus `-heavy_dir * (7.0 * eccentricity)` visual sprite offset in `art.gd` so heavy weapons visibly whip around a wider arc!
  - **Risk / Reward:** Grants up to **`+35%` weapon damage** (`W_base`), **`+25%` weapon knockback**, and costs up to **`+25%` extra passive RPM drain** (`× (1.0 + 0.25 * eccentricity)`).

---

## 6. Tuning

Keep all gameplay and layout constants in `game/scripts/tuning.gd`. Unlisted M1 constants (gesture pixels, `0.28 s` parry window + `0.06 s` grace, `+900 / -200` parry RPM, launch base `420–980 px/s`, core slam & parry damage formulas, friction, restitution) remain identical to `docs/design.md`.

| Group | Parameter | Exact M2 Value | Formula / Rule |
|---|---|---|---|
| **Run & Draft** | Run / Wave / Draft Ticks | `90 s` (`3 × 30 s` waves) | Draft pauses at `15, 30, 45, 60, 75 s` (`900, 1800, 2700, 3600, 4500` ticks); wave advances at `1800` & `3600` |
| **Draft** | Bolt Bonus / Grace | `+250 RPM` / `0.35 s` | Granted on every Draft card pick (`5 × 250 = +1,250 RPM` over full run) |
| **Draft** | Reforge Cost / Floor | `-300 RPM` / `> 600 RPM` | Max `1` Reforge per Draft; disabled if `rpm <= 600` or already used |
| **Drain** | Wave 1 / 2 / 3 Base Drain | `-145` / `-240` / `-380` RPM/s | Multiplied by `0.85` if `Balanced Gyro`, else `1.0 + 0.25 * eccentricity` |
| **Drain** | Overdrive Extra Bleed | `-160` RPM/s | Added to base drain before Gyro/Eccentricity multiplier while `rpm > 10,000` |
| **Gyro / Wobble** | Imbalance Formula | `clamp((\|B_local\| - 1.5) / 3.5, 0, 1)` | `Balanced Gyro` when `filled >= 2` and `\|B_local\| <= 0.50`; wobble accel `110 px/s²`, visual offset `7 px` |
| **Rewards** | Kill Pot / Saw-Top | `+300` / `+640` RPM | Full on body/parry kills; `100%` within `0.75 s` of Rip-Launch (`ACTIVE_WEAPON_REWARD_WINDOW`) and `20%` (`0.20×`) outside |
| **Clashes** | Unparried Hit: Pot / Saw | `-250` / `-800` RPM | `0 RPM` lost on Shatter-Through kills; `0.38 s` player `contact_iframe` |
| **Weapons** | Base Damage (`W_base`) | `(16 + 0.007 * rpm) * (1 + 0.35 * ecc)` | Multiplied by `WEAPON_MULT[kind]` and `1.65×` at Tier II |
| **Fusion** | Tier II Multipliers | `1.65×` dmg, `0.80×` CD, `1.15×` range, `1.50×` mass | Visual world scale `0.79×` (`1.28 × 0.62`); max 1 copy per weapon `kind` |
| **Synergies** | Masterwork Mult (`S_mult`) | `1.00×` (`1.50×` if both Tier II) | Checked across all `6` adjacent socket edges `(s, (s + 1) % 6)` |
| **Enemy 1** | **Clay Demon-Pot** (`W1/W2/W3`) | `50` / `75` / `100` HP | `r = 28 px`, accel `260 px/s²`, max `135 px/s`; Wave 1 `50 HP` preserves M1 1-shot opening launch |
| **Enemy 2** | **Crimson Saw-Top** (`W1/W2/W3`) | `240` / `350` / `500` HP | `r = 42 px`, accel `520 px/s²`, max `250 px/s`; `2.8 s` lunge cycle (`0.30 s` telegraph -> `560 px/s`) |
| **Spawns** | Caps & Ring | Max `16` (`<= 5` Saws) | Ring `min(256, 296 - r_enemy)`, `>= 140 px` from player, `0.25 s` spawn grace |
| **Spawns** | Pot / Saw Intervals (`W1, W2, W3`) | Pots `1.6, 1.75, 1.30 s`; Saws `8.0, 4.3, 2.75 s` | Wave 1 spawns `×2` Pots every 3rd event (first Saw at `10.0 s`); Waves 2–3 spawn `×2` Pots every event |

---

## 7. Balance targets

`game/tests/balance_sim.gd` and `game/tests/run_tests.gd` must evaluate **three deterministic bot policies** across **`12` fixed seeds (`SEEDS = [1..12]`)** without touching the renderer:

1. **`idle` Bot (Zero Combat Input):** Never launches or taps; picks `card 0` into `default_socket`.
   - **Full-Run Target:** **`0 / 12` wins (`0%`)** and **`0 / 12` Overdrive** (`peak < 10,000 RPM` on every seed).
   - **Staged Post-Draft Idle Target:** Entering Wave 2 (`tick 1800`, after 2 drafts) or Wave 3 (`tick 3600`, after 4 drafts) at `3,500 RPM` with no subsequent combat input topples in **`>= 9 / 12` seeds (`>= 75%`)** and **never reaches Overdrive (`0 / 12`)**.
2. **`simple` Bot (M1 Naive Masher Baseline):** Picks `card 0` into `default_socket` (no Reforge, ignores fusion/synergy/socket choice), launches at `1.0` strength straight toward the nearest non-spawning enemy whenever `launch_cd <= 0` (even into healthy Saw-Tops), and taps only when a Saw-Top within `185 px` is already lunging at `>= 350 px/s`.
   - **Skill-Ceiling Target (Fixes T09 `100%` Win Issue):** **`simple_wins <= 8` out of `12` (`< 75%` win rate; expected `2..7` wins)**—blind nearest-enemy mashing **must fail on at least `4 / 12` seeds**.
3. **`skilled` Bot (Target-Selective Combat + Build Factory Drafting):**
   - **Draft Policy:** Prioritizes (`a`) Duplicate Fusion (`Tier II`), (`b`) placing an Alloy Partner into an empty socket adjacent to an owned weapon, and (`c`) counterweighting `B_local`; uses `REFORGE` when `rpm > 4,500` if neither Fusion nor Synergy is offered.
   - **Combat Policy:** Launches toward one-shot killable enemies (`hp <= estimated BodyDamage`) along paths that avoid colliding with healthy Saw-Tops, grazes healthy Saw-Tops tangentially instead of slamming head-on, and parries both Saw lunges and imminent non-lethal Saw clashes when `parry_cd <= 0`.
   - **Mastery Target:** Clears **`>= 9 / 12` seeds (`>= 75%` win rate; expected `10..12` wins)**, beats `simple` by **`skilled_wins >= simple_wins + 3`**, reaches Overdrive (`>= 10,000 RPM`) in **`>= 6 / 12` seeds**, and across the `12` seeds achieves **`>= 1` Tier II Fusion in `>= 8` runs** and **`>= 1` Alloy Synergy in `>= 8` runs**.

---

## 8. Out of M2

- Boss encounters (*Bone Regent*, *Furnace Goliath*, *Gemini Idols*) and extra arena bowls / floor hazards (M3)
- Selling, unbolting, or dragging already-bolted weapons between sockets mid-run
- Tier III+ fusions or 3-weapon synergies
- Daily seeds, `?seed=` URL routing, and downloadable share-card PNG generation (M4)
- Persistent meta-progression, coins, unlockable cores, and audio/SFX (M4–M5)

---

## 9. Acceptance

1. **Preserved M1 Opening & Controls:** Game boots straight into Wave 1 (`1:30`) with `1` random rim weapon in `Socket 0`; pull-launch, `< 28 px` cancel, opening Clay Pot 1-shot shatter + cooldown refund, and tap-parry + `0.06 s` grace behave identically to M1.
2. **6-Socket Visual Contraption:** Across `15 s, 30 s, 45 s, 60 s, 75 s` drafts, bolting distinct weapons visibly populates all `6` `60°` rim sockets, and all `12` weapons render with crisp AI sprites (`zero` code-drawn world shapes) and distinct behaviors.
3. **Blueprint Socket Choice & Reforge:** Tapping an empty socket on the Draft Blueprint Ring retargets placement and live-updates card Synergy/Gyro badges; tapping **`REFORGE (-300 RPM)`** spends `300 RPM` once per draft for `3` new cards.
4. **Visible Duplicate Fusion:** Picking an owned Tier I weapon fuses it in-place to **Tier II** (`1.28×` larger sprite + golden `vfx_fusion_collar` + stronger stats), leaves empty sockets open, and never offers a 3rd copy.
5. **Visible Alloy Synergies:** Placing any of the `6` Alloy pairs into adjacent sockets (`0–1` through `5–0`, including `5↔0` wrap) draws a colored `vfx_synergy_arc` bridge on the rim and triggers its named combo effect in combat.
6. **Lopsided Wobble vs. Balanced Gyro:** Stacking heavy weapons on one side visibly wobbles the spinning top and boosts weapon hit power at higher drain, while symmetrical counterweights activate `"BALANCED GYRO (-15% DRAIN)"`.
7. **End Screen & `< 50 ms` Restart:** End screen displays all `6` rim socket slots (showing Tier II & build layout) and **`SPIN AGAIN`** resets cleanly in one tap.
