# T18 M3 live browser QA

Tested the live build from the README at `BUILD 20261201-0917-062a1e9`. Its source commit descends from T17 merge `0788bd5` (09:14:37 UTC). The preceding deployment, `20261201-0902-30cee70`, was still serving when QA began. The playtests used CDP touch input in headless Chromium at a 390 × 693 CSS viewport with touch and mobile emulation. Screenshot links point to local evidence under the ignored `scratch/` directory.

## Runs

Seven runs reported the same build stamp and zero page, console, or Godot errors. Runs 3, 5, and 7 captured active fights with Bone Regent. Each run ended on a visible `TOPPLED!` screen and returned to Bowl 1 after `SPIN AGAIN`.

| Run | End screen | Boss combat evidence |
|---|---|---|
| 1 | [0:19](../scratch/m3-run-1/09-end-screen.png) | No boss combat frame |
| 2 | [0:37](../scratch/m3-run-2/04-end-screen.png) | No boss combat frame |
| 3 | [0:36](../scratch/m3-run-3/09-end-screen.png) | [Reduced Regent HP](../scratch/m3-run-3/08-boss-1-parry-4.png) |
| 4 | [0:14](../scratch/m3-run-4/11-end-screen.png) | No boss combat frame |
| 5 | [0:36](../scratch/m3-run-5/12-end-screen.png) | [Reduced Regent HP](../scratch/m3-run-5/11-boss-1-parry-4.png) |
| 6 | [0:14](../scratch/m3-run-6/06-end-screen.png) | No boss combat frame |
| 7 | [0:33](../scratch/m3-run-7/12-end-screen.png) | [Regent duel](../scratch/m3-run-7/11-boss-1-parry-4.png) |

## Acceptance

| # | Verdict | Screenshot evidence and coverage |
|---|---|---|
| 1. Instant loop and Build Factory | **NOT OBSERVED** | [Opening](../scratch/m3-run-3/01-start.png) shows immediate `BOWL 1/3`, `0:24`, one mounted weapon, and three Clay Pots in Sunken Ossuary. [After launch](../scratch/m3-run-3/02-after-launch.png) shows the player displaced upfield and the kill count increased. [Tap](../scratch/m3-run-3/03-after-parry.png) shows the cyan ring and partial parry cooldown. The frames do not isolate one opening impact or its immediate cooldown refund. |
| 2. M2 UI fixes | **PASS** | [Fusion draft](../scratch/m3-run-5/04-draft-1.png) shows `* FUSE -> TIER II`. [Alloy draft](../scratch/m3-run-1/06-draft-1-reforged.png) shows `+ BLAZING CYCLONE`. The visible badges render without missing-glyph boxes, and the stage, timer, and score labels are hidden. The [end modal](../scratch/m3-run-5/12-end-screen.png) shows all five stats above a visibly separate six-socket ring, with the top bar hidden. |
| 3. Three distinct bowls and sprite-backed world art | **NOT OBSERVED** | [Sunken Ossuary](../scratch/m3-run-1/01-start.png) shows the brass-and-basalt arena and floor hazard artwork. No Slag Foundry or Astral Sanctum transition was captured. The screenshot cannot establish how the art was authored or rendered. |
| 4. Four interactive floor hazards | **NOT OBSERVED** | [Ossuary opening](../scratch/m3-run-1/01-start.png) shows the two pillars and Oil Slick. The saved frames do not isolate a pillar ricochet or slam, oil-induced skating or skid, magnetic pull, or a vent cycle. |
| 5. Bone Regent | **NOT OBSERVED** | [The final horde second](../scratch/m3-run-7/06-before-boss-1.png) and [the next boss frame](../scratch/m3-run-7/07-boss-1-arrival.png) show the timer replaced by the named boss bar and the pot/saw group gone. [The Regent and its first pack](../scratch/m3-run-3/04-boss-1-arrival.png) show `BOSS 1/3`, a named HP bar, and three Skull-Tops in the arena. [Duel](../scratch/m3-run-3/07-boss-1-parry-3.png) shows a shorter HP bar with the player in a cyan parry effect near the Regent. [Run 7](../scratch/m3-run-7/11-boss-1-parry-4.png) shows a red Regent flash. The exact transition tick, Skull-Top one-shot damage, the charge lunge, the precise parry RPM award, and the post-kill draft remain unverified. |
| 6. Furnace Goliath | **NOT OBSERVED** | The furthest captured encounter was [Bone Regent](../scratch/m3-run-5/11-boss-1-parry-4.png). No Furnace Goliath, Saw Ring break, Overheat, exposure, or descent to Bowl 3 frames were captured. |
| 7. Gemini Idols and Gauntlet Clear | **NOT OBSERVED** | [Toppled](../scratch/m3-run-5/12-end-screen.png) and [restart](../scratch/m3-run-5/13-after-restart.png) show that `SPIN AGAIN` returns a loss to Bowl 1. No twin tether, sever, Soul Unbound, or clear screen was captured. The restart pair cannot establish a sub-50 ms restart. |

## Bugs

No game defect was confirmed in the captured scenarios. One playtest defect affected early runs. Near the 12-second draft transition, the bot could issue a combat tap or start a drag at the center card using an earlier arena frame. Run 5 recorded the [open draft](../scratch/m3-run-5/04-draft-1.png), followed by a [frame labeled as socket retargeting](../scratch/m3-run-5/05-draft-1-socket-3.png) that already shows active play and a mounted Mirror Buckler. The harness now starts combat gestures below the modal buttons and saves the same frame used to identify a draft. Run 7 shows the [open draft](../scratch/m3-run-7/04-draft-1.png) and [retargeted draft](../scratch/m3-run-7/05-draft-1-socket-3.png) still open with the opposite socket selected.

## Balance impressions

- In run 1, 17 kills and 0 successful parries accompanied a loss at 0:19 before the boss. The post-draft frames show RPM falling from 1,749 to 1,111 within one displayed countdown second. The opening horde looked punishing when this bot missed defensive timing. [Post-draft](../scratch/m3-run-1/07-post-draft-1-build.png), [next combat frame](../scratch/m3-run-1/08-after-10s-play.png), [loss](../scratch/m3-run-1/09-end-screen.png).
- Run 3 entered the Regent encounter at 4,488 RPM with a nearly full boss bar. By the fourth parry-attempt frame, the player had 248 RPM while most of the Regent's bar remained. Run 5 ended at 0:36 with 28 kills and four parries. Both fights show a large gap between damaging the Regent and finishing the fight with a two-weapon build under automated touch timing. These attempts do not establish a human difficulty curve. [Run 3 arrival](../scratch/m3-run-3/04-boss-1-arrival.png), [run 3 late duel](../scratch/m3-run-3/08-boss-1-parry-4.png), [run 5 loss](../scratch/m3-run-5/12-end-screen.png).
