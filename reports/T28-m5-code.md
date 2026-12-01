# T28 — M5 Code Report: Game Feel, Idol Cores, Onboarding & Web Performance

## Summary of Changes

1. **Tactile Game Feel ("Juice You Can See Muted") (`physics_sim.gd`, `art.gd`, `hud.gd`):**
   - **Tiered Deterministic Hit-Stop & Hit Flash:** Added `T.HEAVY_SLAM_HIT_STOP = 0.035 s` (`2` ticks) on `Crimson Saw-Top` core body-slam kills and exposed Boss core slams while keeping `Clay Pot` and `Skull-Top` kills at `0.0 s` hit-stop. Direct non-DoT hits flash enemy/boss sprites to warm white-gold `Color(1.75, 1.70, 1.45)` for `0.06 s`.
   - **Modal-Safe Arena Screen Shake:** Added damped high-frequency trauma offset (`shake_px <= 10.0 px`, `36.0 px/s` decay) to `bowl` and `dynamic` during `Phase.PLAY` (including during hit-stop freeze frames) with `1.03×` overscaled `bg_pedestal.png` (`742×1318`) and stationary `hud`. Snaps immediately to `(0, 0)` outside `Phase.PLAY` so Drafts, End Screens, `ResultCard` captures, and pixel classifiers never jitter.
   - **All-Class Shatter Shrapnel & Clearer Gesture Signals:** Pooled particles emit directional slash streaks on `impact` and distinct debris bursts for `POT`, `SKULL`, `SAW`, and Bosses (`REGENT` / `GOLIATH` / `GEMINI`). Pull-drags scale aim chevrons (`0.85×..1.22×`), widen spacing (`30..40 px`), and shift from cyan to specular gold (`#FFE082`) at `>= 85%` pull; `launched` spawns trailing slipstream chevrons; `launch_refunded` pulses a cyan-gold ring and flashes `"LAUNCH READY!"` on the HUD; active parry spins/pulses `vfx_parry_ring`; Spark-Parries emit `"PARRY! +%d"` / `"BOSS PARRY! +%d"` callouts and pulse `speed_label` (`"-200 RPM"` shrink ring on whiff); `player_hit` flashes `speed_label` coral-red.

2. **4 Playable Idol Cores, Browser Persistence & `&core=` Sharing (`tuning.gd`, `physics_sim.gd`, `run_seed.gd`, `main.gd`, `hud.gd`, `result_card.gd`, `result_share.js`):**
   - Implemented `enum Core { BRASS = 0, GLASS = 1, BASTION = 2, SURGE = 3 }` with all deterministic stat modifiers (`Glass`: `2.00×` positive gains with `1.00×` grace loss refund, `1.85×` loss, `1.25×` drain; `Bastion`: `0.65×` loss, `0.85×` drain, `1.35×` slam/parry damage, `0.32 s` parry window, `0.90×` launch, `0.80×` gain; `Surge`: `1.22×` launch, `0.55 s` launch CD, `1.00 s` reward window, `1.20×` Rim Weapon/Alloy damage, `0.80×` slam damage, `1.20×` drain, `1.25×` loss) while keeping `REFORGE_COST` (`-300`) and `PARRY_WHIFF` (`-200`) flat.
   - Verified the opening Bowl 1 Clay Pot 1-shot invariant (`>= 52` post-friction center-launch damage at `3,500 RPM` and immediate `launch_cd = 0.0 s` refund) across all 4 Cores.
   - Added `deadspin_meta_v1` persistence (`window.localStorage` via `try/catch` in `result_share.js` on Web, `user://meta_v1.json` on native, strictly isolated from `headless` and `qa_run` sessions), End-Screen 4-Core selector (`end_cores` in `y = 22..222` above `END_TITLE` at `Rect2(28, 232, 664, 68)`), Core swap fallback (`core_texture()` falls back to `player_core.png` until T27 assets merge), `ResultCard` Core subtitle (`"<CORE NAME>  |  SEED <seed>  |  <date> UTC"`), `?core=<slug>` URL parsing, and `Copy Challenge Link` (`core=<slug>` when non-Brass, stripping all `qa_*` query parameters).

3. **Zero-Menu Contextual Onboarding (`hud.gd`, `main.gd`):**
   - Implemented `MOUSE_FILTER_IGNORE` banners at `Rect2(100, 120, 520, 68)` in `PLAY` and `Rect2(80, 104, 560, 52)` in `DRAFT` for **Hint 1** (`PULL BACK & RELEASE TO LAUNCH`, including `4.5 s` zero-launch idle nudge), **Hint 2** (`TAP JUST BEFORE CLASH TO PARRY (+900 RPM)` on Saw spawn / Boss arrival / unparried clash), and **Hint 3** (`TAP SOCKET TO AIM ALLOYS  |  DUPLICATES FUSE` in Draft 1), persisting `hints_done = true` upon the first Draft pick.

4. **Runtime Sprite Atlas, Zero-Allocation FX Pools & `?qa_fps=1` (`art.gd`, `hud.gd`, `run_seed.gd`):**
   - `Art._ready()` shelf-packs all available `<= 256×256` sprites with a `2 px` transparent gutter onto a single `2048×2048` `Image.FORMAT_RGBA8` `ImageTexture` wrapped in `AtlasTexture` regions (`37` sprites packed in this pre-merge worktree; `43` once T27's `6` small PNGs merge), leaving `> 256 px` world bowls/backdrop standalone and touching zero `game/assets/*.import` files. Missing pre-merge sprites log once per path via `print("WARNING: Missing sprite: ...")` on stdout rather than `push_warning()` because Godot's Emscripten shell routes `stderr` warnings to `console.error`, which browser smoke CI treats as a hard error.
   - `Art.reset()` pre-allocates `72` `Sprite2D` particle slots and `24` `Label` popup slots updated in flat loops inside `Art.sync()` (`0` mid-combat `Sprite2D.new()`, `Label.new()`, `create_tween()`, or `queue_free()` allocations), with `0.06 s` per-enemy direct-damage popup coalescing.
   - Extended `RunSeed.parse_qa()` with `qa_fps=1`, `qa_core=`, `qa_unlock=1`, and `qa_hints=1|0`, rendering `FPS %d | %.1f MS | ATLAS %d | FX %d/72` at `Rect2(20, 1236, 440, 32)` when `qa_fps=1`.

---

## Multi-Core Headless Balance Results (`SEEDS = 1..12`)

| Core & Policy | Spec Target | Observed (`12` Seeds) | Notes |
|---|---|---|---|
| **Brass** `idle` | `0/12` wins, `0` Boss 1 kills, `0` Overdrive | **`0/12` wins, `0` Boss 1 kills, `0/12` Overdrive** | Max peak `3,647 RPM`, mean `18.22 s`; staged Bowl 2 & 3 `12/12` toppled |
| **Brass** `simple` | Boss 1 reach `>= 8/12`, wins `<= 6/12` | **`12/12` Boss 1 reach, `0/12` wins** | `5/12` slay Bone Regent; mean `58.87 s` |
| **Brass** `skilled` | Wins `>= 9/12` (`>= simple + 4`), Boss avg `>= 3.5 s` | **`12/12` wins, `12/12` Overdrive, `12/12` Fusion & Alloy** | Mean clear `98.81 s`; Boss 1/2/3 fight means `8.60 / 9.75 / 8.52 s` |
| **Glass** `idle` / `skilled` | `0/12` idle wins & OD / `>= 8/12` skilled wins | **`0/12` idle (`3,876` max RPM) / `12/12` skilled wins** | Skilled averages `87.92 s` in Overdrive (`98.44 s` mean clear) |
| **Bastion** `idle` / `skilled` | `0/12` idle wins & OD / `>= 8/12` skilled wins | **`0/12` idle (`4,025` max RPM) / `12/12` skilled wins** | Skilled clears `12/12` in `96.63 s` mean |
| **Surge** `idle` / `skilled` | `0/12` idle wins & OD / `>= 8/12` skilled wins | **`0/12` idle (`3,500` max RPM) / `12/12` skilled wins** | Fastest skilled clears (`93.89 s` mean) |

---

## Web Export Size & Performance Measurements

### Release Web Export Breakdown (Godot 4.7, `Web` Preset)

| Artifact | Uncompressed Bytes | Gzip (`-9`) Bytes | Brotli (`q=6`) Bytes | Budget / Notes |
|---|---:|---:|---:|---|
| `index.pck` (game scripts, scenes, sprites) | `2,312,252` (`2.31 MB`) | `2,282,486` (`2.28 MB`) | `2,300,186` (`2.30 MB`) | Project game pack |
| `index.js` + `index.html` + icons + worklets | `334,618` (`0.33 MB`) | `111,614` (`0.11 MB`) | `107,670` (`0.11 MB`) | Web shell & glue |
| **Project-Authored Web Bundle Total** | **`2,646,870` (`2.65 MB`)** | **`2,394,100` (`2.39 MB`)** | **`2,407,856` (`2.41 MB`)** | **`PASS` (`< 3.5 MB` target, `< 5.0 MB` cap)**; `+43.1 KB` vs. M4 (`2,603,750 B`) |
| `index.wasm` (stock prebuilt Godot runtime) | `39,514,754` (`39.51 MB`) | `10,153,810` (`10.15 MB`) | `8,182,023` (`8.18 MB`) | Fixed upstream template (HTTP-cached across deploys) |
| `game/assets/**` (`41` pre-T27 PNGs on disk) | `2,735,608` (`2.74 MB`) | — | — | Untouched in T28 (`0` `.png`/`.import` diffs); T27 optimizes `world/*.png` + adds `6` M5 PNGs `< 2.5 MB` |

### Runtime Atlas & Frame-Time Observations
- **Runtime Sprite Atlas (`Art._ready()`):** Packs all `37` currently present `<= 256×256` sprites (`ATLAS 37` on `?qa_fps=1`; ready for `ATLAS 43` once T27's `6` PNGs land) onto a single shared `2048×2048` RGBA8 `ImageTexture`, eliminating per-sprite GL texture binds across dynamic arena draws while keeping `bg_pedestal.png` and `arena_bowl*.png` standalone.
- **Zero-Allocation Combat Loop & Bowl 3 Stress Run:** Rendering `180` active Bowl 3 combat frames (`?qa_bowl=3&qa_god=1&qa_fps=1`) under OpenGL (`gl_compatibility` via Xvfb software rasterizer) completed in `116.66 ms` total (**`0.65 ms/frame`**, well inside the `16.67 ms` `60 FPS` budget), with `effects` child count remaining constant at `96` (`72` pooled `Sprite2D` + `24` pooled `Label`, `FX <= 72`).
- **End-Screen Classifier & ResultCard Verification:** Rendered `720×1280` End-Screen frames under OpenGL confirmed `TOPPLED!` (even with the gold `"CORE UNLOCKED: GLASS IDOL!"` banner at `y = 22..52`) produces `title_red = 40, title_gold = 0` inside `y = 280..420`, `GAUNTLET CLEARED!` produces `title_gold = 90, title_red = 0`, and `ResultCard.render()` outputs a valid `720×900` PNG (`324,295 B`) displaying `"GLASS IDOL  |  SEED 20261201  |  2026-12-01 UTC"`.

---

## Verification

- **Headless Godot Suite (`run_tests.gd`):** Passed **`643` checks with `0` failures** (up from `457` in M4), covering M1–M4 regressions plus all 4 Idol Cores, opening Pot 1-shot math, `deadspin_meta_v1` JSON parsing & unlock thresholds, extended `?qa_*` & `?core=` URL hooks, tiered hit-stop, modal-safe screen shake, `72`/`24` FX pool recycling, `60 ms` popup coalescing, 3-step onboarding hints, End-Screen 4-Core selector layout & equipping, runtime sprite atlas packing (`ATLAS >= 30`), and 12-seed balance runs across all 4 Cores.
- **Browser Helper Suite (`result_share_test.mjs`):** Passed all Node VM checks covering `&core=` link generation, Brass default omission, full `qa_*` query stripping, clipboard fallback dialogs, and `localStorage` meta persistence/blocked-storage resilience.

```sh
godot --headless --path game --import
godot --headless --path game -s res://tests/run_tests.gd
node game/tests/result_share_test.mjs
```
