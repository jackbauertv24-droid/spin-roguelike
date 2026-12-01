# T02 — M1 Design & Asset Spec Report (agy, designer)

## Deliverables Written
- `docs/design.md` — M1 ("hook playable") complete engineering specification (~1,900 words, table-driven).
- `docs/assets.md` — M1 visual style guide, reusable base prompt prefix, and 14-file raster asset contract.
- `reports/T02-design.md` — this task summary.

## Key Decisions Made
1. **Immediate Armed Silhouette + `30 s` / `60 s` Drafts:** Starting at `0.0 s` with 1 random Rim Weapon pre-mounted in Socket 0 (`0°`), then pausing for 3-card drafts at `30.0 s` (`120°`) and `60.0 s` (`240°`) with duplicates allowed, preserves zero-menu instant restarts, puts a spinning blade on screen from Frame 1, and yields 9 build combinations across a `90 s` run.
2. **Any-Source Launch Refund & Shatter-Through:** Refunding `launch_cooldown` on *any* enemy kill while Launch is on cooldown ensures protruding Rim Weapons never "steal" body-slam launch resets. Adding *Shatter-Through* (`0` contact RPM loss and `78%` velocity retained when a body impact kills its target) lets a `3,500 RPM` Rip-Launch (`74+ dmg`) cleave cleanly through `55 HP` Clay Demon-Pots.
3. **Touch-Latency-Safe Parry (`0.28 s` Active + `0.06 s` Post-Hit Grace):** Because touch-down cannot trigger parry before ruling out a pull (`24 px` drag lock), combining a `0.28 s` forward parry window with `0.06 s` retroactive clash forgiveness (`0.34 s` effective window) makes tapping right on impact reliable in mobile browsers.
4. **Desktop Double-Fire Prevention:** `game/project.godot` already enables `pointing/emulate_touch_from_mouse=true`; `docs/design.md` instructs T05 to listen exclusively to `InputEventScreenTouch` / `InputEventScreenDrag` so mouse clicks do not fire twice.
5. **Zero Code-Drawn World Shapes (14 AI Sprites):** Every world element—including `vfx_aim_chevron`, `vfx_lightning_arc` (stretched between Tesla Coil tip and target), `vfx_overdrive_aura`, `vfx_parry_ring`, `vfx_spark_burst`, and `vfx_pot_shard`—is backed by a static top-down PNG with pixel-exact pivot and wall-radius contracts (`arena_bowl.png` inner wall `r = 296 px`; weapon clamps at `(64, 108)` pointing `-Y`).

## Open Questions & Tuning Uncertainties
- **Whiff Penalty (`-200 RPM`) vs Cooldown-Only:** Deducting `-200 RPM` when a `0.28 s` parry expires without contact deters blind tap-spam, though in chaotic Wave 3 fights the `0.65 s` cooldown alone might suffice. Kept in the centralized tuning table for fast playtest adjustment in T06.
- **Wave 3 Passive Drain (`-240 RPM/s` + `-120 RPM/s` Overdrive bleed):** Tuned to keep `10,000+ RPM` Overdrive earned rather than permanent, but real phone playtesting may shift late-run drain by `±20%` depending on multi-weapon kill speed.
- **Native Alpha vs Chroma Cut-Out (Pending T03):** Because T03 is testing transparent sprite output in parallel, `docs/assets.md` documents both native transparent-background suffixing and solid chroma-key (`#00FF00` / `#FF00FF`) cut-out rules so T04 works cleanly under either artist pipeline.
- **Mock-Up Reference Visibility:** Since `scratch/deadspin-mockup.jpg` is gitignored, `docs/assets.md` cites it for workspace continuity while encoding every palette hex, ink weight, lighting rule, and silhouette detail directly in the committed style guide.
