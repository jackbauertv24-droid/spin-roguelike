# T44 — Tutorial storyboard in CI

The normal playtest bypasses the tutorial and keeps its own screenshots and `playtest.json`. The tutorial run opens the exported game with `qa_tutorial=1`, plays the five lessons with touch gestures, and writes `tutorial.json` and the eight frames below. The driver treats browser, game, and capture errors as failures. It does not grade gameplay.

On main, the Web workflow runs the tutorial after the normal playtest. It publishes both galleries through the existing Pages artifact. The tutorial gallery is at `playtest/tutorial/` and links back to the normal storyboard.

| Frame | What the reviewer sees |
| --- | --- |
| `01-smash.png` | Held launch aimed at the first Pot, with the spin-life objective. |
| `02-chain-launch-refill.png` | The first Chain Pot kill, with the reload lesson and the refilled cyan **LAUNCH READY!** bar. |
| `03-parry-tap-now.png` | The red Saw-Top lunge in slow motion with **TAP NOW!** and the parry lesson. |
| `04-parry-success.png` | The Saw-Top impact, damage and **+900 RPM** from a successful Spark-Parry. |
| `05-build.png` | The tutorial weapon draft, socket layout, and Fusion and Synergy guidance. |
| `06-skulls-fuel.png` | A Skull-Top kill with **+240 RPM** and the **SKULLS ARE FUEL** lesson. |
| `07-boss-parry.png` | The Regent's guided charge and **TAP NOW!** prompt. |
| `08-ready.png` | The **YOU'RE READY!** finale before the real run. |

To run the tutorial locally against a served Web export:

```sh
node tools/playtest.mjs --tutorial "$BUILD_URL" "$OUTPUT_DIRECTORY"
```

## Verification

The Web export completed the tutorial in headless Chromium through a scratch CDP adapter for the Playwright calls. The run wrote all eight filenames in order and recorded zero console errors. I inspected the captured Chain refill, Saw-Top impact, Skull-Top reward, and red-flash cues. The gallery script generated a link for every image and the JSON report. The main-branch workflow will exercise the same driver with Playwright.

The normal-mode smoke check reached the standard Bowl 1 opening. Full normal-run verification is pending because the local CDP adapter stalled during a later normal screenshot capture.
