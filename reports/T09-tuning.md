# T09 — DEADSPIN M1 balance and fixes

- Weapon kills earn 20% of their RPM reward outside the 0.90 s window after a successful launch. This applies to the Scythe bonus as well. Weapon damage and knockback stay the same, and every kill still refunds launch cooldown. Body and parry kills always give full RPM.
- Pots now have 50 HP. The opening test launches at full strength from bowl center into a Pot at the initial 220 px radius and verifies shatter-through and cooldown refund. Launch physics and the damage formula are unchanged.
- Saw-Tops now spawn at a 254 px center radius, so their full collision circle fits inside the bowl from the first frame. Player spacing is computed on the actual spawn ring.

## Before and after

Both versions ran the same seeds and bot policies. The idle bot takes the Cleaver whenever offered and otherwise sends no input. The active bot takes the same drafts, launches at full strength toward the nearest enemy when ready, and taps at nearby incoming Saw lunges. Death and Overdrive use simulation seconds. A dash in the death column indicates a 90-second clear.

Before T09, all nine idle runs won and reached Overdrive. After T09, all nine toppled in Wave 1 without reaching Overdrive. All nine active runs won and reached 15,000 RPM. The suite also checks that active play can first reach Overdrive in waves 2–3.

| Seed | Bot | Before won | Death (s) | Peak RPM | Overdrive (s) | Kills | After won | Death (s) | Peak RPM | Overdrive (s) | Kills |
| ---: | :--- | :---: | ---: | ---: | ---: | ---: | :---: | ---: | ---: | ---: | ---: |
| 1 | idle | yes | - | 15000 | 51.75 | 118 | no | 20.07 | 3500 | 0.00 | 15 |
| 1 | active | yes | - | 15000 | 46.97 | 120 | yes | - | 15000 | 45.42 | 120 |
| 2 | idle | yes | - | 15000 | 52.35 | 116 | no | 13.25 | 3500 | 0.00 | 8 |
| 2 | active | yes | - | 15000 | 44.43 | 120 | yes | - | 15000 | 51.30 | 120 |
| 3 | idle | yes | - | 15000 | 52.05 | 117 | no | 12.87 | 3500 | 0.00 | 8 |
| 3 | active | yes | - | 15000 | 39.85 | 120 | yes | - | 15000 | 49.97 | 120 |
| 4 | idle | yes | - | 15000 | 56.27 | 118 | no | 18.17 | 3500 | 0.00 | 13 |
| 4 | active | yes | - | 15000 | 49.07 | 120 | yes | - | 15000 | 48.00 | 120 |
| 5 | idle | yes | - | 15000 | 33.73 | 119 | no | 16.93 | 4338 | 0.00 | 12 |
| 5 | active | yes | - | 15000 | 49.18 | 120 | yes | - | 15000 | 46.97 | 120 |
| 6 | idle | yes | - | 15000 | 53.53 | 117 | no | 15.40 | 3500 | 0.00 | 11 |
| 6 | active | yes | - | 15000 | 39.73 | 120 | yes | - | 15000 | 39.60 | 120 |
| 7 | idle | yes | - | 15000 | 40.07 | 119 | no | 14.80 | 4338 | 0.00 | 11 |
| 7 | active | yes | - | 15000 | 54.50 | 120 | yes | - | 15000 | 54.48 | 120 |
| 8 | idle | yes | - | 15000 | 37.93 | 118 | no | 21.90 | 4338 | 0.00 | 19 |
| 8 | active | yes | - | 15000 | 54.55 | 120 | yes | - | 15000 | 49.78 | 120 |
| 9 | idle | yes | - | 15000 | 62.20 | 115 | no | 14.85 | 3613 | 0.00 | 11 |
| 9 | active | yes | - | 15000 | 47.47 | 120 | yes | - | 15000 | 46.18 | 120 |

## Verification

Run with `godot --headless --path game -s res://tests/run_tests.gd`.

```text
M1 tests: 127 checks, 0 failures
```

Godot 4.7.2 imported the merged assets and ran the full suite. The balance tests assert the idle and active targets alongside gesture, parry, spawn, weapon, wave, and scene tests. A controlled Saw encounter also verifies the active bot’s parry rule. In staged runs entering each draft at 3,500 RPM before the pick, 9 of 9 idlers toppled after Draft 1 and 5 of 9 toppled after Draft 2. None reached Overdrive.

## Open issues

The bot uses exact target positions and launches as soon as it can. All nine clears hit the RPM cap, so the results establish the idle/active split for this policy and draft choice. Human difficulty and other draft choices still need playtesting. Tuned idle runs end before the first draft, so their results measure a run with no combat input from startup. Browser storyboard capture was outside this headless verification.
