# DEADSPIN — M7 clarity pass

## Problem

The owner could see the top move but could not tell where to launch it or what counted as progress. The opening needs to connect four things in the same view: pull back to launch toward an enemy, smash it to restore spin, keep spin above zero until the countdown ends, then defeat the boss. Repeat that loop across three bowls to win. The existing launch hint describes the input, and the RPM gauge displays spin, but the opening leaves the player to infer the target and the link between spin and survival.

## First 10 seconds (storyboard)

Times describe what a player might do, measured from the first playable frame.

| Time | What the player sees |
|---|---|
| 0–1 s | Straight into Bowl 1 at `0:24` and `3500 RPM LIFE`. The goal is above the bowl. A pair of inward-pointing brackets singles out the pot above the top. The existing launch icon and `DRAG BACK AND RELEASE TO SMASH IT` sit above the arena. |
| 1–3 s | The player presses anywhere and pulls down. Bright chevrons start at the top and point up to the pot, opposite the finger's motion. On release the top follows the chevrons and the preview gives way to the existing launch trail. |
| 2–5 s | The pot shatters. The life bar jumps, `+<amount> RPM` appears beside it, and the existing `LAUNCH READY!` flash signals the refund. The directional cue moves to the next enemy. |
| 5–10 s | The timer and life bar keep ticking down. The goal stays visible and the player can repeat the shot. A player who stays idle still sees the drag prompt and a live target while both meters drain. |

For the muted three-second capture, start just before the first pull and finish after the shatter, with the entire portrait HUD in frame.

## Goal display

During horde play, show `SMASH TO REFILL SPIN. SURVIVE TO THE BOSS.` in one fixed line at `Rect2(28, 110, 664, 36)` using 24 px high-contrast ASCII text. Label the countdown `BOSS IN` immediately below its digits and above the goal. At zero the existing boss name and HP bar replace the countdown, and the goal becomes `DEFEAT THE BOSS` or `DEFEAT BOTH BOSSES` in Bowl 3. Hide the goal and countdown label in Draft and End.

Keep the large current RPM digits and relabel the existing unit `RPM LIFE`. Put a horizontal bar at `Rect2(160, 1140, 400, 16)`, with a clearly visible empty track. Fill left to right in proportion to current RPM over the real 15,000 RPM cap. Update on drain, losses and gains. Use the existing cyan, danger red and Overdrive gold thresholds. Retire the redundant radial RPM arc so the number and bar read as a single health display. Keep the launch and parry pills below.

For 0.8 s after a kill restores life, display `+<amount> RPM` to the right of the RPM label, using the actual credited increase after core multipliers and cap. Sum successive kill gains while the label is visible. At the cap the bar stays full. All new HUD controls ignore pointer input.

## Aim preview

During an active pull in Play, draw the path from the player center in the current launch direction using pooled copies of `vfx_aim_chevron_neutral.png` and the existing strength tint and scale. The pull locks at 24 virtual px and the preview starts at 28 px. Use bright cyan for a ready shot and gold from 85% pull. While cooling down, show the existing dim straight direction cue and rejected-release flash. Clear the flight preview on release, cancel, or phase exit.

Use a read-only forecast seeded from the live player position, RPM, Core and pull strength. Reuse the launch speed, player drag, collision radii and rim and pillar response math from the simulation. Step at the existing physics substep for at most 0.9 s or until forecast speed falls below 60 px/s. Treat live enemy centers as a snapshot and stop at first player-body contact with an eligible enemy. Show the first reachable rim or pillar bounce, then stop the path at the next solid collision or after 96 px of rebound travel, whichever comes first. The forecast estimates the immediate shot from current positions. Enemy movement, weapons and soft floor effects can change the outcome.

Place chevrons along distance traveled, starting 52 px from the top with roughly 36 px between markers. Use up to 20 preallocated sprites, dim markers on the rebound segment to 60% opacity, and place a small existing spark sprite at the first bounce point. When the direct leg ends closer than 52 px, use a single smaller direction marker between the top's edge and the endpoint if there is room. Place cues in the same shaken world layer as the top and enemies. Render above the floor and below impact effects and HUD.

## Target cues

Show one pair of inward-facing neutral chevrons around a live enemy, tinted warm gold so the two brackets read as a target even without color. Size and place them just outside the enemy's collision circle. In normal horde play choose the nearest live enemy outside spawn grace, resolving equal distances in spawn order. Keep the current cue until another eligible enemy is at least 32 virtual px closer or the target is gone. While a boss is active, choose among live bosses first, including when a pot escort is closer. In Bowl 3 the cue moves to the surviving Idol after the first falls. Hide the cue when there is no eligible target or Play ends.

During the opening tutorial, prefer the initial topmost pot. While the player aims, brighten the brackets if the estimated path ends at the highlighted enemy. Keep the brackets visible through a miss and move them to the next eligible target when the current target dies. The cue leaves launch direction under player control.

## Tutorial

Use a guided shot in the real opening. The usual three pots spawn, but the first frame singles out the pot at `(360, 380)`, directly above the top. Put `DRAG BACK AND RELEASE TO SMASH IT` and `hint_launch.png` in a single non-interactive pill at `Rect2(76, 154, 568, 60)`. Use the same touch and mouse input path for the shot. The live countdown and drain begin immediately.

On first-run Bowl 1 horde play, keep the prompt through taps, canceled pulls and misses. Clear it and release the tutorial's target preference when the player earns the first kill within the Core's existing active reward window after a successful launch. Accept any enemy kill in that window, including weapon kills. If the marked pot dies before then, point at the nearest eligible enemy. End the guided step for that run on the first Draft, boss start or End, whichever comes first. The parry and draft hints retain their existing triggers and use their existing slots after the launch prompt clears.

Use the existing `hints_done` persistence rules, including completion on the first Draft pick. A returning player with completed hints sees `DRAG BACK AND RELEASE` only after the existing 4.5 s idle nudge, until a valid launch or departure from the horde. `qa_hints=1` forces the opening guide in Bowl 1 horde play, and `qa_hints=0` suppresses the tutorial and idle nudge. Both keep the goal, life HUD and normal targeting rules.

## Win and lose screens

Keep the existing outcome title. Add one centered white reason line at `Rect2(28, 304, 664, 32)` at 24 px. Below it, fit the existing five stat lines into `Rect2(110, 340, 500, 140)` at 22 px. This leaves the core strip, title color probe, seed, build ring, share row and `SPIN AGAIN` at `(360, 920)` available in their existing positions.

| Outcome | Reason line |
|---|---|
| `GAUNTLET CLEARED!` | `YOU DEFEATED ALL 3 BOSS ENCOUNTERS.` |
| `TOPPLED!` before the boss | `RPM HIT 0 BEFORE THE BOWL <n> BOSS.` |
| `TOPPLED!` during a boss fight | `RPM HIT 0 DURING THE BOWL <n> BOSS FIGHT.` |

Use the actual End state after existing parry grace resolves. Replace `<n>` with the current bowl number. Bosses 1 and 2 cleared lead to the existing forge and next bowl. The final win requires both Gemini Idols to be defeated.

## Out of M7

One engineering task (T33) covers HUD, arena cues, onboarding, end copy and the screenshot storyboard. Balance, collision outcomes, seeded run rules, share cards, progression and arena layouts are outside this pass. New art required: none. The brackets, bounce marker, aim chevrons and launch hint reuse existing sprites.

## Acceptance

1. **First playable frame.** In a fresh portrait run capture the bowl with `BOWL 1/3`, `0:24`, `BOSS IN`, the goal line, the `3500` number over `RPM LIFE` and the partially filled bar. The pot immediately north of the player is bracketed and the drag-and-release prompt is visible above the bowl.
2. **Pull, hit and refill.** Capture the held downward pull from anywhere in the play area, with chevrons starting at the top and pointing north to the brightened bracketed pot. Capture release and the shatter with no preview, a larger life fill than immediately before the hit, the positive RPM callout and the `LAUNCH READY!` flash. A follow-up frame shows the next live target bracketed and the tutorial copy gone. Use the first three CI storyboard positions for opening, held aim and impact in that order. Keep the parry capture later in the storyboard.
3. **Bounce and cancellation.** In separate held-aim shots, show a rim bank and a pillar bank, each with a bright approach, spark at the first contact and a dimmer rebound leg ending inside the bowl. Capture the same gesture after returning inside 28 px with no path, and a held pull on cooldown with only the dim direction cue.
4. **Idle, miss and returning play.** Capture an idle first-run frame around five seconds showing lower RPM and a shorter fill, a lower countdown, and the guide still visible. A separate frame after a missed shot shows the guide and surviving target. With completed hints, compare the opening without the guide to the idle nudge at five seconds. With `qa_hints=0`, the five-second frame has the goal, bar and target cue without the nudge.
5. **Boss handoff.** Capture the transition from `BOSS IN` to the named boss and HP bar, with `DEFEAT THE BOSS` and brackets on the boss. Capture Bowl 3 with `DEFEAT BOTH BOSSES`, then with the brackets on the remaining Idol. In a Draft frame, the play goal and world cues are hidden and the forge is readable.
6. **Results.** Capture a pre-boss loss, a boss-fight loss and a final clear. The corresponding reason line appears directly below each title with room for the stats, seed, core strip, build ring and `SPIN AGAIN`. Capture the next Bowl 1 frame after restarting from End.
