# DEADSPIN M4 design

## Scope

Make every run replayable by seed and give players a result card and a challenge link to share from the end screen. Runs still start directly in Bowl 1.

## Rules

- The default seed is the current UTC calendar date as a decimal integer, such as `20261201`. A run records its start day and seed. Restart resolves the current UTC day again so a daily run started after midnight uses the new seed.
- A web URL with exactly one `seed` parameter overrides the daily seed. After URL decoding, accept decimal digits representing an integer from 0 through 4,294,967,295. Missing, duplicate, malformed, or out-of-range values use the daily seed. Challenge retries keep the override.
- The seed determines the starter, spawn randomness, and draft draws. Arena layouts and wave rules are fixed. The same combat inputs and draft choices reproduce a run. Spawn placement still respects the current player position, and draft eligibility still depends on the build. Spawn randomness and draft randomness use separate streams.
- The end screen shows the run seed and offers **Share card**, **Save PNG**, and **Copy challenge link** on the web. A portrait card includes the end outcome, score (peak RPM rounded to an integer, plus 100 per kill and 1,000 per boss encounter cleared), boss progress and furthest boss reached, peak RPM, kills, seed, UTC start day, and the actual core and weapon sprites with fusion collars and Alloy bridges. Card art uses the existing textures and UI chrome.
- Share uses the native share sheet when it accepts PNG files. Save downloads the PNG directly. Copy pins the active seed in the current page URL, keeping other parameters and the fragment. If the browser denies clipboard access, show a panel with the challenge link selected for manual copying. Native builds save the PNG to their user data folder.

## Acceptance

1. The same UTC day and challenge URL resolve consistently. Timezone offsets, midnight rollover, duplicate parameters, percent encoding, and seed bounds have automated coverage.
2. Two runs with the same seed and input reproduce the starter, spawned enemies, and draft hands. Draft randomness is independent of spawn counts.
3. A completed run shows its seed and produces a readable sprite-backed PNG. The web actions can share or download it, and the copied URL restores the same seed in a new session.
4. The end screen fits its stats, build, and actions with the existing restart position. M3 controls and combat coverage still pass.

## QA hooks

- Add `qa_bowl=1`, `2`, or `3` to open at the start of that bowl. Add `qa_phase=boss` with a valid bowl to jump straight to its boss encounter.
- `qa_god=1` works with any starting point. It blocks passive RPM loss and damage while retaining boss attacks, parries, and knockback.
- The hooks are opt-in and case-sensitive. Duplicate or malformed values disable the affected parameter. The seed continues to come from the daily or challenge rule. QA runs display **QA RUN** and have no result sharing controls. Challenge links remove all QA parameters.
