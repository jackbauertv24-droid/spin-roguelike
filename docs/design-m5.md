# DEADSPIN — M5 Design Specification ("Web Polish & Viral First Minute")

**Target:** Godot 4.7 (GDScript, GL Compatibility), `720×1280` portrait, mobile browser first + desktop mouse.  
**Baseline:** Builds directly on `docs/design.md` (M1), `docs/design-m2.md` (M2), `docs/design-m3.md` (M3), and `docs/design-m4.md` (M4 + T22/T25 fixes). **All M1 one-finger controls, gesture dead zones, `4`-substep `60 Hz` deterministic circle/segment physics, M2's 6-socket Build Factory, M3's 3-Bowl Gauntlet & Bosses, and M4's UTC daily seeds & PNG result sharing remain intact.**

---

## 1. Scope

M5 focuses on **going viral in a 3-second muted mobile clip** and maximizing **first-minute feel, visual readability, and instant retention** without adding menus or audio:

1. **Tactile Game Feel ("Juice You Can See Muted"):** Tiered hit-stop on heavy kills and parries, trauma-driven arena screen shake (with steady HUD and zero modal jitter), pooled directional impact/shrapnel particles built from existing sprites across **all** enemy and boss classes, and unmistakable pull-launch tension, kill-refund flash, and Spark-Parry callouts.
2. **4 Playable Idol Cores (Browser-Saved Light Meta-Progression):** **Brass Idol** (starter baseline) plus **3 unlockable Cores** (**Glass Idol**, **Bastion Idol**, **Surge Idol**) persisted in `window.localStorage`, selectable in one tap directly on the **End Screen** (keeping `0.0 s` zero-menu drop-in intact) and shareable via `&core=` challenge links.
3. **Zero-Menu First-Run Onboarding (`3` Contextual Hints):** Non-blocking, `MOUSE_FILTER_IGNORE` contextual callouts with dedicated sprite icons (`Pull & Release to Launch` -> `Tap to Parry` -> `Tap Socket / Fuse Duplicates` in Draft 1) that auto-dismiss as soon as the player performs each action and stay hidden once completed in browser storage.
4. **Mobile Web Performance, Runtime Atlas & Size Budget:** Runtime `AtlasTexture` packing of all `<= 256×256` sprites in `art.gd` (`1` shared GL texture for dynamic arena draws, zero `game/assets/*.import` churn), pre-allocated `Sprite2D` particle and `Label` popup pools (`zero` mid-combat `Tween` or `queue_free()` allocations), optimized world PNGs keeping the project-authored web bundle well under **`< 5 MB`** (`< 3.5 MB` target), and an opt-in `?qa_fps=1` diagnostic overlay.

---

## 2. Game feel

All game-feel additions preserve deterministic simulation state on existing seeds unless explicitly noted below, and all world visuals strictly use AI-generated `Sprite2D` textures (`zero` code-drawn arena shapes).

### Hit-Stop & Impact Flash
- **Deterministic Simulation Hit-Stop (`sim.hitstop` in `physics_sim.gd`):**
  - **Standard Spark-Parry:** `0.05 s` (`T.HIT_STOP`, `3` ticks — unchanged).
  - **Boss Spark-Parry / Ring-Break / Tether-Sever:** `0.07 s` (`T.BOSS_HIT_STOP`, `4` ticks — unchanged).
  - **Heavy Saw-Top Kill & Direct Boss Core Slam:** Killing a `Crimson Saw-Top` via core body-slam (`clash`) or direct exposed Boss core slam sets `sim.hitstop = maxf(sim.hitstop, 0.035)` (`T.HEAVY_SLAM_HIT_STOP = 0.035`, `2` ticks). **Never** trigger `sim.hitstop` on `Clay Pot` or `Skull-Top` kills so rapid multi-kill slingshot chains stay fluid and M1 opening-frame unit tests remain exact.
- **Hit-Stop Flash (`art.gd`):** Whenever an enemy/boss takes direct non-DoT hit damage or is Spark-Parried, tint its `Sprite2D.modulate` to bright warm white-gold `Color(1.75, 1.70, 1.45)` for `0.06 s` (`hit_flash` timer in `art.gd`) before returning to its normal/telegraph tint.

### Arena Screen Shake (`art.gd` Trauma Offset)
- Maintain a scalar `shake_px` (`0.0 .. T.SHAKE_MAX = 10.0 px`) on `art.gd` decaying at `T.SHAKE_DECAY = 36.0 px/s`:
  - Apply deterministic high-frequency 2D jitter `Vector2(sin(shake_clock * 53.0), cos(shake_clock * 41.0)) * shake_px` to `bowl.position` (`T.CENTER + offset`) and `dynamic.position` (`offset`) during `T.Phase.PLAY` (including while `sim.hitstop > 0.0` so freeze-frames vibrate with impact energy!).
  - Scale `backdrop` (`bg_pedestal.png`) by `1.03×` (`742×1318`) at fixed `T.VIEW / 2.0` so shaking the bowl never exposes raw viewport edges, and keep `hud` at `(0, 0)` so text stays razor-sharp.
  - **Modal Cleanliness Rule:** Immediately snap `shake_px = 0.0`, `bowl.position = T.CENTER`, and `dynamic.position = Vector2.ZERO` whenever `sim.phase != T.Phase.PLAY` so Draft modals, End Screens, `ResultCard` captures, and automated pixel classifiers are 100% static.
- **Shake Impulses (`shake_px = minf(T.SHAKE_MAX, shake_px + impulse)`):**
  - Fast wall bounce (`speed > WALL_SPARK_SPEED`) or Bumper Pillar ricochet: `+2.5 px`
  - Rip-Launch release or `Clay Pot` / `Skull-Top` shatter: `+3.5 px`
  - `Saw-Top` shatter, Tier II Fusion, `Hellfire Mortar` blast, or `Solar Aegis` nova: `+5.5 px`
  - Unparried player contact/hazard RPM loss (`sim.player_hit` signal): `+6.5 px`
  - **Spark-Parry Success:** `+7.5 px`
  - **Boss Spark-Parry (`RING BROKEN!` / `TETHER SEVERED!`) or Boss Slain:** `+10.0 px`

### Pooled Impact Particles from Existing Sprites (`art.gd`)
Reuse existing `vfx_spark_burst.png`, `vfx_pot_shard.png`, `vfx_aim_chevron.png`, `vfx_parry_ring.png`, and `vfx_synergy_nova.png` inside the pre-allocated particle pool (no new particle PNGs required):
1. **Directional Slash & Clash Streaks:** Each `sim.impact(point)` emits `1` core `vfx_spark_burst` flash (`0.14 s`) plus `3` radial/tangential spark streaks (`vfx_aim_chevron.png` scaled `0.42×`, tinted `#FFE082` / `#FF9E1B`, flying at `240–420 px/s` for `0.16 s` while shrinking to `0.15×`).
2. **All-Enemy Shatter Shrapnel (`sim.shattered(kind, point)`):** Replaces M1's Pot-only check so every enemy class bursts distinct debris:
   - `POT`: `6` ivory/terracotta `vfx_pot_shard` fragments (`Color.WHITE`, `70–115 px` travel, `0.38 s`, spinning `±9 rad/s`).
   - `SKULL`: `5` bone-cyan `vfx_pot_shard` fragments (`Color(0.88, 0.98, 1.0)`, `65–100 px` travel, `0.32 s`).
   - `SAW`: `8` crimson-steel `vfx_pot_shard` shrapnel pieces (`Color(1.0, 0.42, 0.45)`, `110–165 px` travel, `0.42 s`) + `1` crimson-gold `vfx_synergy_nova` (`r = 56 px`, `0.20 s`).
   - `REGENT` / `GOLIATH` / `GEMINI`: `14` gold-and-crimson shrapnel pieces (`130–220 px` travel, `0.50 s`) + twin concentric `vfx_synergy_nova` (`r = 120 px`, `#FFE082`) and `vfx_parry_ring` (`1.9×`, `#2CE8F5`) shockwaves.

### Clearer Launch & Spark-Parry Feedback
1. **Pull-Aim Power Escalation (`art.gd`):** While `input.aiming()` in `Phase.PLAY` (`launch_cd <= 0`), scale the `4` `vfx_aim_chevron` sprites from `0.85×` (`0%` pull) to `1.22×` (`100%` pull), widen spacing `AIM_STEP` from `30 px` to `40 px` with `input.strength()`, and shift chevron tint from `#2CE8F5` (Cyan) to `#FFE082` (Specular Gold) at `input.strength() >= 0.85` so full-power slingshots read unmistakably.
2. **Launch Slipstream & Kill-Refund Pulse (`sim.launched` & `sim.launch_refunded` signals):**
   - On `sim.launch(dir, strength)`, emit `launched(position, dir, strength)`: spawn `3` trailing cyan-white `vfx_aim_chevron` slipstream ghosts behind the player (`-dir`, `0.16 s` fade) so viewers immediately see every finger flick in a muted video.
   - Whenever a kill resets `launch_cd` from `> 0.0` to `0.0`, emit `launch_refunded(position)`: pulse a tight cyan-gold `vfx_parry_ring` (`0.58× -> 0.95×`, `0.16 s`) around the player and flash `hud.launch_label` text to `"LAUNCH READY!"` in `#FFE082` Gold for `0.28 s` before returning to `"LAUNCH"`.
3. **Unmistakable Spark-Parry Callouts (`art.gd` & `hud.gd`):**
   - **Active Window (`parry_active > 0`):** Spin `ring` (`vfx_parry_ring`) at `+14.0 rad/s` and pulse scale `1.00×..1.12×` so the `0.28 s` (`0.32 s` on Bastion) shield window looks alive.
   - **Parry Success (`&"success"`):** Emit `6` cyan-gold radial spark streaks, expand `vfx_parry_ring` (`1.85×`) + `vfx_synergy_nova` (`r = 92 px`, `#2CE8F5`), spawn a floating **`"PARRY! +%d"`** callout (`#2CE8F5` Cyan, or **`"BOSS PARRY! +%d"`** in `#FFE082` Gold showing exact RPM gained), and pulse `hud.speed_label` scale (`1.24× -> 1.00×` over `0.18 s`).
   - **Parry Whiff (`&"whiff"`):** Shrink `vfx_parry_ring` inward (`1.0× -> 0.62×` over `0.14 s` in muted coral-slate `Color(0.75, 0.42, 0.45)`) and float `"-200 RPM"` (`18 px`) so mistimed taps clearly communicate their cost.
   - **Player Clash Danger Flash (`sim.player_hit`):** On unparried RPM loss, flash `hud.speed_label` coral-red (`#FF625E`) for `0.16 s`.

---

## 3. Cores

DEADSPIN features **4 playable Idol Cores** (`enum Core { BRASS = 0, GLASS = 1, BASTION = 2, SURGE = 3 }`). Every Core shares the exact `r = 38 px` collision circle and `6` `60°` rim weapon sockets so all `12` weapons, Tier II fusions, and `6` Alloy Synergies work with every Core.

### Core Specifications & Unlock Milestones

| ID | Idol Core Name | Slug (`core=`) | Sprite (`res://assets/player/...`) | Unlock Condition (Any Non-QA Run) | Exact Deterministic Modifiers (`1.00×` / M3 Default Where Unlisted) |
|---:|---|---|---|---|---|
| `0` | **Brass Idol** | `brass` | `player_core.png` *(existing M1)* | **Always Unlocked** *(Default)* | `1.00×` all stats (`3,500` Start RPM, `0.75 s` Launch CD, `0.28 s` Parry window, `0.75 s` Active Weapon Reward window). |
| `1` | **Glass Idol** | `glass` | `core_glass.png` *(new M5)* | Reach **`>= 6,000` Peak RPM** **or** **`>= 25` Kills** in one run | **`2.00×` positive RPM gains** (enemy/boss kill rewards, weapon/Alloy RPM procs, Spark-Parry `+900/+1,200`, Draft `+350` bolt bonus; post-hit grace parry `refund` restores exact `recent_loss` at `1.00×` before adding `2.00×` parry gain); **`1.85×` unparried contact/tether/hazard RPM loss**; **`1.25×` passive RPM drain**. |
| `2` | **Bastion Idol** | `bastion` | `core_bastion.png` *(new M5)* | **Slay Bone Regent (`bosses_slain >= 1`)** **or** land **`>= 5` Parries** in one run | **`0.65×` unparried contact/tether/hazard RPM loss**; **`0.85×` passive RPM drain**; **`1.35×` Core Body-Slam & Spark-Parry damage**; **`0.32 s` Spark-Parry active window** (`+0.04 s`); **`0.90×` Launch Speed**; **`0.80×` positive RPM gains**. |
| `3` | **Surge Idol** | `surge` | `core_surge.png` *(new M5)* | **Slay Furnace Goliath (`bosses_slain >= 2`)** **or** activate **`>= 2` Alloy Synergies** in one run | **`1.22×` Launch Speed**; **`0.55 s` Launch Cooldown** (`-27%` CD); **`1.00 s` Active Weapon Reward window**; **`1.20×` Rim Weapon & Alloy Synergy damage** (`W_base * 1.20`); **`0.80×` Core Body-Slam damage**; **`1.20×` passive RPM drain**; **`1.25×` unparried contact/tether/hazard RPM loss**. |

- **Preserved Opening Pot 1-Shot Invariant:** All 4 Cores start at `3,500 RPM` and deal **`>= 52` post-friction center-launch `BodyDamage`** (`Brass` `52+`, `Glass` `52+`, `Bastion` `53+`, `Surge` `53+`), guaranteeing that a full-pull `0.0 s` launch shatters a `50 HP` Bowl 1 Clay Pot in 1 hit and refunds `launch_cd = 0.0 s` on every Core.
- **Self-Spent Flat Costs Unchanged:** Draft `REFORGE_COST` (`-300 RPM`) and `PARRY_WHIFF` (`-200 RPM`) remain flat `1.00×` across all Cores so UI cost labels stay exact.

### Browser Persistence (`localStorage` Schema)
- Persist light meta-progression in `window.localStorage["deadspin_meta_v1"]` on Web (wrapped in `try/catch` with in-memory fallback if storage is blocked) and `user://meta_v1.json` on non-headless native builds:
  ```json
  {"version": 1, "unlocked": [0, 1], "selected": 1, "hints_done": true}
  ```
- **Headless & QA Isolation Rule:** Never read or write persistent storage during headless test execution (`DisplayServer.get_name() == "headless"`, unless exercising the storage parser unit tests against an isolated mock/path) and **never persist unlocks, selection changes, or `hints_done` while `sim.qa_run == true`**.
- **Unlock Evaluation Timing:** Evaluate unlock conditions once when transitioning into `T.Phase.END` (`not sim.qa_run`). Newly unlocked Core IDs append to `unlocked`, save immediately, and display a celebratory gold banner at the top of the End Screen (`"CORE UNLOCKED: GLASS IDOL!"`).

### Zero-Menu Core Selection (End Screen Strip & Challenge URLs)
- **Instant Boot Preserved:** Loading the game URL still drops **straight into `BOWL 1/3` (`0:24`) with zero start menu**, equipping `selected` from `deadspin_meta_v1` (`0` = `Brass Idol` on first visit) unless overridden by `?core=<slug>` or `?qa_core=<slug>`.
- **End-Screen 4-Core Selector (`y = 22..224` on `end_screen`, above `END_TITLE`):**
  - Renders inside its own `end_cores: Control` container (kept separate from `end_icons` so `end_icons` continues to hold only the 6 weapon-socket buttons and Core preview):
    - `END_CORE_BANNER`: `Rect2(36, 22, 648, 30)` (`21 px` Gold `"CORE UNLOCKED: <NAME>!"` if unlocked this run, else Cyan `"IDOL CORES - TAP TO EQUIP NEXT RUN"`).
    - **4 Core Buttons (`Rect2(38 + i * 164, 58, 152, 110)` for `i = 0..3`):** Each shows its `60×60` Core sprite (`dimmed 0.38×` modulate if locked) and uppercase short label (`BRASS`, `GLASS`, `BASTION`, `SURGE`). Border style: `#2CE8F5` Cyan (`3 px`) when currently equipped for next run, `#FFE082` Gold (`2 px`) when unlocked, `#424451` Slate (`2 px`) when locked.
    - `END_CORE_INFO`: `Rect2(28, 174, 664, 48)` (`17 px` centered 2-line label). Defaults to the equipped Core's trait summary (e.g., `"GLASS IDOL: 2x RPM GAIN  |  FRAGILE HULL"`). Tapping an **unlocked** Core equips it immediately (`selected = id`, saved to `deadspin_meta_v1` unless `qa_run` or URL-pinned challenge) and updates `END_CORE_INFO`; tapping a **locked** Core keeps the current selection and displays `"LOCKED: <exact unlock condition>"` (e.g., `"LOCKED: Reach 6,000 Peak RPM or 25 Kills in a run"`).
  - Keep `END_TITLE` at `Rect2(28, 232, 664, 68)` (`y = 232..300`, keeping gold/red title glyphs inside `y = 280..300` without any other gold text in `y = 280..420`), `END_STATS` at `Rect2(110, 304, 500, 176)`, `END_SEED` at `Rect2(36, 482, 648, 36)` (exact `"%sSEED  %d"` format preserved), `END_BLUEPRINT_CENTER = Vector2(360, 652)`, share row at `y = 788`, and `RESTART_CENTER = Vector2(360, 920)`.
- **Sprite Swap & Result Card Integration:** Render `CORES[sim.core]` (falling back to `player_core.png` if a new asset is missing) on `art.top`, `hud.draft` Blueprint center, `hud.end_icons` center, and `ResultCard.render()` (adding core name to the `ResultCard` subtitle/stats, e.g., `"GLASS IDOL  |  SEED 20261201  |  2026-12-01 UTC"`).
- **Challenge URL `&core=` Sharing:**
  - `RunSeed.parse_core(query)` accepts one optional `core` parameter matching `brass`, `glass`, `bastion`, or `surge` (percent-decoding supported; duplicate or invalid `core` falls back to saved `selected`). A valid `?core=<slug>` lets a friend try that exact Core on the shared challenge run even if locked locally, without permanently unlocking it; tapping an unlocked Core on the End Screen switches future spins to that chosen Core.
  - `Copy Challenge Link` (`result_share.js`) writes `seed=<run_seed>`, sets `core=<slug>` when `sim.core != Core.BRASS` (deleting `core` when `BRASS` so default links match M4 `?seed=<seed>`), and strips **all** `qa_*` query parameters.

---

## 4. Onboarding

First-run onboarding uses **3 non-blocking contextual hints** (`zero` start menus, `zero` tutorial popups, `zero` paused combat dialogs):

- **Non-Blocking Layout & Input Pass-Through (`hud.gd`):**
  - Combat hints (`Hint 1` & `Hint 2`) render inside a single `MOUSE_FILTER_IGNORE` pill container at **`Rect2(100, 120, 520, 68)`** (safely below the top HUD bar `y <= 108` and above the outer bowl rim `y >= 248`, never covering the arena or thumb drag zone and never intercepting touch events).
  - Draft hint (`Hint 3`) renders inside `hud.draft` (`MOUSE_FILTER_IGNORE`) at **`Rect2(80, 104, 560, 52)`** (between `DRAFT_TITLE` `y = 38..94` and the Blueprint Ring `y = 162..354`).
  - Each hint displays its `48×48` `Sprite2D` icon on the left (`x + 34, y + h/2`) paired with pure-ASCII `20 px` bold outlined text (`#FFE082` Gold / `#FFFFFF` White over `Color("#181521D8")` with `#2CE8F5` `2 px` border).

| Step | Icon (`res://assets/ui/...`) | Exact Banner Text (Pure ASCII) | Trigger Rule | Auto-Dismiss Rule |
|---:|---|---|---|---|
| **Hint 1** | `hint_launch.png` | `PULL BACK & RELEASE TO LAUNCH` | Shown at `Bowl 1` start (`0.0 s`) when `not hints_done`, **or** on any Bowl 1 run if `sim_time >= 4.5 s` with `0` launches (`idle` nudge). | Fades out immediately (`0.18 s`) on first successful `Rip-Launch`. |
| **Hint 2** | `hint_parry.png` | `TAP JUST BEFORE CLASH TO PARRY (+900 RPM)` | Shown during `Bowl 1` when `not hints_done` (after Hint 1 clears) on first `Crimson Saw-Top` spawn (`9.0 s`), Boss 1 arrival, or first unparried enemy clash. | Fades out immediately on first successful `Spark-Parry` (`parries >= 1`), on Draft open, or after `6.5 s` displayed. |
| **Hint 3** | `hint_socket.png` | `TAP SOCKET TO AIM ALLOYS  |  DUPLICATES FUSE` | Shown inside the first `Forge Draft` (`phase == DRAFT`) when `not hints_done`. | Dismisses when the player picks a Draft card and sets **`hints_done = true`** in `deadspin_meta_v1` (unless `sim.qa_run`). |

---

## 5. Performance

### Size Budget (`< 5 MB` Game Payload Target)
- **Project-Authored Web Bundle Budget (`index.pck` + `index.html` + `index.js` + icons + worklets):** Must total **`< 3,500,000` bytes (`3.5 MB`) uncompressed** and **`< 3,000,000` bytes gzipped**—well inside the **`< 5,000,000` byte (`< 5 MB`)** game payload ceiling.
- **Source PNG Asset Budget (`game/assets/**`):** Must total **`< 2,500,000` bytes (`2.5 MB`)** on disk across all M1–M5 PNGs (`6` new small M5 PNGs `< 180 KB` + lossless/8-bit-RGBA optimization of the `4` large `world/*.png` textures in T27, down from `2.78 MB` in M4).
- **Stock Engine Runtime Note (`index.wasm`):** CI deploys using official prebuilt Godot `4.7.2` `web_release` templates (`.github/workflows/web.yml`), whose engine `index.wasm` binary is fixed upstream (`~8.2 MB` Brotli / `~10.1 MB` Gzip, cached across deployments by browser HTTP cache). Custom C++ SCons WASM module stripping is outside `game/` (`Out of M5`); `T28` and `T29` measure and enforce the `< 5 MB` budget on the project-controlled game download (`index.pck` + web shell/scripts/icons) and report both game-pack bytes and engine `index.wasm` bytes separately.

### Runtime Sprite Texture Atlas (`art.gd` — Zero `game/assets/` File Conflict)
- **Why Runtime Packing:** `T27` (art) and `T28` (code) execute in parallel git worktrees; `T28` **must not modify `.png` or `.png.import` files inside `game/assets/**`**. Packing sprites into a shared runtime `ImageTexture` inside `Art._ready()` eliminates per-sprite WebGL texture switches without touching asset import files:
  1. Load all available `Texture2D` assets as today. Leave full-arena textures (`> 256 px` on either axis: `bg_pedestal.png` and `arena_bowl*.png`) as standalone textures.
  2. Pack all loaded `<= 256×256` sprites (all `4` cores, `12` weapons, `6` enemies, `4` hazards, `14` VFX, and `3` hint icons — up to `43` sprites) onto a single `2048×2048` `Image.FORMAT_RGBA8` sheet using shelf row-packing with a **`2 px` transparent border (`gutter = 2`)** around each sprite so bilinear filtering never bleeds across neighbors.
  3. Upload once via `ImageTexture.create_from_image(sheet)` and store an `AtlasTexture` (`atlas = shared_tex`, `region = Rect2(pos, size)`, `filter_clip = true`) in `art.textures[path]`, recording `art.atlas_count` (number of packed sprites).
  4. **Headless Fallback:** When running under the dummy/headless renderer where `Texture2D.get_image()` may return `null`/empty, keep the original `Texture2D` in `art.textures[path]` so all headless unit tests pass unchanged.

### Zero-Allocation Pooling (`60 FPS` Mid-Range Mobile Budget)
- **Eliminate Combat `Tween` & Node Churn (`art.gd`):**
  - Pre-allocate **`PARTICLE_POOL_SIZE = 72` `Sprite2D` nodes** and **`LABEL_POOL_SIZE = 24` `Label` nodes** once inside `art.reset()`, keeping them hidden (`visible = false`) when inactive.
  - Advance position, rotation, scale, and alpha fade in a flat array loop inside `art.sync(sim, input, dt, squash)` (`zero` `Sprite2D.new()`, `Label.new()`, `create_tween()`, or `queue_free()` calls during `Phase.PLAY`). When a pool is full, recycle the oldest active slot (`oldest_index = (cursor + 1) % POOL_SIZE`).
  - **Popup Coalescing:** Throttle per-enemy direct damage popups to at most `1` popup every `0.06 s` per enemy (accumulating rapid multi-socket hits within that `60 ms` window into one crisp summed number) so Bowl 3 Overdrive builds maintain steady `60 FPS` on mobile WebGL2.

### QA Hooks & Debug FPS Overlay (`?qa_fps=1`)
Extend `RunSeed.parse_qa(query)` using M4's exact case-sensitive, percent-decoded, duplicate-disables-parameter rules:
- `qa_bowl=1|2|3`, `qa_phase=boss`, `qa_god=1` — Unchanged from M4 (`sets sim.qa_run = true`).
- **`qa_fps=1`** — Shows a non-interactive (`MOUSE_FILTER_IGNORE`) diagnostic strip at **`Rect2(20, 1236, 440, 32)`** (`16 px` pure ASCII white/cyan text on `#100C15CC`, updated every `0.25 s`, visible across `PLAY`, `DRAFT`, and `END`):
  **`FPS 60 | 16.7 MS | ATLAS 43 | FX 12/72`**
  Passing `qa_fps=1` **alone** does **not** set `sim.qa_run = true` (allowing real runs to be profiled without disabling End-Screen Core UI or sharing; `result_share.js` strips all `qa_*` params from copied challenge links).
- **`qa_core=brass|glass|bastion|surge`** — Forces `sim.core` for the session (`sets sim.qa_run = true`).
- **`qa_unlock=1`** — Treats all `4` Idol Cores as unlocked in the End-Screen selector for the session (`sets sim.qa_run = true`, never persisted).
- **`qa_hints=1` / `qa_hints=0`** — `1` forces onboarding `hints_done = false` for the session; `0` suppresses onboarding hints (`does not set qa_run` on its own, but skips persisting `hints_done` if `qa_hints` was overridden).

---

## 6. Tuning

All M1–M4 gameplay constants in `game/scripts/tuning.gd` remain unchanged unless listed below:

| Group | Parameter | Exact M5 Value | Formula / Rule |
|---|---|---|---|
| **Hit-Stop** | Parry / Boss Parry / Heavy Slam | `0.05 s` / `0.07 s` / `0.035 s` | `0.035 s` applies to `SAW` core-slam kills & direct exposed Boss core slams (`0.0 s` on `POT`/`SKULL`) |
| **Screen Shake** | Max Offset / Decay | `10.0 px` / `36.0 px/s` | Impulses: Wall/Pillar `2.5`, Launch/Pot `3.5`, Saw/Fuse/AoE `5.5`, Hit Taken `6.5`, Parry `7.5`, Boss Parry/Kill `10.0`; `0.0` outside `PLAY` |
| **FX Pools** | Particle / Label Pool Caps | `72` `Sprite2D` / `24` `Label` | Pre-allocated in `art.reset()`; ring-buffer recycle; `0.06 s` per-enemy popup coalescing |
| **Atlas** | Max Packed Sprite / Sheet / Gutter | `<= 256×256` / `2048×2048` / `2 px` | Built once in `Art._ready()` via `ImageTexture` + `AtlasTexture`; bowls & backdrop excluded |
| **Core 0** | **Brass Idol** (`BRASS`) | `1.00×` all stats | Unlocked by default (`player_core.png`); `3,500` Start RPM |
| **Core 1** | **Glass Idol** (`GLASS`) | `2.00×` RPM gain, `1.85×` loss, `1.25×` drain | Unlocks at `peak >= 6,000` or `kills >= 25`; grace refund restores `1.00×` loss + `2.00×` parry gain |
| **Core 2** | **Bastion Idol** (`BASTION`) | `0.65×` loss, `0.85×` drain, `1.35×` slam/parry dmg, `0.32 s` parry, `0.90×` launch, `0.80×` gain | Unlocks at `bosses_slain >= 1` or `parries >= 5` |
| **Core 3** | **Surge Idol** (`SURGE`) | `1.22×` launch, `0.55 s` launch CD, `1.00 s` reward window, `1.20×` weapon dmg, `0.80×` slam dmg, `1.20×` drain, `1.25×` loss | Unlocks at `bosses_slain >= 2` or `active_alloys >= 2` |
| **Onboarding** | Hint Rects (`PLAY` / `DRAFT`) | `Rect2(100, 120, 520, 68)` / `Rect2(80, 104, 560, 52)` | Hint 1 idle re-show `4.5 s`; Hint 2 max display `6.5 s`; Hint 3 sets `hints_done = true` on Draft pick |
| **End Cores** | Banner / 4 Cards / Info | `y = 22..52` / `y = 58..168` (`152×110`) / `y = 174..222` | `END_TITLE` `Rect2(28, 232, 664, 68)`, `END_STATS` `Rect2(110, 304, 500, 176)`, `RESTART_CENTER = (360, 920)` |
| **FPS Overlay** | `?qa_fps=1` Bounds & Cadence | `Rect2(20, 1236, 440, 32)` / `0.25 s` | Hidden by default; format `FPS %d \| %.1f MS \| ATLAS %d \| FX %d/%d` |
| **Size Budget** | Game Web Pack / Disk PNGs | `< 3.5 MB` (`< 5 MB` cap) / `< 2.5 MB` | Measured across all exported files excluding upstream `index.wasm`, plus `game/assets/**` bytes |

### Multi-Core Headless Balance Targets (`balance_sim.gd` & `run_tests.gd`)
1. **Brass Baseline (`Core.BRASS`, `SEEDS = [1..12]`):** Preserves all M3/M4 targets (`idle == 0/12` wins & `0/12` Overdrive; staged Bowl 2/3 idle `>= 10/12` toppled & `0/12` Overdrive; `simple` reaches Boss 1 `>= 8/12` and clears `<= 6/12`; `skilled` clears `>= 9/12`, `>= simple + 4`, Boss avg `>= 3.5 s`).
2. **Unlockable Cores (`GLASS`, `BASTION`, `SURGE`, `SEEDS = [1..12]`):**
   - **Opening 1-Shot Invariant:** On all `4` Cores, a `1.0`-strength center launch at `tick 0` (`3,500 RPM`) shatters a Bowl 1 Clay Pot at `r = 220 px` in 1 hit and refunds `launch_cd = 0.0 s`.
   - **Anti-Idle Invariant:** `idle` bot achieves **`0 / 12` Gauntlet wins**, **`0 / 12` Boss 1 kills**, and **`0 / 12` Overdrive (`peak < 10,000 RPM`)** on every Core (proving `Glass Idol`'s `2.0×` gain cannot be AFK-farmed).
   - **Mastery Viability:** `skilled` bot (updated to pass `sim.core` into launch/body-damage estimates) clears the full 3-Bowl Gauntlet in **`>= 8 / 12` seeds** on every Core (`GLASS`, `BASTION`, `SURGE`).

---

## 7. Out of M5

- Audio, procedural spin-hum synthesizer, music, and impact SFX (deferred to a dedicated audio milestone)
- Start screen, title menu, settings modal, or pause menu (`0.0 s` instant drop-in remains sacred)
- Currency shops, multi-rank stat-grind trees, or permanent power inflation (Cores are horizontal risk/reward playstyles, not "+5% HP" upgrades)
- Online leaderboards, backend accounts, or cloud saves beyond browser `localStorage`
- Custom C++ SCons recompilation of Godot's stock `index.wasm` export template or CI workflow edits outside `game/`
- Native Android / iOS store packaging and haptic vibration APIs

---

## 8. Acceptance

Every item below is verifiable directly on the live web build via short Playwright/CDP checks, URL hooks, `localStorage` reads, network byte inspection, and screenshots:

1. **Instant Drop-In & Contextual First-Run Onboarding:** Opening the game in a fresh browser profile (or with `?qa_hints=1`) boots straight into `BOWL 1/3` (`0:24`) with **zero start menu** and shows **Hint 1** (`PULL BACK & RELEASE TO LAUNCH` + icon) above the bowl without blocking touch input; completing one pull-launch dismisses Hint 1, **Hint 2** (`TAP JUST BEFORE CLASH TO PARRY` + icon) appears on Saw-Top spawn/clash, and **Hint 3** (`TAP SOCKET TO AIM ALLOYS  |  DUPLICATES FUSE` + icon) appears in Draft 1 (`12.0 s`), after which picking a card sets `hints_done: true` in `localStorage["deadspin_meta_v1"]` and a clean reload hides the hints.
2. **Pull-Launch Power Readability & Kill-Refund Feedback:** Holding a pull-drag scales and brightens the `4` `vfx_aim_chevron` aim markers (turning gold `#FFE082` near full pull), releasing spawns trailing slipstream chevrons behind the top, and shattering an opening Clay Pot immediately restores the bottom-left `LAUNCH` pill to full cyan readiness (`LAUNCH READY!` flash).
3. **Hit-Stop, Screen Shake & All-Enemy Shatter Particles:** Using `?qa_bowl=1&qa_phase=boss&qa_god=1` (or live Bowl 1 play), clashes and enemy/minion kills emit multi-streak sparks and tinted shrapnel fragments, active impacts visibly offset the arena bowl while HUD labels remain stationary (`0` shake on Draft/End modals), and landing a Spark-Parry displays an expanding shockwave ring plus a floating **`PARRY! +900`** / **`BOSS PARRY! +1200`** callout.
4. **End-Screen 4-Core Selector & Layout Integrity:** Reaching the End Screen renders the `4` Idol Core buttons (`BRASS`, `GLASS`, `BASTION`, `SURGE`) with their sprites in the top band (`y < 230`) cleanly separated from `TOPPLED!` / `GAUNTLET CLEARED!`, run stats, the 6-socket ring, share buttons, and `SPIN AGAIN` at `(360, 920)`. Tapping a locked Core in a fresh profile displays its `LOCKED:` requirement; with `?qa_unlock=1`, tapping `GLASS`, `BASTION`, or `SURGE` marks it `EQUIPPED` and tapping `SPIN AGAIN` starts Bowl 1 visibly rendering that Core's sprite on the player top.
5. **Browser Meta-Progression Persistence & Glass Idol `2x` Rules:** Unlocking/selecting a Core in a non-QA session (`deadspin_meta_v1` in `localStorage`) persists across a full page reload and equips that Core on boot. Playing **Glass Idol** (`?core=glass` or selected unlocked Core) grants **`2x` RPM** (`+600 RPM` on an opening Clay Pot kill vs `+300` on Brass, and `+700 RPM` on Draft pick vs `+350`), renders `core_glass.png` + `"GLASS IDOL"` on the downloaded `Save PNG` result card, and `Copy Challenge Link` includes `core=glass` (while stripping any `qa_*` flags).
6. **Opt-In Debug FPS & Runtime Atlas Overlay (`?qa_fps=1`):** Default URLs show **no** FPS counter; opening with `?qa_fps=1` renders the bottom-left diagnostic pill (`FPS <n> | <ms> MS | ATLAS <count> | FX <active>/72`) with **`ATLAS >= 30`** confirming runtime sprite atlas packing.
7. **Web Bundle Size Budget & Error-Free Mobile Execution:** Measuring the served build confirms the project-authored web download (`index.pck` + `index.html` + `index.js` + icons + worklets, reported separately from stock Godot `index.wasm`) totals **`< 5,000,000` bytes (`< 5 MB`)**, `game/assets/**` PNGs total **`< 2,500,000` bytes`**, zero `pageerror` / `console.error` / Godot `ERROR:` lines occur, and active Bowl 3 combat (`?qa_bowl=3&qa_god=1&qa_fps=1`) runs cleanly within the bounded `FX <= 72` pool.
