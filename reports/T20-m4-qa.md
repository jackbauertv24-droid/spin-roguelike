# T20 M4 live browser QA

Tested `BUILD 20261201-0934-d8148fc` from the play link in the README. The revision is the T19 merge. The first deployment check found `20261201-0928-494b8fb`, so the acceptance runs waited for the newer stamp. Tests used fresh headless Chromium contexts at a 390 × 693 CSS viewport, 2× pixel density, and CDP touch input. Evidence is under the ignored `scratch/` directory.

## Acceptance

| Item | Verdict | Evidence |
|---|---|---|
| 1. UTC daily seed and URL resolution | **PASS** | The UTC and Honolulu sessions used daily seed `20261201` while their local calendar dates were December 1 and November 30. The Godot suite passed tests for UTC rollover, duplicate and malformed fields, percent decoding, and unsigned 32-bit bounds. The decimal and percent-encoded challenge URLs both selected the upper-bound seed. [Challenge draft comparison](../scratch/m4/challenge-draft-comparison.png). |
| 2. Seeded starter, enemies, and draft draws | **PASS** | Both idle openings started with Grapple Hook. Their first draft captures are byte-identical, including the frozen arena and the offers Plague Censer, Frost Obelisk, and Tesla Coil. Both selected Plague Censer. The fixed-step tests compared enemy kinds and positions and confirmed that five additional spawns left the draft hand unchanged. [Daily A opening](../scratch/m4/daily-a-start.png), [Daily B opening](../scratch/m4/daily-b-start.png), [draft comparison](../scratch/m4/daily-draft-comparison.png). |
| 3. Seed, result card, and share actions | **FAIL** | [End screen](../scratch/m4/daily-a-end.png) shows the seed. Save PNG downloaded a readable, sprite-backed [result card](../scratch/m4/deadspin-20261201.png). Copy Challenge Link left the clipboard empty and showed no selectable prompt. Share Card produced no feedback in Chromium. [Before and after the action taps](../scratch/m4/daily-actions.png), [browser log](../scratch/daily-a.log). Native share-sheet display was **NOT OBSERVED**. |
| 4. End layout and M3 regression | **PASS** | The [end screen](../scratch/m4/daily-a-end.png) fits the stats, seed, six-socket build, and three actions at the phone viewport. Spin Again stayed at the existing position and returned to Bowl 1. The [touch sequence](../scratch/m4/restart-controls.png) shows a successful launch after restart. The full headless suite passed 419 checks with zero failures, including the M3 controls and combat coverage. [Godot log](../scratch/godot-tests.log). |

## Daily replay and PNG

The two runs also had byte-identical [end screens](../scratch/m4/daily-end-comparison.png). Both toppled at 0:21 with peak RPM 3,925, 15 kills, zero parries, and zero bosses cleared. Their arena images at the first draft match exactly. Earlier screenshots were captured on different simulation ticks.

`deadspin-20261201.png` decoded as a 720 × 900 portrait. The gold frame surrounds a dark panel with a coral TOPPLED! title, the brass bowl and core, and the mounted Grapple Hook and green Plague Censer. The text is readable at native size. The score of 5,425 matches 3,925 peak RPM plus 100 for each of the 15 kills. The card also shows 0/3 bosses and NONE reached, the run time and parries, seed `20261201`, and `2026-12-01 UTC`.

## Share and copy defect

On the live daily result screen, tap Share Card, then Save PNG, then Copy Challenge Link. Share Card leaves the screen unchanged. Save PNG starts a download and displays confirmation. Copy Challenge Link leaves that prior message unchanged and supplies no URL, including after granting clipboard access and retapping. The copied-link replay is therefore **NOT OBSERVED**.

The deployed JavaScript bridge explains both symptoms. The game's `main.gd` expects `JavaScriptBridge.eval()` to return the plain object from `result_share.js`. The deployed evaluator handles primitive values and byte buffers and returns the null variant for a plain object. Both buttons use that object, while Save PNG calls the download bridge directly. [Deployed evaluator excerpt](../scratch/live-bridge-eval.txt).

## Direct challenge replay

Opened `?ref=fusion&seed=%34%32%39%34%39%36%37%32%39%35#replay` and `?ref=fusion&seed=4294967295#replay` in fresh sessions. Both started with Iron Anchor and offered Iron Anchor, Bone Scythe, and Plague Censer. Picking Iron Anchor fused it to Tier II. Both runs toppled at 0:18 with peak RPM 3,500 and 14 kills. The [drafts](../scratch/m4/challenge-draft-comparison.png) and [end screens](../scratch/m4/challenge-end-comparison.png) matched byte for byte. The [challenge PNG](../scratch/m4/deadspin-4294967295.png) shows the fused Anchor and its gold collar at the mount.

Seed `63` offered the Volcanic Barrage Alloy when Hellfire Mortar was placed next to Magma Cleaver. The [draft](../scratch/m4/alloy-63-draft.png) shows the Alloy badge, and the [downloaded card](../scratch/m4/deadspin-63.png) shows both weapons and the small orange Alloy bridge between their mounts.
