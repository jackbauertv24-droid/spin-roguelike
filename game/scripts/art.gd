extends Node2D

const T := preload("res://scripts/tuning.gd")
const Sim := preload("res://scripts/physics_sim.gd")
const InputState := preload("res://scripts/input_controller.gd")

const BACKDROP := "res://assets/world/bg_pedestal.png"
const BOWLS := ["res://assets/world/arena_bowl.png", "res://assets/world/arena_bowl_foundry.png",
	"res://assets/world/arena_bowl_sanctum.png"]
const BOWL_TINTS := [Color.WHITE, Color(1.15, 0.88, 0.80), Color(0.82, 0.92, 1.20)]
const HAZARDS := ["res://assets/hazards/hazard_bumper_pillar.png", "res://assets/hazards/hazard_oil_slick.png",
	"res://assets/hazards/hazard_magnetic_drain.png", "res://assets/hazards/hazard_furnace_vent.png"]
const SAW_RING := "res://assets/vfx/vfx_goliath_saw_ring.png"
const TETHER := "res://assets/vfx/vfx_boss_tether.png"
const CORE := "res://assets/player/player_core.png"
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
var backdrop: Sprite2D
var bowl: Sprite2D
var hazard_sprites: Array[Sprite2D] = []
var rendered_bowl := -1
var saw_ring: Sprite2D
var tether: Sprite2D
var dynamic: Node2D
var effects: Node2D
var top: Node2D
var enemy_sprites := {}
var weapon_sprites: Array[Sprite2D] = []
var collars: Array[Sprite2D] = []
var bridges: Array[Sprite2D] = []
var projectile_sprites := {}
var chevrons: Array[Sprite2D] = []
var aura: Sprite2D
var ring: Sprite2D
var wobble_clock := 0.0
var aim_flash := 0.0
var flashed_direction := Vector2.ZERO

func _ready() -> void:
	for path in [BACKDROP, SAW_RING, TETHER, CORE, AIM, AURA, PARRY, SPARK, SHARD, LIGHTNING, COLLAR, ARC, NOVA, FLAME, CHAKRAM, SHELL] + ENEMIES + WEAPONS + BOWLS + HAZARDS:
		texture(path)
	backdrop = sprite(self, BACKDROP, -10, T.VIEW / 2.0, T.BACKDROP_SIZE)
	bowl = sprite(self, BOWLS[0], -5, T.CENTER, T.BOWL_SIZE)

func texture(path: String) -> Texture2D:
	if not textures.has(path):
		var loaded: Texture2D
		if ResourceLoader.exists(path, "Texture2D"):
			loaded = load(path) as Texture2D
		if loaded == null:
			push_warning("Missing sprite: " + path)
		textures[path] = loaded
	return textures[path]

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
	hazard_sprites.clear()
	rendered_bowl = -1
	weapon_sprites.clear()
	collars.clear()
	bridges.clear()
	projectile_sprites.clear()
	chevrons.clear()
	aim_flash = 0.0
	wobble_clock = 0.0
	dynamic = Node2D.new()
	add_child(dynamic)
	saw_ring = sprite(dynamic, SAW_RING, 4, Vector2.ZERO, Vector2(204, 204))
	tether = sprite(dynamic, TETHER, 2, Vector2.ZERO)
	effects = Node2D.new()
	dynamic.add_child(effects)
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
	sprite(top, CORE, 5, Vector2.ZERO, T.CORE_SIZE)
	for index in T.AIM_COUNT:
		chevrons.append(sprite(dynamic, AIM, 6, Vector2.ZERO, T.AIM_SIZE))
	sim.impact.connect(spark)
	sim.damage_popup.connect(popup)
	sim.shattered.connect(shatter)
	sim.lightning.connect(zap)
	sim.parry_feedback.connect(parry_effect)
	sim.boss_popup.connect(func(message: String, point: Vector2) -> void:
		floating_label(point, message, Color("#ffe082")))
	sim.nova.connect(nova_effect)
	sim.flame.connect(flame_effect)
	sim.fusion.connect(func(point: Vector2) -> void:
		var item := sprite(effects, SPARK, 7, point)
		item.scale *= T.FUSION_SPARK_SCALE
		item.modulate = T.ALLOY_COLORS[T.Alloy.SOLAR]
		fade(item, T.SPARK_TIME))
	sim.alloy_forged.connect(func(alloy: int) -> void:
		floating_label(top.position, "ALLOY: %s!" % T.ALLOY_NAMES[alloy].to_upper(), T.ALLOY_COLORS[alloy]))

func sync(sim: Sim, input: InputState, dt: float, topple_progress: float) -> void:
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
		item.modulate = Color(1.0, 0.32, 0.32) if enemy.telegraphing() else Color.WHITE
	sync_arena(sim)
	sync_rim(sim)
	sync_projectiles(sim)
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
	var flash := aim_flash > 0.0
	aim_flash = maxf(0.0, aim_flash - dt)
	var direction := flashed_direction if flash else input.direction()
	for index in chevrons.size():
		var item := chevrons[index]
		item.visible = sim.phase == T.Phase.PLAY and (flash or input.aiming())
		item.position = sim.position + direction * (T.AIM_START + index * T.AIM_STEP)
		item.rotation = direction.angle() + PI / 2.0
		item.modulate = Color(1.0, 0.18, 0.18) if flash else Color(1, 1, 1,
			T.AIM_DIM if sim.launch_cd > 0.0 else 1.0)

func blocked_launch(direction: Vector2) -> void:
	flashed_direction = direction
	aim_flash = T.AIM_FLASH

func spark(point: Vector2) -> void:
	var item := sprite(effects, SPARK, 7, point)
	item.rotation = randf() * TAU
	item.scale *= randf_range(T.SPARK_MIN, T.SPARK_MAX)
	fade(item, T.SPARK_TIME)

func shatter(kind: int, point: Vector2) -> void:
	spark(point)
	if kind != T.Enemy.POT:
		return
	var start := randf() * TAU
	for index in T.SHARD_COUNT:
		var item := sprite(effects, SHARD, 7, point)
		item.rotation = start + TAU * index / T.SHARD_COUNT
		item.scale *= T.SHARD_SCALE
		var tween := fade(item, T.SHARD_TIME)
		tween.parallel().tween_property(item, "position",
			point + Vector2.from_angle(item.rotation) * T.SHARD_TRAVEL, T.SHARD_TIME)

func zap(from: Vector2, to: Vector2) -> void:
	var item := sprite(effects, LIGHTNING, 7, (from + to) / 2.0)
	item.rotation = (to - from).angle()
	item.scale.x = from.distance_to(to) / T.LIGHTNING_SPAN
	fade(item, T.LIGHTNING_TIME)

func parry_effect(result: StringName, point: Vector2) -> void:
	if result == &"cooldown":
		return
	var burst := result == &"success"
	var item := sprite(effects, PARRY, 7, point, T.PARRY_SIZE)
	if burst:
		item.scale *= T.PARRY_BURST_SCALE
	else:
		item.modulate = Color(0.56, 0.56, 0.56)
	fade(item, T.PARRY_BURST_TIME if burst else T.PARRY_FIZZLE_TIME)

func popup(point: Vector2, amount: float, overdrive: bool) -> void:
	floating_label(point, "%d" % roundi(amount), Color("#ffe082") if overdrive else Color.WHITE)

func floating_label(point: Vector2, message: String, color: Color) -> void:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 9
	label.text = message
	label.position = point
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	effects.add_child(label)
	var tween := fade(label, T.POPUP_TIME)
	tween.parallel().tween_property(label, "position", point + Vector2.UP * T.POPUP_RISE, T.POPUP_TIME)

func fade(item: CanvasItem, duration: float) -> Tween:
	var tween := item.create_tween()
	tween.tween_property(item, "modulate:a", 0.0, duration)
	tween.tween_callback(item.queue_free)
	return tween

func sync_rim(sim: Sim) -> void:
	for slot in T.SOCKETS:
		var kind := sim.weapons[slot]
		var fused := sim.socket_tier[slot] == 2
		var item := weapon_sprites[slot]
		item.visible = kind != Sim.NO_WEAPON
		if item.visible:
			item.texture = texture(WEAPONS[kind])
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
	var item := sprite(effects, NOVA, 7, point)
	item.scale = Vector2.ONE * radius * 2.0 / T.NOVA_ART_DIAMETER
	item.modulate = tint
	fade(item, T.PARRY_BURST_TIME)

func flame_effect(point: Vector2, direction: Vector2, tint: Color) -> void:
	var item := sprite(effects, FLAME, 7, point)
	item.centered = false
	item.offset = T.FLAME_ORIGIN
	item.rotation = direction.angle() + PI / 2.0
	item.scale = Vector2.ONE * T.FLAME_SCALE
	item.modulate = tint
	fade(item, T.SPARK_TIME)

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
	for index in hazard_sprites.size():
		var item := hazard_sprites[index]
		var hazard := sim.hazards[index]
		if hazard.kind == T.Hazard.MAGNET:
			item.rotation = -sim.sim_time * 1.8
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
		elif boss.kind == T.Enemy.GEMINI and not boss.telegraphing():
			enemy_sprites[boss].modulate = Color(1.0, 0.72, 1.0) if boss.twin_side > 0.0 else Color(0.72, 1.0, 1.0)
	if sim.tether_live() and not bosses[0].spawning() and not bosses[1].spawning():
		var first := bosses[0].position
		var second := bosses[1].position
		tether.show()
		tether.position = (first + second) * 0.5
		tether.rotation = first.angle_to_point(second)
		tether.scale.x = first.distance_to(second) / T.TETHER_ART_SPAN
