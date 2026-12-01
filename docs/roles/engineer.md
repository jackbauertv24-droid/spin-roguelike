# DEADSPIN engineer notes

- `game/scenes/main.tscn` loads `main.gd`. It routes unhandled touch events, drives the pure simulation from the physics tick, and owns restart and overlay timing. Godot emulates touch from the left mouse button. Keep mouse events out of the gesture handler.
- `input_controller.gd` classifies primary-pointer gestures in 720×1280 coordinates. Pull lock uses the farthest drag distance, and release uses the current distance.
- `physics_sim.gd` owns combat, weapon sockets, spawns, and waves. `enemy.gd` holds enemy state and steering. Keep the simulation node-free and deterministic given the seed and input. Rendering consumes signals via `art.gd`, and `hud.gd` draws the UI.
- Put gameplay numbers in `tuning.gd` and sync changed table rows in the design doc. T09 reduced passive weapon-kill RPM while preserving weapon damage, effects, and kill refunds. The full-reward window has its own timer because a kill clears launch cooldown. Pot HP was lowered to 50 to account for launch friction from the initial spawn distance.
- Watch simulation time versus wall time. Drafts and hit-stop pause wave progression. The bot suite reports simulation seconds and picks Cleaver whenever a draft opens. It reproduces balance changes without using the renderer.
- Keep world and VFX art sprite-only. Check asset existence before loading. Missing textures log one warning per path. Keep the `BUILD <stamp>` startup line for browser CI.

Import once with `godot --headless --path game --editor --import --quit`, then run `godot --headless --path game -s res://tests/run_tests.gd`. The runner prints a seed table and exits nonzero on failures.

## M2 build factory

- `weapons`, `socket_tier`, and `socket_cd` use six fixed indices. Empty sockets use `Sim.NO_WEAPON` and tier zero. `refresh_build()` recomputes mass, gyro, and adjacent alloys whenever a pick changes the rim. Use `preview_imbalance()` and `preview_alloy()` for hypothetical placements.
- `open_draft()` samples the seeded run RNG. `pick()` accepts a weapon ID from the current hand and fuses owned copies in place. The HUD reports card and socket hit targets separately. A draft at a wave boundary schedules new spawns while preserving existing enemies and their original HP.
- Projectiles, per-enemy hit cooldowns, and conditions use the same four-substep clock as contact. Capture projectile damage and condition DPS when fired or applied. Keep the launch reward timer independent from launch cooldown, and route all kills through `hurt()` so damage vulnerability, RPM, and refunds stay consistent.
- `art.gd` loads the M2 textures by the paths in `docs/assets-m2.md`. Texture lookups, including misses, are cached. Import the merged sprites before checking the six-socket mount, fusion collar, alloy bridge, and effects on a phone.
- The headless runner now runs idle, simple, and skilled policies on seeds 1 through 12. Its staged idle cases use the normal card-zero build, an empty bowl, and 3,500 RPM after the boundary pick. See `reports/T13-m2-code.md` for the baseline and M2 results.

## M3 gauntlet

- `PhysicsSim.wave` is the zero-based bowl index. `stage_ticks` advances during the 24-second horde, `boss_ticks` advances during the duel, and `sim_time` drives substep effects and reports played time. Bosses enter at the end of the horde. `resolve_boss_clear()` runs after combat so a kill can safely clear the arena after projectile and enemy iteration.
- Mid-bowl drafts keep the arena and spawn schedule. Post-boss picks call `start_bowl()` to reset the floor layout, recenter the player, and seed three Pots. The final clear requires both Gemini Idols. The starter and five picks still use the M2 build path.
- Bosses share the enemy array and the ordinary damage, status, and reward path. Store boss clash geometry separately from the core radius. The post-hit record preserves ring and tether contact data for grace parries. Vent phase comes from `sim_time + offset`.
- The renderer loads all twelve M3 paths from the asset spec with the existing cached missing-sprite behavior. Check the bowl, hazard telegraphs, boss accents, and tether alignment after the M3 art lands.
- The headless balance suite reports boss reach, clears, active fight durations, Overdrive, and build outcomes for 12 fixed seeds. Staged idle tests take the ordinary card-zero picks before starting Bowl 2 and Bowl 3 with live hazards and 3,500 RPM.

## M4 daily runs and sharing

- `run_seed.gd` resolves the UTC date seed and validates one unsigned 32-bit `seed` query value. `main.gd` snapshots the run day and seed on every start and retry. The simulation uses separate RNGs for spawn positions and the starter/draft sequence.
- `result_card.gd` snapshots the mounted sprite tree into its own viewport. Wait for `frame_post_draw` before reading pixels. Prepare the PNG on end-screen entry so Share and Save can run directly during a player gesture. The run serial keeps late results from an earlier attempt out of a newer end screen.
- The Web preset includes `scripts/result_share.js` in the pack. It calls Web Share for PNG files and reports unsupported or denied shares so the player can save instead. Copy pins the run seed in the current URL and uses a selectable prompt if clipboard writes fail.

## T22 web input and QA

- Register the share helper on `window` and fetch it with `JavaScriptBridge.get_interface()`. The eval return path does not wrap plain JavaScript objects. While the web result screen is active, dispatch input without accumulation so Clipboard and Web Share are called from the release event. Restore the previous input mode on restart or teardown.
- Clipboard fallback presents a browser dialog with a selected, read-only challenge URL. Browser callbacks carry the run serial so a delayed result cannot update the next run.
- `RunSeed.parse_qa()` handles the explicit QA flags independently of seed selection. `PhysicsSim.apply_qa()` uses the regular bowl and boss setup paths. God mode preserves contact and parry processing while suppressing RPM loss. QA runs are marked and have sharing disabled.
