# T19 M4 viral features

## Changes

- Daily runs use the UTC calendar date as their seed. A valid `?seed=` override pins a challenge across UTC days, and the end screen displays the actual seed. The same input and draft choices reproduce the run. Independent spawn and draft streams prevent combat spawn counts from changing draft draws.
- The end screen generates a 720 × 900 PNG with the finished core and mounted weapons, outcome, score, peak RPM, kills, boss progress, seed, and UTC start date. Fusion collars and Alloy bridges come from the same sprite tree used in the arena.
- Web builds offer Share Card, Save PNG, and Copy Challenge Link. Browsers without PNG sharing can use Save PNG. Clipboard denial opens a selectable link. Native builds save the card to the game’s user data folder.
- T18 recorded no game defects marked FAIL. Its confirmed issue was in the playtest harness and had already been corrected there.

## Verification

- Godot 4.7.2 passed **419 checks with zero failures**. Coverage includes UTC rollover, strict URL decoding and bounds, same-seed combat and draft replay, matching reforges, and the end-screen seed. Existing M3 balance gates passed after the RNG split. Idle cleared 0/12, simple reached Bone Regent 12/12 and cleared 0/12, and skilled cleared 12/12.
- The release Web export built successfully and included the sharing script. A Node mock of the browser APIs verified PNG file handoff, share cancellation and unsupported sharing, clipboard success, clipboard-denied prompt fallback, and the challenge URL’s query and fragment handling.
- Live browser PNG capture, download, clipboard, and share-sheet behavior remain unverified. Playwright could not be resolved from this worktree and no Chromium executable was on its command path.

```sh
godot --headless --path game --editor --import --quit
godot --headless --path game -s res://tests/run_tests.gd
```
