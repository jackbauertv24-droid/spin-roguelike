# T36 — Floor hazard clarity

T34's reviewer spotted a dark swirl near the bottom of Bowl 1. The floor layout places an oil slick there, and Bowl 3 has the magnetic drains. Bowl 1 now explains the slick on approach or after two seconds of play. Bumpers, magnetic drains and vents each show a short explanation on first approach.

The labels sit next to the floor sprites, ignore pointer input and use the existing player metadata to track which hazard types have been seen. Each explanation is shown once per player profile. A magnetic drain points an existing chevron inward while it pulls the top. Actual spin loss from oil or a drain starts a brief `-RPM` popup once per continuous exposure.

The Godot regression test checks that the opening still shows the M7 goal and `YOU`, that the oil label stays seen through metadata serialization and a restart, and that the magnetic drain signals its effect even after its label has been seen.

The Web release export succeeded. Native portrait captures confirmed the goal banner and `YOU` marker on the opening frame, the oil explanation beside the Bowl 1 slick and the drain explanation with the spin-loss popup in Bowl 3. The Chromium storyboard runner could not resolve the Playwright package in this worktree.

The full headless Godot suite passed all 705 checks. The Node share-helper suite also passed.
