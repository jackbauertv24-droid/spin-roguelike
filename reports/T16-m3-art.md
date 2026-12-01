# T16 — M3 art

The 12 new sprites total **1,497,776 bytes**. The 41 PNGs across M1–M3 total **2,735,608 bytes**. The [contact sheet](../docs/art/m3-contact-sheet.png) shows the new bowls, hazards, enemies, and effects on dark slate. All 12 came from built-in ImageGen renders. The existing pedestal remains the only opaque full-screen image.

## Asset verification

Each new PNG decoded at its listed dimensions with zero alpha across all eight outer pixels on every edge. Centers come from the silhouette bounds at alpha ≥ 24. Bowl texture coordinates use the specified center (352, 352).

| File under `game/assets/` | Size (px) | Bytes | Alpha | Landmark check |
| --- | --- | ---: | --- | --- |
| `world/arena_bowl_foundry.png` | 704×704 | 550,032 | 8-bit RGBA | Center (351.5, 351.5) and wall seam at r = 296 |
| `world/arena_bowl_sanctum.png` | 704×704 | 544,087 | 8-bit RGBA | Center (351.5, 351.5) and wall seam at r = 296 |
| `hazards/hazard_bumper_pillar.png` | 128×128 | 26,966 | 8-bit RGBA | Center (64, 64) |
| `hazards/hazard_oil_slick.png` | 160×160 | 29,600 | 8-bit RGBA | Center (80, 80) |
| `hazards/hazard_magnetic_drain.png` | 160×160 | 47,784 | 8-bit RGBA | Center (80, 80) |
| `hazards/hazard_furnace_vent.png` | 128×128 | 27,648 | 8-bit RGBA | Center (64, 64) |
| `enemies/enemy_skull_top.png` | 128×128 | 26,849 | 8-bit RGBA | Center (64, 64) |
| `enemies/enemy_boss_regent.png` | 192×192 | 67,139 | 8-bit RGBA | Center (96, 96) |
| `enemies/enemy_boss_goliath.png` | 192×192 | 67,429 | 8-bit RGBA | Center (96, 96) |
| `vfx/vfx_goliath_saw_ring.png` | 256×256 | 58,387 | 8-bit RGBA | Center (128, 128) and 12 teeth, zero alpha inside r < 72 |
| `enemies/enemy_boss_gemini.png` | 160×160 | 35,632 | 8-bit RGBA | Center (80, 80) |
| `vfx/vfx_boss_tether.png` | 256×64 | 16,223 | 8-bit RGBA | Anchor alpha 251 and 252 at (16, 32) and (240, 32) |

## Bowl measurements

Both bowls were radially resampled from the source seams onto the 296 px target with an outside radius cap of 344 px. I sampled luminance across the floor inside r < 288 and measured the darkest point on 360 spokes near the wall seam. These are the 5th, 50th, and 95th percentiles. Individual samples vary with painted detail and pixel rounding.

- Slag Foundry floor luminance percentiles were 16%, 18.1%, 20.9%. The corresponding darkest wall-seam sample radii were 295, 296, 296 px.
- Astral Sanctum floor luminance percentiles were 15.7%, 17.7%, 20.5%. The corresponding darkest wall-seam sample radii were 295, 296, 296 px.

## Style and geometry notes

- Both bowls keep the original arena's diamond floor motif and readable inner wall. The Foundry adds riveted deck plates and ember seams. The Sanctum keeps its astrolabe lines deliberately faint and puts saturated cyan on the rim.
- The bumper's eight studs, drain's six coils, Goliath's six exhaust ports, Regent's eight-point crown, and Gemini's four crescent wings are visible in the rendered sprites. The minion uses a central ivory skull with red lacquer and bone teeth to echo the M1 saw top.
- The saw ring has four small friction glints composited from `vfx/vfx_spark_burst.png`. The original prompt for that source is in [the M1 art report](T04-art.md). The tether was fitted along its white-hot endpoints. Its colored strands remain distinct against dark slate.
- The new gold rims use brighter specular highlights than some M1 sprites. The thinnest teeth and energy strokes fall below the 3–5 px ink target. Review was on the decoded PNGs and contact sheet. In-game rotation and tinting remain untested.

## Exact generation prompts

### `world/arena_bowl_foundry.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Circular sunken dark-iron foundry crucible floor (#231A18 / #382622) scored with riveted steel deck plates and subtle dim ember-slag seams (kept dark & low-contrast so sprites pop), ringed by a thick weathered bronze-and-black-iron industrial furnace wall (#C97A34 / #5C6672) with glowing magma rivets (#FF5722). Exact geometry: centered at (352, 352), outer rim radius 344 px (>= 8 px transparent margin), inner playable wall boundary at exact radius 296 px. Isolated single object centered on a completely transparent background. Use the supplied M1 bowl as a geometry and rendering reference. Make the floor warm almost-black matte iron, with every ember seam thin and subdued. Explicitly separate the flat floor and the thick raised perimeter wall with one continuous dark, sharp circular seam. The rim is a circle, with no protrusions. No text.

Style reference `game/assets/world/arena_bowl.png`.

### `world/arena_bowl_sanctum.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Circular sunken obsidian-indigo starstone mirror floor (#171A2B / #252A44) inlaid with subtle dark-gold astrolabe rings and faint constellation lines (kept dark & low-contrast for gameplay clarity), ringed by an ornate pale-gold and silver-brass celestial sanctum wall (#FFE082 / #E8B243) set with glowing cyan rune prisms (#2CE8F5). Exact geometry: centered at (352, 352), outer rim radius 344 px (>= 8 px transparent margin), inner playable wall boundary at exact radius 296 px. Isolated single object centered on a completely transparent background. Use the supplied M1 bowl as a geometry and rendering reference. Keep the whole playable circle matte and dark with dim inked geometry. Leave the bright rune prisms on the perimeter. Explicitly separate the flat floor and the raised perimeter wall with one continuous dark, sharp circular seam. The rim is a circle, with no protrusions. No text.

Style reference `game/assets/world/arena_bowl.png`.

### `hazards/hazard_bumper_pillar.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Concentric octagonal burnished-brass and dark-basalt pinball bumper column seen straight from above (104 px diameter centered at (64, 64), rendered at 60×60 px in-game), ringed with 8 spring-loaded specular-gold shock studs (#FFE082) and a glowing electric-cyan impact rune cap (#2CE8F5). Isolated single object centered on a completely transparent background. Use the supplied M1 sheet as a style reference. Eight evenly spaced studs, one per octagon side. Plan view with all eight sides equally visible. No text.

Style reference `docs/art/m1-contact-sheet.png`.

### `hazards/hazard_oil_slick.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Concentric rounded puddle of glossy pitch-black demon tar (#121018, 136 px diameter centered at (80, 80), rendered at 120×120 px in-game) with swirling iridescent teal-and-violet oil-sheen highlights (#34B8A8 / #9B5DE5), small tar bubbles, and a crisp comic ink puddle contour. Isolated single object centered on a completely transparent background. Use the supplied M1 sheet as a style reference. Use teal and violet as sparse iridescent edge reflections on a predominantly pitch-black dark liquid. Low flat puddle with no raised lip or second object. No text.

Style reference `docs/art/m1-contact-sheet.png`.

### `hazards/hazard_magnetic_drain.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Concentric recessed dark-iron lodestone vortex grate (140 px diameter centered at (80, 80), rendered at 144×144 px in-game) with 6 inward-spiraling copper induction coils and crackling violet-cyan magnetic arcs (#B85CFF / #2CE8F5) framing a dark sunken central drain core (60 px inner ring). Isolated single object centered on a completely transparent background. Use the supplied M1 sheet as a style reference. Six evenly spaced copper induction windings in a pinwheel pattern, arcs tucked into the grate silhouette. Keep the core round and clearly recessed. No text.

Style reference `docs/art/m1-contact-sheet.png`.

### `hazards/hazard_furnace_vent.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Concentric heavy circular blackened-iron and brass floor exhaust grate (108 px diameter centered at (64, 64), rendered at 100×100 px in-game) with bold riveted cross-bars revealing glowing crimson-orange magma embers (#FF5722 / #B8252E) deep inside the slots. Isolated single object centered on a completely transparent background. Use the supplied M1 sheet as a style reference. Oblique-free circular grate, thick bold dark bars, ember light confined under the bars. No text.

Style reference `docs/art/m1-contact-sheet.png`.

### `enemies/enemy_skull_top.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Concentric pale-ivory carved demon-skull spinning top seen straight from above (104 px diameter centered at (64, 64), rendered at 56×56 px in-game) ringed with jagged bone-spur teeth (#ECE6DC), dark bronze spindle cap, and glowing cyan necromantic eye sockets (#2CE8F5). Isolated single object centered on a completely transparent background. Use the supplied M1 sheet as a style reference. Use an unmistakable central skull mask and a balanced continuous circumference of ivory spurs. Keep the central mask integral to a radial top. No text.

Style reference `docs/art/m1-contact-sheet.png`.

### `enemies/enemy_boss_regent.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Massive concentric ossuary monarch war-top seen straight from above (168 px diameter centered at (96, 96), rendered at 128×128 px in-game), built from a ring of carved ivory skulls (#ECE6DC), royal crimson lacquer armor plates (#B8252E), and an 8-pointed gilded bone crown (#E8B243) around a glowing cyan-jade necromantic core. Isolated single object centered on a completely transparent background. Use the supplied M1 sheet as a style reference. Keep the central core at the exact center, all eight crown points on radial spokes, and the skulls repeated around the whole circumference. No text.

Style reference `docs/art/m1-contact-sheet.png`.

### `enemies/enemy_boss_goliath.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Massive concentric industrial siege-furnace dreadnought top seen straight from above (170 px diameter centered at (96, 96), rendered at 136×136 px in-game), armored in thick riveted gunmetal-iron plates (#2C2A38 / #5C6672) with 6 glowing magma exhaust ports and a white-hot molten crucible core (#FF5722 / #FFE082). Isolated single object centered on a completely transparent background. Use the supplied M1 sheet as a style reference. Exactly six large round orange exhaust ports evenly spaced every 60 degrees around the central crucible. Use chunky dark gunmetal on the armor and confined white-hot highlights. No text.

Style reference `docs/art/m1-contact-sheet.png`.

### `vfx/vfx_goliath_saw_ring.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Concentric hollow circular-saw armor ring centered at (128, 128) (232 px outer tooth tip diameter, completely transparent hollow interior r < 72 px so enemy_boss_goliath.png shows through cleanly; rendered at 204×204 px when Armed), featuring 12 hooked steel buzzsaw teeth (#BCC6D0), brass rivet track, and orange friction-spark accents (#FF9E1B). Isolated single object centered on a completely transparent background. Use the supplied M1 sheet as a style reference. Exactly twelve evenly spaced identical hooked teeth, one every thirty degrees, like clock hour marks. Broad open center occupying roughly two thirds of diameter, no hub or spokes. No external sparks beyond the tooth tips. No text.

Style reference `docs/art/m1-contact-sheet.png`.

### `enemies/enemy_boss_gemini.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Concentric ornate twin-aspect astral idol war-top seen straight from above (140 px diameter centered at (80, 80), rendered at 104×104 px in-game), forged in polished burnished gold (#E8B243) and dark starstone (#1E1D28) with 4 symmetrical crescent-blade wings and a radiant white-cyan prism core (#BFF9FF / #2CE8F5) suitable for subtle cyan/magenta pair tinting. Isolated single object centered on a completely transparent background. Use the supplied M1 sheet as a style reference. Exactly four substantial identical crescent blade wings at the four cardinal points, radially mirrored around a vividly luminous centered prism. No text.

Style reference `docs/art/m1-contact-sheet.png`.

### `vfx/vfx_boss_tether.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Horizontal high-voltage twin-helix arcane lightning conduit (#FF62D8 magenta and #2CE8F5 cyan intertwined outer arcs around a blazing #FFFFFF core with crisp black ink crackle forks) spanning cleanly from left anchor (16, 32) to right anchor (240, 32) (224 px active span, >= 8 px clear 0-alpha border on all 4 edges). Isolated single object centered on a completely transparent background. Use the supplied M1 sheet's cyan lightning arc as a style reference. Both ends visibly taper to points on the same horizontal centerline. Keep a continuous white lightning spine with clearly separate intertwined cyan and hot magenta strokes. Extreme wide banner composition. No physical hardware, no text.

Style reference `docs/art/m1-contact-sheet.png`.
