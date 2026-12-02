# DEADSPIN — M8 Design Specification ("Tutorial Training Bowl")

**Target:** Godot 4.7 (GDScript, GL Compatibility), `720×1280` portrait, mobile browser first + desktop mouse.  
**Baseline:** Builds on `docs/design.md` (M1), `docs/design-m2.md` (M2), `docs/design-m3.md` (M3), `docs/design-m5.md` (M5), `docs/design-m7.md` (M7), and `game/scripts/tuning.gd`. **All M1 one-finger gestures, `4`-substep `60 Hz` circle math, existing AI-generated world sprites, and M7 HUD clarity rules remain intact.**

---

## Owner feedback

After playing the M7 build, the owner reported two remaining blockers to surviving and understanding the core combat loop:

> "The game went smooth now ... but I still couldn't survive the first boss."

> "I have no idea what parry is about in the game, and when exactly I am supposed to hit it. I just tend to keep launching myself around, I know that used up the bottom left bar but I am not sure if I am doing the right thing or not. Overall, I think we need some kind of tutorial mode."

M8 addresses both problems together:
1. **Interactive `60–90 s` Tutorial Training Bowl (this spec, implemented in T41):** Teaches smashing for `+RPM` life, instant `LAUNCH` bar kill reloads, slow-motion `"TAP NOW"` Spark-Parry timing (`PARRY` cooldown bar + `-200 RPM` whiff cost), 1-pick Rim Weapon drafting (Fusion + Synergy), and Bone Regent counterplay (`"SKULLS ARE FUEL"` + guided Boss Charge parry) across **5 mandatory, completion-gated steps** ending on **`"YOU'RE READY"`** before dropping into a real run.
2. **First-Boss Survival Tuning (measured in T40, applied in T41):** Measures novice, average, and skilled Bowl 1 bots across `>= 30` seeds and tunes Bowl 1 / Bone Regent so an average player clears the first boss `70–85%` of the time (`25–40%` for a no-parry novice).

---

## Flow

### End-to-End Sequence (`60–90 s` Human Playtime)

```
Fresh Launch (tutorial_done == false)
  └─► Step 1: Smash (1 stationary Pot -> +350 RPM into SPIN = LIFE bar)
        └─► Step 2: Chain (2 stationary Pots -> LAUNCH bar snaps back to full: "KILLS RELOAD YOUR LAUNCH")
              └─► Step 3: Parry (1 Saw-Top red flash + ~30% slow-mo lunge + "TAP NOW" cue; retry until parried)
                    └─► Step 4: Build (1 weapon Draft pick + 1 line Fusion + 1 line Synergy)
                          └─► Step 5: Mini-Boss (weak Bone Regent: "SKULLS ARE FUEL" summon + 1 guided Boss Parry + kill)
                                └─► Finale: "YOU'RE READY" banner (1.40 s) ──► Real Run: BOWL 1/3 (0:24)
```

- **Strict Step Gating:** Every step `1..5` **must be completed by player action** to advance. Steps never auto-advance or expire on a timer.
- **Training Bowl Sandbox Rules (`sim.tutorial_mode == true`):**
  - **Arena & Zero Hazards:** Uses *Sunken Ossuary* (`arena_bowl.png`, `C_bowl = (360, 600)`, `R_bowl = 296 px`) with **`0` floor hazards** (`sim.hazards` empty) so pillars, oil slicks, and hazard popups never obstruct tutorial shots or banners.
  - **Core & Unarmed Opening (`Steps 1–3`):** Runs on `Core.BRASS` baseline (`3,500` Start RPM, `1.00×` modifiers) so HUD numbers always match tutorial copy, and starts **unarmed (`weapons` all `NO_WEAPON`)** through Steps 1–3 so auto-firing weapons cannot kill tutorial targets before the player acts. The player bolts on their first Rim Weapon in **Step 4** and uses it against the **Step 5** Mini-Boss.
  - **Spin Floor (Zero Tutorial Topple):** Passive spin drain runs at a gentle **`-40.0 RPM/s`** (`T.TUTORIAL_DRAIN`, paused during Draft, hit-stop, active `0.30×` `"TAP NOW"` slow-motion, and `"YOU'RE READY"`), and `sim.rpm` clamps to **`[2000.0, 15000.0]` (`T.TUTORIAL_MIN_RPM = 2000.0`)**. Spin visibly ticks down and refills on every reward, but the player **cannot topple** inside the tutorial.
  - **Existing Sprites & M7 Chrome Only:** Reuses `arena_bowl.png`, `player_core.png`, `enemy_clay_pot.png`, `enemy_saw_top.png`, `enemy_boss_regent.png`, `enemy_skull_top.png`, existing weapon/VFX sprites, and `hint_launch.png` / `hint_parry.png` / `hint_socket.png`. All tutorial banners, highlights, and `"TAP NOW"` cues are pure-ASCII UI chrome (`Control` / `Panel` / `StyleBoxFlat` / `Label` in `hud.gd`; `zero` new PNGs and `zero` code-drawn world art).

### Shared Tutorial HUD Layout (`720×1280` Virtual Coordinates)

All non-button tutorial chrome uses `MOUSE_FILTER_IGNORE` so touches pass straight through to arena gestures:

| Element | Virtual Rect / Position | Styling & Behavior |
|---|---|---|
| **Step Counter** (`wave_label`) | `Rect2(28, 28, 210, 42)` | `26 px` White: `TUTORIAL 1/5` .. `TUTORIAL 5/5` (hidden during Step 4 Draft). |
| **Mode / Boss Header** | `Rect2(220, 28, 280, 36)` | Steps 1–3: `22 px` `#C3BACB` `TRAINING BOWL` (replaces `BOSS IN 0:24` so there is no countdown pressure). Step 5: M3 `BONE REGENT` label (`Rect2(190, 20, 340, 28)`) + crimson/gold Boss HP bar (`Rect2(200, 52, 320, 16)`). |
| **`SKIP TUTORIAL` Button** | `Rect2(536, 22, 156, 48)` | `20 px` pure ASCII `SKIP TUTORIAL` (`#23212F` fill, `#2CE8F5` `2 px` border). Hidden on the forced first launch (`not tutorial_seen`); visible on subsequent/replay sessions (`score_label` hidden in tutorial). |
| **Primary Headline** (`goal_panel`) | `Rect2(28, 96, 664, 50)` | Exact M7 `GOAL_RECT`: `32–34 px` centered White text (Gold `#FFE082` during `"TAP NOW"` and `"YOU'RE READY"`) on `#15111EEB` rounded backing (`r = 12`). |
| **Instruction Banner** (`guide_hint`) | `Rect2(44, 154, 632, 64)` | M7 banner style (`#181521D8` fill, `#2CE8F5` `2 px` border, `48×48` hint icon at `(34, 32)`, `19–20 px` `#FFE082` pure-ASCII wrapped copy). Bottom at `y = 218`, `30 px` clear of outer bowl rim (`y = 248`). |
| **In-Arena `"TAP NOW!"` Pill** | Centered `76 px` below player (clamped `y = 268..912`) | Shown only during active `0.30×` slow-motion parry cue in Steps 3 & 5: `200×48 px` `#181521F0` pill, `#FFE082` `3 px` border, `28 px` Gold `TAP NOW!`. |
| **Bottom-Bar Note Pill** | `Rect2(60, 996, 600, 38)` | Shown in Step 3 (`y = 996..1034`, below bowl `y = 952` and above `RPM_LABEL` `y = 1044`; `OVERDRIVE_LABEL` suppressed while visible). |
| **Bar Highlight Frame** | `LAUNCH`: `Rect2(88, 1170, 246, 68)`<br>`PARRY`: `Rect2(386, 1170, 246, 68)` | `2 px` rounded outline (`#FFE082` Gold on `LAUNCH` in Step 2; `#2CE8F5` Cyan / `#FFE082` Gold on `PARRY` in Step 3 & `"TAP NOW"`). |

### First 8 CI Storyboard Screenshots (`tools/playtest.mjs` -> T42 Input)

When CI runs `tools/playtest.mjs` against a fresh browser profile, the tutorial auto-starts and the **first 8 saved screenshots (`01`..`08`)** must capture the complete tutorial arc in order before continuing into the real run:

| Shot # | Slug | Exact Moment Captured |
|---:|---|---|
| `01` | `01-tut-step1-smash.png` | **Step 1 held pull-aim:** `TUTORIAL 1/5`, `TRAINING BOWL`, `SMASH ENEMIES TO KEEP SPINNING`, `YOU` ring, aim chevrons pointing into the single bracketed north Pot, and `SPIN = LIFE`. |
| `02` | `02-tut-step2-chain.png` | **Step 2 after 1st Chain Pot kill:** `TUTORIAL 2/5`, `KILLS RELOAD YOUR LAUNCH`, `LAUNCH BAR = RELOAD TIMER  |  KILLS REFILL IT INSTANTLY`, gold-highlighted `LAUNCH READY!` full cyan bar, `+350 RPM` flight, and 2nd Pot bracketed. |
| `03` | `03-tut-step3-parry-cue.png` | **Step 3 slow-motion lunge (`0.30×`):** `TUTORIAL 3/5`, red-flashing lunging Saw-Top, `TAP NOW TO PARRY!` + `TAP NOW!` pill, `TAP RIGHT AS AN ENEMY FLASHES RED & LUNGES (+900 SPIN & DMG)`, and `PARRY BAR = COOLDOWN  |  MISTIMED TAP COSTS -200 RPM`. |
| `04` | `04-tut-step3-parry-hit.png` | **Step 3 parry landed:** Expanding cyan `vfx_parry_ring`, damage popup on knocked-back Saw-Top, `PARRY! +900` world callout, and boosted `SPIN = LIFE` bar. |
| `05` | `05-tut-step4-build.png` | **Step 4 Build modal:** `STEP 4/5 - BOLT A RIM WEAPON`, 6-socket Blueprint Ring, 3 weapon cards, and the 2-line Fusion + Synergy banner below the cards. |
| `06` | `06-tut-step5-skulls.png` | **Step 5 Mini-Boss summon:** `TUTORIAL 5/5`, `BONE REGENT` HP bar, `SKULLS ARE FUEL - DEFEAT THE BOSS`, summoned Skull-Tops (one bracketed), and `SKULLS ARE FUEL! EASY 1-HIT KILLS THAT REFUEL SPIN (+240)`. |
| `07` | `07-tut-step5-boss-parry.png` | **Step 5 guided Boss Charge parry:** Either the `0.30×` `TAP NOW!` Sovereign Charge cue or the `BOSS PARRY! +1200` impact frame showing boss counter-damage and spin surge. |
| `08` | `08-tut-ready.png` | **Tutorial completion:** `YOU'RE READY!` headline + `STARTING REAL RUN - SURVIVE 3 BOWLS & BEAT ALL 3 BOSSES` banner right before transitioning into `BOWL 1/3` (`0:24`). |

---

## Step 1 — Smash

Teaches one-finger pull-aim-release launching and connects smashing enemies directly to refilling the `SPIN = LIFE` bar.

- **Entry Trigger:** Immediately when Tutorial Mode starts (`tutorial_step = 1`).
- **Arena Setup:**
  - Spawn player at `(360, 600)` with `velocity = Vector2.ZERO`, `3,500 RPM`, `launch_cd = 0.0 s`, `parry_cd = 0.0 s`, `0` weapons, and the M7 `YOU` white ring + label visible throughout Step 1 (no `6 s` fade-out until Step 2 starts).
  - Spawn **`1` stationary `Clay Demon-Pot`** (`Enemy.POT`) at **`(360, 380)`** (`age = T.SPAWN_GRACE`, `hp = T.TUTORIAL_POT_HP = 14.0`, `velocity = Vector2.ZERO`, steering disabled so it never drifts into an idle player). Highlight it with warm-gold M7 target brackets.
- **HUD Chrome:**
  - `wave_label`: `TUTORIAL 1/5` · `timer_label`: `TRAINING BOWL`
  - `goal_label`: `SMASH ENEMIES TO KEEP SPINNING`
  - `guide_hint` (`hint_launch.png`): `DRAG BACK & RELEASE TO SMASH THE POT (+350 SPIN LIFE)`
- **Input Rules:** Standard M1 pull-launch (`>= 28 px` pull opposite target, `< 28 px` cancel). At `>= 2,000 RPM` against `14 HP`, any valid launch that contacts the Pot shatters it in 1 hit (`Shatter-Through`, `0` contact loss). Taps do not advance the step.
- **Success Condition & Transition:**
  - Triggered when the Step 1 Pot is killed (`enemies.is_empty()`).
  - Credits **`+350 RPM`** (capped at `15,000`), flashes the `SPIN = LIFE` bar outline white, and flies `+350 RPM` from `(360, 380)` into the life bar (`hud.on_kill_gain`).
  - Hold `0.45 s` (`T.TUTORIAL_STEP_PAUSE`) in `Phase.PLAY` so the shatter and `+350 RPM` refill read clearly, then advance to **Step 2**.

---

## Step 2 — Chain

Answers the owner's question about the bottom-left `LAUNCH` bar by showing it deplete on launch, refill on a short timer when missed, and **snap instantly back to `100%` full on any kill**.

- **Entry Trigger:** `0.45 s` after Step 1's Pot shatters (`tutorial_step = 2`).
- **Arena Setup:**
  - Fade out the `YOU` ring over `0.5 s`; keep player in live motion (no abrupt teleport) with `launch_cd = 0.0 s`.
  - Spawn **`2` stationary `Clay Demon-Pots`** (`hp = 14.0`, `age = T.SPAWN_GRACE`, steering disabled) on opposite upper flanks at **`(220, 430)`** and **`(500, 430)`** (`280 px` apart so one straight launch from center hits one Pot first, leaving the second Pot open for an immediate reloaded chain shot). Target brackets highlight the nearest live Pot.
- **HUD Chrome:**
  - `wave_label`: `TUTORIAL 2/5` · `timer_label`: `TRAINING BOWL`
  - `goal_label`: `KILLS RELOAD YOUR LAUNCH`
  - `guide_hint` (`hint_launch.png`): `LAUNCH BAR = RELOAD TIMER  |  KILLS REFILL IT INSTANTLY`
  - Draw a `2 px` `#FFE082` Gold highlight frame around the bottom-left `LAUNCH` label and pill (`Rect2(88, 1170, 246, 68)`).
- **Kill-Reload Demonstration:**
  - Launching starts the normal `0.75 s` `launch_cd` (`LAUNCH` bar empties to `0%` and visibly refills over `0.75 s` if the shot misses).
  - Shattering the first Pot while `launch_cd > 0.0` snaps `launch_cd` to **`0.0 s`** (`100%` full cyan `LAUNCH` bar), emits `launch_refunded` (gold ring pulse + **`LAUNCH READY!`** gold label flash extended to `0.65 s` in Step 2 so screenshots and human eyes catch it cleanly), and awards **`+350 RPM`**.
- **Success Condition & Transition:**
  - Triggered when **both** Step 2 Pots are shattered (`0` enemies remaining; even if a player banks a single trick shot through both Pots, completion still counts).
  - Hold `0.45 s` after the second Pot shatters, clear the `LAUNCH` highlight frame, and advance to **Step 3**.

---

## Step 3 — Parry

Directly resolves *"I have no idea what parry is about in the game, and when exactly I am supposed to hit it"* with a slow-motion red-flash lunge, an explicit `"TAP NOW"` cue, automatic retries until landed, and a 1-line explanation of the `PARRY` bar and whiff cost.

- **Entry Trigger:** `0.45 s` after Step 2 completes (`tutorial_step = 3`).
- **Arena & Retry Setup:**
  - Re-center player at **`(360, 660)`** with `velocity = Vector2.ZERO`, `parry_cd = 0.0 s`, `contact_iframe = 0.0 s`.
  - **Lock `Rip-Launch` during Step 3** (`sim.launch()` returns `false` with `0` penalty and shows a brief dim chevron flash if dragged) so the player cannot slingshot away from the lunge and practices **tapping** instead of dragging.
  - Spawn **`1` `Crimson Saw-Top`** (`Enemy.SAW`, `r = 42 px`, `hp = 220.0`) at **`(360, 390)`** (`270 px` north of player) with `saw_clock = 0.85 s` (`0.25 s` spawn grace + `0.30 s` approach + `0.30 s` red flash telegraph -> `560 px/s` straight lunge at `(360, 660)`). Clamp the Saw-Top's `hp >= 100.0` until the parry lands so it cannot die prematurely.
- **HUD Chrome & One-Line `PARRY` Bar Explanation:**
  - `wave_label`: `TUTORIAL 3/5` · `timer_label`: `TRAINING BOWL`
  - `goal_label`: `PARRY RED-FLASH LUNGES` (switches to `#FFE082` Gold **`TAP NOW TO PARRY!`** during the slow-motion cue).
  - `guide_hint` (`hint_parry.png`): `TAP RIGHT AS AN ENEMY FLASHES RED & LUNGES (+900 SPIN & DMG)`
  - **One-Line `PARRY` Bar & Whiff Cost Strip (`Rect2(60, 996, 600, 38)`):**
    `PARRY BAR = COOLDOWN  |  MISTIMED TAP COSTS -200 RPM`
  - Draw a `2 px` `#2CE8F5` Cyan highlight frame (`#FFE082` Gold during `"TAP NOW"`) around the bottom-right `PARRY` label and pill (`Rect2(386, 1170, 246, 68)`).
- **Exact `0.30×` Slow-Motion & `"TAP NOW"` Cue Math:**
  1. **Red Telegraph (`0.30 s`):** Saw-Top tints bright red (`Color(1.0, 0.32, 0.32)` via `enemy.telegraphing()`). If `parry_cd > 0.0` from an early mistimed tap, hold `saw_clock` at `0.32 s` until `parry_cd == 0.0` so the player always has a ready `PARRY` bar when the lunge begins.
  2. **Slow-Motion Trigger (`T.TUTORIAL_SLOWMO_SCALE = 0.30`):** Once the Saw-Top has launched its lunge (`velocity.length() >= 320 px/s`) and its center distance to the player reaches **`d <= 175.0 px`** (`95 px` surface gap = `0.257 s` of simulation travel, strictly inside the real **`0.28 s` `PARRY_WINDOW`**), set simulation `time_scale = 0.30` (`sim.frame(delta * 0.30)`), pause passive drain, and display **`TAP NOW TO PARRY!`** + the in-arena **`TAP NOW!`** pill below the player.
  3. **Guaranteed Real-Rules Window (`~1.06 s` Real Time):** At `0.30×` time scale, the `0.257 s` pre-clash travel lasts **`0.86 s` of real time**, and keeping `time_scale = 0.30` through the `0.06 s` post-hit `PARRY_GRACE` adds **`0.20 s` of real time**. **Any valid tap (`<= 0.25 s` hold, `< 24 px` drag) anywhere in that `1.06 s` `"TAP NOW"` window triggers a real Spark-Parry** (`+900 RPM`, `ParryDamage`, `620 px/s` knockback, `0.05 s` hit-stop) with zero artificial hitbox changes.
  4. **Retry Until Landed:**
     - **Early tap before `"TAP NOW"`:** Runs normal `0.28 s` window -> expires as a **`-200 RPM` whiff** (`-200 RPM` popup + `PARRY` bar cooldown refill), demonstrating the whiff rule live before the next lunge.
     - **Missed lunge (no tap through `0.06 s` grace):** Restore `time_scale = 1.0`, hide `"TAP NOW!"`, apply softened tutorial Saw contact (`-220 RPM`, clamped `>= 2,000 RPM`), gently ease player back toward `(360, 660)` and reset Saw-Top to `(360, 390)` (or `saw_clock = 1.40 s` short cycle) to **retry until `1` Spark-Parry lands**.
- **Success Condition & Transition:**
  - Triggered when `parry_landed` fires (`step_parries >= 1`).
  - Immediately restore `time_scale = 1.0` (after `0.05 s` hit-stop), hide `"TAP NOW!"`, show expanding cyan `vfx_parry_ring`, damage popup on the recoiling Saw-Top, **`PARRY! +900`**, and `+900 RPM` flying into the flashing `SPIN = LIFE` bar.
  - Hold `0.65 s` in `Phase.PLAY` so the reward and knockback read clearly, shatter/clear the tutorial Saw-Top (`0` extra RPM), clear the Step 3 bottom-bar strip, and open **Step 4**.

---

## Step 4 — Build

Introduces the 6-socket Forge Draft in one clean pick and explains **Fusion** and **Synergy** in one concise line each.

- **Entry Trigger:** `0.65 s` after Step 3's Spark-Parry lands (`tutorial_step = 4`, `sim.phase = T.Phase.DRAFT`).
- **Draft Offer & Layout:**
  - Reuses the M2 `hud.draft` overlay (`6`-socket Blueprint Ring at `(360, 258)` with `Socket 0` selected by default + `3` weapon cards at `y = 430..750`).
  - Offer a deterministic starter trio (`[Weapon.SCYTHE, Weapon.CLEAVER, Weapon.TESLA]`) so all 3 choices are iconic, easy-to-read Tier I weapons for Step 5.
  - **Hide `REFORGE (-300 RPM)`** during Step 4 (`reforge_button.visible = false`, `REFORGE` target disabled) so new players cannot burn spin rerolling their tutorial pick and so the space below the cards stays uncluttered.
- **HUD Chrome (Exact Copy — Pure ASCII):**
  - `draft_title` (`Rect2(28, 38, 664, 56)`, `32 px` White): `STEP 4/5 - BOLT A RIM WEAPON`
  - `draft_hint` (`Rect2(80, 96, 560, 42)`, `19 px` Gold, no icon overlap with sockets at `y >= 143`): `TAP ANY WEAPON CARD TO BOLT IT ONTO YOUR RIM (+350 RPM)`
  - **2-Line Fusion & Synergy Banner (`Rect2(36, 766, 648, 90)`, `#181521E8` fill, `#2CE8F5` `2 px` border, `hint_socket.png` at `(36, 45)`, `18 px` pure-ASCII 2-line label):**
    - Line 1 (Fusion): `FUSION: PICK A DUPLICATE WEAPON TO UPGRADE IT TO TIER II`
    - Line 2 (Synergy): `SYNERGY: PLACE MATCHING ALLOY PARTNERS SIDE BY SIDE`
- **Input Rules:** Optional tap on any of the `6` empty Blueprint Ring sockets (`0..5`) retargets `target_socket` as in M2; tapping any of the `3` weapon cards selects that weapon.
- **Success Condition & Transition:**
  - Triggered when the player taps any `1` weapon card (`sim.pick(kind)`).
  - Bolts the chosen Tier I weapon onto `target_socket`, grants **`+350 RPM`**, closes `hud.draft`, and immediately starts **Step 5**.

---

## Step 5 — Mini-boss

Combines launching, rim weapons, Skull-Top refueling, and a guided Boss Spark-Parry against a weak **Bone Regent**, then celebrates with **`"YOU'RE READY"`** and launches a real run.

- **Entry Trigger:** Immediately upon picking the Step 4 weapon card (`tutorial_step = 5`, `sim.phase = T.Phase.PLAY`, `sim.boss_active = true`).
- **Arena & Weak Bone Regent Setup:**
  - Place player at **`(360, 680)`** (`velocity = Vector2.ZERO`, `launch_cd = 0.0 s`, `parry_cd = 0.0 s`, `contact_iframe = 0.50 s`, `Rip-Launch` unlocked).
  - Spawn `1` **weak `Bone Regent`** (`Enemy.REGENT`, `r = 56 px`) at **`(360, 420)`**:
    - **`hp = T.TUTORIAL_REGENT_HP = 900.0`** (`max_hp = 900.0` for `boss_bar.value = hp / 900.0`).
    - **`summon_clock = 0.60 s`** (summons `3` Skull-Tops at `0.60 s`, then every `4.0 s`, cap `4`).
    - **Tutorial `Skull-Top` (`Enemy.SKULL`):** **`hp = T.TUTORIAL_SKULL_HP = 20.0`** (guaranteed 1-hit `Shatter-Through` at `>= 2,000 RPM`), grants full **`+240 RPM`** + instant `LAUNCH` reload (`launch_cd = 0.0 s`).
    - **Boss Parry HP Gate:** Until the player lands **`>= 1` Boss Spark-Parry** in Step 5 (`not step5_boss_parried`), clamp Bone Regent's `hp` to **`>= 180.0`** (`20%` bar) so aggressive weapon/slam damage can never kill the boss before the guided charge parry is completed.

### Sub-Step Progression Inside Step 5

1. **Sub-Step 5a — First Summon (`"SKULLS ARE FUEL"` at `t = 0.60 s`):**
   - At `0.60 s`, Bone Regent emits its cyan summon nova and spawns `3` Skull-Tops. Hold Regent's first charge clock (`saw_clock = 2.60 s`) so the summon lesson reads cleanly first.
   - **HUD & World Callouts:**
     - `wave_label`: `TUTORIAL 5/5` · `boss_label`: `BONE REGENT` + Boss HP bar
     - `goal_label`: `SKULLS ARE FUEL - DEFEAT THE BOSS`
     - `guide_hint` (`hint_launch.png`): `SKULLS ARE FUEL! EASY 1-HIT KILLS THAT REFUEL SPIN (+240)`
     - Emit floating gold popup **`SKULLS ARE FUEL!`** above Bone Regent and prefer a live `SKULL` for the gold target brackets until the player kills `>= 1` Skull-Top (then return target-bracket priority to Bone Regent).
2. **Sub-Step 5b — Guided Boss Parry on First Sovereign Charge:**
   - Once the first summon has fired **and** (`step5_skull_kills >= 1` **or** `2.40 s` elapsed since summon) **and** `parry_cd == 0.0`, Bone Regent begins its **Sovereign Charge** (`0.40 s` red flash telegraph -> `600 px/s` lunge straight at `sim.position`).
   - During the `0.40 s` red telegraph + slow-motion window while `not step5_boss_parried`, temporarily lock `Rip-Launch` (same as Step 3) and set `guide_hint` (`hint_parry.png`) to:
     `BOSS FLASHING RED - TAP RIGHT AS IT CHARGES (+1200 SPIN)!`
   - When the charging Regent reaches **`d <= 192.0 px`** (`98 px` surface gap = `0.242 s` sim travel < `0.28 s` `PARRY_WINDOW`), activate **`time_scale = 0.30`**, pause passive drain, switch `goal_label` to Gold **`TAP NOW TO PARRY THE BOSS!`**, and show the in-arena **`TAP NOW!`** pill + Gold `PARRY` bar highlight (`~1.01 s` real-time window including `0.06 s` grace).
   - **If missed:** Restore `time_scale = 1.0`, unlock `Rip-Launch`, and repeat the guided `0.30×` `"TAP NOW!"` sequence on each subsequent Sovereign Charge (`2.40 s` retry period) until **`1` Boss Spark-Parry lands**.
   - **When landed (`step5_boss_parried = true`):** Restore `time_scale = 1.0` (after `0.07 s` hit-stop + `10 px` shake), unlock `Rip-Launch`, lift the `180 HP` floor, grant **`+1,200 RPM`** + `1.5× ParryDamage` + floating Gold **`BOSS PARRY! +1200`**, and update `goal_label` to `DEFEAT THE BOSS` and `guide_hint` (`hint_launch.png`) to `LAUNCH & SLASH TO FINISH BONE REGENT!` (subsequent charges run at normal `1.0×` speed).
3. **Sub-Step 5c — Boss Kill & `"YOU'RE READY"` Finale -> Real Run:**
   - **Success Condition:** Tutorial Bone Regent reaches `hp <= 0.0` (after `step5_boss_parried == true`).
   - Shatter Bone Regent + remaining Skull-Tops (`+1,000 RPM`), stop spawns and drain (`tutorial_ready_timer = T.TUTORIAL_READY_TIME = 1.40 s`), and display:
     - `goal_label` (`36 px` `#FFE082` Gold): **`YOU'RE READY!`**
     - `guide_hint` (`hint_launch.png`, Gold border): **`STARTING REAL RUN - SURVIVE 3 BOWLS & BEAT ALL 3 BOSSES`**
   - Persist `tutorial_done = true` and `hints_done = true` in `deadspin_meta_v1` immediately (when not QA-overridden).
   - When `tutorial_ready_timer` reaches `0.0 s` (or on any tap after `0.45 s`), call `restart()` to start a fresh **real `BOWL 1/3` (`0:24`) run** at `3,500 RPM` with the player's `equipped_core`, `1` seeded-random starter weapon in `Socket 0`, Bowl 1 hazards, and standard gauntlet rules.

---

## Skip and replay

### Browser & Native Persistence (`deadspin_meta_v1`)

Extend `RunSeed.default_meta()`, `sanitize_meta()`, and `serialize_meta()` (`window.localStorage["deadspin_meta_v1"]` on Web; `user://meta_v1.json` on native; missing keys default to `false` for backward compatibility):

```json
{
  "version": 1,
  "unlocked": [0],
  "selected": 0,
  "hints_done": false,
  "hazards_seen": [],
  "tutorial_seen": false,
  "tutorial_done": false
}
```

### Entry, Forced First Launch, Skip & Replay Rules

| Scenario | Boot / Action Behavior | `SKIP TUTORIAL` Button (`Rect2(536, 22, 156, 48)`) | Persistence Update (Non-QA) |
|---|---|---|---|
| **1. First Launch Ever** (`not tutorial_seen` and `not tutorial_done`) | **Forced auto-start:** Boots directly into Tutorial Step 1. | **Hidden** (all 5 steps must be completed on first launch). | Immediately sets **`tutorial_seen = true`** and saves on tutorial start; sets **`tutorial_done = true`** & **`hints_done = true`** on Step 5 `"YOU'RE READY"`. |
| **2. Subsequent Launch Before Completion** (`tutorial_seen` and `not tutorial_done`, e.g., page reload mid-tutorial) | Auto-starts Tutorial Step 1, **now skippable**. | **Visible** in `PLAY` and `DRAFT`. Tapping (`press + release` inside button with `max_dist < 24 px`) immediately starts a real `BOWL 1/3` run. | Tapping `SKIP TUTORIAL` sets **`tutorial_done = true`** & **`hints_done = true`** and saves immediately (**Skip is remembered**). |
| **3. Returning Player** (`tutorial_done == true`) | **Not forced again:** Boots straight into a real `BOWL 1/3` (`0:24`) run. | N/A (not in tutorial). | Unchanged (`tutorial_done` stays `true`). |
| **4. Replay from End Screen** (`REPLAY TUTORIAL` button) | Starts Tutorial Step 1 on demand from any End Screen. | **Visible** (`SKIP TUTORIAL` exits straight into a real `BOWL 1/3` run). | Keeps `tutorial_done = true` & `tutorial_seen = true` saved. |

### End-Screen `REPLAY TUTORIAL` Button Layout (`Zero` Classifier Conflict)

Place **`REPLAY TUTORIAL`** on `hud.end_screen` at **`Rect2(200, 1032, 320, 64)`** (`T.END_TUTORIAL_RECT`, center `(360, 1064)`, `22 px` pure-ASCII label, `#23212F` fill, `#2CE8F5` Cyan `2 px` border, disabled while `end_guard > 0.0`):
- Sits cleanly below `SPIN AGAIN` (`y = 872..968` at `(360, 920)`) and `END_SHARE_STATUS` (`y = 978..1018`), and well above `?qa_fps=1` (`y = 1236..1268`) and build stamp (`y = 1254`).
- Preserves all existing pixel probes in `tools/playtest.mjs` (`END_CORE_*` `y = 22..222`, `END_TITLE` `y = 232..300`, `y = 280..420` gold/red check, `END_STATS`, `END_SEED`, `end_icons`, share row `y = 788..856`, and `SPIN AGAIN` at `(360, 920)`).

### QA URL Hooks & Headless Test Isolation

Extend `RunSeed.parse_qa(query)` with **`qa_tutorial`** (`-1` default, `1` for `?qa_tutorial=1`, `0` for `?qa_tutorial=0`; percent-decoded; duplicate/invalid resets to `-1`; stripped by `result_share.js` from copied links):
- **`?qa_tutorial=1`:** Forces booting into Tutorial Step 1 even when `tutorial_done == true`, with `SKIP TUTORIAL` **visible** so automated QA can exercise both full step-by-step completion and `SKIP` on demand. Like `qa_hints`, `qa_tutorial` alone does not set `sim.qa_run = true`, and skips mutating saved `tutorial_seen` / `tutorial_done` when `qa_tutorial != -1` unless `localStorage` persistence is being tested on normal URLs (or `?qa_tutorial=0` is absent).
- **`?qa_tutorial=0` (or any `?qa_bowl=1|2|3` or `?qa_hints=1`):** Bypasses auto-starting the tutorial for that session and boots directly into the requested Bowl (`BOWL 1/3` for `qa_tutorial=0`).
- **Headless Unit-Test Isolation:** `Sim.new(seed, core)` still constructs a standard `BOWL 1/3` run by default (entering tutorial via an explicit `sim.start_tutorial()` / mode flag), and `Main.load_meta()` in `headless` mode defaults `tutorial_done = true` unless `?qa_tutorial=1` or an explicit tutorial test helper is called—keeping all existing M1–M7 headless unit tests green.

---

## Fresh-eyes questions

A reviewer who has never seen DEADSPIN is given **only** the first `8` CI play-test screenshots (`shot1.png` .. `shot8.png`, captured from the tutorial) with no rules or captions, and must answer all `5` multiple-choice questions (`A / B / C / D`) correctly (`tasks/T42.json` & `tasks/T42.md`):

| Field | Question | Choices (`A` / `B` / `C` / `D`) | Correct Answer | Visual Proof in Shots `01`–`08` |
|---|---|---|---:|---|
| **`q1_launch_bar`** | What is the `LAUNCH` bar at the bottom-left? | **A:** Reload timer for launching, refilled instantly when you smash an enemy<br>**B:** Your health<br>**C:** Launching costs it and it never refills<br>**D:** Can't tell | **`A`** | Shot `02` (`Step 2`): Headline `KILLS RELOAD YOUR LAUNCH`, banner `LAUNCH BAR = RELOAD TIMER  \|  KILLS REFILL IT INSTANTLY`, and gold-framed `LAUNCH READY!` full cyan bar beside `SPIN = LIFE`. |
| **`q2_when_parry`** | When should you tap to parry? | **A:** Right as an enemy flashes red and lunges into you<br>**B:** Constantly, as often as possible<br>**C:** Only when your spin is low<br>**D:** Can't tell | **`A`** | Shots `03` & `07` (`Steps 3 & 5`): Red-flashing lunging Saw-Top / Regent with `TAP NOW!`, `TAP RIGHT AS AN ENEMY FLASHES RED & LUNGES`, and `PARRY BAR = COOLDOWN  \|  MISTIMED TAP COSTS -200 RPM`. |
| **`q3_parry_reward`** | What does a good parry give? | **A:** A big spin/life boost and damage to the enemy<br>**B:** Nothing, it only blocks<br>**C:** Extra time<br>**D:** Can't tell | **`A`** | Shots `03`, `04`, & `07`: Banner `(+900 SPIN & DMG)` plus impact frame showing `PARRY! +900` / `BOSS PARRY! +1200`, enemy damage popup, and boosted `SPIN = LIFE` bar. |
| **`q4_skulls`** | What are the small skull enemies during the boss? | **A:** Easy kills that refuel your spin<br>**B:** Dangerous, avoid them<br>**C:** Decoration<br>**D:** Can't tell | **`A`** | Shot `06` (`Step 5a`): Summoned Skull-Tops around Bone Regent with headline `SKULLS ARE FUEL - DEFEAT THE BOSS` and banner `SKULLS ARE FUEL! EASY 1-HIT KILLS THAT REFUEL SPIN (+240)`. |
| **`q5_objective`** | What is the overall objective? | **A:** Smash enemies to keep spinning and beat the boss<br>**B:** Just survive the timer<br>**C:** Collect items<br>**D:** Can't tell | **`A`** | Shots `01`, `06`, `07`, & `08`: `SMASH ENEMIES TO KEEP SPINNING` + `SPIN = LIFE` + `DEFEAT THE BOSS` (`BONE REGENT` HP bar) + `SURVIVE 3 BOWLS & BEAT ALL 3 BOSSES` (and `TRAINING BOWL` instead of a survival clock). |

---

## Out of M8

- **New PNG Art Assets:** M8 introduces `0` new `.png` files; all tutorial visuals reuse existing sprites and `hud.gd` UI chrome.
- **Audio / SFX / Haptics:** Remains muted-first (`0` audio files or synth nodes).
- **Bowl 2 & Bowl 3 Boss Tutorials:** *Furnace Goliath* (`RING BROKEN!`) and *Gemini Idols* (`TETHER SEVERED!`) remain discovery encounters in Bowls 2–3; M8's tutorial covers core launch/reload, Spark-Parry, drafting, and Bowl 1's *Bone Regent*.
- **Start Menu or Settings Screen:** Zero title menu; returning players still drop straight into `BOWL 1/3` (`0:24`) at `0.0 s`.
- **New Weapons, Idol Cores, or Floor Hazards:** Unchanged from M2–M5 (`12` weapons, `4` Cores, `4` hazards). *(First-boss balance measurement and Bowl 1 / Bone Regent tuning run in companion M8 tasks T40 and T41.)*

---

## Acceptance

Every item below is directly verifiable by headless Godot tests (`run_tests.gd`), automated Playwright scripts (`playtest.mjs` + `localStorage` inspection), or live browser screenshots:

1. **Forced Auto-Start on Fresh Storage:** Opening the web build with empty `localStorage` boots directly into **`TUTORIAL 1/5`** (`TRAINING BOWL`, `SMASH ENEMIES TO KEEP SPINNING`, `1` stationary north Clay Pot, `0` floor hazards, `0` rim weapons, **`SKIP TUTORIAL` hidden**) and immediately writes `"tutorial_seen": true, "tutorial_done": false` to `localStorage["deadspin_meta_v1"]`.
2. **Step 1 (Smash) & Step 2 (Chain) Completion Gates:** Idle frames in Step 1 never kill the stationary Pot or topple (`rpm >= 2,000`). Drag-launching into the Step 1 Pot shatters it, flies `+350 RPM` into the flashing `SPIN = LIFE` bar, and advances to **`TUTORIAL 2/5`** (`KILLS RELOAD YOUR LAUNCH`, `2` stationary Pots, gold-highlighted `LAUNCH` bar). Killing the first Step 2 Pot snaps `launch_cd` to `0.0 s` (`LAUNCH READY!` flash + `100%` cyan `LAUNCH` bar); killing the second advances to **`TUTORIAL 3/5`**.
3. **Step 3 Slow-Motion `"TAP NOW"` Parry, Bar Explanation & Retry:** Step 3 spawns `1` Crimson Saw-Top, locks `Rip-Launch`, highlights the `PARRY` bar with `PARRY BAR = COOLDOWN  |  MISTIMED TAP COSTS -200 RPM`, flashes the Saw-Top red, and drops to **`0.30×` time scale** with **`TAP NOW!`** as the lunge enters clash range. Missing or tapping early (`-200 RPM` whiff) retries cleanly without killing the Saw-Top or advancing; tapping during `"TAP NOW!"` lands a real Spark-Parry (`PARRY! +900`, enemy damage popup, `1.0×` speed restored) and opens **Step 4**.
4. **Step 4 (Build) One-Pick Draft:** Step 4 opens the Blueprint + 3-card modal (`STEP 4/5 - BOLT A RIM WEAPON`) with `REFORGE` hidden and displays the 2-line banner (`FUSION: PICK A DUPLICATE WEAPON TO UPGRADE IT TO TIER II` and `SYNERGY: PLACE MATCHING ALLOY PARTNERS SIDE BY SIDE`) cleanly below the cards (`y = 766..856`, zero overlap). Tapping `1` card bolts it onto the player rim (`+350 RPM`) and starts **Step 5**.
5. **Step 5 (Mini-Boss) `"SKULLS ARE FUEL"`, Guided Boss Parry & `"YOU'RE READY"` -> Real Run:** Step 5 spawns a `900 HP` Bone Regent (`BONE REGENT` HP bar), shows **`SKULLS ARE FUEL`** + `+240` spin-fuel banner on the `0.60 s` Skull-Top summon, clamps Regent `hp >= 180` until the player lands `1` guided `0.30×` **`TAP NOW!`** Boss Spark-Parry (`BOSS PARRY! +1200`), and on Regent death displays **`YOU'RE READY!`** (`1.40 s`), persists `"tutorial_done": true` in `deadspin_meta_v1`, and starts a real **`BOWL 1/3` (`0:24`)** run with `1` starter weapon and Bowl 1 hazards.
6. **Skip (After First Launch), Returning Player & End-Screen Replay:** Reloading the page *before* finishing Launch 1 (`tutorial_seen: true, tutorial_done: false`) shows **`SKIP TUTORIAL`** at `Rect2(536, 22, 156, 48)`; tapping it enters a real `BOWL 1/3` run immediately and persists `"tutorial_done": true`. Reloading with `"tutorial_done": true` skips straight to `BOWL 1/3` (`not forced again`). Reaching any End Screen shows **`REPLAY TUTORIAL`** at `Rect2(200, 1032, 320, 64)` without overlapping `SPIN AGAIN` at `(360, 920)` or share controls; tapping it starts `TUTORIAL 1/5` with `SKIP TUTORIAL` visible.
7. **QA Hooks, CI Storyboard & 5/5 Fresh-Eyes Comprehension:** `?qa_tutorial=1` starts `TUTORIAL 1/5` (with `SKIP TUTORIAL` visible) even when `tutorial_done == true`; `?qa_tutorial=0` and `?qa_bowl=1|2|3` bypass the tutorial; `Copy Challenge Link` strips `qa_tutorial`. Running `tools/playtest.mjs` on a fresh profile captures all tutorial beats in shots `01`..`08`, finishes a real run, verifies `SPIN AGAIN` lands in `BOWL 1/3`, produces `0` console/Godot errors, and passes all `5 / 5` `T42` fresh-eyes multiple-choice questions (`A` on `q1..q5`).
