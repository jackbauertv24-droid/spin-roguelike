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
| T10 | Play test: reliable end-screen detection and honest claims | agy (qa) | done | [T10](reports/) |
| T11 | M2 design: build factory | agy (designer) | done | [T11](reports/) |
| T12 | M2 art: new weapons and synergy effects | codex (artist) | done | [T12](reports/) |
| T13 | M2 code: build factory | codex (engineer) | done | [T13](reports/) |
| T14 | M2 QA: play test the build factory | agy (qa) | done | [T14](reports/) |
| T15 | M3 design: arenas and bosses | agy (designer) | done | [T15](reports/) |
| T16 | M3 art: bowls, hazards, bosses | codex (artist) | done | [T16](reports/) |
| T17 | M3 code: arenas and bosses | codex (engineer) | done | [T17](reports/) |
| T18 | M3 QA: bowls and bosses | codex (qa) | done | [T18](reports/) |
| T19 | M4 viral features: daily seed, share link, result card | codex (engineer) | done | [T19](reports/) |
| T20 | M4 QA: viral features on the live build | codex (qa) | done | [T20](reports/) |
| T21 | M2 bug fixes from QA | codex (engineer) | done | [T21](reports/) |
| T22 | Fix share/copy actions; QA jump-to-boss URL hooks | codex (engineer) | done | [T22](reports/) |
| T23 | QA: bosses and share actions on the live build | codex (qa) | done | [T23](reports/) |
| T24 | CI-gate end-to-end check (scripted, no LLM) | shell (infra) | done | [T24](reports/) |
| T25 | Fix stale copy instruction after closing the link fallback | codex (engineer) | done | [T25](reports/) |
| T26 | M5 design: game feel, cores, onboarding, performance | agy (designer) | done | [T26](reports/) |
| T27 | M5 art: cores and hint icons | codex (artist) | done | [T27](reports/) |
| T28 | M5 code: game feel, cores, onboarding, performance | codex (engineer) | done | [T28](reports/) |
| T29 | M5 QA against the acceptance list | agy (qa) | done | [T29](reports/) |
| T29C | Coverage re-check for T29 | codex (qa) | done | [T29C](reports/) |
| T29CF | Fix QA failures from T29C | codex (engineer) | done | [T29CF](reports/) |
| T29CR | Re-check T29C failures | codex (qa) | done | [T29CR](reports/) |
| T30 | Android: debug APK built in GitHub Actions | codex (engineer) | done | [T30](reports/) |
