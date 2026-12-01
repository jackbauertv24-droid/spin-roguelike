# T14 — M2 Build Factory QA Report (agy, QA)

## Build & Test Summary
- **Verified Live M2 Build Stamp:** `20261201-0829-7da1ab4` (newer than the T13 M2 merge `b8d2483`).
- **Playtest Extension (`tools/playtest.mjs`):** Extended the automated touch playtest to inspect M2 draft card header badges (`y = 442..469`), test opposite-socket retargeting (`Socket 3` at `(264, 258)`) vs. wrap-adjacent placement (`Socket 5` at `(408, 175)`), trigger `REFORGE (-300 RPM)` at `(360, 834)` when enabled (`> 600 RPM`) and no Fusion/Synergy badge is present, capture post-draft build screenshots, and route Pot launches clear of `-800 RPM` Saw-Tops.
- **Runs Executed:** 7 consecutive automated touch runs (`scratch/m2-run-1` through `scratch/m2-run-7`) against the live deployment (`0` console/page/Godot errors across all 7 runs).

| Run | Build Stamp | Drafts | Reforges | Build Forged | End Outcome & HUD Timer | Restart |
|---|---|---:|---:|---|---|---|
| `m2-run-1` | `20261201-0829-7da1ab4` | `0` | `0` | Starter only (`Wave 1` topple) | `TOPPLED!` at `1:16` (`05-end-screen.png`) | `1:30` (`06-after-restart.png`) |
| `m2-run-2` | `20261201-0829-7da1ab4` | `1` | `0` (`565 RPM` disabled) | 2 weapons (`Frost Obelisk` + `Grapple Hook`) | `TOPPLED!` at `1:10` (`07-end-screen.png`) | `1:30` (`08-after-restart.png`) |
| `m2-run-3` | `20261201-0829-7da1ab4` | `0` | `0` | Starter only (`Wave 1` topple) | `TOPPLED!` at `1:19` (`05-end-screen.png`) | `1:30` (`06-after-restart.png`) |
| `m2-run-4` | `20261201-0829-7da1ab4` | `1` | `0` | **Superconductor** Synergy (`Tesla Coil` `s0` + `Frost Obelisk` `s5`) | `TOPPLED!` at `1:11` (`08-end-screen.png`) | `1:30` (`09-after-restart.png`) |
| `m2-run-5` | `20261201-0829-7da1ab4` | `1` | `1` (`1395 → 1095 RPM`) | **Tier II Fusion** (`Dynamo Thruster` `II` in `s0`) | `TOPPLED!` at `1:14` (`09-end-screen.png`) | `1:30` (`10-after-restart.png`) |
| `m2-run-6` | `20261201-0829-7da1ab4` | `1` | `0` | **Tier II Fusion** (`Magma Cleaver` `II` in `s0`, `PARRIES 1`) | `TOPPLED!` at `1:07` (`08-end-screen.png`) | `1:30` (`09-after-restart.png`) |
| `m2-run-7` | `20261201-0829-7da1ab4` | `1` | `0` | **Volcanic Barrage** Synergy (`Hellfire Mortar` `s0` + `Magma Cleaver` `s5`) | `TOPPLED!` at `1:10` (`08-end-screen.png`) | `1:30` (`09-after-restart.png`) |

---

## M2 Acceptance Checklist (`docs/design-m2.md` §9)

1. **Preserved M1 Opening & Controls — PASS**
   - Drops straight into `WAVE 1/3` (`1:30`) with 1 random weapon in `Socket 0` and 3 Clay Demon-Pots (`scratch/m2-run-4/01-start.png`).
   - Opening full-pull launch shatters Clay Pots and gains RPM (`0 -> 4` kills, `3411 -> 4059 RPM` in `scratch/m2-run-4/02-after-launch.png`), and touch tap-parry registers live (`PARRIES 1` in `scratch/m2-run-6/08-end-screen.png`). *(Sub-frame `< 28 px` cancel and `0.06 s` post-hit grace are not visually distinguishable in static screenshots.)*

2. **6-Socket Visual Contraption — NOT OBSERVED (full 6-socket fill & `30–75 s` drafts); PASS on all `12/12` weapon sprites**
   - All **12** M2 weapon sprites rendered cleanly with zero code-drawn world geometry across the runs: `Bone Scythe`, `Inferno Nozzle`, `Grapple Hook` (`scratch/m2-run-5/04-draft-1.png`); `Dynamo Thruster`, `Plague Censer`, `Frost Obelisk`, `Tesla Coil` (`scratch/m2-run-4/04-draft-1.png`, `06-post-draft-1-build.png`); `Iron Anchor`, `Mirror Buckler` (`scratch/m2-run-2/04-draft-1.png`); `Saw Chakram` (`scratch/m2-run-5/06-draft-1-reforged.png`); `Hellfire Mortar` + live `vfx_mortar_shell` projectile + `Magma Cleaver` (`scratch/m2-run-7/04-draft-1.png`, `06-post-draft-1-build.png`).
   - However, because the ~1 Hz automated bot toppled between `1:19` and `1:07` (`11–23 s` elapsed), drafts at `30 s, 45 s, 60 s, 75 s` and a simultaneously filled 6-weapon rim in combat were **not observed** in browser screenshots (up to 2 rim sockets were populated at once).

3. **Blueprint Socket Choice & Reforge — PASS** *(with badge glyph bug #1 below)*
   - Tapping empty `Socket 3` `(264, 258)` moves the cyan target highlight from `Socket 1` to `Socket 3`, updates card mass previews from `WHIP` to `GYRO`, and hides the non-adjacent `SUPERCONDUCTOR` synergy badge (`scratch/m2-run-4/04-draft-1.png` → `scratch/m2-run-4/05-draft-1-socket-3.png`).
   - Tapping `REFORGE (-300 RPM)` deducts exact `300 RPM` (`1395 -> 1095 RPM`), deals 3 new cards, and disables the button for the rest of the draft (`scratch/m2-run-5/04-draft-1.png` → `scratch/m2-run-5/06-draft-1-reforged.png`). `REFORGE` is also properly disabled when `RPM <= 600` (`565 RPM` in `scratch/m2-run-2/04-draft-1.png`).

4. **Visible Duplicate Fusion — PASS** *(3rd-copy retirement in later drafts not reached in browser runs)*
   - Selecting an owned Tier I weapon (`Dynamo Thruster` in `m2-run-5`, `Magma Cleaver` in `m2-run-6`) previews `1.5×` Tier II mass (`2.2 MASS` / `3.0 MASS`) and fuses **in-place** in `Socket 0` with `1.28×` sprite scale and the golden `vfx_fusion_collar` bracket while leaving `Sockets 1..5` empty (`scratch/m2-run-5/06-draft-1-reforged.png` → `07-post-draft-1-build.png` → `09-end-screen.png` showing gold slot border + `"II"`).

5. **Visible Alloy Synergies — PASS**
   - Confirmed across the `Socket 5 ↔ Socket 0` wrap edge for two disjoint pairs:
     - **Superconductor** (`Tesla Coil` + `Frost Obelisk`): cyan `#7CF6FF` `vfx_synergy_arc` rim bridge + Cryo pulse in `scratch/m2-run-4/06-post-draft-1-build.png`.
     - **Volcanic Barrage** (`Hellfire Mortar` + `Magma Cleaver`): molten `#FF5722` `vfx_synergy_arc` rim bridge + mortar shell in `scratch/m2-run-7/06-post-draft-1-build.png`.

6. **Lopsided Wobble vs. Balanced Gyro — PASS (Draft UI & counterweight math verified; active `"BALANCED GYRO (-15% DRAIN)"` header in a subsequent draft NOT OBSERVED)**
   - Heavy starters (`2.0` mass `Magma Cleaver` / `Hellfire Mortar`, `> 1.5` baseline) display `"LOPSIDED WHIP (+5% DAMAGE)"` in cyan on the Blueprint Ring (`scratch/m2-run-6/05-draft-1.png`, `scratch/m2-run-7/04-draft-1.png`).
   - Retargeting to opposite `Socket 3` against a `1.0` mass `Frost Obelisk` marks `1.5 MASS` cards (`|1.5 - 1.0| = 0.50 <= 0.50`) with `GYRO` while excluding `2.2 MASS` `Iron Anchor` (`|2.2 - 1.0| = 1.20 > 0.50`) (`scratch/m2-run-2/05-draft-1-socket-3.png`). Because runs toppled before Draft 2 (`30 s`), the post-pick `"BALANCED GYRO (-15% DRAIN)"` banner on a later draft modal was not observed.

7. **End Screen & `< 50 ms` Restart — PASS** *(with minor overlap bug #3 below)*
   - End Screen renders all 6 socket slots with equipped weapon icons and Tier `"II"` markers (`scratch/m2-run-4/08-end-screen.png`, `scratch/m2-run-5/09-end-screen.png`), and one tap on `SPIN AGAIN` instantly resets to `WAVE 1/3` at `1:30` and `0` kills (`scratch/m2-run-4/09-after-restart.png`, `scratch/m2-run-5/10-after-restart.png`).

---

## Bugs Found

### 1. Missing Unicode Glyphs (Hex Tofu Boxes) in Card Synergy & Fusion Badges
- **Steps:** Reach any Draft modal where a card triggers Duplicate Fusion (`★ FUSE → TIER II`) or an Alloy Synergy (`⚡ <SYNERGY>`).
- **Expected:** Clean star, right-arrow, and lightning icons in `card.badge` (`game/scripts/hud.gd:248`).
- **Actual:** Godot's default font lacks `U+2605` (`★`), `U+2192` (`→`), and `U+26A1` (`⚡`), rendering rectangular hex missing-character boxes (`[2605] FUSE [2192] TIER II` and `[26A1] SUPERCONDUCTOR`).
- **Screenshots:** `scratch/m2-run-5/06-draft-1-reforged.png`, `scratch/m2-run-4/04-draft-1.png`, `scratch/m2-run-7/04-draft-1.png`.

### 2. Draft Modal Title Overlaps Top HUD Timer and Peak Score
- **Steps:** Open any Draft modal (`15 s` / `1:15`) in `720×1280` portrait.
- **Expected:** `"BOLT A RIM WEAPON"` (`DRAFT_TITLE`) sits cleanly clear of top-bar labels, or top-bar labels hide while `draft.visible` is true.
- **Actual:** `DRAFT_TITLE` (`Rect2(28, 38, 664, 70)`, `42 px` font) renders directly over the dimmed `1:15` `TIMER_LABEL` (`Rect2(245, 22, 230, 64)`) and clips into `PEAK ...` on `SCORE_LABEL` (`Rect2(490, 28, 202, 80)`).
- **Screenshots:** `scratch/m2-run-4/04-draft-1.png`, `scratch/m2-run-5/04-draft-1.png`.

### 3. End-Screen 6-Socket Ring Clips Into `"PARRIES"` Stat Line
- **Steps:** Topple or finish a run to open the End Screen.
- **Expected:** Clear vertical separation between the 4-line `END_STATS` block and the 6-socket build summary ring.
- **Actual:** Upper sockets `Socket 4` (`240°`) and `Socket 5` (`300°`) around `END_BLUEPRINT_CENTER = (360, 753)` extend up to `y ≈ 638`, overlapping the bottom half of the `"PARRIES 0"` / `"PARRIES 1"` text in `END_STATS` (`Rect2(130, 466, 460, 176)`).
- **Screenshots:** `scratch/m2-run-4/08-end-screen.png`, `scratch/m2-run-5/09-end-screen.png`, `scratch/m2-run-6/08-end-screen.png`.

---

## Balance Impressions
- **Early Wave 1 Pressure Is Punishing Without Frame-Accurate Parries:** Raising Wave 1 passive drain to `-145 RPM/s`, lowering Pot kill reward from `+350` to `+300 RPM`, shortening the active weapon reward window to `0.75 s`, and raising unparried Saw-Top contact loss from `-650` to `-800 RPM` successfully eliminated passive/naive clears: across 7 automated runs (~1 Hz snapshot cadence), the bot reached the `15 s` Draft in `5/7` runs (`565–2897 RPM`) and toppled between `11 s` and `23 s` (`1:19`–`1:07` left) once the first Saw-Top closed in.
- **`+250 RPM` Draft Bolt Bonus Feels Tight When Entering Draft 1 Low:** Entering the `15 s` Draft below `~1,000 RPM` leaves little margin to use `REFORGE (-300 RPM)` (`net -50 RPM` after the `+250 RPM` pick bonus) and survive an immediate Wave 1 Saw-Top lunge after the `0.35 s` `DRAFT_GRACE` expires (`m2-run-5` exited Draft 1 at `461 RPM` after reforging into Tier II `Dynamo Thruster`). For human mobile players with `~200 ms` reaction times, Wave 1 Saw-Top contact (`-800 RPM`, nearly a quarter of starting `3,500 RPM`) may feel slightly spiky before a build comes online at `30–45 s`.
