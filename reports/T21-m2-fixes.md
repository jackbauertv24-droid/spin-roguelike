# T21 — M2 QA fixes

| QA bug | Fix | Verification |
| --- | --- | --- |
| Missing glyphs on Fusion and Alloy draft badges | Use `FUSE TO TIER II` and `ALLOY: <NAME>` in the existing badge style. | Exercise all six Alloy names, duplicate offers, and unrelated offers. Check that displayed characters exist in the default font and that the text fits inside the badge. |
| Draft title overlaps the top HUD | Hide the wave, timer, and score labels while the draft is visible. Restore them when play resumes. | The scene test opens a draft through the physics tick, checks that all three labels are hidden, then selects a card through touch input and checks that they return. |
| End-screen upper sockets overlap the Parries line | Move the stats block up 18 virtual pixels. | The scene test opens the defeat screen and checks that the four-line label sits below the title and at least 10 virtual pixels above each socket. |

Godot completed the headless suite with 303 checks and zero failures, including the existing combat, balance, and restart checks. Verification used scene state, actual font metrics, and control bounds. Browser screenshots were outside this verification.
