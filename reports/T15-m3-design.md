# T15 — M3 Design Report: Arenas & Bosses

## Summary of Deliverables
- `docs/design-m3.md` — Complete M3 gameplay, UI, and balance specification covering Scope, 3 Bowls, 4 Floor Hazards, 3 Signature Bosses + Skull-Top Minion, 3-Bowl Gauntlet Run Structure, Master Tuning, 3-Tier Headless Bot Balance Targets, Out-of-M3 boundaries, and Phone Acceptance criteria.
- `docs/assets-m3.md` — M3 visual style continuity guide, verbatim M1 Base Prompt Prefix, concentric/span geometry contracts, `0`-alpha corner gate rules, and 12-file `8-bit RGBA` asset list (`2` new bowls, `4` floor hazards, `4` boss/minion tops, `2` boss ring/tether effects).
- `docs/roles/designer.md` — Updated designer role notes capturing M3 boss-DPS scaling, symmetrical safe-lane hazard placement, T14 font/layout fixes, and PNG gate conventions.

## Key Design Decisions

1. **3-Bowl Gauntlet (`3 × 24 s` Horde + 3 Mandatory Boss Kills) Preserving Exact 6-Pick Build Math:**
   - Rather than auto-winning on a countdown clock, each of the 3 bowls (*Sunken Ossuary*, *Slag Foundry*, *Astral Sanctum*) runs a brisk `24.0 s` Horde phase (`Mid-Bowl Forge Draft` at `12.0 s`) ending in its signature Boss (`Post-Boss Forge Draft` on Boss 1 and Boss 2 kills, which transitions straight into the next Bowl on card pick).
   - `1` starter weapon (`0.0 s`) + `3` mid-bowl drafts + `2` post-boss drafts = **exact `6` total weapon acquisitions**, preserving every M2 invariant (guaranteed empty socket for unowned picks, in-place Tier II fusion, pool retirement, and 6-socket Alloys) while keeping full Gauntlet clears right around DEADSPIN's signature `~90–100 s` active runtime.

2. **Boss Fights Engineered Around Viral "Comeback Parry" & "Build Shred" Moments:**
   - **Bone Regent (`Bowl 1`, `4,800 HP`):** Summons packs of `45 HP` **Skull-Tops** (guaranteed 1-shot **Shatter-Through** even at low RPM for rapid multi-kill slingshot chains) alongside telegraphed Sovereign Charges.
   - **Furnace Goliath (`Bowl 2`, `14,000 HP`):** Surrounded by an outer `r = 92 px` **Rotating Saw Ring** (`0.55×` armor, `-680 RPM` bounce on unparried slams). Tapping **Spark-Parry** into the spinning ring triggers **`"RING BROKEN!"`** (`+1,200 RPM`, `0.07 s` hit-stop) and retracts the ring for `3.2 s`, exposing Goliath's molten core (`1.30×` vulnerability) to full contraption shred (with a `1.8 s` post-charge Overheat window as a non-parry fallback).
   - **Gemini Idols (`Bowl 3`, `2 × 11,500 HP`):** Twin synchronized idols sweep a live `14 px` **Arcane Tether Beam** across the bowl; **Spark-Parrying** the beam triggers **`"TETHER SEVERED!"`**, overloading both Idols simultaneously for `1.5× ParryDamage` and disabling the tether for `3.0 s`, before the surviving twin enters **Soul Unbound** (`255 px/s` speed) for a frantic 1v1 finale.
   - **Unified `sim.enemies` Architecture:** Representing `SKULL`, `REGENT`, `GOLIATH`, and `GEMINI` inside `sim.enemies` (`0.35×` boss knockback, `50%` slow strength, `0.35 s` boss `body_cd`, `420 px/s` Boss Parry player recoil) lets all 12 M2 weapons and 6 Alloy Synergies interact with bosses automatically in one compact engineering pass.

3. **Symmetrical Safe-Lane Floor Hazards (`4` Types Across `3` Bowls):**
   - Placing **Bumper Pillars**, **Oil Slicks**, **Magnetic Drains**, and **Furnace Vents** on `{330°, 210°, 90°, 0°, 180°}` (`r = 146..168 px`) keeps bowl center `(360, 600)` and all three `{270°, 30°, 150°}` opening Clay Pot launch rays 100% clear while creating left-right symmetrical pinball lanes, enemy-clustering vortexes, and timed thermal traps.

4. **Compact, Gate-Clean 12-Sprite Art Scope:**
   - Reusing `world/arena_bowl.png` for Bowl 1 and runtime-tinting `world/bg_pedestal.png` per bowl keeps M3 to **12 new `8-bit RGBA` PNGs** (`< 1.8 MB` target, zero new opaque exceptions needed for the `png-assets` gate, and concentric `(W/2, H/2)` silhouettes on 11 of 12 sprites plus 1 horizontal tether span).

5. **M2 QA Fixes & Early-Bowl Onboarding (`reports/T14-m2-qa.md`):**
   - Folded all three M2 UI bugs into M3 scope: pure ASCII Draft card badges (`* FUSE -> TIER II`, `+ <SYNERGY>`) eliminate missing-glyph tofu boxes; top-bar HUD labels hide while Draft/End modals are open; and End Screen layout (`END_TITLE` `y = 286..358`, `END_STATS` `y = 366..546`, `END_BLUEPRINT_CENTER = (360, 706)`, `RESTART_CENTER = (360, 920)`) prevents socket-ring clipping while preserving touch playtest coordinates.
   - Raised Draft Bolt Bonus from `+250` to **`+350 RPM`** (making `REFORGE (-300 RPM)` net-positive on pick) and smoothed Bowl 1 Saw-Top contact from `-800` to **`-550 RPM`** (`-550 / -720 / -850` across Bowls 1–3) so first-time players and ~1 Hz browser QA bots reliably reach and fight **Bone Regent**.

## Deterministic Balance Probe Verification (`24` Seeds, `60 Hz × 4` Substeps)

Validated M3 tuning before locking `docs/design-m3.md` using a deterministic 60 Hz / 4-substep simulation across 24 seeds (`idle`, `simple`, ~1.2 Hz `playtest`, and `skilled` policies, plus staged Bowl 2/3 idle checks):

- **Contraption DPS Discovery:** Against large `46–60 px` boss hulls where all 4–6 sockets strike on cooldown, Overdrive builds deal `~800 DPS` (Bowl 1), `~1,800 DPS` (Bowl 2), and `~3,000+ DPS` (Bowl 3). Scaling Boss HP to `4,800` / `14,000` / `2 × 11,500` with `0.35 s` boss `body_cd` and `420 px/s` parry recoil yielded dramatic **`6.2–7.4 s` average boss fights** (`3.8–11.7 s` range) and **`91.2 s` average full-gauntlet clear time**.
- **Policy Separation (`24` seeds):**
  - `idle`: `0/24` wins, `0/24` Boss 1 kills, `0/24` Overdrive; staged Bowl 2 & Bowl 3 idle toppled `12/12` (`0/12` Overdrive).
  - `simple` (nearest-target masher): Reached Boss 1 in `24/24` seeds and slew Bone Regent in `13/24` (`54%`), then wiped `24/24` (`0/24` full wins) against Furnace Goliath's Rotating Saw Ring and Foundry hazards.
  - `~1.2 Hz` browser cadence probe: Reached Boss 1 in `24/24` seeds and reached Bowl 2 in `17/24`, ensuring automated browser QA can exercise multi-bowl boss gameplay.
  - `skilled`: `24/24` Gauntlet clears, `24/24` Overdrive, `24/24` Fusions, and `24/24` Alloys.

## Open Questions for Implementation & QA
- **Goliath Saw Ring Readability on Phone:** Verify in T18 QA that `0.55×` scale + `0.35` alpha during Goliath's retracted `"RING BROKEN!"` state reads unmistakably against `enemy_boss_goliath.png` on a `390×693` mobile viewport (if needed, `art.gd` can hide the ring sprite completely while `saw_ring_down > 0.25 s` and flash it back in during the final `0.25 s` re-arm warning).
- **Godot PRNG Sequence vs. Probe LCG:** As in M2, `docs/design-m3.md` specifies non-brittle acceptance bands (`idle == 0/12`, `simple` reaches Boss 1 `>= 8/12` and clears `<= 6/12`, `skilled` clears `>= 9/12` and `>= simple + 4`) to accommodate Godot `RandomNumberGenerator` sequence differences.
