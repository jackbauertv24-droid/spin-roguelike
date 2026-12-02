# spin-roguelike

Working title. Codename **DEADSPIN**: a fast, one-finger roguelite for the browser (later Android and iOS).
You are a spinning war-top in a demon-filled stone bowl. Your spin speed is your health, speed and damage.
Pull back and release to launch, tap on impact to parry, and bolt weapons onto your rim to build something absurd.

**Play the latest build:** https://jackbauertv24-droid.github.io/spin-roguelike/

**Install on Android:** Download the [debug APK](../../releases/download/android-latest/spin-roguelike-debug.apk), open it, and allow installs from unknown sources for the app that opened it when Android prompts you.

Built with Godot 4.7 (GDScript), exported to the web by GitHub Actions.

## How this project is made
This game is also an experiment in running several AI coding agents as one team, each in its own role:
a coordinator, a designer, an artist and an engineer. The playbook, with everything learned so far, is in
[WORKFLOW.md](WORKFLOW.md). The distilled, reusable lessons are in [MANUAL.md](MANUAL.md). Progress is tracked in [TASKS.md](TASKS.md); each task leaves a report in
[reports/](reports/).

## Layout
- `game/` Godot project
- `docs/` design doc and asset list
- `reports/` one report per task
- `tools/` agent dispatch and public-content check
