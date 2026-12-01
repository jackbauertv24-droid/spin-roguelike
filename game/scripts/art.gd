extends Node2D

const T := preload("res://scripts/tuning.gd")
const Sim := preload("res://scripts/physics_sim.gd")
const InputState := preload("res://scripts/input_controller.gd")

const BACKDROP := "res://assets/world/bg_pedestal.png"
const BOWL := "res://assets/world/arena_bowl.png"
const CORE := "res://assets/player/player_core.png"
const ENEMIES := ["res://assets/enemies/enemy_clay_pot.png", "res://assets/enemies/enemy_saw_top.png"]
const WEAPONS := ["res://assets/weapons/weapon_bone_scythe.png",
	"res://assets/weapons/weapon_magma_cleaver.png", "res://assets/weapons/weapon_tesla_coil.png"]
const AIM := "res://assets/vfx/vfx_aim_chevron.png"
const AURA := "res://assets/vfx/vfx_overdrive_aura.png"
const PARRY := "res://assets/vfx/vfx_parry_ring.png"
const SPARK := "res://assets/vfx/vfx_spark_burst.png"
const SHARD := "res://assets/vfx/vfx_pot_shard.png"
const LIGHTNING := "res://assets/vfx/vfx_lightning_arc.png"

var textures := {}
var dynamic: Node2D
var effects: Node2D
var top: Node2D
var enemy_sprites := {}
var weapon_sprites: Array[Sprite2D] = []
var chevrons: Array[Sprite2D] = []
var aura: Sprite2D
var ring: Sprite2D
var wobble_clock := 0.0
var aim_flash := 0.0
var flashed_direction := Vector2.ZERO

func _ready() -> void:
	for path in [BACKDROP, BOWL, CORE, AIM, AURA, PARRY, SPARK, SHARD, LIGHTNING] + ENEMIES + WEAPONS:
		texture(path)
	sprite(self, BACKDROP, -10, T.VIEW / 2.0, T.BACKDROP_SIZE)
	sprite(self, BOWL, -5, T.CENTER, T.BOWL_SIZE)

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
	weapon_sprites.clear()
	chevrons.clear()
	aim_flash = 0.0
	wobble_clock = 0.0
	dynamic = Node2D.new()
	add_child(dynamic)
	effects = Node2D.new()
	dynamic.add_child(effects)
	aura = sprite(dynamic, AURA, 1, sim.position, T.AURA_SIZE)
	ring = sprite(dynamic, PARRY, 7, sim.position, T.PARRY_SIZE)
	top = Node2D.new()
	dynamic.add_child(top)
	sprite(top, CORE, 5, Vector2.ZERO, T.CORE_SIZE)
	for index in T.AIM_COUNT:
		chevrons.append(sprite(dynamic, AIM, 6, Vector2.ZERO, T.AIM_SIZE))
	sim.impact.connect(spark)
	sim.damage_popup.connect(popup)
	sim.shattered.connect(shatter)
	sim.lightning.connect(zap)
	sim.parry_feedback.connect(parry_effect)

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
	while weapon_sprites.size() < sim.weapons.size():
		var item := sprite(top, WEAPONS[sim.weapons[weapon_sprites.size()]], 4, Vector2.ZERO)
		item.centered = false
		item.offset = T.WEAPON_ORIGIN
		item.scale = Vector2.ONE * T.WEAPON_SCALE
		weapon_sprites.append(item)
	for slot in weapon_sprites.size():
		var direction := sim.socket_direction(slot)
		weapon_sprites[slot].position = direction.rotated(-sim.angle) * T.PLAYER_RADIUS
		weapon_sprites[slot].rotation = direction.angle() - sim.angle + PI / 2.0
	top.position = sim.position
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
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 9
	label.text = "%d" % roundi(amount)
	label.position = point
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", Color("#ffe082") if overdrive else Color.WHITE)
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
