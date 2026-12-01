# T26 — M5 Design Report: Web Polish, Idol Cores, Onboarding & Performance

## Summary of Deliverables
- [docs/design-m5.md](../docs/design-m5.md) — Complete M5 specification covering `Scope`, `Game feel`, `Cores`, `Onboarding`, `Performance`, `Tuning`, `Out of M5`, and screenshot/script-verifiable `Acceptance` criteria.
- [docs/assets-m5.md](../docs/assets-m5.md) — M5 visual style guide, reusable M1 prompt prefix, `color_type = 6` PNG gate rules, in-place `world/*.png` optimization budget (`< 2.5 MB` across all 47 sprites), and `6` new `8-bit RGBA` assets (`3` unlockable Idol Cores + `3` onboarding hint icons).
- [docs/roles/designer.md](../docs/roles/designer.md) — Updated designer memory with M4–M5 conventions, automated-QA pixel invariants, parallel art/code merge rules, and multi-core opening-launch math.

## Key Design Decisions

1. **First-Minute Muted-Clip Readability (`Game feel`):**
   - **Surgical Hit-Stop:** Keeps `0.05 s` regular Spark-Parry and `0.07 s` Boss Spark-Parry freezes, and adds `0.035 s` heavy-slam hit-stop on `Crimson Saw-Top` core-slam kills and exposed Boss core slams while keeping `Clay Pot` and `Skull-Top` shatters at `0.0 s` freeze so multi-kill slingshot chains stay rapid and existing M1 frame-1 unit checks remain exact.
   - **Modal-Safe Trauma Shake:** Applies up to `10.0 px` damped high-frequency offset (`36.0 px/s` decay) to `bowl` and `dynamic` during `Phase.PLAY` (with `1.03×` overscaled `bg_pedestal` and stationary `hud`), snapping immediately to `(0, 0)` outside `Phase.PLAY` so Drafts, End Screens, `ResultCard` captures, and `tools/playtest.mjs` pixel classifiers never jitter.
   - **Zero-New-Art Impact Particles & Clearer Gesture Signals:** Reuses `vfx_spark_burst.png`, `vfx_pot_shard.png`, `vfx_aim_chevron.png`, `vfx_parry_ring.png`, and `vfx_synergy_nova.png` in a pre-allocated pool so `POT`, `SKULL`, `SAW`, and all `3` Bosses burst distinct shrapnel, pull-drags escalate chevron scale/gold color with strength, launches leave trailing slipstream wakes, kill cooldown refunds flash `LAUNCH READY!`, and Spark-Parries spawn floating `PARRY! +900` / `BOSS PARRY! +1200` callouts.

2. **4 Playable Idol Cores Without Menus (`Cores`):**
   - **Starter + 3 Horizontal Risk/Reward Unlocks:**
     - `0` **Brass Idol** (`player_core.png`, always unlocked): `1.00×` baseline (`100%` M1–M4 test compatibility and `playtest.mjs` gold-hub tracking).
     - `1` **Glass Idol** (`core_glass.png`, unlocks at `peak >= 6,000 RPM` or `kills >= 25`): `2.00×` positive RPM gains (`+600` Pot kill, `+1,800` Parry, `+700` Draft bolt), `1.85×` contact/hazard loss, `1.25×` passive drain (`1.00×` grace-parry loss refund so proactive and grace parries net identical spin). Unlock threshold sits cleanly above the 12-seed `idle` ceiling (`max 3,647 RPM`, `19` kills) while unlocking inside 1–2 active runs.
     - `2` **Bastion Idol** (`core_bastion.png`, unlocks at `bosses_slain >= 1` or `parries >= 5`): `0.65×` contact/hazard loss, `0.85×` drain, `1.35×` core slam/parry damage, `0.32 s` parry window, `0.90×` launch speed, `0.80×` RPM gain.
     - `3` **Surge Idol** (`core_surge.png`, unlocks at `bosses_slain >= 2` or `>= 2` active Alloys): `1.22×` launch speed, `0.55 s` launch CD, `1.00 s` active weapon reward window, `1.20×` weapon/Alloy damage, `0.80×` core slam damage, `1.20×` drain, `1.25×` contact loss.
   - **Exact Opening 1-Shot Math Across All 4 Cores:** Because linear drag removes `k * travel ≈ 385 px/s` across the `154 px` initial center-to-Pot distance at `3,500 RPM`, each Core's `(launch_mult, slam_mult)` pair was verified to deal `>= 52` impact damage (`52–53+` vs. `50 HP` Bowl 1 Clay Pot).
   - **End-Screen Selector & Viral `&core=` Links:** Placing the 4-Core selector in `y = 22..224` on `end_screen` (above `END_TITLE` at `y = 232..300`, separate from `end_icons`) preserves zero-menu instant boot, keeps `Phase.PLAY` 100% free of HUD buttons that could steal combat taps, avoids `playtest.mjs`'s `y = 280..420` `titleGold`/`titleRed` band, and lets `Copy Challenge Link` share `&core=glass` runs with friends.

3. **3 Contextual First-Run Hints (`Onboarding`):**
   - `MOUSE_FILTER_IGNORE` banners at `Rect2(100, 120, 520, 68)` in `PLAY` and `Rect2(80, 104, 560, 52)` in `DRAFT` teach `Pull & Release to Launch` -> `Tap to Parry` -> `Tap Socket / Fuse Duplicates` without pausing gameplay or intercepting touches, then persist `hints_done: true` in `localStorage["deadspin_meta_v1"]`.

4. **Parallel-Safe Runtime Atlas, Pooling & Honest Web Budget (`Performance`):**
   - **Measured Baseline:** Exporting the current M4 project produces `2,603,750 B` raw (`2,351,987 B` gzip) across all project-authored web files (`index.pck` = `2.27 MB`, `index.js`, `index.html`, icons, worklets) alongside stock prebuilt Godot 4.7.2 `index.wasm` (`39.5 MB` raw / `10.15 MB` gzip / `8.18 MB` brotli), while `game/assets/` totals `2,775,291 B` (`1.83 MB` in `world/*.png`).
   - **Actionable Budget & Conflict-Free Architecture:** T27 optimizes `world/*.png` in-place (preserving `color_type = 6` 8-bit truecolor RGBA so `verify.mjs` `png-assets` passes) to bring all 47 source PNGs `< 2.5 MB` and keep the project-authored web bundle `< 3.5 MB` (`< 5 MB` hard cap). T28 builds a single `2048×2048` runtime `ImageTexture` + `AtlasTexture` sheet in `Art._ready()` for all `<= 256×256` sprites (`0` edits to `game/assets/*.import`, preventing parallel branch merge conflicts with T27), pools `72` `Sprite2D` particles and `24` `Label` popups (`0` mid-combat `Tween`/`queue_free` churn), and exposes `FPS | MS | ATLAS | FX` behind `?qa_fps=1`.

5. **100% Observable QA Acceptance Criteria (`Acceptance`):**
   - Addressing the `NOT OBSERVED` lessons from T18 and T23, every clause in M5's 7 acceptance items can be verified directly in short headless browser sessions via `?qa_fps=1`, `?qa_unlock=1`, `?qa_core=glass`, `?qa_hints=1`, `?qa_bowl=`, `localStorage`, and served file byte checks.
