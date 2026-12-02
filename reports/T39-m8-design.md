# T39 — M8 Tutorial Training Bowl Design Report

## Summary

Wrote [docs/design-m8.md](../docs/design-m8.md) specifying DEADSPIN's `60–90 s`, 5-step interactive **Tutorial Training Bowl** and updated [docs/roles/designer.md](../docs/roles/designer.md) with M8 layout, timing, and QA invariants for T41, T42, and T43.

## Key Design Decisions & Rationale

1. **5 Completion-Gated Steps Ending on `"YOU'RE READY"` -> Real Run:**
   - **Step 1 — Smash:** `1` stationary north Clay Pot (`14 HP`) at `(360, 380)` so idle tops never drift into an accidental kill and any valid pull-launch (`>= 28 px`) shatters it in 1 hit, flying `+350 RPM` into `SPIN = LIFE`.
   - **Step 2 — Chain:** `2` stationary Clay Pots at `(220, 430)` and `(500, 430)` with headline `KILLS RELOAD YOUR LAUNCH`, banner `LAUNCH BAR = RELOAD TIMER  |  KILLS REFILL IT INSTANTLY`, and a gold highlight around the bottom-left `LAUNCH` bar snapping back to `100%` (`LAUNCH READY!`) on kill.
   - **Step 3 — Parry:** Spawns `1` Crimson Saw-Top, temporarily locks `Rip-Launch` so the player taps instead of dragging away, displays the 1-line strip `PARRY BAR = COOLDOWN  |  MISTIMED TAP COSTS -200 RPM` at `Rect2(60, 996, 600, 38)`, and drops simulation speed to **`0.30×` (`30%` time scale)** with **`TAP NOW!`** once the lunging Saw-Top enters `d <= 175 px` (`0.257 s` sim travel < `0.28 s` `PARRY_WINDOW`, giving `~1.06 s` of real-time reaction window including `0.06 s` grace under unmodified parry math). Retries cleanly until `1` Spark-Parry lands.
   - **Step 4 — Build:** Starts Steps 1–3 unarmed (`0` auto-weapon interference), then opens the 6-socket Forge Draft (`STEP 4/5 - BOLT A RIM WEAPON`) offering `[SCYTHE, CLEAVER, TESLA]`, hides `REFORGE`, and renders 1 line on Fusion + 1 line on Synergy in a chrome banner at `Rect2(36, 766, 648, 90)`.
   - **Step 5 — Mini-boss:** Spawns a `900 HP` weak Bone Regent (`20 HP` Skull-Tops), calls out **`SKULLS ARE FUEL`** on the `0.60 s` summon, gates Regent `hp >= 180` until the player lands `1` guided `0.30×` **`TAP NOW!`** Boss Spark-Parry (`+1,200 RPM`), and on Regent death displays **`YOU'RE READY!`** (`1.40 s`) before starting a real `BOWL 1/3` run.
2. **Forced First Launch, Skippable Afterwards, End-Screen Replay & QA Hooks:**
   - Persists `tutorial_seen` and `tutorial_done` in `deadspin_meta_v1`. Launch 1 (`not tutorial_seen`) auto-starts forced (`SKIP TUTORIAL` hidden) and saves `tutorial_seen = true`; subsequent unfinished launches, End-Screen replays (`REPLAY TUTORIAL` at `Rect2(200, 1032, 320, 64)`, clear of `SPIN AGAIN` at `(360, 920)`), and `?qa_tutorial=1` display `SKIP TUTORIAL` at `Rect2(536, 22, 156, 48)`, persisting `tutorial_done = true` when skipped or completed.
   - Headless `Main.load_meta()` keeps `tutorial_done = true` unless `?qa_tutorial=1` or a tutorial test helper is invoked so all existing M1–M7 headless tests stay green.
3. **8-Shot CI Storyboard Aligned 1:1 with `T42` Fresh-Eyes Questions:**
   - Defines shots `01`..`08` so every `T42` multiple-choice question (`q1_launch_bar`, `q2_when_parry`, `q3_parry_reward`, `q4_skulls`, `q5_objective` — all `A`) is answered directly by visible pure-ASCII HUD chrome using zero new PNG assets.

## Verification

- Verified `doc-sections`, `deliverables`, `allowed-paths`, `public-content`, and `result-json` gates via `node tools/verify.mjs tasks/T39.json .` and `./tools/check-public.sh`.
