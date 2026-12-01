# T27 — M5 art

Delivered three unlockable Idol Cores and three onboarding hints. The six new PNGs total **123,699 bytes** against the **180,000-byte** limit. All **47 asset PNGs** total **1,995,281 bytes** against the **2,500,000-byte** limit. The [M5 contact sheet](../docs/art/m5-contact-sheet.png) shows source sizes and the 84 px world, 60 px card, and 48 px HUD previews over slate.

## 1. Existing sprite size optimization (`< 2.5 MB` budget)

All 5 large world/VFX textures listed in `docs/assets-m5.md` §1.5 were optimized in-place while keeping exact pixel dimensions, `world/bg_pedestal.png` as the sole opaque `720×1280` RGB8 PNG (`color_type = 2`), and all transparent textures as `8-bit truecolor RGBA` (`IHDR color_type = 6`, `alpha == 0` at all four corners and outer transparent borders, zeroed RGB on `alpha == 0` pixels, gentle `step = 8` RGB quantization at ~40 dB PSNR, partial alpha rounded by at most 2 levels with adaptive PNG row filtering + level-9 deflate):

| File under `game/assets/` | Size (px) | PNG Color Type | Before (bytes) | After (bytes) | Saved (bytes) | Reduction | PSNR (dB) |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| `world/arena_bowl_foundry.png` | 704×704 | `6` (8-bit RGBA) | 550,032 | 212,961 | 337,071 | 61.3% | 40.49 |
| `world/arena_bowl_sanctum.png` | 704×704 | `6` (8-bit RGBA) | 544,087 | 256,041 | 288,046 | 52.9% | 40.26 |
| `world/arena_bowl.png` | 704×704 | `6` (8-bit RGBA) | 528,891 | 325,251 | 203,640 | 38.5% | 39.10 |
| `world/bg_pedestal.png` | 720×1280 | `2` (8-bit RGB, opaque) | 203,344 | 201,245 | 2,099 | 1.0% | lossless |
| `vfx/vfx_overdrive_aura.png` | 256×256 | `6` (8-bit RGBA) | 92,524 | 59,354 | 33,170 | 35.9% | 40.74 |
| **36 other M1–M3 PNGs (unchanged)** | — | `6` (8-bit RGBA) | 816,730 | 816,730 | 0 | 0.0% | lossless |
| **Total across all 41 M1–M3 PNGs** | — | — | **2,735,608** | **1,871,582** | **864,026** | **31.6%** | — |

### Post-optimization bowl geometry & luminance check

Using the same 360-spoke seam scan (`r = 289..303` around `(352, 352)`) and playable-floor luminance sampling (`r < 288`) as [T16](T16-m3-art.md):

- `world/arena_bowl.png`: floor luminance 5th / 50th / 95th percentiles **4.03% / 15.91% / 37.17%** (before: 3.58% / 14.79% / 36.94%); darkest wall-seam radius percentiles **294 / 296 / 296 px**.
- `world/arena_bowl_foundry.png`: floor luminance percentiles **16.13% / 19.26% / 20.37%** (before: 16.02% / 18.14% / 20.88%); darkest wall-seam radius percentiles **294 / 295 / 296 px** (before: 294 / 295 / 297 px).
- `world/arena_bowl_sanctum.png`: floor luminance percentiles **16.14% / 18.61% / 19.72%** (before: 15.72% / 17.74% / 20.50%); darkest wall-seam radius percentiles **295 / 295 / 296 px** (before: 295 / 296 / 297 px).

The baseline and delivered files have identical dimensions and zero-alpha footprints. The opaque pedestal is pixel-identical. The largest shift in sampled seam percentiles is 1 px and the largest shift in sampled floor luminance is 1.12 percentage points.

## 2. Sprite delivery and verification

Alpha bounds below are inclusive and use every pixel with alpha greater than zero. Each file is non-interlaced, 8-bit truecolor RGBA (PNG color type 6) with at least 8 fully transparent pixels on all four sides.

| File under `game/assets/` | Canvas | Alpha bounds (x, y) | Bytes | Visual review |
|---|---|---|---:|---|
| `player/core_glass.png` | 128×128 | 8–119, 8–119 | 33,062 | Cyan and magenta facets and a white star-prism |
| `player/core_bastion.png` | 128×128 | 8–119, 8–119 | 31,713 | Riveted steel plates, amber ward ring, and a round bronze spindle cap |
| `player/core_surge.png` | 128×128 | 8–119, 8–119 | 31,896 | Three curved copper coils and cyan-violet arcs around a white capacitor |
| `ui/hint_launch.png` | 96×96 | 8–87, 8–87 | 8,353 | Diagonal pull line and launch arrow with a profiled top pictogram |
| `ui/hint_parry.png` | 96×96 | 8–87, 8–87 | 10,264 | Cyan pointed ring and a white-gold impact flash over a crimson saw edge |
| `ui/hint_socket.png` | 96×96 | 8–87, 14–82 | 8,411 | Two open brass brackets joined by a cyan-gold arc with a star crest |

The three core renders were fitted with alpha-weighted Lanczos sampling. Independent horizontal and vertical scales corrected the source silhouette by under 3% to land on the exact 112 px bounding diameter. The socket hint was fitted uniformly to the 80×80 box to retain its wider silhouette. Its visible center is within 0.5 px of the canvas midpoint, and all three hints are letter-free. Launch and Parry retain their previous checker-cutout renders. The four new renders used the built-in image generator with native alpha.

The socket recesses are centered on the horizontal and diagonal mount axes, leaving smooth rim plates at 12 and 6 o’clock. Socket centers were estimated from crimson inset pixel centroids in the 47–55 px annulus, clockwise from the right.

| Core | Measured angles (degrees) |
|---|---|
| Brass reference | 1.3, 58.8, 120.2, 181.0, 240.5, 300.3 |
| Glass | 0.7, 60.0, 120.1, 179.7, 240.1, 299.7 |
| Bastion | −0.3, 61.3, 118.4, 180.2, 242.4, 298.3 |
| Surge | −1.0, 59.2, 120.8, 181.0, 239.5, 300.5 |

The largest measured offset from a nominal 60° axis is 2.4° (about 2.2 px on the texture). Bastion’s generated spindle reads as a round bronze cap at card scale. The launch arrow and pull line stay legible at 48 px, where the profiled top is secondary.

## 3. Verification

- `node tools/verify.mjs tasks/T27.json .` checks deliverables, allowed paths, public content, PNGs, and the result JSON. The standalone public-content check also passed.
- Godot 4.7.2 completed a fresh headless import. All six texture resources loaded into a `Sprite2D` at their specified dimensions. The full headless suite reported **452 checks, 0 failures**.
- The Godot Web release exported successfully. WebAssembly compiled and the exported pack contained all six texture resource paths. The hosted CI job and Chromium phone smoke test were not run in this workspace.

## 4. Exact generation prompts

### `ui/hint_launch.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Crisp comic-ink arcade gesture emblem (80×80 px centered at (48, 48)): a small golden spinning top silhouette (#E8B243) at center with a taut glowing cyan-and-gold slingshot pull-back tension line (#2CE8F5 / #FFE082) drawn downward-left and a bold blazing specular-gold launch arrow (#FFE082 / #FF9E1B) rocketing upward-right, bold black India-ink contour, instant readability at 48×48 px mobile scale. No text or letters. Isolated single object centered on a completely transparent background. Match the supplied M1 sheet as a style reference for bold black India-ink outlines, burnished brass, and glowing cyan/gold highlights. Compact single connected emblem with no outer frame box, no letters, numbers, or cast shadow.

Style reference: `docs/art/m1-contact-sheet.png`.

### `ui/hint_parry.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Crisp comic-ink arcade parry emblem (80×80 px centered at (48, 48)): an electric-cyan 8-point arcane shockwave shield ring (#2CE8F5 / #BFF9FF) with a bright white-gold impact starburst (#FFFFFF / #FFE082) deflecting a jagged crimson saw-tooth edge (#B8252E), bold black India-ink contour, instant readability at 48×48 px mobile scale. No text or letters. Isolated single object centered on a completely transparent background. Match the supplied M1 sheet (especially Parry Ring, Spark Burst, and Crimson Saw) as a style reference for bold black India-ink outlines and vibrant cel-shaded contrast. Compact single emblem with no outer frame box, no letters, numbers, or cast shadow.

Style reference: `docs/art/m1-contact-sheet.png`.

### `player/core_glass.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Circular ornate prismatic-crystal and obsidian-glass war-top seen straight from above (112 px outer diameter centered at (64, 64)), built from razor-faceted translucent diamond-cyan and radiant magenta crystal shards (#BFF9FF / #2CE8F5 / #FF62D8 with crisp specular white highlights and dark ink facet lines) around a blazing star-prism spindle, framed by 6 evenly spaced burnished-brass (#E8B243) rim socket notches every 60° (0°, 60°, 120°, 180°, 240°, 300°). Use game/assets/player/player_core.png as exact outer diameter and 6-socket landmark reference. No text. Isolated single object centered on a completely transparent background. Match the supplied M1 player core reference for exact circular outer rim silhouette and 6 evenly spaced brass socket notches at 3, 5, 7, 9, 11, and 1 o'clock (with smooth rim plates at 12 and 6 o'clock), strictly 90-degree plan view with zero perspective tilt and zero cast shadow.

Style reference supplied to the generator was `game/assets/player/player_core.png`.

### `player/core_bastion.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Circular heavy fortress-armored war-top seen straight from above (112 px outer diameter centered at (64, 64)), forged from thick overlapping blackened-iron and brushed gunmetal-steel bastion plates (#2C2A38 / #5C6672 / #BCC6D0) with heavy dome rivets and a glowing molten-amber ward rune ring (#FF9E1B / #FFE082) around a heavy bronze anvil spindle, framed by 6 evenly spaced burnished-brass (#E8B243) rim socket notches every 60° (0°, 60°, 120°, 180°, 240°, 300°). Use game/assets/player/player_core.png as exact outer diameter and 6-socket landmark reference. No text. Isolated single object centered on a completely transparent background. Match the supplied M1 player core reference for exact circular outer rim silhouette and 6 evenly spaced brass socket notches at 3, 5, 7, 9, 11, and 1 o'clock (with smooth rim plates at 12 and 6 o'clock), strictly 90-degree plan view with zero perspective tilt and zero cast shadow.

Style reference supplied to the generator was `game/assets/player/player_core.png`.

### `player/core_surge.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Circular arcane-dynamo and starstone turbine war-top seen straight from above (112 px outer diameter centered at (64, 64)), featuring 3 curved copper induction coils (#C97A34), dark starstone rotor vents (#1E1D28), and crackling electric-cyan and violet plasma arcs (#2CE8F5 / #B85CFF) spiraling around a white-hot capacitor core (#FFFFFF), framed by 6 evenly spaced burnished-brass (#E8B243) rim socket notches every 60° (0°, 60°, 120°, 180°, 240°, 300°). Use game/assets/player/player_core.png as exact outer diameter and 6-socket landmark reference. No text. Isolated single object centered on a completely transparent background. Match the supplied M1 player core reference for exact circular outer rim silhouette and 6 evenly spaced brass socket notches at 3, 5, 7, 9, 11, and 1 o'clock (with smooth rim plates at 12 and 6 o'clock), strictly 90-degree plan view with zero perspective tilt and zero cast shadow.

Style reference supplied to the generator was `game/assets/player/player_core.png`.

### `ui/hint_socket.png`

Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5). Crisp comic-ink arcade forge-socket emblem (80×80 px centered at (48, 48)): two adjacent burnished-brass rim socket brackets (#E8B243) linked by a glowing golden-cyan synergy arc (#FFE082 / #2CE8F5) and crowned with a radiant gold fusion star-crest (#FFE082) at top-center, bold black India-ink contour, instant readability at 48×48 px mobile scale. No text or letters. Isolated single object centered on a completely transparent background. Match the supplied M1 and M2 sheets (especially Fusion Collar and Synergy Arc) as a style reference for engraved burnished brass, bold black India-ink outlines, and glowing cyan-gold energy. Compact single emblem with no outer frame box, no letters, numbers, or cast shadow.

Style reference: `docs/art/m1-contact-sheet.png`, `docs/art/m2-contact-sheet.png`.
