# T40 — Bowl 1 boss balance

The benchmark plays the full Bowl 1 with the Brass Core on seeds 1–40 for each bot. Each run starts with its seeded starter, takes the first card in the mid-bowl Forge Draft, and ends at the Bone Regent kill or toppling. The watchdog is 240 seconds of 60 Hz frames. The regular headless suite prints the table without asserting difficulty targets.

All bots launch at full strength when ready. Novice aims at the nearest targetable enemy and never taps. Average and skilled both prioritize the nearest targetable Skull-Top, then fall back to the nearest enemy. They read Saw-Top and Regent windups, wait at least 150 ms from the cue, and time the tap against the approaching lunge. A separate seeded RNG sometimes delays the tap, allowing a whiff or a missed opportunity. The simulation resolves every tap through its normal combat rules.

## Results

Win rate uses all starts. Mean time to kill uses clears only and measures active simulation time from boss arrival. Mean arrival RPM uses runs that reached the duel. The death column records the final RPM loss, including a Regent hit whose grace window expired.

| Bot | Boss reached | Wins / starts | Mean time to kill | Mean arrival RPM | Deaths by cause | Parries / taps | Whiffs |
| --- | ---: | ---: | ---: | ---: | --- | ---: | ---: |
| Novice | 40/40 | 0/40 (0.0%) | — | 6,531 | Regent contact 24, passive drain 10, Skull contact 6 | — | 0 |
| Average | 40/40 | 3/40 (7.5%) | 23.58 s | 6,621 | Regent contact 25, passive drain 8, parry whiff 3, Skull contact 1 | 54/106 (50.9%) | 52 |
| Skilled | 40/40 | 15/40 (37.5%) | 22.89 s | 6,697 | Regent contact 14, passive drain 10, Skull contact 1 | 146/160 (91.3%) | 14 |

All 120 runs finished with a clear or a duel death. The parry timing probabilities were calibrated on these seeds to approximate the requested landed-parry rates. The clear rates describe these scripted policies using the first draft card.

## Tuning recommendation

Start with Regent durability. Test **2,800, 3,200, 3,600, and 4,000 HP** against the current **4,800 HP**. Every bot reached the duel on all 40 seeds, and Regent contact was the most common finishing event for the novice. A shorter duel gives players fewer chances to lose RPM to contact and passive drain.

Choose an HP range that puts novice at **25–40%**. If novice still falls short and Regent contact still leads deaths, try reducing Regent contact loss from **550 to 450 RPM**. If novice reaches its band while average remains below the **70–85%** target, test a Regent-only increase to successful parry damage, starting with **1.75× or 2.0×** against the current **1.50×**. That lever rewards the average bot’s successful taps while the non-parrying novice gets no direct benefit. Recheck both target bands together and repeat on held-out seeds before adopting values. These are candidates for a follow-up sweep.

## Reproduce

```sh
godot --headless --path game --editor --import --quit
godot --headless --path game -s res://tests/run_tests.gd
```
