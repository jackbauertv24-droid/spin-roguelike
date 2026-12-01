# T17 M3 code report

## Changes

- The gauntlet starts in Sunken Ossuary and descends through Slag Foundry and Astral Sanctum. Every bowl has a 12-second draft and a 24-second horde deadline. The boss kill opens the next descent draft or ends the run after both Gemini Idols die. The starter and five draft picks share the existing build path.
- Bumper Pillars, Oil Slicks, Magnetic Drains, and Furnace Vents run on the deterministic substep clock. Pillars also interact with Chakram and Mortar projectiles.
- Bone Regent summons Skull-Tops and charges. Furnace Goliath alternates between armed armor and an exposed core through Ring-Break Spark-Parries and Crucible Overheat. Gemini Idols flank, sweep with a severable tether, and transition to Soul Unbound when the first Idol dies. Bosses share the existing weapon and status pipeline.
- The renderer uses the twelve specified sprite paths, with per-bowl backdrop tints, hazard animation, a rotating Saw Ring, and a sprite-scaled tether. The HUD adds the boss bar and descent title, uses ASCII draft badges, hides the top bar during modals, and separates the end stats from the socket ring.

## Deviations and implementation decisions

- This worktree is missing all twelve M3 PNGs. Headless scene startup and the tests exercise the cached missing-sprite behavior. A browser visual check of the authored art remains pending until the assets are available.
- Direct hazard kills follow the existing active and passive RPM reward window for ordinary enemies. Boss rewards are paid in full. The Soul Unbound nova uses the same 320 RPM loss and contact protection as the Crucible nova.
- Active clear time averaged 101.80 seconds, within the approximate 90–105 second design range. Individual skilled clears ranged from 89.67 to 110.84 seconds.

## Balance

The deterministic simulation ran seeds 1–12 for each policy with a 240-second frame cap. Boss durations measure active simulation time and exclude hit-stop and drafts.

| Metric | Spec target | Observed |
|---|---:|---:|
| Idle wins / Boss 1 kills / Overdrive | 0 / 0 / 0 | 0 / 0 / 0 |
| Staged idle topples, Bowl 2 / Bowl 3 | ≥10 / ≥10 | 12 / 12 |
| Staged idle Overdrive, Bowl 2 / Bowl 3 | 0 / 0 | 0 / 0 |
| Simple reaches Boss 1 | ≥8 | 12 |
| Simple wins | ≤6 | 0 |
| Skilled wins with all three bosses slain | ≥9 | 12 |
| Skilled lead over simple | ≥4 wins | 12 wins |
| Skilled Overdrive / Fusion / Alloy | ≥6 / ≥8 / ≥8 | 12 / 12 / 11 |
| Skilled mean fight time, Regent / Goliath / Gemini | ≥3.5 s each | 9.15 / 12.02 / 8.67 s |

Six simple runs defeated Bone Regent. The other six ended in the Regent encounter.

## Verification

Godot 4.7.2 passed **382 checks with 0 failures**. The suite covers the M1/M2 controls, combat, and build behaviors alongside the three transitions, hazard collisions, boss signatures, retroactive Spark-Parry, modal HUD, and scripted restart.

```sh
godot --headless --path game --editor --import --quit
godot --headless --path game -s res://tests/run_tests.gd
```
