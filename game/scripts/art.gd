extends Node2D

const T := preload("res://scripts/tuning.gd")
const Sim := preload("res://scripts/physics_sim.gd")
const InputState := preload("res://scripts/input_controller.gd")
const Enemy := preload("res://scripts/enemy.gd")

const BACKDROP := "res://assets/world/bg_pedestal.png"
const BOWLS := ["res://assets/world/arena_bowl.png", "res://assets/world/arena_bowl_foundry.png",
	"res://assets/world/arena_bowl_sanctum.png"]
const BOWL_TINTS := [Color.WHITE, Color(1.15, 0.88, 0.80), Color(0.82, 0.92, 1.20)]
const HAZARDS := ["res://assets/hazards/hazard_bumper_pillar.png", "res://assets/hazards/hazard_oil_slick.png",
	"res://assets/hazards/hazard_magnetic_drain.png", "res://assets/hazards/hazard_furnace_vent.png"]
const SAW_RING := "res://assets/vfx/vfx_goliath_saw_ring.png"
const TETHER := "res://assets/vfx/vfx_boss_tether.png"
const CORES := ["res://assets/player/player_core.png", "res://assets/player/core_glass.png",
	"res://assets/player/core_bastion.png", "res://assets/player/core_surge.png"]
const CORE := CORES[0]
const HINTS := ["res://assets/ui/hint_launch.png", "res://assets/ui/hint_parry.png",
	"res://assets/ui/hint_socket.png"]
const ENEMIES := ["res://assets/enemies/enemy_clay_pot.png", "res://assets/enemies/enemy_saw_top.png",
	"res://assets/enemies/enemy_skull_top.png", "res://assets/enemies/enemy_boss_regent.png",
	"res://assets/enemies/enemy_boss_goliath.png", "res://assets/enemies/enemy_boss_gemini.png"]
const WEAPONS := ["res://assets/weapons/weapon_bone_scythe.png",
	"res://assets/weapons/weapon_magma_cleaver.png", "res://assets/weapons/weapon_tesla_coil.png",
	"res://assets/weapons/weapon_iron_anchor.png", "res://assets/weapons/weapon_grapple_hook.png",
	"res://assets/weapons/weapon_mirror_buckler.png", "res://assets/weapons/weapon_frost_obelisk.png",
	"res://assets/weapons/weapon_plague_censer.png", "res://assets/weapons/weapon_inferno_nozzle.png",
	"res://assets/weapons/weapon_saw_chakram.png", "res://assets/weapons/weapon_hellfire_mortar.png",
	"res://assets/weapons/weapon_dynamo_thruster.png"]
const AIM := "res://assets/vfx/vfx_aim_chevron.png"
const AIM_MARKER := "res://assets/vfx/vfx_aim_chevron_neutral.png"
const AURA := "res://assets/vfx/vfx_overdrive_aura.png"
const PARRY := "res://assets/vfx/vfx_parry_ring.png"
const SPARK := "res://assets/vfx/vfx_spark_burst.png"
const SHARD := "res://assets/vfx/vfx_pot_shard.png"
const LIGHTNING := "res://assets/vfx/vfx_lightning_arc.png"

const COLLAR := "res://assets/vfx/vfx_fusion_collar.png"
const ARC := "res://assets/vfx/vfx_synergy_arc.png"
const NOVA := "res://assets/vfx/vfx_synergy_nova.png"
const FLAME := "res://assets/vfx/vfx_flame_jet.png"
const CHAKRAM := "res://assets/vfx/vfx_proj_chakram.png"
const SHELL := "res://assets/vfx/vfx_mortar_shell.png"

var textures := {}
static var missing_warned := {}
var shared_atlas: ImageTexture
var atlas_count := 0
var backdrop: Sprite2D
var bowl: Sprite2D
var drain_pull: Sprite2D
var hazard_sprites: Array[Sprite2D] = []
var rendered_bowl := -1
var saw_ring: Sprite2D
var tether: Sprite2D
var dynamic: Node2D
var effects: Node2D
var top: Node2D
var core_sprite: Sprite2D
var enemy_sprites := {}
var hit_flash := {}
var popup_coalesce := {}
var weapon_sprites: Array[Sprite2D] = []
var collars: Array[Sprite2D] = []
var bridges: Array[Sprite2D] = []
var projectile_sprites := {}
var chevrons: Array[Sprite2D] = []
var target_brackets: Array[Sprite2D] = []
var aim_spark: Sprite2D
var player_marker: Node2D
var highlighted: Enemy
var particle_pool: Array[Dictionary] = []
var label_pool: Array[Dictionary] = []
var particle_cursor := -1
var label_cursor := -1
var label_gen := 0
var aura: Sprite2D
var ring: Sprite2D
var ring_spin := 0.0
var wobble_clock := 0.0
var aim_flash := 0.0
var flashed_direction := Vector2.ZERO
var shake_px := 0.0
var shake_clock := 0.0

func _ready() -> void:
	var all_paths := [BACKDROP, SAW_RING, TETHER, AIM, AIM_MARKER, AURA, PARRY, SPARK, SHARD, LIGHTNING,
		COLLAR, ARC, NOVA, FLAME, CHAKRAM, SHELL] + CORES + HINTS + ENEMIES + WEAPONS + BOWLS + HAZARDS
	for path in all_paths:
		texture(path)
	build_runtime_atlas(all_paths)
	backdrop = sprite(self, BACKDROP, -10, T.VIEW / 2.0, T.BACKDROP_OVERSCALE)
	bowl = sprite(self, BOWLS[0], -5, T.CENTER, T.BOWL_SIZE)

func build_runtime_atlas(paths: Array) -> void:
	atlas_count = 0
	var seen := {}
	var candidates: Array[Dictionary] = []
	for path in paths:
		if seen.has(path):
			continue
		seen[path] = true
		var loaded: Texture2D = textures.get(path)
		if loaded == null:
			continue
		var img := loaded.get_image()
		if img == null or img.is_empty():
			continue
		if img.get_width() > T.ATLAS_MAX_SPRITE or img.get_height() > T.ATLAS_MAX_SPRITE:
			continue
		if img.is_compressed():
			img.decompress()
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		candidates.append({"path": path, "image": img, "w": img.get_width(), "h": img.get_height()})
	if candidates.is_empty():
		return
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.h > b.h if a.h != b.h else String(a.path) < String(b.path))
	var sheet := Image.create_empty(T.ATLAS_SHEET_SIZE, T.ATLAS_SHEET_SIZE, false, Image.FORMAT_RGBA8)
	var gutter := T.ATLAS_GUTTER
	var cursor_x := gutter
	var cursor_y := gutter
	var row_h := 0
	var placements: Array[Dictionary] = []
	for entry in candidates:
		var w: int = entry.w
		var h: int = entry.h
		if cursor_x + w + gutter > T.ATLAS_SHEET_SIZE:
			cursor_x = gutter
			cursor_y += row_h + gutter * 2
			row_h = 0
		if cursor_y + h + gutter > T.ATLAS_SHEET_SIZE:
			continue
		sheet.blit_rect(entry.image, Rect2i(Vector2i.ZERO, Vector2i(w, h)), Vector2i(cursor_x, cursor_y))
		placements.append({"path": entry.path, "rect": Rect2(cursor_x, cursor_y, w, h)})
		cursor_x += w + gutter * 2
		row_h = maxi(row_h, h)
	if placements.is_empty():
		return
	shared_atlas = ImageTexture.create_from_image(sheet)
	if shared_atlas == null:
		return
	for placed in placements:
		var region_tex := AtlasTexture.new()
		region_tex.atlas = shared_atlas
		region_tex.region = placed.rect
		region_tex.filter_clip = true
		textures[placed.path] = region_tex
	atlas_count = placements.size()

func texture(path: String) -> Texture2D:
	if not textures.has(path):
		var loaded: Texture2D
		if ResourceLoader.exists(path, "Texture2D"):
			loaded = load(path) as Texture2D
		if loaded == null and not missing_warned.has(path):
			missing_warned[path] = true
			print("WARNING: Missing sprite: " + path)
		textures[path] = loaded
	return textures[path]

func core_texture(core_id: int) -> Texture2D:
	var idx := clampi(core_id, 0, CORES.size() - 1)
	var tex := texture(CORES[idx])
	return tex if tex != null else texture(CORE)

func sprite(parent: Node, path: String, layer: int, point: Vector2, dimensions := Vector2.ZERO) -> Sprite2D:
	var item := Sprite2D.new()
	item.texture = texture(path)
	item.position = point
	item.z_index = layer
	if item.texture != null and dimensions != Vector2.ZERO:
		item.scale = dimensions / item.texture.get_size()
	parent.add_child(item)
	return item

func reset(sim: Sim) -> void:
	if is_instance_valid(dynamic):
		remove_child(dynamic)
		dynamic.queue_free()
	enemy_sprites.clear()
	hit_flash.clear()
	popup_coalesce.clear()
	hazard_sprites.clear()
	rendered_bowl = -1
	weapon_sprites.clear()
	collars.clear()
	bridges.clear()
	projectile_sprites.clear()
	chevrons.clear()
	target_brackets.clear()
	highlighted = null
	particle_pool.clear()
	label_pool.clear()
	particle_cursor = -1
	label_cursor = -1
	aim_flash = 0.0
	wobble_clock = 0.0
	ring_spin = 0.0
	shake_px = 0.0
	shake_clock = 0.0
	if bowl != null:
		bowl.position = T.CENTER
	dynamic = Node2D.new()
	add_child(dynamic)
	saw_ring = sprite(dynamic, SAW_RING, 4, Vector2.ZERO, Vector2(204, 204))
	tether = sprite(dynamic, TETHER, 2, Vector2.ZERO)
	effects = Node2D.new()
	dynamic.add_child(effects)
	init_pools()
	aura = sprite(dynamic, AURA, 1, sim.position, T.AURA_SIZE)
	ring = sprite(dynamic, PARRY, 7, sim.position, T.PARRY_SIZE)
	top = Node2D.new()
	dynamic.add_child(top)
	for slot in T.SOCKETS:
		var mount := Sim.local_direction(slot) * T.PLAYER_RADIUS
		var next := Sim.local_direction((slot + 1) % T.SOCKETS.size()) * T.PLAYER_RADIUS
		var bridge := sprite(top, ARC, 4, (mount + next) / 2.0)
		bridge.rotation = mount.angle_to_point(next)
		bridge.scale = Vector2.ONE * mount.distance_to(next) / T.ARC_ART_SPAN
		bridges.append(bridge)
		collars.append(sprite(top, COLLAR, 4, mount, T.COLLAR_SIZE))
	for slot in T.SOCKETS:
		var mount := Sim.local_direction(slot) * T.PLAYER_RADIUS
		var weapon := Sprite2D.new()
		weapon.centered = false
		weapon.offset = T.WEAPON_ORIGIN
		weapon.position = mount
		weapon.rotation = slot * T.SOCKET_STEP + PI / 2.0
		weapon.z_index = 4
		top.add_child(weapon)
		weapon_sprites.append(weapon)
	core_sprite = Sprite2D.new()
	core_sprite.texture = core_texture(sim.core)
	core_sprite.z_index = 5
	if core_sprite.texture != null:
		core_sprite.scale = T.CORE_SIZE / core_sprite.texture.get_size()
	top.add_child(core_sprite)
	for index in T.AIM_PATH_COUNT:
		chevrons.append(sprite(dynamic, AIM_MARKER, 6, Vector2.ZERO, T.AIM_SIZE))
	for index in 2:
		target_brackets.append(sprite(dynamic, AIM_MARKER, 5, Vector2.ZERO))
	aim_spark = sprite(dynamic, SPARK, 6, Vector2.ZERO, Vector2(26, 26))
	drain_pull = sprite(dynamic, AIM_MARKER, 6, Vector2.ZERO)
	player_marker = make_player_marker()
	sim.hazard_spin_loss.connect(func(point: Vector2) -> void:
		floating_label(point + Vector2.UP * 22.0, "-RPM", Color("#ff625e"), 26, true))
	sim.impact.connect(spark)
	sim.enemy_damaged.connect(on_enemy_damaged)
	sim.shattered.connect(shatter)
	sim.lightning.connect(zap)
	sim.parry_feedback.connect(parry_effect)
	sim.parry_landed.connect(on_parry_landed)
	sim.launched.connect(on_launched)
	sim.launch_refunded.connect(on_launch_refunded)
	sim.player_hit.connect(func(_point: Vector2, _loss: float) -> void:
		add_shake(T.SHAKE_PLAYER_HIT))
	sim.ricochet.connect(func(_point: Vector2) -> void:
		add_shake(T.SHAKE_WALL))
	sim.heavy_blast.connect(func() -> void:
		add_shake(T.SHAKE_HEAVY))
	sim.boss_popup.connect(func(message: String, point: Vector2) -> void:
		floating_label(point, message, Color("#ffe082"), 26))
	sim.nova.connect(nova_effect)
	sim.flame.connect(flame_effect)
	sim.fusion.connect(func(point: Vector2) -> void:
		add_shake(T.SHAKE_HEAVY)
		emit_particle(SPARK, point, Vector2.ZERO, 0.0, 0.0,
			Vector2.ONE * T.FUSION_SPARK_SCALE, Vector2.ONE * (T.FUSION_SPARK_SCALE * 1.2),
			T.ALLOY_COLORS[T.Alloy.SOLAR], T.SPARK_TIME))
	sim.alloy_forged.connect(func(alloy: int) -> void:
		floating_label(top.position, "ALLOY: %s!" % T.ALLOY_NAMES[alloy].to_upper(), T.ALLOY_COLORS[alloy], 24))

func init_pools() -> void:
	for _index in T.PARTICLE_POOL_SIZE:
		var node := Sprite2D.new()
		node.visible = false
		node.z_index = 7
		effects.add_child(node)
		particle_pool.append({
			"node": node, "active": false, "elapsed": 0.0, "duration": 0.1,
			"start_pos": Vector2.ZERO, "vel": Vector2.ZERO,
			"start_rot": 0.0, "spin": 0.0,
			"start_scale": Vector2.ONE, "end_scale": Vector2.ONE,
			"color": Color.WHITE,
		})
	for _index in T.LABEL_POOL_SIZE:
		var lbl := Label.new()
		lbl.visible = false
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.z_index = 9
		lbl.add_theme_font_size_override("font_size", 24)
		lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		lbl.add_theme_constant_override("outline_size", 5)
		effects.add_child(lbl)
		label_pool.append({
			"node": lbl, "active": false, "gen": 0, "elapsed": 0.0, "duration": T.POPUP_TIME,
			"start_pos": Vector2.ZERO, "rise": T.POPUP_RISE, "color": Color.WHITE,
		})

func active_fx_count() -> int:
	var count := 0
	for slot in particle_pool:
		if slot.active:
			count += 1
	return count

func add_shake(impulse: float) -> void:
	shake_px = minf(T.SHAKE_MAX, shake_px + impulse)

func emit_particle(path: String, point: Vector2, vel: Vector2, start_rot: float, spin: float,
		start_scale: Vector2, end_scale: Vector2, color: Color, duration: float,
		centered := true, offset := Vector2.ZERO, layer := 7) -> void:
	if particle_pool.is_empty():
		return
	var chosen := -1
	for step in particle_pool.size():
		var idx := (particle_cursor + 1 + step) % particle_pool.size()
		if not particle_pool[idx].active:
			chosen = idx
			break
	if chosen < 0:
		chosen = (particle_cursor + 1) % particle_pool.size()
	particle_cursor = chosen
	var slot: Dictionary = particle_pool[chosen]
	var node: Sprite2D = slot.node
	var tex := texture(path)
	node.texture = tex
	node.centered = centered
	node.offset = offset
	node.z_index = layer
	node.position = point
	node.rotation = start_rot
	node.scale = start_scale
	node.modulate = color
	node.visible = tex != null
	slot.active = true
	slot.elapsed = 0.0
	slot.duration = maxf(0.01, duration)
	slot.start_pos = point
	slot.vel = vel
	slot.start_rot = start_rot
	slot.spin = spin
	slot.start_scale = start_scale
	slot.end_scale = end_scale
	slot.color = color

func scale_for(path: String, dimensions: Vector2) -> Vector2:
	var tex := texture(path)
	return dimensions / tex.get_size() if tex != null else Vector2.ONE

func sync(sim: Sim, input: InputState, dt: float, topple_progress: float) -> void:
	step_pools(dt)
	for enemy in popup_coalesce.keys():
		var entry: Dictionary = popup_coalesce[enemy]
		entry.timer = maxf(0.0, float(entry.timer) - dt)
		if entry.timer <= 0.0 or not sim.enemies.has(enemy):
			popup_coalesce.erase(enemy)
	for enemy in hit_flash.keys():
		var left := float(hit_flash[enemy]) - dt
		if left <= 0.0 or not sim.enemies.has(enemy):
			hit_flash.erase(enemy)
		else:
			hit_flash[enemy] = left
	for enemy in enemy_sprites.keys():
		if not sim.enemies.has(enemy):
			enemy_sprites[enemy].queue_free()
			enemy_sprites.erase(enemy)
	for enemy in sim.enemies:
		if not enemy_sprites.has(enemy):
			enemy_sprites[enemy] = sprite(dynamic, ENEMIES[enemy.kind], 3, enemy.position)
		var item: Sprite2D = enemy_sprites[enemy]
		item.position = enemy.position
		item.rotation = enemy.angle
		if item.texture != null:
			var growth := clampf(enemy.age / T.SPAWN_GRACE, 0.0, 1.0)
			item.scale = T.ENEMY_SIZE[enemy.kind] / item.texture.get_size() * growth
		if hit_flash.has(enemy):
			item.modulate = T.HIT_FLASH_TINT
		elif enemy.telegraphing() or (sim.tutorial_cue and enemy == sim.tutorial_target):
			item.modulate = Color(1.0, 0.32, 0.32)
		else:
			item.modulate = Color.WHITE
	sync_arena(sim)
	sync_rim(sim)
	sync_projectiles(sim)
	var desired_core := core_texture(sim.core)
	if core_sprite != null and core_sprite.texture != desired_core:
		core_sprite.texture = desired_core
		if desired_core != null:
			core_sprite.scale = T.CORE_SIZE / desired_core.get_size()
	top.position = sim.position - sim.heavy_direction() * (T.WOBBLE_VISUAL * sim.eccentricity)
	top.rotation = sim.angle
	top.scale = Vector2.ONE.lerp(T.TOPPLE_SQUASH, topple_progress)
	if sim.rpm < T.DANGER_RPM and sim.phase == T.Phase.PLAY:
		wobble_clock += dt
		top.scale.y -= absf(sin(wobble_clock * T.DANGER_WOBBLE_RATE)) * T.DANGER_WOBBLE
	aura.position = sim.position
	aura.rotation = sim.angle
	aura.visible = sim.rpm >= T.OVERDRIVE_RPM
	ring.position = sim.position
	ring.visible = sim.parry_active > 0.0 and sim.phase == T.Phase.PLAY
	if ring.visible:
		ring_spin = fposmod(ring_spin + T.PARRY_SPIN_RATE * dt, TAU)
		ring.rotation = ring_spin
		if ring.texture != null:
			var pulse := 1.06 + 0.06 * sin(ring_spin * 2.0)
			ring.scale = (T.PARRY_SIZE / ring.texture.get_size()) * pulse
	sync_cues(sim, input, dt)
	if sim.phase != T.Phase.PLAY:
		shake_px = 0.0
		bowl.position = T.CENTER
		dynamic.position = Vector2.ZERO
	else:
		shake_clock += dt
		var offset := Vector2(sin(shake_clock * 53.0), cos(shake_clock * 41.0)) * shake_px
		bowl.position = T.CENTER + offset
		dynamic.position = offset
		shake_px = maxf(0.0, shake_px - T.SHAKE_DECAY * dt)

func make_player_marker() -> Node2D:
	var marker := Node2D.new()
	marker.z_index = 6
	dynamic.add_child(marker)
	var points := PackedVector2Array()
	for index in 64:
		points.append(Vector2.from_angle(TAU * index / 64.0) * T.YOU_RING_RADIUS)
	for width_px in [8.0, 4.0]:
		var outline := Line2D.new()
		outline.width = width_px
		outline.default_color = Color.WHITE if width_px == 4.0 else Color("#100c15")
		outline.antialiased = true
		outline.closed = true
		outline.points = points
		marker.add_child(outline)
	var tag := Label.new()
	tag.text = "YOU"
	tag.position = Vector2(-33, 54)
	tag.size = Vector2(66, 36)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_theme_font_size_override("font_size", 26)
	var backing := StyleBoxFlat.new()
	backing.bg_color = Color("#100c15")
	backing.set_corner_radius_all(8)
	tag.add_theme_stylebox_override("normal", backing)
	marker.add_child(tag)
	return marker

func sync_cues(sim: Sim, input: InputState, dt: float) -> void:
	var playing := sim.phase == T.Phase.PLAY
	player_marker.position = top.position
	if sim.tutorial_mode:
		if sim.tutorial_step == 1:
			player_marker.modulate.a = 1.0
		else:
			player_marker.modulate.a = maxf(0.0, player_marker.modulate.a - dt / 0.5)
		player_marker.visible = playing and player_marker.modulate.a > 0.0
	else:
		player_marker.modulate.a = clampf((T.GUIDE_MARKER_HOLD + T.GUIDE_MARKER_FADE - sim.sim_time) / T.GUIDE_MARKER_FADE, 0.0, 1.0)
		player_marker.visible = playing and sim.opening_assist and player_marker.modulate.a > 0.0
	highlighted = sim.target_enemy(highlighted)
	var aiming := playing and input.aiming()
	var flash := playing and aim_flash > 0.0 and not aiming
	aim_flash = maxf(0.0, aim_flash - dt) if playing else 0.0
	var direction := flashed_direction if flash else input.direction()
	var pull := input.strength() if aiming else 0.0
	var marker_scale := lerpf(T.AIM_SCALE_MIN, T.AIM_SCALE_MAX, pull)
	var tint := Color("#ffe082") if pull >= T.AIM_GOLD_THRESHOLD else Color("#2ce8f5")
	var preview: Dictionary
	for item in chevrons:
		item.hide()
	aim_spark.hide()
	if aiming and sim.launch_cd <= 0.0 and not sim.tutorial_launch_locked():
		preview = sim.forecast(direction, pull)
		draw_aim_path(preview, tint, marker_scale)
	elif flash or aiming:
		var step := T.AIM_STEP if flash else lerpf(T.AIM_STEP_MIN, T.AIM_STEP_MAX, pull)
		var cue_tint := Color(1.0, 0.18, 0.18) if flash and not sim.tutorial_launch_locked() else Color(Color("#2ce8f5"), T.AIM_DIM)
		for index in T.AIM_COUNT:
			place_chevron(chevrons[index], sim.position + direction * (T.AIM_START + index * step),
				direction, cue_tint, T.AIM_SIZE * (1.0 if flash else marker_scale))
	for index in target_brackets.size():
		var bracket := target_brackets[index]
		bracket.visible = highlighted != null
		if highlighted != null:
			var inward := Vector2.RIGHT if index == 0 else Vector2.LEFT
			var size_px := clampf(highlighted.radius * 1.05, 30.0, 54.0)
			var target_tint := Color("#ffe7a2") if preview.get("target") == highlighted else Color("#dea947")
			place_chevron(bracket, highlighted.position - inward * (highlighted.radius + size_px * 0.45),
				inward, target_tint, Vector2.ONE * size_px)

func draw_aim_path(preview: Dictionary, tint: Color, marker_scale: float) -> void:
	var points: PackedVector2Array = preview.points
	var bounce_index: int = preview.bounce_index
	var distance := 0.0
	var marker_distance := T.AIM_START
	var marker_index := 0
	for index in range(1, points.size()):
		var segment := points[index] - points[index - 1]
		var length := segment.length()
		if length <= 0.0:
			continue
		var direction := segment / length
		var rebound := bounce_index >= 0 and index > bounce_index
		var segment_tint := Color(tint, 0.6) if rebound else tint
		while marker_distance <= distance + length and marker_index < chevrons.size():
			place_chevron(chevrons[marker_index], points[index - 1] + direction * (marker_distance - distance),
				direction, segment_tint, T.AIM_SIZE * marker_scale)
			marker_distance += T.AIM_PATH_SPACING
			marker_index += 1
		distance += length
		if index == bounce_index or (bounce_index < 0 and index == points.size() - 1):
			if distance < T.AIM_START and distance > T.PLAYER_RADIUS + 2.0:
				var direction_to_end := points[0].direction_to(points[index])
				var middle := (distance + T.PLAYER_RADIUS) * 0.5
				place_chevron(chevrons[marker_index], points[0] + direction_to_end * middle,
					direction_to_end, tint, T.AIM_SIZE * 0.6)
				marker_index += 1
			if index == bounce_index:
				aim_spark.position = preview.spark
				aim_spark.modulate = tint
				aim_spark.show()

func place_chevron(item: Sprite2D, point: Vector2, direction: Vector2, tint: Color, dimensions: Vector2) -> void:
	item.position = point
	item.rotation = direction.angle() + PI / 2.0
	item.modulate = tint
	if item.texture != null:
		item.scale = dimensions / item.texture.get_size()
	item.show()

func step_pools(dt: float) -> void:
	for slot in particle_pool:
		if not slot.active:
			continue
		slot.elapsed = float(slot.elapsed) + dt
		var node: Sprite2D = slot.node
		if float(slot.elapsed) >= float(slot.duration):
			slot.active = false
			node.visible = false
			continue
		var ratio := clampf(float(slot.elapsed) / float(slot.duration), 0.0, 1.0)
		node.position = Vector2(slot.start_pos) + Vector2(slot.vel) * float(slot.elapsed)
		node.rotation = float(slot.start_rot) + float(slot.spin) * float(slot.elapsed)
		node.scale = Vector2(slot.start_scale).lerp(Vector2(slot.end_scale), ratio)
		var base_color: Color = slot.color
		node.modulate = Color(base_color.r, base_color.g, base_color.b, base_color.a * (1.0 - ratio))
	for slot in label_pool:
		if not slot.active:
			continue
		slot.elapsed = float(slot.elapsed) + dt
		var lbl: Label = slot.node
		if float(slot.elapsed) >= float(slot.duration):
			slot.active = false
			lbl.visible = false
			continue
		var ratio := clampf(float(slot.elapsed) / float(slot.duration), 0.0, 1.0)
		lbl.position = Vector2(slot.start_pos) + Vector2.UP * (float(slot.rise) * ratio)
		var base_color: Color = slot.color
		lbl.modulate = Color(base_color.r, base_color.g, base_color.b, base_color.a * (1.0 - ratio))

func blocked_launch(direction: Vector2) -> void:
	flashed_direction = direction
	aim_flash = T.AIM_FLASH

func spark(point: Vector2) -> void:
	var burst_scale := randf_range(T.SPARK_MIN, T.SPARK_MAX)
	emit_particle(SPARK, point, Vector2.ZERO, randf() * TAU, 0.0,
		Vector2.ONE * burst_scale, Vector2.ONE * (burst_scale * 0.65), Color.WHITE, 0.14)
	var base_angle := randf() * TAU
	for index in 3:
		var angle := base_angle + TAU * index / 3.0 + randf_range(-0.35, 0.35)
		var speed := randf_range(240.0, 420.0)
		var vel := Vector2.from_angle(angle) * speed
		var tint := Color("#ffe082") if index % 2 == 0 else Color("#ff9e1b")
		emit_particle(AIM, point, vel, angle + PI / 2.0, 0.0,
			Vector2.ONE * 0.42, Vector2.ONE * 0.15, tint, 0.16)

func shatter(kind: int, point: Vector2) -> void:
	spark(point)
	var start := randf() * TAU
	match kind:
		T.Enemy.POT:
			add_shake(T.SHAKE_LAUNCH)
			emit_shards(point, start, 6, 70.0, 115.0, 0.38, 9.0, 0.42, Color.WHITE, Color.WHITE)
		T.Enemy.SKULL:
			add_shake(T.SHAKE_LAUNCH)
			var bone := Color(0.88, 0.98, 1.0)
			emit_shards(point, start, 5, 65.0, 100.0, 0.32, 9.0, 0.38, bone, bone)
		T.Enemy.SAW:
			add_shake(T.SHAKE_HEAVY)
			var crimson := Color(1.0, 0.42, 0.45)
			emit_shards(point, start, 8, 110.0, 165.0, 0.42, 10.0, 0.48, crimson, Color("#ffe082"))
			var nova_scale := Vector2.ONE * (56.0 * 2.0 / T.NOVA_ART_DIAMETER)
			emit_particle(NOVA, point, Vector2.ZERO, 0.0, 0.0,
				nova_scale * 0.65, nova_scale, Color(1.0, 0.52, 0.36), 0.20)
		_:
			add_shake(T.SHAKE_BOSS)
			emit_shards(point, start, 14, 130.0, 220.0, 0.50, 9.5, 0.55,
				Color("#ffe082"), Color(1.0, 0.42, 0.45))
			var boss_nova := Vector2.ONE * (120.0 * 2.0 / T.NOVA_ART_DIAMETER)
			emit_particle(NOVA, point, Vector2.ZERO, 0.0, 0.0,
				boss_nova * 0.55, boss_nova, Color("#ffe082"), 0.30)
			var parry_base := scale_for(PARRY, T.PARRY_SIZE)
			emit_particle(PARRY, point, Vector2.ZERO, 0.0, 5.0,
				parry_base, parry_base * 1.9, Color("#2ce8f5"), 0.30)

func emit_shards(point: Vector2, start: float, count: int, min_travel: float, max_travel: float,
		duration: float, max_spin: float, base_scale: float, primary: Color, secondary: Color) -> void:
	for index in count:
		var angle := start + TAU * index / count + randf_range(-0.18, 0.18)
		var travel := randf_range(min_travel, max_travel)
		var vel := Vector2.from_angle(angle) * (travel / duration)
		var spin := (1.0 if index % 2 == 0 else -1.0) * max_spin
		var tint := primary if index % 2 == 0 else secondary
		emit_particle(SHARD, point, vel, angle, spin,
			Vector2.ONE * base_scale, Vector2.ONE * (base_scale * 0.55), tint, duration)

func on_launched(point: Vector2, direction: Vector2, _strength: float) -> void:
	add_shake(T.SHAKE_LAUNCH)
	var base := scale_for(AIM, T.AIM_SIZE)
	for index in 3:
		var ghost_pos := point - direction * (20.0 + index * 24.0)
		var ghost_scale := base * (1.05 - index * 0.16)
		emit_particle(AIM, ghost_pos, -direction * 85.0, direction.angle() + PI / 2.0, 0.0,
			ghost_scale, ghost_scale * 0.55, Color(0.62, 0.96, 1.0, 0.85), 0.16, true, Vector2.ZERO, 2)

func on_launch_refunded(point: Vector2) -> void:
	var base := scale_for(PARRY, T.PARRY_SIZE)
	emit_particle(PARRY, point, Vector2.ZERO, 0.0, 8.0,
		base * 0.58, base * 0.95, Color("#ffe082"), 0.16)

func zap(from: Vector2, to: Vector2) -> void:
	var span_scale := Vector2(from.distance_to(to) / T.LIGHTNING_SPAN, 1.0)
	emit_particle(LIGHTNING, (from + to) / 2.0, Vector2.ZERO, (to - from).angle(), 0.0,
		span_scale, span_scale, Color.WHITE, T.LIGHTNING_TIME)

func on_parry_landed(point: Vector2, gain: int, boss: bool) -> void:
	add_shake(T.SHAKE_BOSS if boss else T.SHAKE_PARRY)
	var base_ring := scale_for(PARRY, T.PARRY_SIZE)
	emit_particle(PARRY, point, Vector2.ZERO, 0.0, 6.0,
		base_ring, base_ring * T.PARRY_RING_SUCCESS_SCALE, Color("#2ce8f5"), T.PARRY_BURST_TIME)
	var nova_scale := Vector2.ONE * (T.PARRY_NOVA_RADIUS * 2.0 / T.NOVA_ART_DIAMETER)
	emit_particle(NOVA, point, Vector2.ZERO, 0.0, 0.0,
		nova_scale * 0.55, nova_scale, Color("#2ce8f5"), T.PARRY_BURST_TIME)
	var start := randf() * TAU
	for index in 6:
		var angle := start + TAU * index / 6.0
		var speed := randf_range(280.0, 440.0)
		var tint := Color("#2ce8f5") if index % 2 == 0 else Color("#ffe082")
		emit_particle(AIM, point, Vector2.from_angle(angle) * speed, angle + PI / 2.0, 0.0,
			Vector2.ONE * 0.46, Vector2.ONE * 0.16, tint, 0.18)
	var text := ("BOSS PARRY! +%d" if boss else "PARRY! +%d") % gain
	var color := Color("#ffe082") if boss else Color("#2ce8f5")
	floating_label(point + Vector2(-72, -32), text, color, 25 if boss else 23, true)

func parry_effect(result: StringName, point: Vector2) -> void:
	if result != &"whiff":
		return
	var base_ring := scale_for(PARRY, T.PARRY_SIZE)
	emit_particle(PARRY, point, Vector2.ZERO, 0.0, -4.0,
		base_ring, base_ring * T.PARRY_WHIFF_END_SCALE, Color(0.75, 0.42, 0.45), T.PARRY_FIZZLE_TIME)
	floating_label(point + Vector2(-42, -18), "-200 RPM", Color(0.86, 0.48, 0.50), 18, true)

func on_enemy_damaged(enemy: Enemy, point: Vector2, amount: float, overdrive: bool, status_tick: bool) -> void:
	if not status_tick and enemy != null:
		hit_flash[enemy] = T.HIT_FLASH_TIME
		if popup_coalesce.has(enemy):
			var entry: Dictionary = popup_coalesce[enemy]
			var slot_idx: int = entry.slot
			if float(entry.timer) > 0.0 and slot_idx >= 0 and slot_idx < label_pool.size():
				var slot: Dictionary = label_pool[slot_idx]
				if slot.active and int(slot.gen) == int(entry.gen):
					entry.amount = float(entry.amount) + amount
					var lbl: Label = slot.node
					lbl.text = "%d" % roundi(float(entry.amount))
					if overdrive:
						var gold := Color("#ffe082")
						slot.color = gold
						lbl.add_theme_color_override("font_color", gold)
					return
		var color := Color("#ffe082") if overdrive else Color.WHITE
		var allocated := floating_label(point, "%d" % roundi(amount), color, 24)
		if allocated.x >= 0:
			popup_coalesce[enemy] = {
				"slot": allocated.x, "gen": allocated.y,
				"amount": amount, "timer": T.POPUP_COALESCE_TIME,
			}
		return
	floating_label(point, "%d" % roundi(amount), Color("#ffe082") if overdrive else Color.WHITE, 24)

static func position_clear_of_hint(bounds: Rect2, hint: Rect2) -> Vector2:
	# Leave room for the font outline and a small gap above the panel.
	var clearance := hint.grow(8.0)
	if bounds.intersects(clearance):
		return Vector2(bounds.position.x, clearance.position.y - bounds.size.y)
	return bounds.position

func keep_rpm_pops_clear(hint: Rect2) -> void:
	var local_hint := effects.get_global_transform().affine_inverse() * hint
	for slot in label_pool:
		if slot.active and slot.rpm_feedback:
			var popup: Label = slot.node
			var bounds := Rect2(popup.position, popup.size.max(popup.get_minimum_size()))
			popup.position = position_clear_of_hint(bounds, local_hint)

func floating_label(point: Vector2, message: String, color: Color, font_size := 24,
		rpm_feedback := false) -> Vector2i:
	if label_pool.is_empty():
		return Vector2i(-1, 0)
	var chosen := -1
	for step in label_pool.size():
		var idx := (label_cursor + 1 + step) % label_pool.size()
		if not label_pool[idx].active:
			chosen = idx
			break
	if chosen < 0:
		chosen = (label_cursor + 1) % label_pool.size()
	label_cursor = chosen
	label_gen += 1
	var slot: Dictionary = label_pool[chosen]
	var lbl: Label = slot.node
	lbl.text = message
	lbl.position = point
	lbl.modulate = color
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.visible = true
	slot.active = true
	slot.gen = label_gen
	slot.rpm_feedback = rpm_feedback
	slot.elapsed = 0.0
	slot.duration = T.POPUP_TIME
	slot.start_pos = point
	slot.rise = T.POPUP_RISE
	slot.color = color
	return Vector2i(chosen, label_gen)

func sync_rim(sim: Sim) -> void:
	for slot in T.SOCKETS:
		var kind := sim.weapons[slot]
		var fused := sim.socket_tier[slot] == 2
		var item := weapon_sprites[slot]
		item.visible = kind != Sim.NO_WEAPON
		if item.visible:
			var wtex := texture(WEAPONS[kind])
			item.texture = wtex
			item.scale = Vector2.ONE * (T.WEAPON_TIER2_SCALE if fused else T.WEAPON_SCALE)
			item.modulate = T.WEAPON_TIER2_TINT if fused else Color.WHITE
		collars[slot].visible = fused
		var alloy := sim.alloy_edges[slot]
		bridges[slot].visible = alloy >= 0
		if alloy >= 0:
			bridges[slot].modulate = T.ALLOY_COLORS[alloy]

func sync_projectiles(sim: Sim) -> void:
	for shot in projectile_sprites.keys():
		if not sim.projectiles.has(shot):
			projectile_sprites[shot].queue_free()
			projectile_sprites.erase(shot)
	for shot in sim.projectiles:
		if not projectile_sprites.has(shot):
			var is_disc := shot.kind == T.Weapon.CHAKRAM
			var size := Vector2.ONE * shot.radius * 2.0 / (T.CHAKRAM_ART_FILL if is_disc else T.MORTAR_ART_FILL)
			var item := sprite(dynamic, CHAKRAM if is_disc else SHELL, 6, shot.position, size)
			if shot.burn_dps > 0.0:
				item.modulate = T.ALLOY_COLORS[T.Alloy.CYCLONE]
			projectile_sprites[shot] = item
		var item: Sprite2D = projectile_sprites[shot]
		item.position = shot.position
		item.rotation = shot.angle

func nova_effect(point: Vector2, radius: float, tint: Color) -> void:
	var end_scale := Vector2.ONE * radius * 2.0 / T.NOVA_ART_DIAMETER
	emit_particle(NOVA, point, Vector2.ZERO, 0.0, 0.0, end_scale * 0.72, end_scale, tint, T.PARRY_BURST_TIME)

func flame_effect(point: Vector2, direction: Vector2, tint: Color) -> void:
	var base := Vector2.ONE * T.FLAME_SCALE
	emit_particle(FLAME, point, Vector2.ZERO, direction.angle() + PI / 2.0, 0.0,
		base, base * 0.85, tint, T.SPARK_TIME, false, T.FLAME_ORIGIN)

func sync_arena(sim: Sim) -> void:
	if rendered_bowl != sim.wave:
		rendered_bowl = sim.wave
		bowl.texture = texture(BOWLS[sim.wave])
		if bowl.texture != null:
			bowl.scale = T.BOWL_SIZE / bowl.texture.get_size()
		backdrop.modulate = BOWL_TINTS[sim.wave]
		for item in hazard_sprites:
			item.queue_free()
		hazard_sprites.clear()
		for hazard in sim.hazards:
			var kind: int = hazard.kind
			var layer := 2 if kind == T.Hazard.PILLAR else -3
			hazard_sprites.append(sprite(dynamic, HAZARDS[kind], layer, hazard.position,
				Vector2.ONE * T.HAZARD_SIZE[kind]))
	drain_pull.hide()
	var closest_pull := INF
	for index in hazard_sprites.size():
		var item := hazard_sprites[index]
		var hazard := sim.hazards[index]
		if hazard.kind == T.Hazard.MAGNET:
			item.rotation = -sim.sim_time * 1.8
			if sim.phase == T.Phase.PLAY and hazard.get("pulling", false):
				var to_drain: Vector2 = hazard.position - sim.position
				if to_drain.length_squared() < closest_pull:
					closest_pull = to_drain.length_squared()
					var direction := to_drain.normalized()
					var offset := minf(to_drain.length() * 0.75, T.PLAYER_RADIUS + 18.0)
					place_chevron(drain_pull, sim.position + direction * offset, direction,
						Color("#ff9f78"), Vector2(24, 24))
		elif hazard.kind == T.Hazard.PILLAR and item.texture != null:
			item.scale = Vector2.ONE * T.HAZARD_SIZE[hazard.kind] / item.texture.get_size()
			if hazard.pulse > 0.0:
				item.scale *= 1.18
		elif hazard.kind == T.Hazard.VENT:
			var phase := sim.vent_phase(hazard)
			item.modulate = Color.WHITE
			if phase >= T.VENT_WARNING:
				item.modulate = Color(1.3, 0.70, 0.40) if phase >= T.VENT_ERUPTION else Color(1.0, 0.55, 0.35)
	saw_ring.hide()
	tether.hide()
	var bosses := sim.live_bosses()
	for boss in bosses:
		if boss.kind == T.Enemy.GOLIATH:
			saw_ring.show()
			saw_ring.position = boss.position
			saw_ring.rotation = -boss.angle * 1.4
			saw_ring.modulate.a = 1.0 if boss.ring_armed() else 0.35
			if saw_ring.texture != null:
				saw_ring.scale = Vector2(204, 204) / saw_ring.texture.get_size()
				saw_ring.scale *= clampf(boss.age / T.SPAWN_GRACE, 0.0, 1.0)
				if not boss.ring_armed():
					saw_ring.scale *= 0.55
		elif boss.kind == T.Enemy.GEMINI and not boss.telegraphing() and not hit_flash.has(boss):
			enemy_sprites[boss].modulate = Color(1.0, 0.72, 1.0) if boss.twin_side > 0.0 else Color(0.72, 1.0, 1.0)
	if sim.tether_live() and not bosses[0].spawning() and not bosses[1].spawning():
		var first := bosses[0].position
		var second := bosses[1].position
		tether.show()
		tether.position = (first + second) * 0.5
		tether.rotation = first.angle_to_point(second)
		tether.scale.x = first.distance_to(second) / T.TETHER_ART_SPAN
