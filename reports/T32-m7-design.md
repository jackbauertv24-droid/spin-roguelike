# T32 — M7 clarity design report

The [M7 design](../docs/design-m7.md) gives T33 one implementation task. The opening marks the pot directly above the player and uses a drag prompt, directional chevrons and the RPM refill to connect aiming, launching and survival. The countdown explicitly leads to a boss, and the end screen explains whether the player ran out of spin or cleared all three boss encounters.

The guided shot uses the live seeded opening with all three pots and a running timer. This keeps the first target clear while preserving normal movement and spawn timing. The aim preview uses existing sprites and estimates travel through the first rim or pillar bounce. Its forecast uses current enemy positions. The [designer notes](../docs/roles/designer.md) record the three opening shots for future work.

Owner feedback and the current scripts informed the specification. The T31 fresh-eyes report was absent from the worktree. The acceptance section defines the screenshots for T33 to capture after implementation.
