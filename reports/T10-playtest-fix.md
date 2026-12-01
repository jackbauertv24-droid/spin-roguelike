# T10 — Playtest End-Screen & Active-Play Fix (agy, QA)

## What Failed in T07 & What Changed
In T07, `tools/playtest.mjs` inferred the end of a run from low frame-to-frame pixel differences (`changedPixels <= 3` or low global MAE) and decoded screenshots through in-page `OffscreenCanvas` calls. That caused two failures:
1. Static or sparse frames (draft modals, hit-stop, or small sprites moving over a large static bowl) could be mistaken for the End Screen mid-run (`0:55` remaining).
2. Playwright's `page.screenshot()` stability waits plus main-thread `OffscreenCanvas` decoding stalled input for several seconds per check, starving runs of launches or exhausting the wall-clock timeout (`0:21` remaining).

### Fixes in `tools/playtest.mjs`
1. **Explicit HUD/Modal Pixel Classification (Never Static-Frame Alone):**
   - Decodes PNG frames directly in Node (`node:zlib`) with zero browser main-thread contention and maps samples onto `720×1280` design space.
   - Separates active `play` (including `0.05 s` hit-stop and `0.35 s` topple squash, where the golden bowl rim stays bright at `luma >= 95`) from `0.72`-alpha modal overlays (`luma < 85`).
   - Requires explicit End Screen visual invariants before ending a run: dimmed bowl rim, the `#23212f` + bordered `SPIN AGAIN` button at `(150..570, 872..968)` with button text, absence of 3-column draft cards, and either gold `"BOWL CLEARED!"` (`endReason: "bowl_cleared"`) or coral-red `"TOPPLED!"` (`endReason: "toppled"`) title pixels.
   - Detects Weapon Draft modals separately via dimmed bowl rim, 3 `#23212f` card columns across `y = 460..735`, white `"BOLT A RIM WEAPON"` header pixels (supporting both M1 mid-screen and M2 top-header layouts), and absence of `SPIN AGAIN`. When open, captures a `draft-<n>.png` storyboard shot, taps a weapon card at `y = 585`, and verifies the modal closes before incrementing `draftsHandled`.
2. **Direct CDP Captures & Active Enemy-Aimed Play:**
   - Uses CDP `Page.captureScreenshot` rather than `page.screenshot()` stability waits, cutting per-frame inspection overhead from ~5 s to ~0.9 s so launches fire consistently above the `0.75 s` cooldown without long AFK gaps.
   - Tracks the brass player core and enemy clusters inside the bowl, prioritizing Clay Demon-Pots for shatter-through kills and triggering reactive Spark-Parry taps when enemies enter close clash range.
3. **Expanded `playtest.json` Telemetry:**
   - Records top-level and `gameplayObservations` fields: `endReason` (`"bowl_cleared"`, `"toppled"`, `"static_placeholder"`, or `"timeout"`), `finalTimerText` (`6×9` glyph template match on the HUD countdown timer when visible, else `null`), `draftsHandled`, `finalScreenshotIsEndScreen` (measured directly on the saved `*-end-screen.png` buffer), and `restartVerified` (verifying `*-after-restart.png` returns to `play` after tapping `SPIN AGAIN`).

## Results of Two Consecutive Live Runs
Tested twice back-to-back against the live GitHub Pages deployment (`BUILD 20261201-0811-b8d2483`, which already includes M2 6-socket draft UI opening its first draft at `1:15`):

| Metric | Run 1 (`scratch/live-a`) | Run 2 (`scratch/live-b`) |
|---|---|---|
| Exit / Status | `0` (`PASS`, `0` console/page errors) | `0` (`PASS`, `0` console/page errors) |
| Duration | `35.5 s` (`7` screenshots) | `33.7 s` (`7` screenshots) |
| `01-start.png` | `WAVE 1/3`, `1:30`, active arena | `WAVE 1/3`, `1:30`, active arena |
| `02-after-launch.png` | `WAVE 1/3`, `1:28`, post-launch motion | `WAVE 1/3`, `1:28`, post-launch motion |
| `03-after-parry.png` | `WAVE 1/3`, `1:22`, active combat | `WAVE 1/3`, `1:23`, active combat |
| `04-draft-1.png` | `"BOLT A RIM WEAPON"` modal (`12` kills, `1556 RPM`); drafted Card 0 (`Dynamo Thruster`) | `"BOLT A RIM WEAPON"` modal (`11` kills, `4077` peak RPM, `797 RPM`); drafted Card 0 (`Grapple Hook`) |
| `05-after-10s-play.png` | `WAVE 1/3`, `1:14`, gameplay resumed after draft | `WAVE 1/3`, `1:14`, gameplay resumed after draft |
| `06-end-screen.png` | Real **`"TOPPLED!"`** End Screen (`TIME 0:21`, HUD `1:09`, `16` kills, `SPIN AGAIN`, both starter + drafted weapons shown in socket ring) | Real **`"TOPPLED!"`** End Screen (`TIME 0:21`, HUD `1:09`, `4077` peak RPM, `18` kills, `SPIN AGAIN`, both starter + drafted weapons shown in socket ring) |
| `07-after-restart.png` | Fresh restart (`WAVE 1/3`, `1:30`, `KILLS 0`, `3411 RPM`, new starter weapon) | Fresh restart (`WAVE 1/3`, `1:30`, `KILLS 0`, `3420 RPM`, new starter weapon) |
| `playtest.json` summary | `endReason: "toppled"`, `finalTimerText: "1:09"`, `draftsHandled: 1`, `finalScreenshotIsEndScreen: true`, `restartVerified: true` | `endReason: "toppled"`, `finalTimerText: "1:09"`, `draftsHandled: 1`, `finalScreenshotIsEndScreen: true`, `restartVerified: true` |

Both runs handled the first weapon draft modal visually and ended on a verified `"TOPPLED!"` End Screen (`06-end-screen.png`) followed by a verified `1:30` `WAVE 1/3` restart (`07-after-restart.png`). Neither run reached `"BOWL CLEARED!"` or a second draft because Saw-Top clashes around `0:21` elapsed (`1:09` remaining) toppled the heuristic bot.

## Limits
- **Heuristic Bot Skill vs. Saw-Tops:** Coarse RGB clustering on `~0.9 s` CDP snapshots cannot predict `0.30 s` Saw-Top lunge telegraphs at `60 Hz`, so runs on the retuned build typically topple after 1 draft (~21 s simulated) rather than surviving to later drafts or `0:00` `"BOWL CLEARED!"`.
- **Occluded Timer Text on Modals:** When M2's `"BOLT A RIM WEAPON"` header overlaps the top-center timer (`04-draft-1.png`), or when the dimmed red/gray timer fails strict glyph template distance, `timerText` for that frame returns `null` rather than guessing, and `finalTimerText` falls back to the last cleanly decoded HUD timer (`"1:09"`).
- **Layout Coupling:** End-screen and draft classification depend on the `720×1280` button/title color and coordinate layout (`SPIN AGAIN` around `y = 872..968`, 3 draft cards across `y = 430..750`); major UI redesigns will require updating those regions.
