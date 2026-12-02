# DEADSPIN QA notes

## Browser playtest architecture (`tools/playtest.mjs`)
- **CLI & viewport contract:** `node tools/playtest.mjs <url> <outdir>` runs headless Chromium (`390×693` CSS viewport, `deviceScaleFactor: 2`, `isMobile: true`, `hasTouch: true`, SwiftShader WebGL flags), matching `tools/smoke.mjs`. Always wait for `BUILD <stamp>` on stdout/console before acting, and exit `1` only on missing boot stamp, `pageerror`, `console.error`, or Godot `ERROR:` / `SCRIPT ERROR:` lines.
- **Touch-only input:** Never use `page.mouse` (`pointing/emulate_touch_from_mouse=true` is enabled in `project.godot`). Emit real touch drags and taps through a CDP session (`Input.dispatchTouchEvent`) mapped from `720×1280` virtual design coordinates onto the live `<canvas>` bounding box (`canvas_resize_policy=2`).
- **Capture & decode off the browser main thread:** Playwright's `page.screenshot()` stability waits and in-page `OffscreenCanvas` decoding stall input for 4–9 s per call while Godot continues ticking `_physics_process` at `60 Hz`, starving RPM. Use CDP screencast PNGs for combat decisions and reuse the triggering frame for evidence. Use CDP `Page.captureScreenshot` when the stream has no recent frame. Decode PNG scanlines directly in Node with `node:zlib`.

## Reliable screen-state & telemetry rules
- **Never infer run end from static frames:** Hit-stop (`0.05 s`), Draft modals, and small sprites moving over the dark bowl can all look static at coarse resolution. Classify screens strictly from `720×1280` visual invariants:
  - **`play`:** Visible stage HUD, boss bar, or bright bowl rim (`luma >= 95`) after checking modal signatures.
  - **`draft`:** Modal-dimmed bowl rim (`luma < 85`), slate card columns across `y = 430..750`, white draft header (`"BOLT A RIM WEAPON"` or `"BOSS SLAIN - FORGE & DESCEND"`), and no `SPIN AGAIN` button.
  - **`end_cleared` / `end_toppled`:** Modal-dimmed bowl rim (`luma < 85`), `SPIN AGAIN` button (`Rect2(150, 872, 420, 96)`, checking both enabled white text and `0.35 s` `end_guard` disabled gray text), no 3-column draft cards, and gold (`#ffe082`) or coral-red (`#ff625e`) title pixels.
- **Only claim what saved screenshots show:** Always run `inspectPngBuffer` on the saved storyboard PNG buffers themselves, visually inspect every PNG before writing QA reports, and return `null` (never guess) when HUD timer digits are occluded by modal headers.

## M1–M2 QA & balance lessons
- **Opening launch & Saw-Top avoidance:** Wave 1 Clay Pots have `50 HP` so an immediate full-pull center launch (`~52` post-friction damage at `3,500 RPM`) shatters in 1 hit and refunds cooldown. Delaying the opening launch lets passive drain drop RPM below the 1-shot threshold. Unparried Saw-Top clashes cost `-800 RPM` in M2, so automated playtest bots must filter Pot launch lanes for Saw-Top clearance (`>= 92 px`) or kite tangentially.
- **Draft Blueprint & card badges:** In M2 drafts (`15, 30, 45, 60, 75 s`), blueprint sockets sit on `r = 96 px` around `(360, 258)` (`Socket 0` at `(456, 258)`, opposite `Socket 3` at `(264, 258)`, wrap-adjacent `Socket 5` at `(408, 175)`), `REFORGE (-300 RPM)` sits at `(360, 834)`, and gold header pills at `y = 442..469` flag `FUSE -> TIER II` or `ALLOY SYNERGY` cards. Comparing badge visibility at an opposite vs. adjacent socket distinguishes duplicate fusions from adjacency synergies without internal hooks.
- **Font glyph coverage:** Godot's default fallback font lacks several dingbat/arrow Unicode symbols (`★`, `→`, `⚡`), rendering hex tofu boxes in UI badges unless ASCII/supported glyphs or a custom font are used.

## M3 live QA

- Gate live play on the deployed `BUILD` stamp and verify that its source includes the required merge. A newer repo HEAD alone does not show what the live site serves.
- Keep combat gestures outside modal hit targets. A frame can become stale between classification and touch down. Starting at virtual `(360, 1090)` let the bot fight and still explicitly open, retarget, and pick from the timed draft.
- The boss bar is a separate HUD signature and replaces the countdown. Use its border to detect arrival, then track the Regent's cyan hub in its red body for aimed launches and nearby parry attempts. Save the last horde frame and the first boss frame. Treat tap labels as attempted input. Confirm effects and damage from the corresponding PNGs.
- T18 reached Bone Regent in three screenshot-documented runs and recorded a successful loss-screen restart. Use close successive frames or timed input and capture for exact RPM awards, hazard cycles, and restart latency. Later bowls and the clear screen still need live coverage.

## M4 live QA

- Use fresh browser contexts for daily and challenge comparisons. Record the UTC day and the in-game seed for each run. A timezone with a different local calendar date is a useful check that the seed follows UTC.
- An idle opening keeps the combat input fixed. Capture the starter, incoming wave, and first draft, then choose the same card and compare end stats. Screenshots taken at similar wall-clock times can be on different simulation ticks. Use the fixed-step replay test for exact enemy positions and RNG stream independence.
- Capture the end screen and download the card through its Save PNG action. Inspect the downloaded image at full size and compare its seed, score inputs, boss progress, and mounted sprites with the run. A fusion result exercises the collar artwork.
- Record the link generated by Copy Challenge Link and open that exact value in a new context. Start with a query parameter and a fragment to check that both survive. Record whether the clipboard or the selectable prompt supplied the link, and verify the seed override with a non-daily seed.
- Record native PNG sharing separately from the Chromium fallback. The fallback message and a successful download verify the path available when native file sharing is unavailable.
- In T20 the daily draft and end captures matched byte for byte across fresh sessions. Save PNG worked. Copy Challenge Link and Share Card had no visible effect. The deployed evaluator returns null for plain objects, so checking the helper in isolation missed the bridge failure. Capture the actual browser API outcome from the button before marking a share action verified.

## T23 live boss and sharing QA

- Start the progression run with `qa_bowl=1&qa_god=1` to keep the horde and draft transitions intact. Use `qa_phase=boss` with each bowl for controlled mechanic probes. God mode retains boss attacks while suppressing RPM loss. The QA clear screen hides the share actions.
- The full T23 progression reached 3/3 bosses and the clear screen. Separate captures documented the Regent summoning and a 1,200 RPM parry, Goliath's exposed core, and Gemini's linked, severed, and Unbound phases. Inspect the actual frames before citing a damage, descent, or restart label. Screencast frames can lag a touch action, especially when the arena is paused.
- Use a regular run for Share Card and Copy Challenge Link. Grant clipboard access in one fresh context and explicitly deny writes in another. Check the clipboard value after success, then check the focused selection and Close behavior in the denied context. A rejecting Web Share stub tests the denied response and file handoff. Native share-sheet behavior requires a browser and platform that support it.
- T23 confirmed that the denied clipboard panel closes and Save PNG remains usable. The instruction to select Copy stayed visible after the panel closed.

## T29 live M5 QA

- Verify the deployed pack stamp against the merge time and revision before running hooks. When direct browser access is unavailable, the published CI storyboard can document the served export if its recorded stamp matches the live pack. Record that the input ran against the CI export before deploy.
- Use a fresh regular browser session for onboarding persistence and Core unlocks. Capture the first draft, read `deadspin_meta_v1` after the pick, then reload before the idle launch nudge can appear. A same-page Spin Again only proves restart.
- Use `qa_unlock=1` for selector and sprite-swap probes, a regular `core=glass` challenge for RPM and share checks, and `qa_bowl=3&qa_god=1&qa_fps=1` for pool coverage. Capture closely spaced frames for the pull, refund, and parry effects. Inspect each frame before attributing an outcome to a logged touch.
- Measure the served pack, shell, icons, and both audio worklets together. Record the stock WASM separately and measure the source PNGs at the deployed revision.

## T43 M8 tutorial QA

- Check the `main` web workflow conclusion alongside the live `BUILD` stamp: `Play test storyboard` runs only on `refs/heads/main` and gates `deploy-pages`, so a storyboard harness timeout leaves GitHub Pages (and `T42`'s screenshot fetch) on the previous commit even after the branch merge gate passed.
- In `tools/playtest.mjs`, any `page.waitForFunction` predicate is serialized into the browser context and must receive Node loop variables (`targetStep`, `targetKills`) through its `arg` parameter. Always check `step !== targetStep || kills >= targetKills` alongside `launchReady`, because Step 3 locks `Rip-Launch` (`launchReady === false`).
- Avoid synchronous `2×` `Page.captureScreenshot` calls between a `0.30×` slow-motion `"TAP NOW!"` cue (`~1.01–1.06 s` real time) and the parry tap, and avoid holding a touch drag stationary past `~750 ms` in mobile emulation (which triggers Chromium `touchcancel`). Reuse recent screencast frames or `1×` captures during active slow-motion cues, pull tutorial launches from `(360, 900)`, and wrap Step 3 and Step 5 parry taps in a retry loop across `cue` cycles.
- Verify tutorial onboarding states across isolated contexts and full page reloads: fresh storage (`SKIP TUTORIAL` hidden, writes `tutorial_seen: true, tutorial_done: false`), reload before completion (`SKIP TUTORIAL` visible at `Rect2(536, 22, 156, 48)`, writes `tutorial_done: true` on tap), reload after completion (boots straight into `BOWL 1/3`), End-Screen `REPLAY TUTORIAL` (`Rect2(200, 1032, 320, 64)`), and `?qa_tutorial=1|0` plus `Copy Challenge Link` query stripping.
