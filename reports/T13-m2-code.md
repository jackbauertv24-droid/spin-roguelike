# T13 — M2 Build Factory

## What changed

- Expanded the rim to six sockets and twelve deterministic weapons, with in-place Tier II fusion and six adjacency-based Alloys. Added Corrosion, Burn, Hooked, per-source slows, and substepped projectile movement.
- Added five timed forge drafts with seeded distinct offers, optional socket placement, placement previews, and one RPM-priced Reforge per draft. Mid-wave picks preserve spawn clocks. Boundary picks advance the wave with surviving enemies in play.
- Added mass-based precession and Balanced Gyro, the M2 drain and spawn curves, and sprite-driven fusion, alloy, and projectile effects. The end screen shows the six-socket build and tier markers.

## Deviations and implementation decisions

The 15 M2 textures are being produced separately. The game resolves their specified paths and leaves the relevant sprites transparent while the files are absent. Phone readability with the merged textures is pending.

The design gives Mortar a lifetime and names enemy and wall contact as detonation triggers. A shell that reaches its lifetime in free flight expires. Projectile damage and status DPS use the weapon base at firing or application. AoE uses enemy-circle overlap, and a Solar shockwave triggered by a parry credits kills as parry kills.

## Before and after

Both runs use seeds 1–12. The M1 baseline uses the T09 bots and picks Cleaver at both drafts. M2 idle and simple pick card zero, and M2 skilled uses the draft and combat policies in the spec. Staged M1 idle starts at 3,500 RPM before the boundary pick, matching T09. Staged M2 idle starts at 3,500 RPM after it. The staged runs start with no carry-over enemies.

| Measure | M1 T09 baseline | M2 | M2 target |
| --- | --- | --- | --- |
| Full-run idle | 0/12 wins, 0/12 Overdrive | 0/12 wins, 0/12 Overdrive | 0 wins, 0 Overdrive |
| Staged idle Wave 2 | 12/12 toppled, 0/12 Overdrive | 12/12 toppled, 0/12 Overdrive | At least 9 toppled, 0 Overdrive |
| Staged idle Wave 3 | 7/12 toppled, 0/12 Overdrive | 12/12 toppled, 0/12 Overdrive | At least 9 toppled, 0 Overdrive |
| Nearest-target active / simple | 12/12 wins, 12/12 Overdrive | 5/12 wins, 4/12 Overdrive | At most 8 wins |
| Skilled | — | 12/12 wins, 12/12 Overdrive | At least 9 wins, at least 6 Overdrive |
| Skilled win margin over simple | — | +7 wins | At least +3 wins |
| Skilled with at least one fusion | — | 12/12 | At least 8 |
| Skilled with at least one Alloy | — | 11/12 | At least 8 |

Cells show run outcome, peak RPM, and kills. Death times use simulation seconds.

| Seed | M1 idle | M2 idle | M1 active | M2 simple | M2 skilled |
| ---: | --- | --- | --- | --- | --- |
| 1 | 20.07 s / 3500 / 15 | 12.70 s / 3500 / 7 | Clear / 15000 / 120 | 36.75 s / 4850 / 34 | Clear / 15000 / 124 |
| 2 | 13.25 s / 3500 / 8 | 11.28 s / 3500 / 4 | Clear / 15000 / 120 | 13.72 s / 4256 / 11 | Clear / 15000 / 124 |
| 3 | 12.87 s / 3500 / 8 | 12.77 s / 3500 / 7 | Clear / 15000 / 120 | Clear / 9605 / 124 | Clear / 15000 / 124 |
| 4 | 18.17 s / 3500 / 13 | 13.95 s / 3500 / 9 | Clear / 15000 / 120 | 28.03 s / 4225 / 26 | Clear / 15000 / 124 |
| 5 | 16.93 s / 4338 / 12 | 16.47 s / 3500 / 12 | Clear / 15000 / 120 | Clear / 15000 / 124 | Clear / 15000 / 124 |
| 6 | 15.40 s / 3500 / 11 | 12.68 s / 3500 / 9 | Clear / 15000 / 120 | 13.98 s / 4189 / 11 | Clear / 15000 / 124 |
| 7 | 14.80 s / 4338 / 11 | 12.70 s / 3500 / 8 | Clear / 15000 / 120 | 37.38 s / 5277 / 32 | Clear / 15000 / 124 |
| 8 | 21.90 s / 4338 / 19 | 13.55 s / 3500 / 8 | Clear / 15000 / 120 | 37.10 s / 4787 / 35 | Clear / 15000 / 124 |
| 9 | 14.85 s / 3613 / 11 | 15.82 s / 3508 / 13 | Clear / 15000 / 120 | Clear / 11126 / 124 | Clear / 13020 / 124 |
| 10 | 16.25 s / 3500 / 10 | 11.83 s / 3500 / 6 | Clear / 15000 / 120 | 54.77 s / 4946 / 60 | Clear / 15000 / 124 |
| 11 | 14.93 s / 3500 / 11 | 19.53 s / 3500 / 13 | Clear / 15000 / 120 | Clear / 12529 / 124 | Clear / 15000 / 124 |
| 12 | 15.78 s / 4338 / 11 | 17.13 s / 3500 / 10 | Clear / 15000 / 120 | Clear / 15000 / 124 | Clear / 15000 / 124 |

## Verification

- Godot headless import, 258 checks with 0 failures, and Web release export completed. The headless suite covers the M1 controls and physics, the five draft ticks, new weapon and Alloy mechanics, fusion retirement, mass and gyro, modal touch and restart, and the M2 balance targets.
- Run the suite with `godot --headless --path game -s res://tests/run_tests.gd`. Run the pipeline checks with `node tools/verify.mjs tasks/T13.json . --base HEAD` with `GODOT_BIN` set.
