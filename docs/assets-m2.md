# DEADSPIN — M2 Asset List & Visual Style Guide ("The Build Factory")

**Rule:** Every weapon, fusion collar, synergy bridge, projectile, and combat burst inside the arena world **must** be an AI-generated raster image loaded as a Godot `Sprite2D`. **Zero** code-drawn world shapes, lines, circles, polygons, or gradients are allowed in the arena. (UI chrome—HUD bars, radial RPM gauge, Draft Blueprint Ring guides, card frames, buttons, and labels—may be code-drawn via Godot `Control` / `StyleBox` nodes.)

---

## 1. Style

M2 inherits the exact visual language, camera rules, and palette of `docs/assets.md` (M1) so all `9` new weapons and `6` synergy/projectile effects sit seamlessly beside the `14` M1 textures on `player_core.png`:

- **Camera Angle:** **Strict `90°` orthographic top-down (`bird's-eye overhead`)**. Every rim weapon and projectile rotates continuously through `360°` in code; reject any `3/4` tilt or side-wall foreshortening.
- **Line Weight & Cel Shading:** Bold black India-ink outer contour (`3–5 px` after downscaling) for instant silhouette recognition at `80×80 px` phone scale while spinning at `26 rad/s`, paired with clean 2-to-3-tone cel-shaded metallic bevels and crisp specular edge highlights. Avoid noisy micro-filigree inside small silhouettes.
- **Zenithal Lighting & Zero Cast Shadows:** Overhead key light with self-lit emissive accents only; **zero directional drop shadows** outside any sprite's silhouette.
- **Palette Extensions for M2 Archetypes (paired with M1 Master Palette `#E8B243` Brass, `#1E1D28` Basalt, `#B8252E` Crimson, `#2CE8F5` Cyan, `#FF5722` Magma):**
  - **Cryo Crystal Cyan-Blue:** `#7CF6FF` / `#2898D8` (`weapon_frost_obelisk.png` & *Superconductor*)
  - **Plague Venom Jade:** `#4AF576` / `#1D7A3E` (`weapon_plague_censer.png` & *Reaper's Censer*)
  - **Forged Gunmetal Steel:** `#5C6672` / `#BCC6D0` (`weapon_iron_anchor.png`, `weapon_saw_chakram.png`, `weapon_hellfire_mortar.png`)

### Reusable Base Prompt Prefix (Unchanged from M1)

Prepend this exact **Base Prompt Prefix** verbatim to every M2 prompt, followed by the asset-specific suffix in Section 2 and `Isolated single object centered on a completely transparent background.`:

> **Base Prompt Prefix:**  
> `Strict 90-degree orthographic top-down overhead 2D game sprite, hand-inked dark-fantasy arcade comic art style, bold crisp black India-ink outer outline, clean cel-shaded metallic bevels and painterly highlights, zenithal overhead lighting, no directional cast drop shadow, high-contrast silhouette readable at small mobile scale, palette of burnished brass (#E8B243), dark basalt slate (#1E1D28), demon crimson (#B8252E), and glowing arcane cyan (#2CE8F5).`

### Mounting, Centering & PNG Gate Contract

1. **M1 Rim Weapon Mounting Contract (`128×128`):** Every `weapons/weapon_*.png` places the center of its brass/iron mounting clamp at exact pixel **`(64, 108)`** with its functional blade/barrel/tip pointing **straight UP (`-Y`)** toward `y = 10..18`. In Godot, `Sprite2D.centered = false`, `offset = Vector2(-64, -108)`, `scale = Vector2.ONE * 0.62` at Tier I (`0.79` at Tier II), positioned on the `38 px` core rim along socket angle `theta` with `rotation = theta + PI / 2.0`.
2. **Concentric Centering (`±2 px`):** `vfx_fusion_collar`, `vfx_synergy_nova`, `vfx_proj_chakram`, and `vfx_mortar_shell` must have their visual silhouette center within `±2 px` of `(width / 2, height / 2)`.
3. **Alpha & Corner-Pixel Gate:** All `15` M2 files must be **`8-bit RGBA` PNGs (`color_type = 6`)** with **`alpha == 0` at all four corner pixels** (`>= 8 px` clear outer border around artwork and emissive glow).
4. **Size Budget:** All `15` M2 PNGs must total **`< 1.2 MB`** on disk (`< 2.5 MB` combined M1 + M2).

---

## 2. Asset list

All paths live under `game/assets/` (`res://assets/` in Godot). M1's `14` existing files remain unchanged.

| # | File Path (`game/assets/...`) | Purpose | Pixel Size | Transparent BG | Short Visual Description & Subject Prompt Suffix |
|---:|---|---|---|---|---|
| 1 | `weapons/weapon_iron_anchor.png` | Rim Weapon `3`: Momentum Flail (`2.2` mass) & Draft icon | `128×128` | **Yes** (`RGBA`) | Upright radial attachment: heavy brass clamp bracket at bottom-center `(64, 108)` linked by two thick iron chain links to a wide twin-fluke blackened-iron dreadnought ship anchor (`#5C6672` / `#BCC6D0`) reaching `(64, 10)` with notched steel flukes spanning `x = 20..108`. |
| 2 | `weapons/weapon_grapple_hook.png` | Rim Weapon `4`: Catcher Claw (`1.5` mass) & Draft icon | `128×128` | **Yes** (`RGBA`) | Upright radial attachment: burnished brass winch-clamp at bottom-center `(64, 108)` extending a barbed steel harpoon shaft to three inward-curved talon hooks (`#BCC6D0` / `#E8B243`) fanning near `(64, 12)` to snag enemies. |
| 3 | `weapons/weapon_mirror_buckler.png` | Rim Weapon `5`: Rim Shield (`1.5` mass) & Draft icon | `128×128` | **Yes** (`RGBA`) | Upright radial attachment: brass socket bracket at bottom-center `(64, 108)` bracing a wide crescent-curved polished gold-and-silver mirror targe (`x = 16..112`, `y = 26..96`) inlaid with glowing electric-cyan ward runes (`#2CE8F5`). |
| 4 | `weapons/weapon_frost_obelisk.png` | Rim Weapon `6`: Cryo Pulse AoE (`1.0` mass) & Draft icon | `128×128` | **Yes** (`RGBA`) | Upright radial attachment: dark-bronze rune clamp at bottom-center `(64, 108)` gripping a sharp, faceted glacial ice-crystal obelisk (`#7CF6FF` / `#2898D8` with white-cyan inner refraction) tapering to a jagged apex at `(64, 12)`. |
| 5 | `weapons/weapon_plague_censer.png` | Rim Weapon `7`: Acid DoT & Hex (`1.0` mass) & Draft icon | `128×128` | **Yes** (`RGBA`) | Upright radial attachment: brass bracket at bottom-center `(64, 108)` holding a short iron chain and a perforated antique bronze skull-censer centered near `(64, 42)` venting thick comic curls of glowing toxic-jade incense smoke (`#4AF576`) up to `y = 12`. |
| 6 | `weapons/weapon_inferno_nozzle.png` | Rim Weapon `8`: Spinning Flame Jet (`1.5` mass) & Draft icon | `128×128` | **Yes** (`RGBA`) | Upright radial attachment: riveted brass mount at bottom-center `(64, 108)` supporting a blackened-iron dragon-snout flamethrower barrel (`#2C2A38` / `#E8B243`) with glowing molten-orange side vents and open fangs aiming straight up at `(64, 16)`. |
| 7 | `weapons/weapon_saw_chakram.png` | Rim Weapon `9`: Ricochet Slinger (`1.0` mass) & Draft icon | `128×128` | **Yes** (`RGBA`) | Upright radial attachment: brass spring-rail clamp at bottom-center `(64, 108)` cradling a gleaming serrated circular steel ring-blade chakram (`#BCC6D0` with `#2CE8F5` rune ring, `72 px` disc diameter centered at `(64, 48)`) ready to launch upward. |
| 8 | `weapons/weapon_hellfire_mortar.png` | Rim Weapon `10`: Siege AoE Cannon (`2.0` mass) & Draft icon | `128×128` | **Yes** (`RGBA`) | Upright radial attachment: heavy brass trunnion clamp at bottom-center `(64, 108)` holding a stubby, wide-bored blackened-iron siege bombard barrel banded in gold (`#E8B243`) with a glowing magma throat (`#FF5722`) at its upward muzzle `(64, 18)`. |
| 9 | `weapons/weapon_dynamo_thruster.png` | Rim Weapon `11`: Skill Afterburner (`1.5` mass) & Draft icon | `128×128` | **Yes** (`RGBA`) | Upright radial attachment: brass socket mount at bottom-center `(64, 108)` housing a compact twin-vented arcane brass turbine pod (`#E8B243`) with copper coils and a bright white-cyan plasma exhaust core (`#2CE8F5` / `#BFF9FF`) flaring at `(64, 16)`. |
| 10 | `vfx/vfx_fusion_collar.png` | Tier II duplicate-fusion gilded socket crown under fused weapons | `96×96` | **Yes** (`RGBA`) | Symmetrical ornate specular-gold (`#FFE082` / `#E8B243`) crescent overdrive collar and twin arcane wing-rivets centered at `(48, 48)` with radiant amber rim glow, designed to sit under a `1.28×` Tier II weapon clamp. |
| 11 | `vfx/vfx_synergy_arc.png` | Rim conduit bridge linking adjacent Alloy Synergy sockets | `128×64` | **Yes** (`RGBA`) | Horizontal slightly arched rune-etched white-gold energy conduit (`#FFFFFF` / `#FFE082` neutral bright palette for runtime color modulation) spanning cleanly from left socket anchor **`(14, 32)`** to right socket anchor **`(114, 32)`** (`100 px` active span) with crisp dark ink outline. |
| 12 | `vfx/vfx_synergy_nova.png` | Tintable radial elemental burst (Cryo, Plague, Mortar, Solar Aegis) | `256×256` | **Yes** (`RGBA`) | Concentric comic shockwave blast ring centered at `(128, 128)` with translucent center, jagged white-gold energy spikes (`#FFFFFF` / `#FFE082` so `Sprite2D.modulate` tints cleanly to `#7CF6FF`, `#4AF576`, `#FF5722`, or `#FFE082`), and bold black ink speed-lines inside `r <= 118 px`. |
| 13 | `vfx/vfx_flame_jet.png` | Directional flame plume for `Inferno Nozzle` & `Dynamo Thruster` blast | `96×160` | **Yes** (`RGBA`) | Roaring comic-book fire plume erupting from a narrow nozzle base at **`(48, 144)`** straight **UP (`-Y`)** to swirling white-hot and solar-orange (`#BFF9FF` / `#FFE082` / `#FF5722`) flame tongues near `(48, 12)`, framed by crisp black ink licks. |
| 14 | `vfx/vfx_proj_chakram.png` | Free-flying spinning disc projectile for `Saw Chakram` | `96×96` | **Yes** (`RGBA`) | Circular 8-toothed serrated silver-steel ring chakram (`76 px` diameter centered at `(48, 48)`, hollow center `r < 14 px`) with motion-blur edge sheen and bold black ink outline (tinted `#FF9E1B` when ignited by *Blazing Cyclone*). |
| 15 | `vfx/vfx_mortar_shell.png` | Free-flying explosive bomb projectile for `Hellfire Mortar` | `64×64` | **Yes** (`RGBA`) | Spherical blackened-iron siege cannonball (`44 px` diameter centered at `(32, 32)`) split by glowing molten-orange cracks (`#FF5722` / `#FFE082`) and bold black ink contour. |
