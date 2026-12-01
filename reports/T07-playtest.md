# T07 — Automated Mobile Playtest (agy, QA)

## Deliverables
- `tools/playtest.mjs` — Playwright (Node ESM) automated touch playtest and storyboard generator.
- `reports/T07-playtest.md` — QA documentation, local usage guide, live verification results, and limits.

## How It Works
`tools/playtest.mjs` launches headless Chromium with the same SwiftShader WebGL flags and portrait mobile emulation as `tools/smoke.mjs` (`390×693` CSS viewport, `deviceScaleFactor: 2`, `isMobile: true`, `hasTouch: true`).

1. **Boot & Error Gate:** Waits up to `60 s` for Godot to print `BUILD <stamp>` while capturing `pageerror`, `console.error`, and Godot `ERROR:` / `SCRIPT ERROR:` console lines. Missing `BUILD ` output or any recorded error exits `1` after writing `playtest.json`.
2. **Design-to-Canvas Coordinate Mapping:** Queries the live `<canvas>` bounding box and maps `720×1280` virtual design coordinates to page CSS coordinates (`scale = min(w / 720, h / 1280)` with centered letterbox offsets), matching `html/canvas_resize_policy=2` in `game/export_presets.cfg` as well as letterboxed layouts.
3. **Touch-Only Input (No Mouse):** Dispatches multi-step `touchStart` → `touchMove` → `touchEnd` drags (`8 × 16 ms` steps) and crisp `55 ms` touch taps through Chromium DevTools Protocol (`Input.dispatchTouchEvent`), avoiding `page.mouse` and preventing double-fired mouse-emulated input.
4. **Storyboard Sequence (`01`–`06`):**
   - `01-start.png` — Initial state after `BUILD <stamp>` and WebGL frame settle.
   - `02-after-launch.png` — Shortly after a `150 px` virtual pull-and-release slingshot launch away from `(360, 600)`.
   - `03-after-parry.png` — After three cross-bowl `150 px` launches toward `(360, 600)` followed by a quick `55 ms` Spark-Parry tap.
   - `04-after-10s-play.png` — After `~10 s` of active play (excluding PNG encoding time) with periodic directional launches.
   - `05-end-screen.png` — End screen captured once the run finishes (up to `130 s` post-play budget to accommodate SwiftShader frame pacing). Lightweight CSS-scale JPEG diffs (`72×128` `OffscreenCanvas` grid counting cells with RGB delta `> 10`) detect canvas pauses: when static, the script taps `(360, 605)` (middle Weapon Draft card, safely above `SPIN AGAIN`) to clear `30 s` and `60 s` Draft modals and stops once the End Screen remains static (`end_screen_static`). Static placeholder builds short-circuit after a `3 s` stability check (`static_placeholder_detected`).
   - `06-after-restart.png` — Captured after waiting `450 ms` (clearing the `0.35 s` End Screen open guard) and tapping `SPIN AGAIN` at `(360, 920)`.
5. **Structured Output:** Writes `<outdir>/playtest.json` with `pass`/`status`, `buildStamp`, ISO timestamps, `canvasMapping`, `gameplayObservations`, `screenshots`, `actions`, `consoleErrors`, and `consoleLogs`.

## How to Run Locally
Serve an exported `build/web` directory (or pass a deployed URL) with `playwright` and Chromium available:

```bash
# Serve a local web export and run the playtest
(cd build/web && python3 -m http.server 8060 >/dev/null 2>&1 &)
node tools/playtest.mjs http://localhost:8060/index.html build/playtest-out
```

Optional environment overrides:
- `PLAYTEST_BOOT_TIMEOUT_MS` — Max wait for `BUILD ` console output (default `60000`).
- `PLAYTEST_MAX_WAIT_MS` — Max post-10s wait for run completion (default `130000`).
- `CHROMIUM_PATH` — Custom Chromium executable path if needed.

## Verification Summary
- **Live Pages Build (`20261201-0705-c739903`):** Passed (`0` console/page errors, `6/6` storyboard PNGs). Verified Wave 1 launch movement and kill-refunds, automatic `30 s` and `60 s` Weapon Draft card selection, full `1:30` completion (`"BOWL CLEARED!"` End Screen in `05-end-screen.png`), and instant `SPIN AGAIN` reset back to `WAVE 1/3` (`1:29`, `0` kills, new random starter weapon in `06-after-restart.png`).
- **Placeholder & Failure Harnesses:** Verified against a static placeholder canvas (`buildState: "static_placeholder"`, `6/6` screenshots, `exit 0`) and a simulated `SCRIPT ERROR:` page (`pass: false`, `playtest.json` written, `exit 1`).
- **Tuning Observation (for T06):** While idling from `t = 10 s` to `t = 90 s` after drafting Rim Weapons (Bone Scythe + Magma Cleavers), incoming Clay Demon-Pots walked into the spinning blades fast enough to sustain `15,000 RPM` (`OVERDRIVE!`) without player movement.

## Limits
- **Open-Loop Coordinates:** Without JS telemetry hooks into GDScript state, launches and parry taps target fixed virtual coordinates around `(360, 600)` rather than tracking live enemy positions; `PARRIES` can stay `0` if no enemy overlaps during the scheduled tap window.
- **Software WebGL Pacing:** SwiftShader rendering and full-resolution retina PNG encoding add wall-clock overhead (`~2.5 min` for a full `90 s` 3-wave run).
- **Non-Fatal Gameplay Outcomes:** Per QA brief rules, the script fails strictly on boot/page/Godot errors (`exit 1`) and records gameplay outcomes in `playtest.json` without failing on win/loss results.
