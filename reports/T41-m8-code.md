# T41 — Training Bowl and Bone Regent tuning

## Training Bowl

- Fresh launches enter five gated lessons covering smashing, launch reloads, Spark-Parry timing, the Forge Draft, and the mini-Regent. Training uses an unarmed Brass Core, stationary practice Pots, a 2,000 RPM floor, and a hazard-free Ossuary. The Saw and Regent lessons slow to 0.30× around real contacts and retry after a missed window.
- The tutorial uses existing sprites and teaches the refill, parry cooldown, whiff cost, Fusion, Synergy, and Skull-Top fuel through the HUD. The mini-Regent starts at 900 HP and clamps to at least 180 HP until the guided boss parry. The finale starts a fresh gauntlet with the equipped Core.
- The first visit records that the tutorial was seen. Completion and subsequent skips record completion and the onboarding hints. End Screens can replay training. `qa_tutorial=1` forces a skippable tutorial without writing its flags, and `qa_tutorial=0` bypasses it. Copy Challenge Link removes the flag.
- The CI storyboard drives touch gestures and schedules its first eight captures from tutorial state. It captures the held aim, Chain refill, Saw cue and impact, draft, Skull summon, Regent cue, and finale before the real-run captures.

## Bone Regent tuning

The T40 policies and seeds 1–40 are unchanged. The benchmark uses the Brass Core and takes the first mid-bowl draft card. All 120 runs reached the boss before and after tuning.

| Setting | Before | After |
| --- | ---: | ---: |
| Bone Regent HP | 4,800 | 2,100 |
| Regent damage multiplier on a successful Spark-Parry | 1.50× | 2.00× |
| Regent RPM reward on a successful Spark-Parry | 1,200 | 2,000 |
| Regent contact loss | 550 RPM | 550 RPM |

| Bot | Wins before | Wins after | Mean kill time before | Mean kill time after | Mean arrival RPM |
| --- | ---: | ---: | ---: | ---: | ---: |
| Novice | 0/40 (0.0%) | 13/40 (32.5%) | — | 10.65 s | 6,531 |
| Average | 3/40 (7.5%) | 31/40 (77.5%) | 23.58 s | 10.31 s | 6,621 |
| Skilled | 15/40 (37.5%) | 40/40 (100.0%) | 22.89 s | 8.72 s | 6,697 |

The suite asserts an average clear rate of 70–85% and a novice clear rate of 25–40%. These are scripted-policy measurements on the calibration seeds.

The first CI run measured 27/40 average clears at the original 1,200 RPM reward, below the 28-clear minimum. The 2,000 RPM reward applies to the real Regent. The outcomes in the table use the standard local runtime. With Ubuntu 26.04 runtime libraries, the revised benchmark produced 30/40 average clears (75.0%) and 12/40 novice clears (30.0%).

## Verification

- Headless tests cover the complete tutorial, slow-motion drain pause, the missed Saw and Regent retries, the Regent grace parry, the draft, completion, skip, replay, and QA flags.
- The result-share test verifies that copying a challenge link strips `qa_tutorial`. The Web release exported successfully, and the storyboard script passed syntax validation.
- A native render followed the eight tutorial beats and captured both parry cues, the Saw impact, and the finale. The local Node runtime could not resolve the Playwright package, so execution of the browser storyboard and independent fresh-eyes grading remain pending in CI.
- The browser startup checks for the optional storyboard observer before asking Godot for its interface. Headless Chromium verified a normal fresh page load and a load with the observer injected. Both completed with zero console errors, and the injected observer received tutorial step 1.
