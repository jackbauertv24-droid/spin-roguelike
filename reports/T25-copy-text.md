# T25 — Clear stale copy instruction on fallback close

## Fix

- Updated `game/scripts/result_share.js` so dismissing the clipboard-fallback `<dialog>` (either via the **Close** button or via the native dialog `close` event such as `Escape`) invokes `finish(run, "")` once for the active run.
- Guarded dialog teardown against duplicate close notifications when `dialog.close()` queues a subsequent `close` event, and suppressed close callbacks when a panel is replaced or dismissed programmatically (`copy`, `share`, `dismiss`, or `reset`).
- Updated `game/scripts/main.gd` (`on_browser_finish` and `SAVE_CARD`) so an empty browser callback clears `share_status` only when it still shows `"Select Copy to keep the challenge link."`, preserving any newer status text such as `"PNG download started."`, and so saving a PNG also dismisses any open non-modal fallback panel.

## Tests and verification

- Added `game/tests/result_share_test.mjs` covering clipboard success, clipboard denial fallback, **Close** button dismissal (including asynchronous `close` event deduplication), native `close` event dismissal, non-modal fallback dismissal, and programmatic replacement/reset without spurious empty callbacks.
- Added `test_share_fallback_status()` in `game/tests/run_tests.gd` to verify `Main.on_browser_finish` clears the fallback instruction for the active run, ignores stale run serials, preserves unrelated status messages, and executes the Node share-helper test suite during headless test runs.
- Headless Godot 4.7.2 passed **457 checks with 0 failures**, and the release Web export completed cleanly with the updated `scripts/result_share.js` packed. Live browser screenshot capture was not run because Playwright and Chromium were not on the worktree module/command path.
