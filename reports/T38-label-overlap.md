# T38 — Keep hazard labels and RPM pops readable

The oil label and the flying gain shared the same space in storyboard frame 02. The game now checks the visible hazard panel against the gain and the pooled RPM feedback each frame, after applying screen shake. When a pop crosses the panel, it moves above it with eight virtual pixels of clearance for the outline. The hazard label stays beside its sprite and the gain continues toward the life bar.

The regression test reproduces the `+70 RPM` and oil label collision, verifies clearance for a pooled spin-loss popup, and checks that the gain reaches the bar while a clear impact keeps its original position. The Web release exported successfully. The local Chromium storyboard runner could not resolve the Playwright package.

A native 390 × 693 viewport capture showed the oil label and the full gain text with visible space between them. All 709 headless Godot checks and the Node share-helper suite passed.
