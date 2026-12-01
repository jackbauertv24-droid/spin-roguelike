# DEADSPIN — M1 Asset List & Visual Style Guide

**Rule:** Every object, indicator, and visual effect inside the arena world **must** be an AI-generated raster image loaded as a Godot `Sprite2D`. **Zero** code-drawn world shapes, lines, circles, polygons, or gradients are allowed in the world. (UI chrome—HUD bars, radial RPM gauge arc, buttons, draft card frames, and text labels—may be code-drawn via Godot `Control` / `StyleBox` nodes.)

---

## 1. Visual Style Guide

- **Visual Reference:** Matches the key-art gameplay mock-up (`scratch/deadspin-mockup.jpg` in the design workspace): a high-contrast, hand-inked dark-fantasy arcade aesthetic (*Hades* / *Slay the Spire* / *Ballionaire* comic-cel hybrid) where bright brass, crimson lacquer, and electric-cyan runes pop instantly against a recessed dark-basalt ritual bowl.
- **Camera Angle:** **Strict `90°` orthographic top-down (`bird's-eye overhead`)** for every world sprite (`arena_bowl`, tops, rim weapons, and VFX). Circular tops and radial weapons rotate continuously through `360°` in code; any tilted `3/4` perspective or visible side-wall foreshortening on rotatable sprites will wobble unnaturally and must be rejected.
- **Line Weight & Rendering:**
  - **Outer silhouette:** Bold, crisp black India-ink contour (`3–5 px` equivalent after downscaling to final sprite size) so silhouettes read immediately on a `360–430 px` CSS-width phone screen.
  - **Interior detail:** Medium-fine chisel marks, ceramic cracks, and rune grooves (`1.5–2 px` ink lines) with clean 2-to-3-tone cel-shaded metallic bevels and painterly edge highlights. Keep interior texture bold—avoid noisy micro-filigree that muddies when spinning fast.
- **Lighting & Shadow Rule:**
  - **Zenithal overhead key light** with crisp metallic specular rim highlights and deep dark ambient occlusion inside recesses/grooves.
  - **Emissive accents:** Self-lit glow on cyan runes, magma cracks, lightning arcs, and golden overdrive trails.
  - **No baked directional drop shadows** outside any transparent sprite's silhouette (a baked directional shadow rotates around the room as the top spins!). Only tight radial contact occlusion is permitted.

### Master Color Palette

| Role | Swatch Name | Hex | Usage |
|---|---|---|---|
| **Arena Dark 1** | Abyssal Slate | `#1E1D28` | Inner stone bowl floor base (kept dark & low-contrast so sprites pop) |
| **Arena Dark 2** | Cracked Basalt | `#2C2A38` | Stone floor geometric inlays & pedestal shadows |
| **Backdrop Shadow** | Crypt Crimson-Black | `#261019` | Outer vignette / dungeon recess behind pedestal (`bg_pedestal.png`) |
| **Player Brass** | Burnished Idol Gold | `#E8B243` | Player core body, bowl outer rim, weapon mounting brackets |
| **Brass Highlight** | Specular Gold | `#FFE082` | Crisp bevel rims, spindle cap, high-RPM golden sheen |
| **Overdrive Amber** | Solar Spin Orange | `#FF9E1B` | `vfx_overdrive_aura.png` vortex & impact spark midtones |
| **Arcane / Parry** | Electric Rune Cyan | `#2CE8F5` | Player core runes, `vfx_aim_chevron.png`, `vfx_parry_ring.png`, Tesla arcs |
| **Arc Core** | White-Cyan Hotcore | `#BFF9FF` | Center of lightning bolts, parry flash spikes, chevron highlights |
| **Enemy Crimson** | Demon Lacquer Red | `#B8252E` | `enemy_saw_top.png` armor plates & `enemy_clay_pot.png` war-paint |
| **Enemy Steel / Bone** | Sawtooth Steel / Ivory | `#BCC6D0` / `#ECE6DC` | Saw-top outer teeth, skull emblem, porcelain pot glaze & Bone Scythe |
| **Magma Accent** | Molten Cleaver Orange | `#FF5722` | Glowing volcanic cracks inside `weapon_magma_cleaver.png` |

---

## 2. Reusable Base Prompt Prefix

Prepend this exact **Base Prompt Prefix** verbatim to every image generation prompt, followed immediately by the asset-specific prompt suffix from Section 3:

> **Base Prompt Prefix:**  
> `Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5).`

**Transparency & Cut-Out Pipeline Note:**
- If the image generator supports native RGBA alpha, append: `Isolated single object centered on a completely transparent background.`
- If the generator outputs opaque RGB (e.g., `1024×1024` JPEG/PNG), append: `Isolated single object centered on a flat solid #00FF00 chroma green background (use #FF00FF magenta for cyan/blue VFX sprites), zero ground shadow, clean hard outer ink border` — then run alpha cut-out + `1–2 px` edge decontamination before Lanczos downscaling to the exact pixel size in Section 3.

---

## 3. Complete M1 Image Asset List (14 Files)

All paths live under `game/assets/` (`res://assets/` in Godot).

| # | File Path (`game/assets/...`) | Purpose | Pixel Size | View | Transparent BG | Short Visual Description & Subject Prompt Suffix |
|---|---|---|---|---|---|---|
| 1 | `world/bg_pedestal.png` | Full-screen portrait backdrop behind bowl & HUD | `720×1280` | Top-down (`90°`) | **No** (Opaque) | Dark crimson-and-obsidian recessed stone dungeon altar (`#261019` / `#1E1D28`) with subtle bronze corner trim and faint unlit carved runes at top (`y < 230`) and bottom (`y > 960`) framing a dark central recess for the bowl; low-contrast so HUD text and arena action stay clear. |
| 2 | `world/arena_bowl.png` | Playable sunken stone bowl & rune-etched brass rim | `704×704` | Top-down (`90°`) | **Yes** | Circular sunken dark-slate stone arena (`#1E1D28`) scored with geometric diamond grooves, ringed by a thick weathered gold-brass wall (`#E8B243`) etched with ancient runes. **Exact geometry:** centered at `(352, 352)`, outer rim radius `348 px`, **inner vertical wall boundary at exact radius `296 px`** (`592 px` playable inner floor diameter). |
| 3 | `player/player_core.png` | Player spinning war-top idol body | `128×128` | Top-down (`90°`) | **Yes** | Circular ornate hammered-brass war-top (`112 px` outer artwork diameter inside `128×128` canvas; rendered at `84×84 px` in-game for crispness) with central bronze spindle knob, inner glowing cyan rune ring (`#2CE8F5`), and **6 evenly spaced rim socket notches every `60°`** (`0°, 60°, 120°, 180°, 240°, 300°`). |
| 4 | `weapons/weapon_bone_scythe.png` | Rim Weapon 1 (wide sweep + kill RPM harvest) & Draft card icon | `128×128` | Top-down (`90°`) | **Yes** | Upright radial attachment: dark-iron and brass clamp bracket at bottom-center `(64, 108)` with a wickedly curved, notched pale-ivory reaper scythe blade (`#ECE6DC`) sweeping upward to `(64, 12)` and curving slightly clockwise for aggressive spin direction. |
| 5 | `weapons/weapon_magma_cleaver.png` | Rim Weapon 2 (heavy slam + knockback) & Draft card icon | `128×128` | Top-down (`90°`) | **Yes** | Upright radial attachment: brass socket bracket at bottom-center `(64, 108)` supporting a thick, squared blackened-iron butcher cleaver extending to `(64, 14)`, glowing with bright molten orange-red volcanic cracks (`#FF5722` / `#FFE082`) along its heavy bevel. |
| 6 | `weapons/weapon_tesla_coil.png` | Rim Weapon 3 (auto-lightning zap) & Draft card icon | `128×128` | Top-down (`90°`) | **Yes** | Upright radial attachment: brass socket mount at bottom-center `(64, 108)` with a compact copper-wound arcane rod and twin iron discharge rings rising to a glowing cyan-white orb tip at `(64, 16)` (`#2CE8F5` / `#BFF9FF`). |
| 7 | `enemies/enemy_clay_pot.png` | Enemy 1: Swarmer / Launch-refund target | `128×128` | Top-down (`90°`) | **Yes** | Circular glazed white-ivory and terracotta ceramic demon urn seen straight from above (`110 px` diameter centered at `(64, 64)`, rendered at `68×68 px` in-game), painted with fierce crimson demon brow markings (`#B8252E`), dark lid plug, and spiderweb porcelain cracks. |
| 8 | `enemies/enemy_saw_top.png` | Enemy 2: Aggressive bruiser / Parry target | `160×160` | Top-down (`90°`) | **Yes** | Circular crimson-lacquer and brass demonic war-top (`144 px` diameter centered at `(80, 80)`, rendered at `96×96 px` in-game) ringed with cruel steel circular-saw teeth (`#BCC6D0`) and crowned at center with a grinning carved bone skull emblem (matches the red skull saw-top in `scratch/deadspin-mockup.jpg`). |
| 9 | `vfx/vfx_aim_chevron.png` | Pull-launch directional aim marker (instanced ×4) | `64×64` | Top-down (`90°`) | **Yes** | Single sharp glowing arcane cyan (`#2CE8F5`) arrow chevron with bright white-cyan inner core (`#BFF9FF`) and crisp dark outline, pointing straight **UP (`-Y`)**. |
| 10 | `vfx/vfx_overdrive_aura.png` | High-RPM / Overdrive golden vortex ring under player | `256×256` | Top-down (`90°`) | **Yes** | Circular clockwise-swirling golden-amber (`#FF9E1B` / `#FFE082`) comic speed-streak vortex ring with hollow center (`r < 48 px` clear) and ragged fiery outer ribbons, centered at `(128, 128)`. |
| 11 | `vfx/vfx_parry_ring.png` | Active `0.28 s` Spark-Parry shield & parry burst | `192×192` | Top-down (`90°`) | **Yes** | Circular electric-cyan (`#2CE8F5` / `#BFF9FF`) arcane shockwave ring centered at `(96, 96)` with 8 sharp symmetrical lightning-spike points around its perimeter and translucent hollow interior. |
| 12 | `vfx/vfx_spark_burst.png` | Weapon slash, body clash, and wall-bounce impact flash | `160×160` | Top-down (`90°`) | **Yes** | Jagged comic-book impact starburst centered at `(80, 80)` with white-hot core, golden-orange spikes (`#FF9E1B`), and crisp black ink accents. Scaled/rotated randomly (`0.4×–1.1×`) per hit. |
| 13 | `vfx/vfx_pot_shard.png` | Porcelain debris burst when Clay Demon-Pot shatters | `64×64` | Top-down (`90°`) | **Yes** | Single angular broken porcelain pot fragment (`#ECE6DC` glazed exterior face with a strip of `#9E4733` terracotta clay edge and bold black ink outline), centered at `(32, 32)`. Spawn `6` rotated copies flying outward on pot death. |
| 14 | `vfx/vfx_lightning_arc.png` | Tesla Coil instant zap beam between coil tip & enemy | `192×64` | Top-down (`90°`) | **Yes** | Horizontal jagged electric-cyan lightning bolt (`#2CE8F5` outer glow, `#BFF9FF` bright core, crisp ink-accented forks) spanning cleanly from left anchor **`(12, 32)`** to right anchor **`(180, 32)`** (`168 px` active span) so code can place, rotate, and X-scale (`dist / 168.0`) between any two points. |

---

## 4. Alignment, Pivot & Size Budget Rules

1. **Concentric Centering:** `arena_bowl`, `player_core`, `enemy_clay_pot`, `enemy_saw_top`, `vfx_overdrive_aura`, `vfx_parry_ring`, `vfx_spark_burst`, and `vfx_pot_shard` must have their visual geometric center aligned within `±2 px` of `(width / 2, height / 2)` so pure `Sprite2D.rotation` never wobbles off-axis.
2. **Rim Weapon Mounting Contract:** Every `weapons/weapon_*.png` (`128×128`) places its mounting clamp at **`(64, 108)`** with its blade/coil pointing **straight UP (`-Y`)** toward `(64, 12)`. In Godot (`720×1280` space, where `player_core` displays at `0.66×` scale = `84×84 px`), scale weapon sprites to `0.62×`, pivot at `(64, 108)` positioned on the player's `38 px` core rim along socket angle `theta`, and set `rotation = theta + PI / 2.0`.
3. **Web Export Budget:** Optimize final PNGs (`8-bit` indexed RGBA or lossless PNG compression where clean) so all 14 M1 textures total **`< 1.5 MB`** on disk for instant mobile browser loading.
