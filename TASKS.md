# Tasks

| ID | Task | Owner (role) | Status | Report |
|---|---|---|---|---|
| T01 | Repo, Godot skeleton, web export to GitHub Pages, public-content check | Claude (coordinator) | done | [T01](reports/T01-setup.md) |
| T02 | Design doc for M1 and asset list with style guide | agy (designer) | done | [T02](reports/T02-design.md) | |
| T02-X | Cross-check of the design doc | OpenCode | skipped: OpenCode failed 3× (reasoning hit output limit); owner chose to skip | |
| T03 | Image capability test: transparent sprites in the game's style | Codex (test) | done: real alpha, on-style → Codex is the artist | |
| T04 | M1 art | Codex (artist) | done | [T04](reports/T04-art.md) |
| T05 | M1 gameplay code | Codex (engineer) | done | [T05](reports/T05-m1.md) | |
| T05-X | Cross-check of the M1 code | — | dropped: OpenCode suspended; Claude reviews in T06 | |
| T06 | Review, merge, playable M1 on Pages | Claude (coordinator) | blocked by T04, T05 | |
| T08 | CI visual check: headless Chromium loads every build, fails on errors, publishes a screenshot | Claude (coordinator) | done | |
| T09 | M1 tuning round: idle must not win, launch kills a pot, balance sim | Codex (engineer, resumed session) | done | [T09](reports/T09-tuning.md) |
| T07 | Automated play test: Playwright storyboard of a real run, wired into CI | agy (QA) | done (end-screen detection flaky) | [T07](reports/T07-playtest.md) |

## Milestones
- **M1 hook playable:** one bowl, pull-launch with kill refund, tap parry, RPM life/damage loop, 3 rim weapons, 2 enemies, a 90-second run.
- M2 build factory · M3 arenas and bosses · M4 viral features (daily seed, share link, result card) · M5 web polish.
