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
