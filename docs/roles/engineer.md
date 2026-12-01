# DEADSPIN engineer notes

- `game/scenes/main.tscn` loads `main.gd`. It routes unhandled touch events, drives the pure simulation from the physics tick, and owns restart and overlay timing. Godot emulates touch from the left mouse button. Keep mouse events out of the gesture handler.
- `input_controller.gd` classifies primary-pointer gestures in 720×1280 coordinates. Pull lock uses the farthest drag distance, and release uses the current distance.
- `physics_sim.gd` owns combat, weapon sockets, spawns, and waves. `enemy.gd` holds enemy state and steering. Keep the simulation node-free and deterministic given the seed and input. Rendering consumes signals via `art.gd`, and `hud.gd` draws the UI.
- Put gameplay numbers in `tuning.gd` and sync changed table rows in the design doc. T09 reduced passive weapon-kill RPM while preserving weapon damage, effects, and kill refunds. The full-reward window has its own timer because a kill clears launch cooldown. Pot HP was lowered to 50 to account for launch friction from the initial spawn distance.
- Watch simulation time versus wall time. Drafts and hit-stop pause wave progression. The bot suite reports simulation seconds and picks Cleaver whenever a draft opens. It reproduces balance changes without using the renderer.
- Keep world and VFX art sprite-only. Check asset existence before loading. Missing textures log one warning per path. Keep the `BUILD <stamp>` startup line for browser CI.

Import once with `godot --headless --path game --editor --import --quit`, then run `godot --headless --path game -s res://tests/run_tests.gd`. The runner prints a seed table and exits nonzero on failures.
