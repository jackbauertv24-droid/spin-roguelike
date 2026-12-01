# T11 — M2 Design Report: The Build Factory

## Summary of Deliverables
- `docs/design-m2.md` — Complete M2 gameplay, UI, and balance specification covering Scope, 12 Rim Weapons, Duplicate Fusion, 6 Named Alloy Synergies, 5-Draft Blueprint UX & Lopsided Wobble, Master Tuning, 3-Tier Bot Balance Targets, Out-of-M2 boundaries, and Phone Acceptance criteria.
- `docs/assets-m2.md` — M2 visual style continuity rules, reusable prompt prefix, `(64, 108)` mounting contract, `0`-alpha corner gate rules, and 15-file `RGBA` asset specification (`9` new weapons + `6` shared fusion/synergy/projectile VFX sprites).
- `docs/roles/designer.md` — Persistent designer role memory documenting core pillars, mounting/PNG gate conventions, and T05/T07/T09/T11 balance gotchas.

## Key Design Decisions

1. **5 Mid-Run Drafts (`15, 30, 45, 60, 75 s`) + `0 s` Starter = Exact 6-Pick Fit:**
   - M1's `2`-draft schedule (`30 s, 60 s`) granted only `3` total weapons—never enough to fill `6` rim sockets or showcase both fusion and adjacent synergies in a single `90 s` run.
   - Pausing every `15 s` (`900` ticks) while keeping the `3 × 30 s` wave structure yields `6` total weapon acquisitions: a zero-duplicate run fills all `6` sockets for the final `15 s` climax, while 1–2 fusions yield a `4–5` socket multi-synergy contraption without ever needing a sell/discard UI.
2. **In-Place Duplicate Fusion (`Tier I → Tier II`) + Pool Retirement:**
   - Picking a second copy of an owned Tier I weapon upgrades its existing socket in-place (`1.65×` damage, `0.80×` cooldown, `1.15×` range, `1.50×` mass, `1.28×` sprite scale + shared `vfx_fusion_collar.png`) and retires that weapon from future hands.
   - This preserves existing adjacent Alloy Synergies, prevents `6× Cleaver` monoculture builds, eliminates ambiguous 3rd-copy rules, and requires only `1` shared collar texture instead of `12` separate Tier II weapon sprites.
3. **1-to-1 Partitioned Alloy Synergies (`6 × 2 = 12` Weapons):**
   - Every weapon has exactly one named Alloy Partner, and each of the `3` M1 weapons pairs with a new M2 weapon (*Reaper's Censer*, *Volcanic Barrage*, *Superconductor*, plus *Keelhaul*, *Solar Aegis*, and *Blazing Cyclone*). Each card can therefore display one unambiguous `"Alloy: + <Partner>"` hint.
4. **1-Tap Fast Draft + Optional 2-Tap Blueprint Socket Selection + `-300 RPM` Reforge:**
   - A `6`-Socket Blueprint Ring above the `3` draft cards pre-selects the first empty socket so fast players still draft in `1` tap, while deliberate builders can tap any empty socket (`0..5`) to line up adjacent Alloy pairs or counterweight opposite sockets. Spending `-300 RPM` (`> 600 RPM` floor, `1/draft`) turns excess spin directly into build consistency.
5. **Lopsided Whip vs. Balanced Gyro (`|B_local| <= 1.5` Safe Baseline):**
   - Setting `eccentricity = clamp((|B_local| - 1.5) / 3.5, 0, 1)` keeps `0`-weapon and single-starter-weapon Wave 1 physics identical to M1 (preserving existing unit tests), while rewarding symmetrical multi-weapon counterweights (`-15%` drain) and turning heavy one-sided stacks into visibly precessing wrecking rigs (`+35%` weapon dmg, `+25%` knockback, `+25%` drain).
6. **Empirically Probed 3-Tier Balance Targets (Addressing T09's `100%` Simple-Bot Clear Rate):**
   - A deterministic 60 Hz / 4-substep simulation probe across `24` seeds verified that keeping Wave 1 Pots at `50 HP` (preserving the 1-shot opening center launch) while scaling Wave 2–3 HP (`Pots 50/75/100`, `Saws 240/350/500`), Wave 2–3 drain (`-145/-240/-380 RPM/s`), and unparried Saw contact loss (`-800 RPM`) cleanly separates policies: `idle` wins `0%` (`0/24`), M1's naive `simple` masher drops to `~25%` (`6/24`), adding smart synergy/fusion drafting alone lifts naive combat to `~46%` (`11/24`), and `skilled` play (smart draft + target-selective launch + parry) clears `100%` (`24/24`).
   - Also caught and closed a passive-RPM leak during probing: flat weapon/synergy RPM procs (`Mirror Buckler`, `Reaper's Censer`) are gated by the `0.75 s` post-launch active window (`20%` outside) so staged late-wave idlers still topple without reaching Overdrive.

## Open Questions for Playtesting & Engineering

- **Mid-Wave Draft Pace on Phone (`15 s` vs `18 s`):** Five modal pauses over `90 s` (`15 s` intervals) felt brisk on paper because `1`-tap card selection takes `< 2 s`, but real phone playtesting in M2 review should check whether `5` pauses feel exciting or slightly frequent compared to `4` pauses.
- **Godot PRNG Variance on `SEEDS = [1..12]`:** Because Godot's `RandomNumberGenerator` sequence differs from the standalone JS LCG used in design probing, `docs/design-m2.md` sets non-brittle acceptance bands (`idle == 0/12`, `simple <= 8/12`, `skilled >= 9/12` and `>= simple + 3`) rather than fragile exact seed counts.
- **Lopsided Precession Feel (`110 px/s²`):** The `110 px/s²` radial wobble acceleration produces a `~4–7 px` visible orbit without fighting player slingshot aim; phone playtesting can tune `WOBBLE_ACCEL` up or down independently in `tuning.gd` if players want an even wilder physical lurch.
