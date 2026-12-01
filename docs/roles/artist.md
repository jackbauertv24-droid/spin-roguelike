# DEADSPIN artist notes

Read the current milestone asset list alongside [the M1 style guide](../assets.md). Use the [M1 sheet](../art/m1-contact-sheet.png) and the individual sprites as references for silhouette, metal shading, and rim hardware. Check new sprites on the dark arena palette at their in-game scale.

## Prompt prefix

> Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5).

Append the milestone's exact subject suffix and “Isolated single object centered on a completely transparent background.” Give the generator an M1 sprite or sheet as a style reference. Keep a record of the full prompt for the milestone report.

## Pipeline

1. Generate each object separately with native alpha. Keep the raw render in scratch and composite it over dark slate to review contours, halos, and orientation.
2. Mark the visual clamp center and functional tip in the source. Resample to the final canvas with the clamp at `(64, 108)` and its working end toward `-Y`. Align rings and projectiles by their circular silhouette. Align conduit endpoints and plume bases by their attachment landmarks.
3. Resample with alpha-weighted colors to prevent edge halos. Decode each output to confirm dimensions, 8-bit RGBA, clear corners and the required transparent border. Check hollow centers and source landmarks separately from the PNG header. Sum file bytes before handing off.
4. Review a labelled contact sheet and report deviations and verification results. Keep previous milestone images intact unless the task calls for changes.

## Gotchas

- The generator follows the silhouette description more reliably than the supplied pixel coordinates. A centered canvas still needs a separate mount check. Keep the clamp footprint clear enough to recognize on a crowded rim.
- A horizontal bridge needs visible pixels at both socket anchors. The top of the arch is a separate landmark. The nova needs near-white energy for runtime tinting.
- Black ink can disappear on the dark bowl and very fine scratches can turn into noise during rotation. Check the silhouette, bright bevels, and any trim at game scale.

## Circular arenas and boss effects

- Give new bowls the original bowl texture as the geometry reference. Unwrap the render into a polar preview to spot where the painted floor-to-wall seam moves. Remap the source seam and outside edge separately. A uniform resize can align one of those landmarks while leaving the other off the collision radius.
- Tone floor colors separately from the rim. Sample the floor across the playable area to make sure its large lines and bright accents leave enough contrast for sprites. Record the measurement method and any seam variation from raster sampling.
- Inspect the saw ring against its boss hull and check alpha on every pixel inside the gameplay opening. Check the tether against the two actual attachment pixels and scan for gaps between them. Keep the exact delivered prompts, including any corrections after the first render.

## Idol cores, UI hints, and RGBA size optimization

- Every `player/core_*.png` (`128×128`) shares `player/player_core.png`'s exact `112 px` outer diameter (`x = 8..119, y = 8..119`) and places its 6 rim socket notches at `0°, 60°, 120°, 180°, 240°, 300°` (3, 5, 7, 9, 11, and 1 o'clock in screen space, leaving smooth curved rim plates at 12 and 6 o'clock). Verify socket angles before finalizing so `vfx_fusion_collar.png`, `vfx_synergy_arc.png`, and all 12 rim weapons align identically across cores.
- If an image generator outputs opaque RGB JPEGs instead of native RGBA alpha, asking for a "transparent background" bakes in a neutral-gray checkerboard. Either request a flat `#00FF00` chroma-green background per `docs/assets.md` (with spill decontamination along the black India-ink contour) or flood-key connected exterior and interior neutral-gray checker regions while preserving saturated glow and black ink borders.
- Never convert transparent sprites to palette-indexed PNG (`color_type = 3`), because the `png-assets` gate requires `IHDR color_type = 6` (`8-bit truecolor RGBA`) with `alpha == 0` on all four corners (`world/bg_pedestal.png` is the sole opaque exception). To shrink large bowls and radial VFX in-place while keeping `color_type = 6`, zero RGB on `alpha == 0` pixels, gently quantize RGB LSB noise (`step = 8`, ~40 dB PSNR), and write back `8-bit RGBA` with optimal per-row PNG filtering and level-9 deflate, re-checking `r = 296 px` wall seams and floor luminance percentiles afterward.

### M5 review

Use the [M5 contact sheet](../art/m5-contact-sheet.png) to compare the cores at 84 px in-world and 60 px on cards, and the hints at 48 px over slate. Measure core sockets on the finished texture from the inset centers at the rim. The crimson insets on the Brass Idol and M5 cores make the centers easy to sample in the 47–55 px annulus. Fit the cores to the 112×112 px footprint with alpha-weighted resampling. Fit hints proportionally within the 80×80 px box and verify the center using all nonzero alpha pixels.

For recompressed assets, compare against the baseline PNG. Check the entire zero-alpha footprint and record any partial-alpha rounding separately from RGB changes. Sample the bowl wall and floor before and after encoding and keep the actual byte totals and prompts in the [M5 report](../../reports/T27-m5-art.md).
