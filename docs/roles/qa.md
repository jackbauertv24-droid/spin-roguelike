# DEADSPIN QA notes

## Browser playtest architecture (`tools/playtest.mjs`)
- **CLI & viewport contract:** `node tools/playtest.mjs <url> <outdir>` runs headless Chromium (`390×693` CSS viewport, `deviceScaleFactor: 2`, `isMobile: true`, `hasTouch: true`, SwiftShader WebGL flags), matching `tools/smoke.mjs`. Always wait for `BUILD <stamp>` on stdout/console before acting, and exit `1` only on missing boot stamp, `pageerror`, `console.error`, or Godot `ERROR:` / `SCRIPT ERROR:` lines.
- **Touch-only input:** Never use `page.mouse` (`pointing/emulate_touch_from_mouse=true` is enabled in `project.godot`). Emit real touch drags and taps through a CDP session (`Input.dispatchTouchEvent`) mapped from `720×1280` virtual design coordinates onto the live `<canvas>` bounding box (`canvas_resize_policy=2`).
- **Capture & decode off the browser main thread:** Playwright's `page.screenshot()` stability waits and in-page `OffscreenCanvas` decoding stall input for 4–9 s per call while Godot continues ticking `_physics_process` at `60 Hz`, starving RPM. Always capture via CDP `Page.captureScreenshot` and decode PNG scanlines directly in Node (`node:zlib`, `< 50 ms` per frame).

## Reliable screen-state & telemetry rules
- **Never infer run end from static frames:** Hit-stop (`0.05 s`), Draft modals, and small sprites moving over the dark bowl can all look static at coarse resolution. Classify screens strictly from `720×1280` visual invariants:
  - **`play`:** Bright golden bowl rim (`luma >= 95`).
  - **`draft`:** Modal-dimmed bowl rim (`luma < 85`), 3 `#23212f` card columns across `y = 430..750`, white `"BOLT A RIM WEAPON"` title, and no `SPIN AGAIN` button.
  - **`end_cleared` / `end_toppled`:** Modal-dimmed bowl rim (`luma < 85`), `SPIN AGAIN` button (`Rect2(150, 872, 420, 96)`, checking both enabled white text and `0.35 s` `end_guard` disabled gray text), no 3-column draft cards, and gold (`#ffe082`) or coral-red (`#ff625e`) title pixels.
- **Only claim what saved screenshots show:** Always run `inspectPngBuffer` on the saved storyboard PNG buffers themselves, visually inspect every PNG before writing QA reports, and return `null` (never guess) when HUD timer digits are occluded by modal headers.

## M1–M2 QA & balance lessons
- **Opening launch & Saw-Top avoidance:** Wave 1 Clay Pots have `50 HP` so an immediate full-pull center launch (`~52` post-friction damage at `3,500 RPM`) shatters in 1 hit and refunds cooldown. Delaying the opening launch lets passive drain drop RPM below the 1-shot threshold. Unparried Saw-Top clashes cost `-800 RPM` in M2, so automated playtest bots must filter Pot launch lanes for Saw-Top clearance (`>= 92 px`) or kite tangentially.
- **Draft Blueprint & card badges:** In M2 drafts (`15, 30, 45, 60, 75 s`), blueprint sockets sit on `r = 96 px` around `(360, 258)` (`Socket 0` at `(456, 258)`, opposite `Socket 3` at `(264, 258)`, wrap-adjacent `Socket 5` at `(408, 175)`), `REFORGE (-300 RPM)` sits at `(360, 834)`, and gold header pills at `y = 442..469` flag `FUSE -> TIER II` or `ALLOY SYNERGY` cards. Comparing badge visibility at an opposite vs. adjacent socket distinguishes duplicate fusions from adjacency synergies without internal hooks.
- **Font glyph coverage:** Godot's default fallback font lacks several dingbat/arrow Unicode symbols (`★`, `→`, `⚡`), rendering hex tofu boxes in UI badges unless ASCII/supported glyphs or a custom font are used.
