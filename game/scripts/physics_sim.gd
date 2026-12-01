extends RefCounted

const T := preload("res://scripts/tuning.gd")
const Enemy := preload("res://scripts/enemy.gd")
const Projectile := preload("res://scripts/projectile.gd")
const NO_WEAPON := -1

signal impact(point: Vector2)
signal damage_popup(point: Vector2, amount: float, overdrive: bool)
signal shattered(kind: int, point: Vector2)
signal lightning(from: Vector2, to: Vector2)
signal parry_feedback(result: StringName, point: Vector2)

signal fusion(point: Vector2)
signal alloy_forged(alloy: int)
signal nova(point: Vector2, radius: float, tint: Color)
signal flame(point: Vector2, direction: Vector2, tint: Color)

var rng := RandomNumberGenerator.new()
var enemies: Array[Enemy] = []
var weapons: Array[int] = []
var socket_cd: Array[float] = []
var socket_tier: Array[int] = []
var projectiles: Array[Projectile] = []
var draft_hand: Array[int] = []
var target_socket := 0
var draft_rerolled := false
var imbalance := Vector2.ZERO
var eccentricity := 0.0
var balanced_gyro := false
var alloy_strength: Array[float] = []
var alloy_edges: Array[int] = []
var reaper_used: Array[Enemy] = []
var position := T.CENTER
var velocity := Vector2.ZERO
var angle := 0.0
var rpm := T.START_RPM
var peak := T.START_RPM
var kills := 0
var parries := 0
var phase := T.Phase.PLAY
var won := false
var wave := 0
var ticks := 0
var sim_time := 0.0
var launch_cd := 0.0
var weapon_reward_time := 0.0
var parry_cd := 0.0
var parry_active := 0.0
var hitstop := 0.0
var contact_iframe := 0.0
var recent_enemy: Enemy
var recent_normal := Vector2.ZERO
var recent_loss := 0.0
var recent_time := -INF
var pot_events := 0
var next_pot_tick: int
var next_saw_tick: int

func _init(run_seed: int) -> void:
	rng.seed = run_seed
	weapons.resize(T.SOCKETS.size())
	weapons.fill(NO_WEAPON)
	socket_cd.resize(T.SOCKETS.size())
	socket_tier.resize(T.SOCKETS.size())
	alloy_strength.resize(T.ALLOYS.size())
	alloy_edges.resize(T.SOCKETS.size())
	add_weapon(rng.randi_range(0, T.Weapon.size() - 1))
	schedule_wave()
	for index in T.INITIAL_POTS:
		var point := T.CENTER + Vector2.UP.rotated(TAU * index / T.INITIAL_POTS) * T.INITIAL_RING
		var pot := Enemy.new(T.Enemy.POT, point)
		pot.age = T.SPAWN_GRACE
		enemies.append(pot)

static func launch_speed(spin: float, strength: float) -> float:
	return lerpf(T.LAUNCH_MIN, T.LAUNCH_MAX, strength) * (T.SPEED_BASE + T.SPEED_RPM * spin / T.MAX_RPM)

static func body_damage(spin: float, speed: float) -> float:
	return roundf((T.BODY_BASE + T.BODY_RPM * spin) * clampf(
		speed / T.BODY_SPEED, T.BODY_MULT_MIN, T.BODY_MULT_MAX))

static func drain_rate(wave_index: int, spin: float) -> float:
	return float(T.DRAIN[wave_index]) + (T.OVERDRIVE_DRAIN if spin > T.OVERDRIVE_RPM else 0.0)

func change_rpm(amount: float) -> void:
	rpm = clampf(rpm + amount, 0.0, T.MAX_RPM)
	peak = maxf(peak, rpm)
	if rpm <= 0.0:
		phase = T.Phase.TOPPLING

func launch(direction: Vector2, strength: float) -> bool:
	if phase != T.Phase.PLAY or launch_cd > 0.0:
		return false
	var dynamo := weapons.find(T.Weapon.DYNAMO)
	var boost := float(T.DYNAMO_LAUNCH[socket_tier[dynamo] - 1]) if dynamo >= 0 else 0.0
	velocity = direction * launch_speed(rpm, strength) * (1.0 + boost)
	launch_cd = T.LAUNCH_COOLDOWN
	weapon_reward_time = T.ACTIVE_WEAPON_REWARD_WINDOW
	if dynamo >= 0:
		var point := position - direction * T.DYNAMO_OFFSET
		var radius := T.DYNAMO_RADIUS * range_mult(dynamo)
		flame.emit(position, -direction, T.ALLOY_COLORS[T.Alloy.SUPER])
		blast(point, radius, weapon_base() * T.DYNAMO_DAMAGE * damage_mult(dynamo), T.Weapon.DYNAMO)
	return true

func tap() -> void:
	if phase != T.Phase.PLAY:
		return
	if parry_cd > 0.0:
		parry_feedback.emit(&"cooldown", position)
		return
	if sim_time - recent_time <= T.PARRY_GRACE + 1e-9:
		parry(recent_enemy, recent_normal, recent_loss)
	else:
		parry_active = T.PARRY_WINDOW
		parry_cd = T.PARRY_COOLDOWN

func parry(enemy: Enemy, normal: Vector2, refund := 0.0) -> void:
	recent_time = -INF
	recent_enemy = null
	parry_active = 0.0
	parry_cd = T.PARRY_SUCCESS_COOLDOWN
	hitstop = T.HIT_STOP
	parries += 1
	var dynamo := weapons.find(T.Weapon.DYNAMO)
	var bonus := float(T.DYNAMO_PARRY[socket_tier[dynamo] - 1]) if dynamo >= 0 else 0.0
	change_rpm(refund + T.PARRY_GAIN + bonus)
	velocity = -normal * maxf(velocity.length() * T.PARRY_RECOIL, T.PARRY_MIN_RECOIL)
	if enemies.has(enemy):
		enemy.velocity = normal * T.PARRY_KICK
		hurt(enemy, roundf(T.PARRY_BASE + T.PARRY_RPM * rpm))
	solar_shockwave(true)
	parry_feedback.emit(&"success", position)

func frame(delta: float) -> void:
	if phase != T.Phase.PLAY:
		return
	if hitstop > 0.0:
		hitstop = countdown(hitstop, delta)
		return
	ticks += 1
	reaper_used.clear()
	# Cooldowns and collision ordering share the same substep clock.
	var dt := delta / T.SUBSTEPS
	for index in T.SUBSTEPS:
		sim_time += dt
		launch_cd = countdown(launch_cd, dt)
		weapon_reward_time = countdown(weapon_reward_time, dt)
		parry_cd = countdown(parry_cd, dt)
		contact_iframe = countdown(contact_iframe, dt)
		var previous_parry := parry_active
		parry_active = countdown(parry_active, dt)
		if previous_parry > 0.0 and parry_active == 0.0:
			change_rpm(-T.PARRY_WHIFF)
			parry_feedback.emit(&"whiff", position)
		if phase != T.Phase.PLAY:
			return
		step(dt)
		if phase != T.Phase.PLAY:
			return
		if hitstop > 0.0:
			break
	if hitstop <= 0.0:
		change_rpm(-drain_rate(wave, rpm) * drain_multiplier() * delta)
	if phase != T.Phase.PLAY:
		return
	if ticks == T.WAVE_COUNT * T.WAVE_TIME * T.HZ:
		won = true
		phase = T.Phase.END
		for enemy in enemies:
			shattered.emit(enemy.kind, enemy.position)
		enemies.clear()
		projectiles.clear()
		return
	if ticks in T.DRAFT_TICKS:
		if ticks % (T.WAVE_TIME * T.HZ) != 0:
			process_spawns()
		open_draft()
		return
	process_spawns()

static func countdown(time: float, dt: float) -> float:
	return time - dt if time - dt > 1e-9 else 0.0

func step(dt: float) -> void:
	var ratio := rpm / T.MAX_RPM
	velocity += heavy_direction() * (T.WOBBLE_ACCEL * eccentricity) * dt
	position += velocity * dt
	velocity *= exp(-lerpf(T.FRICTION_LOW, T.FRICTION_HIGH, ratio) * dt)
	for enemy in enemies:
		enemy.move_toward_player(position, dt)
	angle = fposmod(angle + lerpf(T.SPIN_MIN, T.SPIN_MAX, ratio) * dt, TAU)
	tick_statuses(dt)
	check_weapons(dt)
	move_projectiles(dt)
	for enemy in enemies.duplicate():
		if enemies.has(enemy) and not enemy.spawning():
			clash(enemy)
		if hitstop > 0.0 or phase != T.Phase.PLAY:
			break
	push_pairs()
	var player_wall := bounce(position, velocity, T.PLAYER_RADIUS, T.PLAYER_WALL)
	position = player_wall[0]
	velocity = player_wall[1]
	if player_wall[2] > T.WALL_SPARK_SPEED:
		impact.emit(position + T.CENTER.direction_to(position) * T.PLAYER_RADIUS)
	for enemy in enemies:
		var wall := bounce(enemy.position, enemy.velocity, enemy.radius, T.ENEMY_WALL)
		enemy.position = wall[0]
		enemy.velocity = wall[1]

func socket_direction(slot: int) -> Vector2:
	return Vector2.from_angle(angle + T.SOCKETS[slot] * T.SOCKET_STEP)

static func normal_between(a: Vector2, b: Vector2) -> Vector2:
	return Vector2.UP if a == b else a.direction_to(b)

func clash(enemy: Enemy) -> void:
	var overlap := T.PLAYER_RADIUS + enemy.radius - position.distance_to(enemy.position)
	if overlap <= 0.0:
		return
	var normal := normal_between(position, enemy.position)
	position -= normal * overlap * T.CLASH_PLAYER_SHARE
	enemy.position += normal * overlap * (1.0 - T.CLASH_PLAYER_SHARE)
	if parry_active > 0.0:
		parry(enemy, normal)
		return
	if enemy.body_cd == 0.0:
		enemy.body_cd = T.BODY_COOLDOWN
		if hurt(enemy, body_damage(rpm, velocity.distance_to(enemy.velocity))):
			velocity *= T.SHATTER_SPEED
			return
	else:
		impact.emit(enemy.position - normal * enemy.radius)
	velocity = clash_kick(velocity, -normal, T.CLASH_PLAYER_KICK)
	enemy.velocity = clash_kick(enemy.velocity, normal, T.CLASH_ENEMY_KICK)
	if contact_iframe == 0.0:
		recent_enemy = enemy
		recent_normal = normal
		recent_loss = minf(rpm, float(T.ENEMY_CONTACT[enemy.kind]))
		recent_time = sim_time
		contact_iframe = T.CONTACT_IFRAME
		change_rpm(-recent_loss)

static func clash_kick(motion: Vector2, outward: Vector2, minimum: float) -> Vector2:
	var along := motion.dot(outward)
	return motion + outward * (maxf(minimum, -along * T.CLASH_RESTITUTION) - along) if along < minimum else motion

func hurt(enemy: Enemy, damage: float, weapon := NO_WEAPON, full_reward := false,
		status_tick := false, reaper_nova := false) -> bool:
	if not enemies.has(enemy):
		return false
	damage *= 1.0 + (enemy.vulnerability if enemy.corrosion > 0.0 else 0.0)
	enemy.hp -= damage
	if status_tick:
		enemy.status_damage += damage
		if enemy.status_popup_cd <= 0.0 or enemy.hp <= 0.0:
			damage_popup.emit(enemy.position, enemy.status_damage, rpm >= T.OVERDRIVE_RPM)
			enemy.status_damage = 0.0
			enemy.status_popup_cd = T.STATUS_POPUP_PERIOD
	else:
		damage_popup.emit(enemy.position, damage, rpm >= T.OVERDRIVE_RPM)
		impact.emit(enemy.position)
	if enemy.hp > 0.0:
		return false
	enemies.erase(enemy)
	shattered.emit(enemy.kind, enemy.position)
	kills += 1
	launch_cd = 0.0
	var reward := float(T.ENEMY_REWARD[enemy.kind])
	if weapon == T.Weapon.SCYTHE:
		reward += T.SCYTHE_BONUS_II if socket_tier[weapons.find(weapon)] == 2 else T.SCYTHE_BONUS
	if weapon != NO_WEAPON and not full_reward:
		reward *= weapon_reward_multiplier()
	change_rpm(reward)
	if enemy.corrosion > 0.0 and not reaper_nova and not reaper_used.has(enemy):
		reaper_burst(enemy.position)
	return true

func push_pairs() -> void:
	for first in enemies.size():
		var a := enemies[first]
		for second in range(first + 1, enemies.size()):
			var b := enemies[second]
			var overlap := a.radius + b.radius - a.position.distance_to(b.position)
			if overlap > 0.0:
				var push := normal_between(a.position, b.position) * overlap * T.PAIR_SHARE
				a.position -= push
				b.position += push

static func bounce(point: Vector2, motion: Vector2, radius: float, restitution: float) -> Array:
	var offset := point - T.CENTER
	var limit := T.BOWL_RADIUS - radius
	if offset.length_squared() <= limit * limit:
		return [point, motion, 0.0]
	var outward := offset.normalized()
	var speed := maxf(motion.dot(outward), 0.0)
	return [T.CENTER + outward * limit, motion - (1.0 + restitution) * speed * outward, speed]

func schedule_wave() -> void:
	pot_events = 0
	next_pot_tick = ticks + roundi(float(T.POT_INTERVAL[wave]) * T.HZ)
	var saw_delay := T.FIRST_SAW if wave == 0 else float(T.SAW_INTERVAL[wave])
	next_saw_tick = ticks + roundi(saw_delay * T.HZ)

func process_spawns() -> void:
	if ticks == next_pot_tick:
		next_pot_tick += roundi(float(T.POT_INTERVAL[wave]) * T.HZ)
		pot_events += 1
		var count := T.POT_DOUBLE if wave > 0 or pot_events % T.POT_DOUBLE_EVERY == 0 else 1
		for index in count:
			spawn(T.Enemy.POT)
	if ticks == next_saw_tick:
		next_saw_tick += roundi(float(T.SAW_INTERVAL[wave]) * T.HZ)
		spawn(T.Enemy.SAW)

func spawn(kind: int) -> void:
	if enemies.size() >= T.ENEMY_CAP:
		return
	if kind == T.Enemy.SAW:
		var saws := 0
		for enemy in enemies:
			if enemy.kind == kind:
				saws += 1
		if saws >= T.SAW_CAP:
			return
	var ring := minf(T.SPAWN_RING, T.BOWL_RADIUS - float(T.ENEMY_RADIUS[kind]))
	var offset := position - T.CENTER
	var distance := offset.length()
	var heading := rng.randf_range(0.0, TAU)
	if distance > ring - T.SPAWN_DISTANCE:
		# Sample only the part of the ring outside the player's exclusion circle.
		var cosine := (distance * distance + ring * ring
			- T.SPAWN_DISTANCE * T.SPAWN_DISTANCE) / (2.0 * distance * ring)
		var excluded := acos(clampf(cosine, -1.0, 1.0))
		heading = offset.angle() + rng.randf_range(excluded, TAU - excluded)
	enemies.append(Enemy.new(kind, T.CENTER + Vector2.from_angle(heading) * ring, wave))

func add_weapon(kind: int, slot := -1) -> void:
	if weapons.has(kind):
		return
	if slot < 0:
		slot = weapons.find(NO_WEAPON)
	if slot < 0 or weapons[slot] != NO_WEAPON:
		return
	weapons[slot] = kind
	socket_tier[slot] = 1
	refresh_build()

func open_draft() -> void:
	phase = T.Phase.DRAFT
	target_socket = weapons.find(NO_WEAPON)
	draft_rerolled = false
	draft_hand = roll_hand()

func roll_hand() -> Array[int]:
	var pool: Array[int] = []
	for kind in T.Weapon.size():
		var owned := weapons.find(kind)
		if owned < 0 or socket_tier[owned] < 2:
			pool.append(kind)
	var hand: Array[int] = []
	for card in T.CARD_COUNT:
		var index := rng.randi_range(0, pool.size() - 1)
		hand.append(pool[index])
		pool.remove_at(index)
	return hand

func can_reforge() -> bool:
	return phase == T.Phase.DRAFT and not draft_rerolled and rpm > T.REFORGE_FLOOR

func reforge() -> void:
	if not can_reforge():
		return
	var old := draft_hand.duplicate()
	old.sort()
	for attempt in T.REFORGE_ATTEMPTS:
		draft_hand = roll_hand()
		var next := draft_hand.duplicate()
		next.sort()
		if next != old:
			break
	# Guarantee a changed offer set even if every random draw repeated it.
	var sorted := draft_hand.duplicate()
	sorted.sort()
	if sorted == old:
		for kind in T.Weapon.size():
			var owned := weapons.find(kind)
			if not draft_hand.has(kind) and (owned < 0 or socket_tier[owned] < 2):
				draft_hand[0] = kind
				break
	draft_rerolled = true
	change_rpm(-T.REFORGE_COST)

func select_socket(slot: int) -> void:
	if phase == T.Phase.DRAFT and slot >= 0 and slot < weapons.size() and weapons[slot] == NO_WEAPON:
		target_socket = slot

func pick(kind: int) -> void:
	if phase != T.Phase.DRAFT or not draft_hand.has(kind):
		return
	var previous := alloy_strength.duplicate()
	var slot := weapons.find(kind)
	if slot >= 0:
		socket_tier[slot] = 2
		socket_cd[slot] = 0.0
		for enemy in enemies:
			enemy.blade_cd[slot] = 0.0
		refresh_build()
		fusion.emit(position + socket_direction(slot) * T.PLAYER_RADIUS)
	else:
		add_weapon(kind, target_socket)
	change_rpm(T.DRAFT_RPM)
	contact_iframe = maxf(contact_iframe, T.DRAFT_GRACE)
	recent_time = -INF
	recent_enemy = null
	if ticks == (wave + 1) * T.WAVE_TIME * T.HZ:
		wave += 1
		schedule_wave()
	phase = T.Phase.PLAY
	for alloy in alloy_strength.size():
		if alloy_strength[alloy] > previous[alloy]:
			alloy_forged.emit(alloy)

static func local_direction(slot: int) -> Vector2:
	return Vector2.from_angle(slot * T.SOCKET_STEP)

static func pair_alloy(first: int, second: int) -> int:
	if first == NO_WEAPON or second == NO_WEAPON:
		return -1
	for alloy in T.ALLOYS.size():
		if first in T.ALLOYS[alloy] and second in T.ALLOYS[alloy] and first != second:
			return alloy
	return -1

static func partner(kind: int) -> int:
	for pair in T.ALLOYS:
		if kind in pair:
			return pair[1] if pair[0] == kind else pair[0]
	return NO_WEAPON

func refresh_build() -> void:
	imbalance = Vector2.ZERO
	alloy_strength.fill(0.0)
	var filled := 0
	for slot in weapons.size():
		var kind := weapons[slot]
		if kind != NO_WEAPON:
			filled += 1
			imbalance += local_direction(slot) * socket_mass(kind, socket_tier[slot])
		var next := (slot + 1) % weapons.size()
		var alloy := pair_alloy(kind, weapons[next])
		alloy_edges[slot] = alloy
		if alloy >= 0:
			alloy_strength[alloy] = T.MASTERWORK if socket_tier[slot] == 2 and socket_tier[next] == 2 else 1.0
	eccentricity = clampf((imbalance.length() - T.IMBALANCE_BASE) / T.IMBALANCE_SPAN, 0.0, 1.0)
	balanced_gyro = filled >= 2 and imbalance.length() <= T.GYRO_LIMIT + 1e-6

static func socket_mass(kind: int, tier: int) -> float:
	return float(T.WEAPON_MASS[kind]) * (T.WEAPON_TIER2_MASS if tier == 2 else 1.0)

func preview_imbalance(kind: int, slot: int) -> Vector2:
	var owned := weapons.find(kind)
	if owned >= 0:
		return imbalance + local_direction(owned) * (socket_mass(kind, 2) - socket_mass(kind, 1))
	return imbalance + local_direction(slot) * socket_mass(kind, 1)

func preview_alloy(kind: int, slot: int) -> int:
	for neighbor in [posmod(slot - 1, weapons.size()), (slot + 1) % weapons.size()]:
		var alloy := pair_alloy(kind, weapons[neighbor])
		if alloy >= 0:
			return alloy
	return -1

func heavy_direction() -> Vector2:
	return imbalance.rotated(angle).normalized()

func drain_multiplier() -> float:
	return T.GYRO_DRAIN if balanced_gyro else 1.0 + T.WOBBLE_DRAIN * eccentricity

func weapon_reward_multiplier() -> float:
	return 1.0 if weapon_reward_time > 0.0 else T.PASSIVE_WEAPON_REWARD_MULT

func weapon_base() -> float:
	return (T.WEAPON_BASE + T.WEAPON_RPM * rpm) * (1.0 + T.WOBBLE_DAMAGE * eccentricity)

func damage_mult(slot: int) -> float:
	return T.WEAPON_TIER2_DMG if socket_tier[slot] == 2 else 1.0

func range_mult(slot: int) -> float:
	return T.WEAPON_TIER2_RANGE if socket_tier[slot] == 2 else 1.0

func cooldown_mult(slot: int) -> float:
	return T.WEAPON_TIER2_CD if socket_tier[slot] == 2 else 1.0

func weapon_damage(kind: int) -> float:
	var scale := float(T.WEAPON_MULT[kind])
	if kind == T.Weapon.ANCHOR:
		scale += T.ANCHOR_SPEED_DAMAGE * clampf(velocity.length() / T.ANCHOR_SPEED, 0.0, 1.0)
	var slot := weapons.find(kind)
	return weapon_base() * scale * (damage_mult(slot) if slot >= 0 else 1.0)

func check_weapons(dt: float) -> void:
	for slot in weapons.size():
		var kind := weapons[slot]
		if kind == NO_WEAPON:
			continue
		var direction := socket_direction(slot)
		var offset := float(T.WEAPON_OFFSET[kind])
		if kind == T.Weapon.ANCHOR and socket_tier[slot] == 2:
			offset = T.ANCHOR_OFFSET_II
		if kind == T.Weapon.HOOK and alloy_strength[T.Alloy.KEELHAUL] > 0.0:
			offset += T.KEELHAUL_REACH
		var tip := position + direction * offset
		if T.BLADE_RADIUS[kind] > 0.0:
			check_contact_weapon(slot, tip)
			continue
		socket_cd[slot] = countdown(socket_cd[slot], dt)
		if socket_cd[slot] == 0.0:
			fire(slot, tip, direction)

func check_contact_weapon(slot: int, tip: Vector2) -> void:
	var kind := weapons[slot]
	var tier := socket_tier[slot] - 1
	var radius := float(T.BLADE_RADIUS[kind]) * range_mult(slot)
	var keelhaul := alloy_strength[T.Alloy.KEELHAUL]
	for enemy in enemies.duplicate():
		if not enemies.has(enemy) or enemy.blade_cd[slot] > 0.0 or not overlaps(enemy, tip, radius):
			continue
		enemy.blade_cd[slot] = float(T.BLADE_COOLDOWN[kind]) * cooldown_mult(slot)
		var kick := float(T.BLADE_KICK[kind])
		if tier == 1:
			match kind:
				T.Weapon.CLEAVER: kick = T.CLEAVER_KICK_II
				T.Weapon.ANCHOR: kick = T.ANCHOR_KICK_II
				T.Weapon.HOOK: kick = T.HOOK_KICK_II
		if kind == T.Weapon.HOOK:
			if tier == 1:
				enemy.apply_slow(T.HOOK_SLOW_II)
			if keelhaul > 0.0:
				enemy.hooked = T.KEELHAUL_TIME
		else:
			kick *= 1.0 + T.WOBBLE_KICK * eccentricity
		enemy.velocity = normal_between(position, enemy.position) * kick
		var execute: bool = kind == T.Weapon.ANCHOR and keelhaul > 0.0 and enemy.hooked > 0.0
		var damage: float = weapon_damage(kind) * (T.KEELHAUL_DAMAGE * keelhaul if execute else 1.0)
		var died := hurt(enemy, damage, kind, execute)
		match kind:
			T.Weapon.CENSER:
				if not died:
					corrode(enemy, tier, damage_mult(slot))
			T.Weapon.CLEAVER:
				if alloy_strength[T.Alloy.VOLCANIC] > 0.0:
					var mortar := weapons.find(T.Weapon.MORTAR)
					socket_cd[mortar] = countdown(socket_cd[mortar], T.VOLCANIC_CUT)
			T.Weapon.BUCKLER:
				change_rpm(float(T.BUCKLER_RPM[tier]) * weapon_reward_multiplier())
				parry_cd = countdown(parry_cd, T.BUCKLER_PARRY_CUT[tier])
				solar_shockwave()

func fire(slot: int, tip: Vector2, direction: Vector2) -> void:
	var kind := weapons[slot]
	var period := 0.0
	match kind:
		T.Weapon.TESLA:
			if zap(slot, tip):
				period = scaled_period(Vector3(T.TESLA_PERIOD_MIN, T.TESLA_PERIOD_MAX, T.TESLA_RPM_DIVISOR))
		T.Weapon.FROST:
			var radius := T.FROST_RADIUS * range_mult(slot)
			var damage := weapon_damage(kind)
			for enemy in enemies.duplicate():
				if enemies.has(enemy) and overlaps(enemy, tip, radius):
					cryo_hit(enemy, slot, damage)
					period = scaled_period(T.FROST_PERIOD)
			if period > 0.0:
				nova.emit(tip, radius, T.ALLOY_COLORS[T.Alloy.SUPER])
		T.Weapon.INFERNO:
			inferno(slot, direction)
			period = T.INFERNO_PERIOD
		T.Weapon.CHAKRAM:
			var aim := (direction * T.CHAKRAM_DIRECTION.x + direction.rotated(PI / 2.0) * T.CHAKRAM_DIRECTION.y).normalized()
			shoot(slot, tip, aim)
			period = scaled_period(T.CHAKRAM_PERIOD)
			if alloy_strength[T.Alloy.CYCLONE] > 0.0:
				period *= T.CYCLONE_PERIOD
		T.Weapon.MORTAR:
			if alloy_strength[T.Alloy.VOLCANIC] > 0.0:
				shoot(slot, tip, direction.rotated(-T.VOLCANIC_ANGLE))
				shoot(slot, tip, direction.rotated(T.VOLCANIC_ANGLE))
			else:
				shoot(slot, tip, direction)
			period = scaled_period(T.MORTAR_PERIOD)
	socket_cd[slot] = period * cooldown_mult(slot)

func scaled_period(values: Vector3) -> float:
	return clampf(values.y - rpm / values.z, values.x, values.y)

func zap(slot: int, tip: Vector2) -> bool:
	var superconductor := alloy_strength[T.Alloy.SUPER]
	var radius := (T.SUPER_RANGE if superconductor > 0.0 else T.TESLA_RANGE) * range_mult(slot)
	var targets: Array[Enemy] = []
	for enemy in enemies:
		if not enemy.spawning() and tip.distance_squared_to(enemy.position) <= radius * radius:
			targets.append(enemy)
	if targets.is_empty():
		return false
	targets.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return tip.distance_squared_to(a.position) < tip.distance_squared_to(b.position))
	var damage := weapon_damage(T.Weapon.TESLA)
	var limit := socket_tier[slot]
	if superconductor > 0.0:
		damage *= T.SUPER_DAMAGE * superconductor
		limit = T.SUPER_TARGETS
	var hits := 0
	for enemy in targets:
		if not enemies.has(enemy) or (superconductor > 0.0 and hits > 0 and enemy.slow <= 0.0):
			continue
		lightning.emit(tip, enemy.position)
		cryo_hit(enemy, slot, damage)
		hits += 1
		if hits == limit:
			break
	return true

func cryo_hit(enemy: Enemy, slot: int, damage: float) -> void:
	var superconductor := alloy_strength[T.Alloy.SUPER]
	var tier := socket_tier[slot] - 1
	if superconductor > 0.0 and enemy.slow > 0.0:
		damage += T.SUPER_SHATTER * superconductor * weapon_base()
		enemy.apply_slow(T.FROST_SLOW[0], T.FROST_SPEED[0], true)
	elif weapons[slot] == T.Weapon.FROST:
		enemy.apply_slow(T.FROST_SLOW[tier], T.FROST_SPEED[tier])
	else:
		enemy.apply_slow(T.TESLA_SLOW_II if tier == 1 else T.TESLA_SLOW_TIME)
	hurt(enemy, damage, weapons[slot])

func inferno(slot: int, direction: Vector2) -> void:
	flame.emit(position + direction * T.PLAYER_RADIUS, direction, T.ALLOY_COLORS[T.Alloy.CYCLONE])
	var radius := T.INFERNO_RADIUS * range_mult(slot)
	var damage := weapon_damage(T.Weapon.INFERNO)
	for enemy in enemies.duplicate():
		if not enemies.has(enemy):
			continue
		for offset in T.INFERNO_OFFSETS[socket_tier[slot] - 1]:
			if overlaps(enemy, position + direction * float(offset), radius):
				var burn_bonus := T.CYCLONE_FLAME * alloy_strength[T.Alloy.CYCLONE] if enemy.burn > 0.0 else 0.0
				enemy.velocity += direction * T.INFERNO_PUSH
				hurt(enemy, damage * (1.0 + burn_bonus), T.Weapon.INFERNO)
				break

func shoot(slot: int, point: Vector2, direction: Vector2) -> void:
	var shot := Projectile.new()
	shot.kind = weapons[slot]
	shot.position = point
	shot.damage = weapon_damage(shot.kind)
	shot.tier = socket_tier[slot]
	if shot.kind == T.Weapon.CHAKRAM:
		var cyclone := alloy_strength[T.Alloy.CYCLONE]
		shot.velocity = direction * T.CHAKRAM_SPEED
		shot.radius = T.CHAKRAM_RADIUS * range_mult(slot)
		shot.ttl = T.CHAKRAM_TTL
		shot.bounces = shot.tier
		shot.pierce = T.CHAKRAM_PIERCE[shot.tier - 1]
		if cyclone > 0.0:
			shot.bounces += 1
			shot.damage *= T.CYCLONE_DAMAGE * cyclone
			shot.burn_dps = T.CYCLONE_BURN * cyclone * weapon_base() * damage_mult(slot)
	else:
		shot.velocity = direction * T.MORTAR_SPEED
		shot.radius = T.MORTAR_RADIUS * range_mult(slot)
		shot.ttl = T.MORTAR_TTL
		var volcanic := alloy_strength[T.Alloy.VOLCANIC]
		if volcanic > 0.0:
			shot.damage *= 1.0 + T.VOLCANIC_DAMAGE * (volcanic - 1.0)
	projectiles.append(shot)

func move_projectiles(dt: float) -> void:
	for index in range(projectiles.size() - 1, -1, -1):
		if step_projectile(projectiles[index], dt):
			projectiles.remove_at(index)

func step_projectile(shot: Projectile, dt: float) -> bool:
	shot.ttl = countdown(shot.ttl, dt)
	shot.angle = fposmod(shot.angle + T.SPIN_MAX * dt, TAU)
	var point := shot.position + shot.velocity * dt
	var wall := bounce(point, shot.velocity, shot.radius, T.CHAKRAM_RESTITUTION)
	var wall_hit: bool = point != wall[0]
	shot.position = wall[0]
	if shot.kind == T.Weapon.MORTAR:
		if wall_hit:
			detonate(shot)
			return true
		for enemy in enemies:
			if overlaps(enemy, shot.position, shot.radius):
				detonate(shot)
				return true
		return shot.ttl == 0.0
	if wall_hit:
		if shot.bounces == 0:
			return true
		shot.bounces -= 1
		shot.velocity = wall[1]
	for enemy in enemies.duplicate():
		if not shot.hit.has(enemy) and enemies.has(enemy) and overlaps(enemy, shot.position, shot.radius):
			shot.hit[enemy] = true
			if shot.burn_dps > 0.0:
				enemy.burn = T.CYCLONE_TIME
				enemy.burn_dps = shot.burn_dps
			hurt(enemy, shot.damage, shot.kind)
			shot.pierce -= 1
			if shot.pierce == 0:
				return true
	return shot.ttl == 0.0

func detonate(shot: Projectile) -> void:
	var radius := float(T.MORTAR_BLAST[shot.tier - 1])
	nova.emit(shot.position, radius, T.ALLOY_COLORS[T.Alloy.VOLCANIC])
	blast(shot.position, radius, shot.damage, shot.kind, T.MORTAR_KICK)

static func overlaps(enemy: Enemy, point: Vector2, radius: float) -> bool:
	var reach := radius + enemy.radius
	return not enemy.spawning() and point.distance_squared_to(enemy.position) < reach * reach

func blast(point: Vector2, radius: float, damage: float, kind: int, kick := 0.0) -> void:
	for enemy in enemies.duplicate():
		if enemies.has(enemy) and overlaps(enemy, point, radius):
			if kick > 0.0:
				enemy.velocity = normal_between(point, enemy.position) * kick
			hurt(enemy, damage, kind)

func solar_shockwave(from_parry := false) -> void:
	var solar := alloy_strength[T.Alloy.SOLAR]
	if solar <= 0.0:
		return
	launch_cd = 0.0
	nova.emit(position, T.SOLAR_RADIUS, T.ALLOY_COLORS[T.Alloy.SOLAR])
	blast(position, T.SOLAR_RADIUS, T.SOLAR_DAMAGE * solar * weapon_base(),
		NO_WEAPON if from_parry else T.Weapon.BUCKLER, T.SOLAR_KICK)

func corrode(enemy: Enemy, tier: int, multiplier: float) -> void:
	var dps := weapon_base() * float(T.CORROSION_DAMAGE[tier]) * multiplier
	if enemy.corrosion <= 0.0 or dps >= enemy.corrosion_dps:
		enemy.corrosion_dps = dps
		enemy.vulnerability = T.CORROSION_VULNERABILITY[tier]
	enemy.corrosion = T.CORROSION_TIME

func reaper_burst(point: Vector2) -> void:
	var reaper := alloy_strength[T.Alloy.REAPER]
	if reaper <= 0.0:
		return
	var damage: float = T.REAPER_DAMAGE * reaper * weapon_base()
	change_rpm(T.REAPER_RPM * reaper * weapon_reward_multiplier())
	nova.emit(point, T.REAPER_RADIUS, T.ALLOY_COLORS[T.Alloy.REAPER])
	for enemy in enemies.duplicate():
		if overlaps(enemy, point, T.REAPER_RADIUS):
			reaper_used.append(enemy)
			if not hurt(enemy, damage, T.Weapon.CENSER, false, false, true):
				corrode(enemy, 0, 1.0)

func tick_statuses(dt: float) -> void:
	for enemy in enemies.duplicate():
		if not enemies.has(enemy):
			continue
		enemy.hooked = countdown(enemy.hooked, dt)
		enemy.status_popup_cd = countdown(enemy.status_popup_cd, dt)
		var damage: float = enemy.corrosion_dps * minf(dt, enemy.corrosion) + enemy.burn_dps * minf(dt, enemy.burn)
		if damage > 0.0:
			hurt(enemy, damage, T.Weapon.CENSER, false, true)
		enemy.corrosion = countdown(enemy.corrosion, dt)
		enemy.burn = countdown(enemy.burn, dt)
