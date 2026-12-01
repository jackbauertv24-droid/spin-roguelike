# T04 — M1 art

The 14 PNGs under `game/assets/` total **1,033,126 bytes**, within the 1.5 MB budget. All decoded at their specified pixel dimensions. The pedestal is 8-bit RGB and the other 13 are 8-bit RGBA with alpha 0 at all four corner pixels. The [contact sheet](../docs/art/m1-contact-sheet.png) shows the whole set.

## Asset verification

| File under `game/assets/` | Size (px) | Bytes | Alpha | Checks passed |
| --- | --- | ---: | --- | --- |
| `world/bg_pedestal.png` | 720 × 1280 | 203,344 | No (RGB) | Opaque corners. Empty central recess with carved trim at the top and bottom. |
| `world/arena_bowl.png` | 704 × 704 | 528,891 | Yes (RGBA) | Center (352, 352). Rim radius 348 px. Inner seam mapped to 296 px. See geometry notes. |
| `player/player_core.png` | 128 × 128 | 30,176 | Yes (RGBA) | Center (64, 64). Artwork 112 × 112 px. Six rim sockets at 60° intervals. Measured socket color centers were within 0.7° of their target angles. |
| `weapons/weapon_bone_scythe.png` | 128 × 128 | 8,911 | Yes (RGBA) | Clamp centered on (64, 108). Upper blade reaches y = 12 and curves clockwise. |
| `weapons/weapon_magma_cleaver.png` | 128 × 128 | 7,403 | Yes (RGBA) | Clamp centered on (64, 108). Upright cleaver with an angled upper bevel near y = 14. |
| `weapons/weapon_tesla_coil.png` | 128 × 128 | 6,791 | Yes (RGBA) | Clamp centered on (64, 108) by the landmark map. Orb center at (64, 16). |
| `enemies/enemy_clay_pot.png` | 128 × 128 | 27,663 | Yes (RGBA) | Center (64, 64). Artwork 110 × 110 px. |
| `enemies/enemy_saw_top.png` | 160 × 160 | 47,748 | Yes (RGBA) | Center (80, 80). Artwork 144 × 144 px. |
| `vfx/vfx_aim_chevron.png` | 64 × 64 | 3,289 | Yes (RGBA) | Center (32, 32). Single chevron points up. |
| `vfx/vfx_overdrive_aura.png` | 256 × 256 | 92,524 | Yes (RGBA) | Center (128, 127.5). Every pixel centered at r < 48 px has zero alpha. |
| `vfx/vfx_parry_ring.png` | 192 × 192 | 30,882 | Yes (RGBA) | Center (96, 96). Eight primary spikes and a clear center. |
| `vfx/vfx_spark_burst.png` | 160 × 160 | 26,891 | Yes (RGBA) | Silhouette center (78.5, 80). White-hot core center (81.54, 79.99). |
| `vfx/vfx_pot_shard.png` | 64 × 64 | 4,296 | Yes (RGBA) | Silhouette center (33, 33.5). Single glazed shard. |
| `vfx/vfx_lightning_arc.png` | 192 × 64 | 14,317 | Yes (RGBA) | Horizontal bolt. Alpha 251 at both (12, 32) and (180, 32). See geometry notes. |

## Geometry and style notes

- Centers in the table use the silhouette bounds at alpha ≥ 24, with the white-hot center measured separately for the spark. All eight assets subject to the ±2 px rule passed on both axes. The weapons use selected artwork landmarks as their pivots. At row 108, the midpoints of the visible clamp silhouettes were x = 64, 64, and 64.5 for Bone Scythe, Magma Cleaver, and Tesla Coil respectively.
- The arena was radially resampled from generated artwork using a 296 px seam target and a hard 348 px outer radius. A 360-angle luminance check put the median darkest seam pixel at 296 px, with the middle 90% of samples spanning 295–296.5 px. A few probes picked up darker pixels as far inward as 289 px where floor details approach the seam. Pixel-exact correspondence of the visible inner edge at every angle remains unverified.
- The lightning has visible endpoint pixels at both gameplay anchors. The illustrated end caps and glow extend a few pixels beyond the 168 px attachment span.
- The brass and cyan of the player, arena and Tesla Coil follow the mockup palette, and the saw-top keeps the mockup's red lacquer, ivory skull and steel teeth. The player and weapons have more painterly specular highlights than the flatter pot and impact burst. The small effects use brighter cores and less ink so their silhouettes remain readable. The thinnest contours on the tops and effects fall below the 3–5 px style target. The pedestal has stronger gold at the extreme corners than across the HUD area.
- The supplied Bone Scythe was mirrored for the clockwise sweep and fitted to the new pivot and canvas. The original generation prompt was absent from the supplied references. Its entry below records the source artwork. The other entries reproduce the exact prompts sent for the delivered artwork.

## Generation prompts

### `world/bg_pedestal.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Dark crimson-and-obsidian recessed stone dungeon altar (#261019 / #1E1D28) with subtle bronze corner trim and faint unlit carved runes at top (y < 230) and bottom (y > 960) framing a dark central recess for the bowl; low-contrast so HUD text and arena action stay clear. Fill a portrait 9:16 opaque canvas edge to edge. The attached cropped trim sample is a material and palette reference. Create a completely EMPTY dark slate rectangular recess covering the full middle 57 percent of the image as a low-contrast, almost featureless stone surface. Faint crimson-and-obsidian carved masonry and subdued bronze accents only in the very top and bottom margins. Background plate only. No circular shapes, no bowl or rings, no pedestal object, no weapons, no enemies, no characters, no skull, no chevrons, no coins, no effects, no UI, no border around the center, no text.

Reference image `scratch/pedestal-reference.png`.

### `world/arena_bowl.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Circular sunken dark-slate stone arena (#1E1D28) scored with geometric diamond grooves, ringed by a thick weathered gold-brass wall (#E8B243) etched with ancient runes. Exact geometry: centered at (352, 352), outer rim radius 348 px, inner vertical wall boundary at exact radius 296 px (592 px playable inner floor diameter). Isolated single object centered on a completely transparent background. The attached gameplay mockup is a style reference. Render only the specified asset, with no UI, labels, frames or other gameplay elements.

Reference image `scratch/refs/mockup.jpg`.

### `player/player_core.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Circular ornate hammered-brass war-top (112 px outer artwork diameter inside 128×128 canvas; rendered at 84×84 px in-game for crispness) with central bronze spindle knob, inner glowing cyan rune ring (#2CE8F5), and 6 evenly spaced rim socket notches every 60° (0°, 60°, 120°, 180°, 240°, 300°). Isolated single object centered on a completely transparent background. The attached gameplay mockup is a style reference. Render only the specified asset, with no UI, labels, frames or other gameplay elements.

Reference images `scratch/refs/mockup.jpg`, `scratch/refs/player_top.png`.

### `weapons/weapon_bone_scythe.png`

Reused `scratch/refs/weapon_bone_scythe.png`. No new generation prompt was used.

### `weapons/weapon_magma_cleaver.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Upright radial attachment: brass socket bracket at bottom-center (64, 108) supporting a thick, squared blackened-iron butcher cleaver extending to (64, 14), glowing with bright molten orange-red volcanic cracks (#FF5722 / #FFE082) along its heavy bevel. Isolated single object centered on a completely transparent background. The attached gameplay mockup is a style reference. Render only the specified asset, with no UI, labels, frames or other gameplay elements.

Reference images `scratch/refs/mockup.jpg`, `scratch/refs/weapon_bone_scythe.png`.

### `weapons/weapon_tesla_coil.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Upright radial attachment: brass socket mount at bottom-center (64, 108) with a compact copper-wound arcane rod and twin iron discharge rings rising to a glowing cyan-white orb tip at (64, 16) (#2CE8F5 / #BFF9FF). Isolated single object centered on a completely transparent background. The attached gameplay mockup is a style reference. Render only the specified asset, with no UI, labels, frames or other gameplay elements.

Reference images `scratch/refs/mockup.jpg`, `scratch/refs/weapon_bone_scythe.png`.

### `enemies/enemy_clay_pot.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Circular glazed white-ivory and terracotta ceramic demon urn seen straight from above (110 px diameter centered at (64, 64), rendered at 68×68 px in-game), painted with fierce crimson demon brow markings (#B8252E), dark lid plug, and spiderweb porcelain cracks. Isolated single object centered on a completely transparent background. The attached gameplay mockup is a style reference. Render only the specified asset, with no UI, labels, frames or other gameplay elements.

Reference images `scratch/refs/mockup.jpg`, `scratch/refs/player_top.png`.

### `enemies/enemy_saw_top.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Circular crimson-lacquer and brass demonic war-top (144 px diameter centered at (80, 80), rendered at 96×96 px in-game) ringed with cruel steel circular-saw teeth (#BCC6D0) and crowned at center with a grinning carved bone skull emblem (matches the red skull saw-top in scratch/deadspin-mockup.jpg). Isolated single object centered on a completely transparent background. The attached gameplay mockup is a style reference. Render only the specified asset, with no UI, labels, frames or other gameplay elements.

Reference images `scratch/refs/mockup.jpg`, `scratch/refs/player_top.png`.

### `vfx/vfx_aim_chevron.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Single sharp glowing arcane cyan (#2CE8F5) arrow chevron with bright white-cyan inner core (#BFF9FF) and crisp dark outline, pointing straight UP (-Y). Isolated single object centered on a completely transparent background. The attached gameplay mockup is a style reference. Render only the specified asset, with no UI, labels, frames or other gameplay elements.

Reference image `scratch/refs/mockup.jpg`.

### `vfx/vfx_overdrive_aura.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Circular clockwise-swirling golden-amber (#FF9E1B / #FFE082) comic speed-streak vortex ring with hollow center (r < 48 px clear) and ragged fiery outer ribbons, centered at (128, 128). Isolated single object centered on a completely transparent background. The attached gameplay mockup is a style reference. Render only the specified asset, with no UI, labels, frames or other gameplay elements.

Reference image `scratch/refs/mockup.jpg`.

### `vfx/vfx_parry_ring.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Circular electric-cyan (#2CE8F5 / #BFF9FF) arcane shockwave ring centered at (96, 96) with 8 sharp symmetrical lightning-spike points around its perimeter and translucent hollow interior. Isolated single object centered on a completely transparent background. The attached gameplay mockup is a style reference. Render only the specified asset, with no UI, labels, frames or other gameplay elements.

Reference image `scratch/refs/mockup.jpg`.

### `vfx/vfx_spark_burst.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Jagged comic-book impact starburst centered at (80, 80) with white-hot core, golden-orange spikes (#FF9E1B), and crisp black ink accents. Scaled/rotated randomly (0.4×–1.1×) per hit. Isolated single object centered on a completely transparent background. The attached gameplay mockup is a style reference. Render only the specified asset, with no UI, labels, frames or other gameplay elements.

Reference image `scratch/refs/mockup.jpg`.

### `vfx/vfx_pot_shard.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Single angular broken porcelain pot fragment (#ECE6DC glazed exterior face with a strip of #9E4733 terracotta clay edge and bold black ink outline), centered at (32, 32). Spawn 6 rotated copies flying outward on pot death. Isolated single object centered on a completely transparent background. The attached gameplay mockup is a style reference. Render only the specified asset, with no UI, labels, frames or other gameplay elements.

Reference image `scratch/refs/mockup.jpg`.

### `vfx/vfx_lightning_arc.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Horizontal jagged electric-cyan lightning bolt (#2CE8F5 outer glow, #BFF9FF bright core, crisp ink-accented forks) spanning cleanly from left anchor (12, 32) to right anchor (180, 32) (168 px active span) so code can place, rotate, and X-scale (dist / 168.0) between any two points. Isolated single object centered on a completely transparent background. The attached gameplay mockup is a style reference. Render only the specified asset, with no UI, labels, frames or other gameplay elements.

Reference image `scratch/refs/mockup.jpg`.
