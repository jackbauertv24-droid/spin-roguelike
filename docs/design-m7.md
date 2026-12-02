# DEADSPIN — M7 clarity pass

## Problem

The owner could see the top move but could not tell where to launch it or what counted as progress. The opening needs to connect four things in the same view: pull back to launch toward an enemy, smash it to restore spin, keep spin above zero until the countdown ends, then defeat the boss. Repeat that loop across three bowls to win. The existing launch hint describes the input, and the RPM gauge displays spin, but the opening leaves the player to infer the target and the link between spin and survival.

## Owner feedback

> I saw some hints but quickly my attention goes to the count down and basically forget about everything else, tried to survive then I couldn't figure out if I am doing right or wrong, then I died shortly after that.

The screenshot-only reviewer was unsure which top they controlled, how to clear a bowl and what happened at 0:00. They described the big number as spin speed and reported 3/5 confidence. The opening now leads with the smash goal, identifies the player on the top itself and shows how a hit helps the player survive. [Fresh-eyes baseline](../reports/T31.md)

## First 10 seconds (storyboard)

Times describe what a player might do, measured from the first playable frame.

| Time | What the player sees |
|---|---|
| 0–1 s | Bowl 1 opens with `SMASH ENEMIES TO KEEP SPINNING` as the largest headline above the bowl. A smaller `BOSS IN 0:24` sits in the top row. A ring and `YOU` tag follow the player top. The bottom HUD shows `3500` above `SPIN = LIFE` and the life bar. A pair of inward-pointing brackets singles out the pot above the top. The existing launch icon and `DRAG BACK AND RELEASE TO SMASH IT` sit above the arena. |
| 1–3 s | The player presses anywhere and pulls down. Bright chevrons start at the top and point up to the pot, opposite the finger's motion. On release the top follows the chevrons and the preview gives way to the existing launch trail. |
| 2–5 s | The pot shatters. The life bar jumps and flashes, `+350 RPM` flies from the impact to the bar, and the existing `LAUNCH READY!` flash signals the refund. The directional cue moves to the next enemy. |
| 5–10 s | The timer and life bar keep ticking down. The goal stays visible and the player can repeat the shot. The `YOU` marker fades out by 6 s. No Saw-Top can spawn before the third kill. A player who stays idle still sees the drag prompt and a live target while both meters drain. |

For the muted three-second capture, start just before the first pull and finish after the gain reaches the bar, with the entire portrait HUD in frame.

## Goal display

Use the 720 × 1280 virtual viewport for all positions and sizes. During horde play, center `SMASH ENEMIES TO KEEP SPINNING` above the bowl at `Rect2(28, 96, 664, 50)` in 36 px white text on a dark backing. Make it the brightest and largest HUD text. Center `BOSS IN 0:24` as one line at `Rect2(220, 28, 280, 36)` in 22 px muted, readable text. Keep the timer steady through the final seconds. At zero the existing boss name and HP bar replace the countdown, and the headline becomes `DEFEAT THE BOSS` or `DEFEAT BOTH BOSSES` in Bowl 3. Hide the goal and countdown in Draft and End.

Center the 34 px RPM digits at `Rect2(270, 1044, 180, 58)` with the 24 px `SPIN = LIFE` label immediately below at `Rect2(240, 1102, 240, 32)`. Place the life bar at `Rect2(160, 1140, 400, 16)` with a visible empty track. Fill left to right against the 15,000 RPM cap and update on every drain, loss and gain. Use cyan in normal play and gold above 10,000 RPM. At or below 1,500 RPM, turn the fill red, pulse the track outline once per second and show `LOW SPIN` in 22 px text at `Rect2(566, 1134, 134, 28)`. Remove the radial RPM arc and keep the launch and parry pills below the bar.

On a kill that restores life, increase the fill immediately and flash its outline white for 0.25 s. Show the credited increase after modifiers and cap, rounded to whole RPM, in outlined 34 px cyan text at the shatter position in screen space. Hold for 0.20 s, fly the text to just above the bar's fill edge over 0.45 s, then hold for 0.25 s. If a new kill grants life while the callout is visible, sum the credited amounts and restart the animation from the latest shatter. A kill at full life produces no gain flash or callout. Clear the callout on phase exit. All new HUD controls ignore pointer input.

## Aim preview

During an active pull in Play, draw the path from the player center in the current launch direction using pooled copies of `vfx_aim_chevron_neutral.png` and the existing strength tint and scale. The pull locks at 24 virtual px and the preview starts at 28 px. Use bright cyan for a ready shot and gold from 85% pull. While cooling down, show the existing dim straight direction cue and rejected-release flash. Clear the flight preview on release, cancel, or phase exit.

Use a read-only forecast seeded from the live player position, RPM, Core and pull strength. Reuse the launch speed, player drag, collision radii and rim and pillar response math from the simulation. Step at the existing physics substep for at most 0.9 s or until forecast speed falls below 60 px/s. Treat live enemy centers as a snapshot and stop at first player-body contact with an eligible enemy. Show the first reachable rim or pillar bounce, then stop the path at the next solid collision or after 96 px of rebound travel, whichever comes first. The forecast estimates the immediate shot from current positions. Enemy movement, weapons and soft floor effects can change the outcome.

Place chevrons along distance traveled, starting 52 px from the top with roughly 36 px between markers. Use up to 20 preallocated sprites, dim markers on the rebound segment to 60% opacity, and place a small existing spark sprite at the first bounce point. When the direct leg ends closer than 52 px, use a single smaller direction marker between the top's edge and the endpoint if there is room. Place cues in the same shaken world layer as the top and enemies. Render above the floor and below impact effects and HUD.

## Target cues

Show one pair of inward-facing neutral chevrons around a live enemy, tinted warm gold so the two brackets read as a target even without color. Size and place them just outside the enemy's collision circle. In normal horde play choose the nearest live enemy outside spawn grace, resolving equal distances in spawn order. Keep the current cue until another eligible enemy is at least 32 virtual px closer or the target is gone. While a boss is active, choose among live bosses first, including when a pot escort is closer. In Bowl 3 the cue moves to the surviving Idol after the first falls. Hide the cue when there is no eligible target or Play ends.

During the opening tutorial, prefer the initial topmost pot. While the player aims, brighten the brackets if the estimated path ends at the highlighted enemy. Keep the brackets visible through a miss and move them to the next eligible target when the current target dies. The cue leaves launch direction under player control.

## Tutorial

Use a guided shot in the real opening. The usual three pots spawn, but the first frame singles out the pot at `(360, 380)`, directly above the top. Put `DRAG BACK AND RELEASE TO SMASH IT` and `hint_launch.png` in a single non-interactive pill at `Rect2(76, 154, 568, 60)`. Use the same touch and mouse input path for the shot. The live countdown and drain begin immediately.

For the first 6 s of the guided opening, draw a 4 px white ring with a dark outline at a radius of 46 px around the player. Center a 26 px white `YOU` label on a dark backing 72 px below the player's center. Both follow the top in its shaken world layer above the sprite and below impact effects and HUD. Keep the label upright. Hold at full opacity for 5 s and fade over the last second. Clear the marker on leaving Play. The marker runs independently of the launch prompt.

During the guided Bowl 1 horde, set base drain to 75 RPM/s (standard 135) and base pot kill reward to 350 RPM (standard 300). Apply the existing modifiers, contact losses and cap. The assist lasts through the horde even if the launch prompt clears earlier. At 0:00 restore standard drain and rewards with the existing boss rules. Keep the pot schedule. Before three total kills in the bowl, skip scheduled Saw-Top spawns without consuming spawn RNG or queuing a replacement. After the third kill, the next scheduled event uses the normal spawn rules.

On first-run Bowl 1 horde play, keep the prompt through taps, canceled pulls and misses. Clear it and release the tutorial's target preference when the player earns the first kill within the Core's existing active reward window after a successful launch. Accept any enemy kill in that window, including weapon kills. If the marked pot dies before then, point at the nearest eligible enemy. End the guided step for that run on the first Draft, boss start or End, whichever comes first. The parry and draft hints retain their existing triggers and use their existing slots after the launch prompt clears.

Latch guide and assist eligibility at Bowl 1 start from the existing `hints_done` flag, which is set on the first Draft pick. Retries before that pick get the assisted opening again. A returning player with completed hints sees `DRAG BACK AND RELEASE` only after the existing 4.5 s idle nudge, until a valid launch or departure from the horde. `qa_hints=1` forces the opening guide and assist in Bowl 1 horde play, and `qa_hints=0` suppresses the guide, assist and idle nudge. Both keep the goal, life HUD and normal targeting rules.

## Win and lose screens

Keep the existing outcome title. Add one centered white reason line at `Rect2(28, 304, 664, 32)` at 24 px. Below it, fit the existing five stat lines into `Rect2(110, 340, 500, 140)` at 22 px. This leaves the core strip, title color probe, seed, build ring, share row and `SPIN AGAIN` at `(360, 920)` available in their existing positions.

| Outcome | Reason line |
|---|---|
| `GAUNTLET CLEARED!` | `YOU DEFEATED ALL 3 BOSS ENCOUNTERS.` |
| `TOPPLED!` before the boss | `RPM HIT 0 BEFORE THE BOWL <n> BOSS.` |
| `TOPPLED!` during a boss fight | `RPM HIT 0 DURING THE BOWL <n> BOSS FIGHT.` |

Use the actual End state after existing parry grace resolves. Replace `<n>` with the current bowl number. Bosses 1 and 2 cleared lead to the existing forge and next bowl. The final win requires both Gemini Idols to be defeated.

## Out of M7

T33 covers the HUD, arena cues, onboarding, first-run assist, end copy and screenshot storyboard in one engineering task. Balance changes are limited to the assisted Bowl 1 horde. Collision outcomes, seed selection, share cards, progression and arena layouts are outside this pass. Draw the player marker with existing rendering primitives and reuse sprites for the other cues.

## Acceptance

1. **First playable frame.** In a fresh portrait run capture the bowl with `BOWL 1/3`, the 36 px goal above the bowl, the steady 22 px `BOSS IN 0:24` in the top row, the `YOU` tag and ring on the player, and `3500` over `SPIN = LIFE` with a roughly 23% fill. Check that the marker follows the moving top and fades from 5 to 6 s. The pot immediately north of the player is bracketed and the drag-and-release prompt is visible above the bowl.
2. **Pull, hit and refill.** Capture the held downward pull from anywhere in the play area, with chevrons starting at the top and pointing north to the brightened bracketed pot. Capture release and the shatter with no preview, a larger life fill than immediately before the hit, the 34 px `+350 RPM` callout flying from impact to the bar on a full-credit starting Brass pot kill, the white outline flash and the `LAUNCH READY!` flash. A follow-up frame shows the next live target bracketed and the tutorial copy gone. Use the first three CI storyboard positions for opening, held aim and impact in that order. Keep the parry capture later in the storyboard. Check that a capped kill displays only the credited gain and that a kill at full life produces no gain callout.
3. **Bounce and cancellation.** In separate held-aim shots, show a rim bank and a pillar bank, each with a bright approach, spark at the first contact and a dimmer rebound leg ending inside the bowl. Capture the same gesture after returning inside 28 px with no path, and a held pull on cooldown with only the dim direction cue.
4. **Idle, miss and returning play.** Capture an idle first-run frame around five seconds showing lower RPM and a shorter fill, a lower countdown, and the guide still visible. A separate frame after a missed shot shows the guide and surviving target. With completed hints, compare the opening without the guide to the idle nudge at five seconds. With `qa_hints=0`, the five-second frame has the goal, bar and target cue without the nudge.
5. **Boss handoff.** Capture the transition from `BOSS IN` to the named boss and HP bar, with `DEFEAT THE BOSS` and brackets on the boss. Capture Bowl 3 with `DEFEAT BOTH BOSSES`, then with the brackets on the remaining Idol. In a Draft frame, the play goal and world cues are hidden and the forge is readable.
6. **Results.** Capture a pre-boss loss, a boss-fight loss and a final clear. The corresponding reason line appears directly below each title with room for the stats, seed, core strip, build ring and `SPIN AGAIN`. Capture the next Bowl 1 frame after restarting from End.

7. **First-run assist and low life.** With starting Brass, no damage and no gains, verify the assisted horde drains 75 RPM per playable second and reaches about 1,700 RPM at the 24 s boss handoff. Verify scheduled Saw-Top events are skipped at zero, one and two kills, and that the next scheduled event can spawn one after the third kill. Verify standard tuning at the boss handoff and on a returning run with completed hints. Drive life to 1,500 RPM and capture the shortened red bar and `LOW SPIN` beside it. Verify the outline pulses once per second and normal styling returns above the threshold.
8. **Fresh-eyes multiple choice.** Give a reviewer unfamiliar with the game only the full-viewport opening, held-aim and impact screenshots from the first five seconds, in order. Supply no rules, captions, answer key or later frames. Require all four answers correct.

   | Question | Choices | Expected answer |
   |---|---|---|
   | What should you do now? | Wait for the timer / Smash enemies to keep spinning until the boss arrives / Collect the gold brackets | Smash enemies to keep spinning until the boss arrives |
   | Which piece do you control? | The north pot in brackets / The top inside the ring labelled YOU / Any piece you drag from | The top inside the ring labelled YOU |
   | What does the large number above the bottom bar measure? | Score / Seconds until the boss / Remaining life measured in RPM | Remaining life measured in RPM |
   | Where should the launch path point? | Toward a live enemy such as the bracketed pot / Toward the timer / Toward the bottom bar | Toward a live enemy such as the bracketed pot |

9. **Floor hazard clarity.** In a fresh Bowl 1 run, verify the first storyboard frame still shows the goal and `YOU`. Within two seconds or on approach, see `OIL: SLIDE FAST OR LOSE SPIN` beside the dark slick. On first approach in Bowl 3, see `DRAIN: PULLS YOU IN, EATS SPIN` beside the magnetic vortex. Look for an inward chevron while the drain pulls the top and a brief `-RPM` when spin loss begins. Bumpers and vents each show their own one-line explanation on first approach. Verify that repeat encounters, retries and a reload of saved progress keep each seen label hidden.
