extends RefCounted

const T := preload("res://scripts/tuning.gd")
const Enemy := preload("res://scripts/enemy.gd")
const NO_WEAPON := -1

signal impact(point: Vector2)
signal damage_popup(point: Vector2, amount: float, overdrive: bool)
signal shattered(kind: int, point: Vector2)
signal lightning(from: Vector2, to: Vector2)
signal parry_feedback(result: StringName, point: Vector2)

var rng := RandomNumberGenerator.new()
var enemies: Array[Enemy] = []
var weapons: Array[int] = []
var zap_cd: Array[float] = []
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
	add_weapon(rng.randi_range(T.Weapon.SCYTHE, T.Weapon.TESLA))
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
	velocity = direction * launch_speed(rpm, strength)
	launch_cd = T.LAUNCH_COOLDOWN
	weapon_reward_time = T.ACTIVE_WEAPON_REWARD_WINDOW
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
	change_rpm(refund + T.PARRY_GAIN)
	velocity = -normal * maxf(velocity.length() * T.PARRY_RECOIL, T.PARRY_MIN_RECOIL)
	if enemies.has(enemy):
		enemy.velocity = normal * T.PARRY_KICK
		hurt(enemy, roundf(T.PARRY_BASE + T.PARRY_RPM * rpm))
	parry_feedback.emit(&"success", position)

func frame(delta: float) -> void:
	if phase != T.Phase.PLAY:
		return
	if hitstop > 0.0:
		hitstop = countdown(hitstop, delta)
		return
	ticks += 1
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
		change_rpm(-drain_rate(wave, rpm) * delta)
	if phase != T.Phase.PLAY:
		return
	if ticks == (wave + 1) * T.WAVE_TIME * T.HZ:
		if wave + 1 < T.WAVE_COUNT:
			phase = T.Phase.DRAFT
		else:
			won = true
			phase = T.Phase.END
			for enemy in enemies:
				shattered.emit(enemy.kind, enemy.position)
			enemies.clear()
		return
	process_spawns()

static func countdown(time: float, dt: float) -> float:
	return time - dt if time - dt > 1e-9 else 0.0

func step(dt: float) -> void:
	var ratio := rpm / T.MAX_RPM
	position += velocity * dt
	velocity *= exp(-lerpf(T.FRICTION_LOW, T.FRICTION_HIGH, ratio) * dt)
	for enemy in enemies:
		enemy.move_toward_player(position, dt)
	angle = fposmod(angle + lerpf(T.SPIN_MIN, T.SPIN_MAX, ratio) * dt, TAU)
	check_weapons(dt)
	for enemy in enemies.duplicate():
		if not enemy.spawning():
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

func check_weapons(dt: float) -> void:
	for slot in weapons.size():
		var kind := weapons[slot]
		var direction := socket_direction(slot)
		var tip := position + direction * float(T.WEAPON_OFFSET[kind])
		if kind == T.Weapon.TESLA:
			zap_cd[slot] = countdown(zap_cd[slot], dt)
			if zap_cd[slot] == 0.0:
				zap(slot, tip)
			continue
		for enemy in enemies.duplicate():
			if enemy.spawning() or enemy.blade_cd[slot] > 0.0:
				continue
			if tip.distance_to(enemy.position) >= float(T.BLADE_RADIUS[kind]) + enemy.radius:
				continue
			enemy.blade_cd[slot] = T.BLADE_COOLDOWN[kind]
			enemy.velocity = normal_between(position, enemy.position) * float(T.BLADE_KICK[kind])
			hurt(enemy, weapon_damage(kind), kind)

func weapon_damage(kind: int) -> float:
	return (T.WEAPON_BASE + T.WEAPON_RPM * rpm) * float(T.WEAPON_MULT[kind])

func zap(slot: int, tip: Vector2) -> void:
	var nearest: Enemy
	var best := T.TESLA_RANGE * T.TESLA_RANGE
	for enemy in enemies:
		if enemy.spawning():
			continue
		var distance := tip.distance_squared_to(enemy.position)
		if distance <= best and (nearest == null or distance < best):
			nearest = enemy
			best = distance
	if nearest != null:
		zap_cd[slot] = clampf(T.TESLA_PERIOD_MAX - rpm / T.TESLA_RPM_DIVISOR,
			T.TESLA_PERIOD_MIN, T.TESLA_PERIOD_MAX)
		nearest.apply_slow()
		lightning.emit(tip, nearest.position)
		hurt(nearest, weapon_damage(T.Weapon.TESLA), T.Weapon.TESLA)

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

func hurt(enemy: Enemy, damage: float, weapon := NO_WEAPON) -> bool:
	enemy.hp -= damage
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
		reward += T.SCYTHE_BONUS
	if weapon != NO_WEAPON and weapon_reward_time == 0.0:
		reward *= T.PASSIVE_WEAPON_REWARD_MULT
	change_rpm(reward)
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

func add_weapon(kind: int) -> void:
	weapons.append(kind)
	zap_cd.append(0.0)

func pick(kind: int) -> void:
	if phase != T.Phase.DRAFT or kind < T.Weapon.SCYTHE or kind > T.Weapon.TESLA:
		return
	add_weapon(kind)
	change_rpm(T.DRAFT_RPM)
	contact_iframe = maxf(contact_iframe, T.DRAFT_GRACE)
	recent_time = -INF
	recent_enemy = null
	wave += 1
	schedule_wave()
	phase = T.Phase.PLAY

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
	enemies.append(Enemy.new(kind, T.CENTER + Vector2.from_angle(heading) * ring))
