extends RefCounted

const T := preload("res://scripts/tuning.gd")
const Enemy := preload("res://scripts/enemy.gd")
const Projectile := preload("res://scripts/projectile.gd")
const NO_WEAPON := -1

signal hazard_spin_loss(point: Vector2)
signal boss_popup(message: String, point: Vector2)

signal impact(point: Vector2)
signal damage_popup(point: Vector2, amount: float, overdrive: bool)
signal shattered(kind: int, point: Vector2)
signal lightning(from: Vector2, to: Vector2)
signal parry_feedback(result: StringName, point: Vector2)

signal fusion(point: Vector2)
signal alloy_forged(alloy: int)
signal nova(point: Vector2, radius: float, tint: Color)
signal flame(point: Vector2, direction: Vector2, tint: Color)
signal launched(point: Vector2, direction: Vector2, strength: float)
signal launch_refunded(point: Vector2)
signal kill_gain(point: Vector2, credited: float)
signal player_hit(point: Vector2, loss: float)
signal enemy_damaged(enemy: Enemy, point: Vector2, amount: float, overdrive: bool, status_tick: bool)
signal parry_landed(point: Vector2, gain: int, boss: bool)
signal ricochet(point: Vector2)
signal heavy_blast()
signal tutorial_completed()

var rng := RandomNumberGenerator.new()
var spawn_rng := RandomNumberGenerator.new()
var run_seed: int
var core := T.Core.BRASS
var qa_run := false
var qa_god := false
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
var stage_ticks := 0
var boss_ticks := 0
var boss_active := false
var bosses_slain := 0
var post_boss_draft := false
var tether_down := 0.0
var recent_tether := false
var recent_ring := false
var boss_grace_pending := false
var escort_tick := 0
var hazards: Array[Dictionary] = []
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
var launches := 0
var unparried_hits := 0
var saw_spawned := false
var opening_assist := false
var guide_pending := false
var opening_idle_nudge := false
var opening_pot: Enemy

var tutorial_mode := false
var tutorial_step := 0
var tutorial_cue := false
var tutorial_clash_at := -INF
var tutorial_pause := 0.0
var tutorial_ready_timer := 0.0
var tutorial_finished := false
var tutorial_skull_kills := 0
var tutorial_summoned_at := -INF
var tutorial_boss_parried := false
var tutorial_target: Enemy
var tutorial_charge_state := TutorialCharge.WAITING

enum TutorialCharge { WAITING, WARNING, LUNGE, RETRY, LANDED }

func start_tutorial() -> void:
	tutorial_mode = true
	tutorial_step = 1
	tutorial_cue = false
	tutorial_clash_at = -INF
	tutorial_pause = 0.0
	tutorial_ready_timer = 0.0
	tutorial_finished = false
	tutorial_skull_kills = 0
	tutorial_summoned_at = -INF
	tutorial_boss_parried = false
	tutorial_target = null
	tutorial_charge_state = TutorialCharge.WAITING
	weapon_reward_time = 0.0
	angle = 0.0
	phase = T.Phase.PLAY
	wave = 0
	boss_active = false
	post_boss_draft = false
	won = false
	qa_god = false
	sim_time = 0.0
	ticks = 0
	stage_ticks = 0
	boss_ticks = 0
	kills = 0
	parries = 0
	bosses_slain = 0
	launches = 0
	unparried_hits = 0
	hitstop = 0.0
	set_core(T.Core.BRASS)
	clear_arena()
	hazards.clear()
	weapons.fill(NO_WEAPON)
	socket_tier.fill(0)
	socket_cd.fill(0.0)
	refresh_build()
	reset_tutorial_pose(T.CENTER)
	rpm = T.START_RPM
	peak = rpm
	opening_assist = false
	guide_pending = false
	opening_idle_nudge = false
	tutorial_spawn(T.Enemy.POT, Vector2(360, 380), T.TUTORIAL_POT_HP).age = T.SPAWN_GRACE

func tutorial_spawn(kind: int, point: Vector2, hp: float) -> Enemy:
	var enemy := Enemy.new(kind, point)
	enemy.hp = hp
	enemies.append(enemy)
	return enemy

func tutorial_launch_locked() -> bool:
	return tutorial_mode and (tutorial_step == 3 or tutorial_ready_timer > 0.0 or tutorial_finished
		or (tutorial_step == 5 and not tutorial_boss_parried
			and tutorial_charge_state in [TutorialCharge.WARNING, TutorialCharge.LUNGE]))

func advance_tutorial(next: int) -> void:
	tutorial_step = next
	match next:
		2:
			launch_cd = 0.0
			tutorial_spawn(T.Enemy.POT, Vector2(220, 430), T.TUTORIAL_POT_HP).age = T.SPAWN_GRACE
			tutorial_spawn(T.Enemy.POT, Vector2(500, 430), T.TUTORIAL_POT_HP).age = T.SPAWN_GRACE
		3:
			setup_tutorial_saw()
		4:
			clear_arena()
			phase = T.Phase.DRAFT
			target_socket = 0
			draft_hand.assign([T.Weapon.SCYTHE, T.Weapon.CLEAVER, T.Weapon.TESLA])
		5:
			reset_tutorial_pose(Vector2(360, 680))
			contact_iframe = 0.50
			boss_active = true
			tutorial_target = tutorial_spawn(T.Enemy.REGENT, Vector2(360, 420), T.TUTORIAL_REGENT_HP)
			tutorial_target.saw_clock = 2.60
			tutorial_charge_state = TutorialCharge.WAITING

func reset_tutorial_pose(point: Vector2) -> void:
	position = point
	velocity = Vector2.ZERO
	launch_cd = 0.0
	parry_cd = 0.0
	parry_active = 0.0
	contact_iframe = 0.0
	recent_enemy = null
	recent_time = -INF

func setup_tutorial_saw() -> void:
	clear_arena()
	reset_tutorial_pose(Vector2(360, 660))
	tutorial_target = tutorial_spawn(T.Enemy.SAW, Vector2(360, 390), 220.0)
	tutorial_target.saw_clock = 0.85
	tutorial_charge_state = TutorialCharge.WAITING

func move_tutorial_target(enemy: Enemy, dt: float, traction: float) -> void:
	if enemy.kind == T.Enemy.POT:
		enemy.age += dt
		enemy.body_cd = countdown(enemy.body_cd, dt)
		return
	if enemy != tutorial_target or tutorial_charge_state == TutorialCharge.LANDED:
		enemy.move_toward_player(position, dt, traction, position)
		return
	var saw := enemy.kind == T.Enemy.SAW
	var warning := enemy.charge_warning()
	if not saw and tutorial_charge_state == TutorialCharge.WAITING and parry_cd == 0.0:
		if tutorial_summoned_at > -INF and (tutorial_skull_kills > 0 or sim_time >= tutorial_summoned_at + 2.40):
			enemy.saw_clock = warning
	if parry_cd > 0.0 and tutorial_charge_state != TutorialCharge.LUNGE:
		enemy.saw_clock = maxf(enemy.saw_clock, warning + 0.02 + dt)
		if tutorial_charge_state == TutorialCharge.WARNING:
			tutorial_charge_state = TutorialCharge.WAITING if saw else TutorialCharge.RETRY
	if tutorial_cue and tutorial_clash_at == -INF:
		# Preserve the demo's closing time as the player coasts and the lunge slows.
		# Contact and the parry window still use the regular circle collision.
		var closing_speed := 370.0 if saw else 405.0
		enemy.velocity = velocity + enemy.position.direction_to(position) * closing_speed
	var clock := enemy.saw_clock
	enemy.move_toward_player(position, dt, traction, position)
	if not saw and tutorial_charge_state == TutorialCharge.WAITING and clock > warning:
		enemy.saw_clock = clock
	if enemy.telegraphing():
		tutorial_charge_state = TutorialCharge.WARNING
	if enemy.saw_clock > clock:
		tutorial_charge_state = TutorialCharge.LUNGE
		if not saw:
			enemy.saw_clock = 2.40
			enemy.velocity = enemy.position.direction_to(position) * 600.0
	var cue_distance := T.TUTORIAL_SAW_DISTANCE if saw else T.TUTORIAL_REGENT_DISTANCE
	var distance := enemy.position.distance_to(position)
	if tutorial_charge_state in [TutorialCharge.WAITING, TutorialCharge.WARNING, TutorialCharge.RETRY]:
		# Leave room for the charge even when the player approaches during the windup.
		if distance <= cue_distance + 10.0:
			var charge_start := position + normal_between(position, enemy.position) * (cue_distance + 10.0)
			if charge_start.distance_to(T.CENTER) > T.BOWL_RADIUS - enemy.radius:
				charge_start = position + normal_between(position, T.CENTER) * (cue_distance + 10.0)
			enemy.position = charge_start
			enemy.velocity = Vector2.ZERO
	elif tutorial_charge_state == TutorialCharge.LUNGE:
		if tutorial_cue and sim_time - tutorial_clash_at > T.PARRY_GRACE and tutorial_clash_at > -INF:
			tutorial_cue = false
			tutorial_charge_state = TutorialCharge.RETRY
		elif not tutorial_cue:
			var closing := enemy.velocity.dot(enemy.position.direction_to(position))
			if closing >= 320.0 and distance <= cue_distance:
				tutorial_clash_at = -INF
				tutorial_cue = true
			elif closing < 320.0:
				tutorial_charge_state = TutorialCharge.RETRY

func finish_tutorial_frame(delta: float, was_cued: bool) -> void:
	if tutorial_step == 3 and tutorial_charge_state == TutorialCharge.RETRY:
		setup_tutorial_saw()
	if hitstop > 0.0:
		return
	if tutorial_ready_timer == 0.0 and not tutorial_cue and not was_cued:
		change_rpm(-T.TUTORIAL_DRAIN * delta)
	if tutorial_step <= 2 and enemies.is_empty() and tutorial_pause == 0.0:
		tutorial_pause = T.TUTORIAL_STEP_PAUSE
		return
	if tutorial_pause > 0.0:
		tutorial_pause = countdown(tutorial_pause, delta)
		if tutorial_pause == 0.0:
			advance_tutorial(tutorial_step + 1)

func configure_opening(completed_hints: bool, hints_override: int) -> void:
	opening_assist = wave == 0 and not boss_active and (
		hints_override == 1 or (hints_override == -1 and not completed_hints))
	guide_pending = opening_assist
	opening_idle_nudge = completed_hints and hints_override == -1
	opening_pot = enemies[0] if guide_pending and not enemies.is_empty() else null

func active_opening_assist() -> bool:
	return opening_assist and wave == 0 and not boss_active

func target_enemy(current: Enemy) -> Enemy:
	if phase != T.Phase.PLAY:
		return null
	if tutorial_mode and boss_active and tutorial_skull_kills == 0:
		for enemy in enemies:
			if enemy.kind == T.Enemy.SKULL:
				return enemy
	if guide_pending:
		if enemies.has(opening_pot):
			return opening_pot
	var nearest: Enemy
	var nearest_distance := INF
	var current_distance := INF
	for enemy in enemies:
		if (not enemy.is_boss() if boss_active else enemy.spawning()):
			continue
		var distance := position.distance_to(enemy.position)
		if distance < nearest_distance:
			nearest = enemy
			nearest_distance = distance
		if enemy == current:
			current_distance = distance
	if not tutorial_mode and nearest != null and current_distance < nearest_distance + T.TARGET_SWITCH_DISTANCE:
		return current
	return nearest

func _init(seed_value: int, core_id := T.Core.BRASS) -> void:
	run_seed = seed_value
	set_core(core_id)
	rng.seed = run_seed
	spawn_rng.seed = run_seed ^ 0x9e3779b9
	weapons.resize(T.SOCKETS.size())
	weapons.fill(NO_WEAPON)
	socket_cd.resize(T.SOCKETS.size())
	socket_tier.resize(T.SOCKETS.size())
	alloy_strength.resize(T.ALLOYS.size())
	alloy_edges.resize(T.SOCKETS.size())
	add_weapon(rng.randi_range(0, T.Weapon.size() - 1))
	start_bowl()

func start_bowl() -> void:
	stage_ticks = 0
	boss_ticks = 0
	tether_down = 0.0
	recent_ring = false
	recent_tether = false
	position = T.CENTER
	velocity = Vector2.ZERO
	hazards.clear()
	for entry in T.HAZARD_LAYOUT[wave]:
		hazards.append({"kind": entry[0], "position": T.CENTER + Vector2.from_angle(deg_to_rad(entry[1])) * entry[2],
			"offset": entry[3], "pulse": 0.0, "erupting": false, "pulling": false, "draining": false})
	schedule_wave()
	for index in T.INITIAL_POTS:
		var point := T.CENTER + Vector2.UP.rotated(TAU * index / T.INITIAL_POTS) * T.INITIAL_RING
		var pot := Enemy.new(T.Enemy.POT, point, wave)
		pot.age = T.SPAWN_GRACE
		enemies.append(pot)

static func launch_speed(spin: float, strength: float, core_id := T.Core.BRASS) -> float:
	return lerpf(T.LAUNCH_MIN, T.LAUNCH_MAX, strength) * (
		T.SPEED_BASE + T.SPEED_RPM * spin / T.MAX_RPM) * float(T.CORE_LAUNCH_SPEED[core_id])

static func body_damage(spin: float, speed: float, core_id := T.Core.BRASS) -> float:
	return roundf((T.BODY_BASE + T.BODY_RPM * spin) * clampf(
		speed / T.BODY_SPEED, T.BODY_MULT_MIN, T.BODY_MULT_MAX) * float(T.CORE_SLAM_DMG[core_id]))

static func drain_rate(wave_index: int, spin: float) -> float:
	return float(T.DRAIN[wave_index]) + (T.OVERDRIVE_DRAIN if spin > T.OVERDRIVE_RPM else 0.0)

func set_core(core_id: int) -> void:
	core = clampi(core_id, 0, T.CORE_SLUGS.size() - 1)

func max_launch_cd() -> float:
	return float(T.CORE_LAUNCH_CD[core])

func active_reward_window() -> float:
	return float(T.CORE_REWARD_WINDOW[core])

func parry_window() -> float:
	return float(T.CORE_PARRY_WINDOW[core])

func core_gain_mult() -> float:
	return float(T.CORE_RPM_GAIN[core])

func core_loss_mult() -> float:
	return float(T.CORE_RPM_LOSS[core])

func core_drain_mult() -> float:
	return float(T.CORE_DRAIN[core])

func active_alloy_count() -> int:
	return alloy_strength.size() - alloy_strength.count(0.0)

func apply_qa(options: Dictionary) -> void:
	qa_god = bool(options.get("god", false))
	var bowl := int(options.get("bowl", 0))
	var qa_core := int(options.get("core", -1))
	var qa_unlock := bool(options.get("unlock", false))
	if qa_core >= 0:
		set_core(qa_core)
	qa_run = qa_god or bowl > 0 or qa_core >= 0 or qa_unlock
	if bowl == 0:
		return
	wave = bowl - 1
	enemies.clear()
	start_bowl()
	if bool(options.get("boss", false)):
		stage_ticks = T.WAVE_TIME * T.HZ
		start_boss()

func change_rpm(amount: float, purchase := false) -> void:
	if qa_god and amount < 0.0 and not purchase:
		return
	rpm = clampf(rpm + amount, T.TUTORIAL_MIN_RPM if tutorial_mode else 0.0, T.MAX_RPM)
	peak = maxf(peak, rpm)
	if rpm <= 0.0 and not boss_grace_pending:
		guide_pending = false
		phase = T.Phase.TOPPLING

func launch(direction: Vector2, strength: float) -> bool:
	if phase != T.Phase.PLAY or launch_cd > 0.0 or tutorial_launch_locked():
		return false
	var dynamo := weapons.find(T.Weapon.DYNAMO)
	velocity = shot_velocity(direction, strength)
	launch_cd = max_launch_cd()
	weapon_reward_time = active_reward_window()
	launches += 1
	launched.emit(position, direction, strength)
	if dynamo >= 0:
		var point := position - direction * T.DYNAMO_OFFSET
		var radius := T.DYNAMO_RADIUS * range_mult(dynamo)
		flame.emit(position, -direction, T.ALLOY_COLORS[T.Alloy.SUPER])
		blast(point, radius, weapon_base() * T.DYNAMO_DAMAGE * damage_mult(dynamo), T.Weapon.DYNAMO)
	return true

func tap() -> void:
	if phase != T.Phase.PLAY:
		return
	if tutorial_ready_timer > 0.0 or tutorial_finished:
		if tutorial_ready_timer <= T.TUTORIAL_READY_TIME - T.TUTORIAL_STEP_PAUSE:
			tutorial_finished = true
		return
	if parry_cd > 0.0:
		parry_feedback.emit(&"cooldown", position)
		return
	if sim_time - recent_time <= T.PARRY_GRACE + 1e-9 and (not tutorial_cue or recent_enemy == tutorial_target):
		parry(recent_enemy, recent_normal, recent_loss, recent_tether, recent_ring)
		resolve_boss_clear()
	else:
		parry_active = parry_window()
		parry_cd = T.PARRY_COOLDOWN

func parry(enemy: Enemy, normal: Vector2, refund := 0.0, beam := false, ring_hit := false) -> void:
	recent_time = -INF
	recent_enemy = null
	boss_grace_pending = false
	parry_active = 0.0
	var boss := beam or (enemy != null and enemy.is_boss())
	if tutorial_mode and enemy == tutorial_target and enemy != null and tutorial_cue:
		tutorial_charge_state = TutorialCharge.LANDED
		tutorial_cue = false
		if tutorial_step == 3:
			tutorial_pause = T.TUTORIAL_PARRY_PAUSE
		elif boss:
			tutorial_boss_parried = true
	parry_cd = T.PARRY_SUCCESS_COOLDOWN
	hitstop = T.BOSS_HIT_STOP if boss else T.HIT_STOP
	if boss:
		weapon_reward_time = active_reward_window()
	parries += 1
	var dynamo := weapons.find(T.Weapon.DYNAMO)
	var bonus := float(T.DYNAMO_PARRY[socket_tier[dynamo] - 1]) if dynamo >= 0 else 0.0
	var real_regent := not tutorial_mode and enemy != null and enemy.kind == T.Enemy.REGENT
	var base_gain := T.BOSS_PARRY_GAIN if boss else T.PARRY_GAIN
	if real_regent:
		base_gain = T.REGENT_PARRY_GAIN
	var parry_gain := (base_gain + bonus) * core_gain_mult()
	change_rpm(refund + parry_gain)
	velocity = -normal * maxf(velocity.length() * T.PARRY_RECOIL, T.BOSS_MIN_RECOIL if boss else T.PARRY_MIN_RECOIL)
	var parry_damage_mult := T.BOSS_PARRY_DAMAGE_MULT if boss else 1.0
	if real_regent:
		parry_damage_mult = T.REGENT_PARRY_DAMAGE_MULT
	var damage := roundf((T.PARRY_BASE + T.PARRY_RPM * rpm) * parry_damage_mult * float(T.CORE_PARRY_DMG[core]))
	if beam:
		tether_down = T.TETHER_BREAK_TIME
		boss_popup.emit("TETHER SEVERED!", position)
		for idol in live_bosses():
			hurt(idol, damage)
	elif enemies.has(enemy):
		if ring_hit or enemy.ring_armed():
			enemy.saw_ring_down = T.RING_BREAK_TIME
			boss_popup.emit("RING BROKEN!", enemy.position)
		enemy.velocity = normal * T.PARRY_KICK * knockback(enemy)
		hurt(enemy, damage)
	solar_shockwave(true)
	parry_landed.emit(position, roundi(parry_gain), boss)
	parry_feedback.emit(&"success", position)

func frame(delta: float) -> void:
	if phase != T.Phase.PLAY:
		return
	if hitstop > 0.0:
		hitstop = countdown(hitstop, delta)
		return
	if tutorial_ready_timer > 0.0 or tutorial_finished:
		tutorial_ready_timer = countdown(tutorial_ready_timer, delta)
		tutorial_finished = tutorial_finished or tutorial_ready_timer == 0.0
		return
	var was_cued := tutorial_cue
	if was_cued:
		delta *= T.TUTORIAL_SLOWMO_SCALE
	ticks += 1
	if boss_active:
		boss_ticks += 1
	else:
		stage_ticks += 1
	reaper_used.clear()
	# Cooldowns and collision ordering share the same substep clock.
	var dt := delta / T.SUBSTEPS
	for index in T.SUBSTEPS:
		sim_time += dt
		if boss_grace_pending and sim_time - recent_time > T.PARRY_GRACE + 1e-9:
			boss_grace_pending = false
			change_rpm(0.0)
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
		resolve_boss_clear()
		if phase != T.Phase.PLAY:
			return
		if hitstop > 0.0:
			break
	if tutorial_mode:
		finish_tutorial_frame(delta, was_cued)
		return
	if hitstop <= 0.0:
		change_rpm(-live_drain_rate() * drain_multiplier() * core_drain_mult() * (
			T.BOSS_DRAIN_MULT if boss_active else 1.0) * delta)
	if phase != T.Phase.PLAY:
		return
	if boss_active:
		if wave > 0 and boss_ticks == escort_tick:
			escort_tick += T.ESCORT_TICKS
			if count_kind(T.Enemy.POT) < T.ESCORT_CAP:
				spawn(T.Enemy.POT)
	elif stage_ticks == T.WAVE_TIME * T.HZ:
		start_boss()
	else:
		process_spawns()
		if stage_ticks == T.MID_BOWL_TICK:
			open_draft()

static func countdown(time: float, dt: float) -> float:
	return time - dt if time - dt > 1e-9 else 0.0

func live_drain_rate() -> float:
	var rate := drain_rate(wave, rpm)
	return rate - T.DRAIN[0] + T.GUIDED_DRAIN if active_opening_assist() else rate

func shot_velocity(direction: Vector2, strength: float) -> Vector2:
	var dynamo := weapons.find(T.Weapon.DYNAMO)
	var boost := float(T.DYNAMO_LAUNCH[socket_tier[dynamo] - 1]) if dynamo >= 0 else 0.0
	return direction * launch_speed(rpm, strength, core) * (1.0 + boost)

func player_drag(dt: float, traction: float) -> float:
	return exp(-lerpf(T.FRICTION_LOW, T.FRICTION_HIGH, rpm / T.MAX_RPM) * traction * dt)

func forecast(direction: Vector2, strength: float) -> Dictionary:
	var point := position
	var motion := shot_velocity(direction, strength)
	var dt := 1.0 / (T.HZ * T.SUBSTEPS)
	var points := PackedVector2Array([point])
	var bounce_index := -1
	var spark_point := Vector2.ZERO
	var rebound_left := T.AIM_REBOUND
	var target: Enemy
	var pillars: Array[Dictionary] = []
	for hazard in hazards:
		if hazard.kind == T.Hazard.PILLAR:
			pillars.append(hazard)
	for iteration in roundi(T.AIM_SECONDS / dt):
		var speed := motion.length()
		if speed < T.AIM_STOP_SPEED:
			break
		var traveled := speed * dt
		if bounce_index >= 0:
			traveled = minf(traveled, rebound_left)
			rebound_left -= traveled
		var next := point + motion / speed * traveled
		motion *= player_drag(dt, 1.0)
		var contacts := 0
		var contact_point := Vector2.ZERO
		for pillar in pillars:
			var center: Vector2 = pillar.position
			var radius: float = T.HAZARD_RADIUS[T.Hazard.PILLAR]
			if next.distance_squared_to(center) < pow(radius + T.PLAYER_RADIUS, 2):
				var outward := normal_between(center, next)
				next = center + outward * (radius + T.PLAYER_RADIUS)
				motion = pillar_kick(motion, outward, T.PILLAR_PLAYER_RESTITUTION, T.PILLAR_PLAYER_KICK)
				contact_point = center + outward * radius
				contacts += 1
		for enemy in enemies:
			if not enemy.spawning() and next.distance_squared_to(enemy.position) < pow(T.PLAYER_RADIUS + enemy.clash_radius(), 2):
				target = enemy
				break
		if target == null:
			var wall := bounce(next, motion, T.PLAYER_RADIUS, T.PLAYER_WALL)
			if next != wall[0]:
				next = wall[0]
				motion = wall[1]
				if contacts == 0:
					contact_point = next + T.CENTER.direction_to(next) * T.PLAYER_RADIUS
				contacts += 1
		points.append(next)
		if contacts > 0:
			if bounce_index >= 0:
				break
			bounce_index = points.size() - 1
			spark_point = contact_point
		if target != null or contacts > 1 or rebound_left <= 0.0:
			break
		point = next
	return {"points": points, "bounce_index": bounce_index, "spark": spark_point, "target": target}

func step(dt: float) -> void:
	var ratio := rpm / T.MAX_RPM
	velocity += heavy_direction() * (T.WOBBLE_ACCEL * eccentricity) * dt
	position += velocity * dt
	velocity *= player_drag(dt, oil_traction(position, T.PLAYER_RADIUS, T.OIL_PLAYER_TRACTION))
	tether_down = countdown(tether_down, dt)
	var tethered := tether_live()
	var movers := enemies.size()
	for index in movers:
		var enemy := enemies[index]
		var target := position
		if tethered and enemy.kind == T.Enemy.GEMINI:
			target = inside_bowl(position + Vector2.from_angle(sim_time * T.TETHER_FLANK_RATE) * T.TETHER_FLANK_DISTANCE * enemy.twin_side, enemy.radius)
		var traction := oil_traction(enemy.position, enemy.radius, T.OIL_ENEMY_TRACTION)
		if tutorial_mode:
			move_tutorial_target(enemy, dt, traction)
		else:
			enemy.move_toward_player(target, dt, traction, position if enemy.is_boss() else Vector2.INF)
		tick_boss(enemy, dt)
		if phase != T.Phase.PLAY:
			return
	tick_hazards(dt)
	if phase != T.Phase.PLAY:
		return
	angle = fposmod(angle + lerpf(T.SPIN_MIN, T.SPIN_MAX, ratio) * dt, TAU)
	tick_statuses(dt)
	check_weapons(dt)
	move_projectiles(dt)
	for enemy in enemies.duplicate():
		if enemies.has(enemy) and not enemy.spawning():
			clash(enemy)
		if hitstop > 0.0 or phase != T.Phase.PLAY:
			break
	if hitstop == 0.0 and phase == T.Phase.PLAY:
		check_tether()
	push_pairs()
	var player_wall := bounce(position, velocity, T.PLAYER_RADIUS, T.PLAYER_WALL)
	position = player_wall[0]
	velocity = player_wall[1]
	if player_wall[2] > T.WALL_SPARK_SPEED:
		var wall_point := position + T.CENTER.direction_to(position) * T.PLAYER_RADIUS
		impact.emit(wall_point)
		ricochet.emit(wall_point)
	for enemy in enemies:
		var wall := bounce(enemy.position, enemy.velocity, enemy.radius, T.ENEMY_WALL)
		enemy.position = wall[0]
		enemy.velocity = wall[1]

func socket_direction(slot: int) -> Vector2:
	return Vector2.from_angle(angle + T.SOCKETS[slot] * T.SOCKET_STEP)

static func normal_between(a: Vector2, b: Vector2) -> Vector2:
	return Vector2.UP if a == b else a.direction_to(b)

func clash(enemy: Enemy) -> void:
	var overlap := T.PLAYER_RADIUS + enemy.clash_radius() - position.distance_to(enemy.position)
	if overlap <= 0.0:
		return
	var normal := normal_between(position, enemy.position)
	var share := T.BOSS_PLAYER_SHARE if enemy.is_boss() else T.CLASH_PLAYER_SHARE
	position -= normal * overlap * share
	enemy.position += normal * overlap * (1.0 - share)
	if parry_active > 0.0 and (not tutorial_cue or enemy == tutorial_target):
		parry(enemy, normal)
		return
	if enemy.body_cd == 0.0 and not enemy.ring_armed():
		enemy.body_cd = T.BOSS_BODY_COOLDOWN if enemy.is_boss() else T.BODY_COOLDOWN
		var damage := body_damage(rpm, velocity.distance_to(enemy.velocity), core)
		if tutorial_mode and enemy.kind == T.Enemy.SKULL and weapon_reward_time > 0.0:
			damage = maxf(damage, T.TUTORIAL_SKULL_HP)
		var killed := hurt(enemy, damage)
		if enemy.is_boss() or (killed and enemy.kind == T.Enemy.SAW):
			hitstop = maxf(hitstop, T.HEAVY_SLAM_HIT_STOP)
		if killed:
			velocity *= T.SHATTER_SPEED
			return
	else:
		impact.emit(enemy.position - normal * enemy.radius)
	velocity = clash_kick(velocity, -normal, T.RING_KICK if enemy.ring_armed() else T.CLASH_PLAYER_KICK)
	enemy.velocity = enemy.velocity.lerp(clash_kick(enemy.velocity, normal, T.CLASH_ENEMY_KICK), knockback(enemy))
	if (not tutorial_cue and contact_iframe == 0.0) or (tutorial_cue and enemy == tutorial_target and tutorial_clash_at == -INF):
		var loss: float = (T.ENEMY_CONTACT[wave][enemy.kind] if enemy.kind < T.Enemy.SKULL else T.SPECIAL_CONTACT[enemy.kind - T.Enemy.SKULL]) * core_loss_mult()
		if tutorial_mode and tutorial_step == 3:
			loss = 220.0
		record_hit(enemy, normal, loss, T.CONTACT_IFRAME)

static func clash_kick(motion: Vector2, outward: Vector2, minimum: float) -> Vector2:
	var along := motion.dot(outward)
	return motion + outward * (maxf(minimum, -along * T.CLASH_RESTITUTION) - along) if along < minimum else motion

func hurt(enemy: Enemy, damage: float, weapon := NO_WEAPON, full_reward := false,
		status_tick := false, reaper_nova := false, passive := false) -> bool:
	if not enemies.has(enemy):
		return false
	if enemy.kind == T.Enemy.GOLIATH:
		if not enemy.ring_armed():
			damage *= T.RING_EXPOSED_MULT
		elif weapon != NO_WEAPON:
			damage *= T.RING_ARMOR_MULT
	damage *= 1.0 + (enemy.vulnerability if enemy.corrosion > 0.0 else 0.0)
	enemy.hp -= damage
	if tutorial_mode and enemy == tutorial_target:
		if tutorial_step == 3:
			enemy.hp = maxf(100.0, enemy.hp)
		elif not tutorial_boss_parried:
			enemy.hp = maxf(T.TUTORIAL_REGENT_FLOOR, enemy.hp)
	if status_tick:
		enemy.status_damage += damage
		if enemy.status_popup_cd <= 0.0 or enemy.hp <= 0.0:
			var overdrive := rpm >= T.OVERDRIVE_RPM
			damage_popup.emit(enemy.position, enemy.status_damage, overdrive)
			enemy_damaged.emit(enemy, enemy.position, enemy.status_damage, overdrive, true)
			enemy.status_damage = 0.0
			enemy.status_popup_cd = T.STATUS_POPUP_PERIOD
	else:
		var overdrive := rpm >= T.OVERDRIVE_RPM
		damage_popup.emit(enemy.position, damage, overdrive)
		enemy_damaged.emit(enemy, enemy.position, damage, overdrive, false)
		impact.emit(enemy.position)
	if enemy.hp > 0.0:
		return false
	enemies.erase(enemy)
	shattered.emit(enemy.kind, enemy.position)
	kills += 1
	if weapon_reward_time > 0.0:
		guide_pending = false
	var was_cooling := launch_cd > 0.0
	launch_cd = 0.0
	if was_cooling:
		launch_refunded.emit(position)
	var reward := T.GUIDED_POT_REWARD if active_opening_assist() and enemy.kind == T.Enemy.POT else float(T.ENEMY_REWARD[enemy.kind])
	if enemy.kind == T.Enemy.GEMINI and count_kind(T.Enemy.GEMINI) == 1:
		reward = T.GEMINI_FIRST_REWARD
		for survivor in live_bosses():
			survivor.unbound = true
			survivor.saw_clock = minf(survivor.saw_clock, survivor.charge_period())
	if weapon == T.Weapon.SCYTHE and not enemy.is_boss():
		reward += T.SCYTHE_BONUS_II if socket_tier[weapons.find(weapon)] == 2 else T.SCYTHE_BONUS
	if (weapon != NO_WEAPON or passive) and not full_reward and not enemy.is_boss():
		reward *= weapon_reward_multiplier()
	if tutorial_mode:
		if enemy.kind == T.Enemy.POT:
			reward = T.GUIDED_POT_REWARD
		elif enemy.kind == T.Enemy.SKULL:
			tutorial_skull_kills += 1
			reward = float(T.ENEMY_REWARD[T.Enemy.SKULL])
	var before := rpm
	change_rpm(reward * core_gain_mult())
	if rpm > before:
		kill_gain.emit(enemy.position, rpm - before)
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
		if not active_opening_assist() or kills >= T.GUIDED_SAW_KILLS:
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
	var heading := spawn_rng.randf_range(0.0, TAU)
	if distance > ring - T.SPAWN_DISTANCE:
		# Sample only the part of the ring outside the player's exclusion circle.
		var cosine := (distance * distance + ring * ring
			- T.SPAWN_DISTANCE * T.SPAWN_DISTANCE) / (2.0 * distance * ring)
		var excluded := acos(clampf(cosine, -1.0, 1.0))
		heading = offset.angle() + spawn_rng.randf_range(excluded, TAU - excluded)
	enemies.append(Enemy.new(kind, T.CENTER + Vector2.from_angle(heading) * ring, wave))
	if kind == T.Enemy.SAW:
		saw_spawned = true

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
	guide_pending = false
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
	return phase == T.Phase.DRAFT and not tutorial_mode and not draft_rerolled and rpm > T.REFORGE_FLOOR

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
	change_rpm(-T.REFORGE_COST, true)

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
	change_rpm(T.DRAFT_RPM * core_gain_mult())
	contact_iframe = maxf(contact_iframe, T.DRAFT_GRACE)
	recent_time = -INF
	recent_enemy = null
	if post_boss_draft:
		post_boss_draft = false
		wave += 1
		start_bowl()
		contact_iframe = maxf(contact_iframe, T.DESCENT_GRACE)
	phase = T.Phase.PLAY
	if tutorial_mode:
		advance_tutorial(5)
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
	return (T.WEAPON_BASE + T.WEAPON_RPM * rpm) * (
		1.0 + T.WOBBLE_DAMAGE * eccentricity) * float(T.CORE_WEAPON_DMG[core])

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
		enemy.velocity = normal_between(position, enemy.position) * kick * knockback(enemy)
		var execute: bool = kind == T.Weapon.ANCHOR and keelhaul > 0.0 and enemy.hooked > 0.0
		var damage: float = weapon_damage(kind) * ((T.BOSS_KEELHAUL_DAMAGE if enemy.is_boss() else T.KEELHAUL_DAMAGE) * keelhaul if execute else 1.0)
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
				change_rpm(float(T.BUCKLER_RPM[tier]) * weapon_reward_multiplier() * core_gain_mult())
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
				enemy.velocity += direction * T.INFERNO_PUSH * knockback(enemy)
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
	for hazard in hazards:
		if hazard.kind != T.Hazard.PILLAR:
			continue
		var reach := shot.radius + float(T.HAZARD_RADIUS[T.Hazard.PILLAR])
		if shot.position.distance_squared_to(hazard.position) >= reach * reach:
			continue
		if shot.kind == T.Weapon.MORTAR:
			detonate(shot)
			return true
		if shot.bounces == 0:
			return true
		var normal := normal_between(hazard.position, shot.position)
		shot.position = hazard.position + normal * reach
		shot.velocity = pillar_kick(shot.velocity, normal, T.PILLAR_SHOT_RESTITUTION, 0.0)
		shot.bounces -= 1
		hazard.pulse = T.PILLAR_PULSE_TIME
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
	heavy_blast.emit()
	nova.emit(shot.position, radius, T.ALLOY_COLORS[T.Alloy.VOLCANIC])
	blast(shot.position, radius, shot.damage, shot.kind, T.MORTAR_KICK)

static func overlaps(enemy: Enemy, point: Vector2, radius: float) -> bool:
	var reach := radius + enemy.radius
	return not enemy.spawning() and point.distance_squared_to(enemy.position) < reach * reach

func blast(point: Vector2, radius: float, damage: float, kind: int, kick := 0.0) -> void:
	for enemy in enemies.duplicate():
		if enemies.has(enemy) and overlaps(enemy, point, radius):
			if kick > 0.0:
				enemy.velocity = normal_between(point, enemy.position) * kick * knockback(enemy)
			hurt(enemy, damage, kind)

func solar_shockwave(from_parry := false) -> void:
	var solar := alloy_strength[T.Alloy.SOLAR]
	if solar <= 0.0:
		return
	launch_cd = 0.0
	heavy_blast.emit()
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
	change_rpm(T.REAPER_RPM * reaper * weapon_reward_multiplier() * core_gain_mult())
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

func record_hit(enemy: Enemy, normal: Vector2, loss: float, iframe: float, beam := false) -> void:
	if tutorial_cue and enemy == tutorial_target:
		tutorial_clash_at = sim_time
	recent_enemy = enemy
	recent_normal = normal
	recent_loss = 0.0 if qa_god else minf(rpm, loss)
	recent_time = sim_time
	recent_ring = enemy != null and enemy.ring_armed()
	recent_tether = beam
	contact_iframe = iframe
	unparried_hits += 1
	var spark_hit := beam or (enemy != null and enemy.is_boss())
	boss_grace_pending = not qa_god and spark_hit and loss >= rpm and parry_cd <= T.PARRY_GRACE
	player_hit.emit(position, loss)
	change_rpm(-recent_loss)

static func knockback(enemy: Enemy) -> float:
	return T.BOSS_KNOCKBACK_MULT if enemy.is_boss() else 1.0

static func inside_bowl(point: Vector2, radius: float) -> Vector2:
	return T.CENTER + (point - T.CENTER).limit_length(T.BOWL_RADIUS - radius)

func count_kind(kind: int) -> int:
	var count := 0
	for enemy in enemies:
		count += int(enemy.kind == kind)
	return count

func live_bosses() -> Array[Enemy]:
	var result: Array[Enemy] = []
	for enemy in enemies:
		if enemy.is_boss():
			result.append(enemy)
	return result

func clear_arena() -> void:
	boss_grace_pending = false
	for enemy in enemies:
		shattered.emit(enemy.kind, enemy.position)
	enemies.clear()
	projectiles.clear()
	recent_time = -INF
	recent_enemy = null

func start_boss() -> void:
	guide_pending = false
	opening_assist = false
	clear_arena()
	boss_active = true
	boss_ticks = 0
	escort_tick = T.ESCORT_TICKS
	contact_iframe = maxf(contact_iframe, T.BOSS_IFRAME)
	var y := T.BOSS_ALTERNATE_Y if position.y < T.BOSS_SPAWN_PLAYER_Y else T.BOSS_SPAWN_Y
	if wave < 2:
		enemies.append(Enemy.new(T.Enemy.REGENT + wave, Vector2(T.CENTER.x, y), wave))
	else:
		for side in [-1.0, 1.0]:
			var idol := Enemy.new(T.Enemy.GEMINI, Vector2(T.CENTER.x + T.GEMINI_OFFSET * side, y), wave)
			idol.twin_side = side
			enemies.append(idol)

func resolve_boss_clear() -> void:
	if not boss_active or phase != T.Phase.PLAY:
		return
	for enemy in enemies:
		if enemy.is_boss():
			return
	boss_active = false
	if tutorial_mode:
		clear_arena()
		tutorial_ready_timer = T.TUTORIAL_READY_TIME
		tutorial_completed.emit()
		return
	bosses_slain += 1
	clear_arena()
	if wave == T.WAVE_COUNT - 1:
		won = true
		phase = T.Phase.END
	else:
		post_boss_draft = true
		open_draft()

func tick_boss(enemy: Enemy, dt: float) -> void:
	if not enemy.is_boss():
		return
	enemy.saw_ring_down = countdown(enemy.saw_ring_down, dt)
	if enemy.kind == T.Enemy.REGENT:
		enemy.summon_clock = countdown(enemy.summon_clock, dt)
		if enemy.summon_clock == 0.0:
			var summon_phase := int(enemy.enraged())
			enemy.summon_clock = 4.0 if tutorial_mode else T.REGENT_SUMMON_PERIOD[summon_phase]
			var pack: int = 3 if tutorial_mode else T.REGENT_SUMMON_PACK[summon_phase]
			var cap := 4 if tutorial_mode else T.REGENT_SUMMON_CAP
			var count := mini(pack, cap - count_kind(T.Enemy.SKULL))
			if tutorial_mode and tutorial_summoned_at == -INF:
				tutorial_summoned_at = sim_time
				boss_popup.emit("SKULLS ARE FUEL!", enemy.position + Vector2(-108, -78))
			nova.emit(enemy.position, T.REGENT_SUMMON_NOVA, Color("#2ce8f5"))
			for index in count:
				var point := enemy.position + Vector2.from_angle(enemy.angle + TAU * index / pack) * T.REGENT_SUMMON_RANGE
				point = inside_bowl(point, T.ENEMY_RADIUS[T.Enemy.SKULL])
				if tutorial_mode:
					tutorial_spawn(T.Enemy.SKULL, point, T.TUTORIAL_SKULL_HP)
				else:
					enemies.append(Enemy.new(T.Enemy.SKULL, point, wave))
	if enemy.burst_clock > 0.0:
		enemy.burst_clock = countdown(enemy.burst_clock, dt)
		if enemy.burst_clock == 0.0:
			if enemy.kind == T.Enemy.GOLIATH:
				enemy.saw_ring_down = maxf(enemy.saw_ring_down, T.RING_OVERHEAT_TIME)
			nova.emit(enemy.position, T.BOSS_BURST_RADIUS, Color("#ff5722") if enemy.kind == T.Enemy.GOLIATH else Color("#ff62d8"))
			if position.distance_to(enemy.position) < T.BOSS_BURST_RADIUS and contact_iframe == 0.0 and parry_active == 0.0:
				var burst_loss := T.BOSS_BURST_LOSS * core_loss_mult()
				contact_iframe = T.BOSS_IFRAME
				player_hit.emit(position, burst_loss)
				change_rpm(-burst_loss)

func tether_live() -> bool:
	return boss_active and wave == 2 and tether_down == 0.0 and count_kind(T.Enemy.GEMINI) == 2

func check_tether() -> void:
	if not tether_live():
		return
	var idols := live_bosses()
	var a := idols[0]
	var b := idols[1]
	if a.spawning() or b.spawning():
		return
	for idol in idols:
		if position.distance_to(idol.position) <= T.PLAYER_RADIUS + idol.radius + 0.001:
			return
	var point := Geometry2D.get_closest_point_to_segment(position, a.position, b.position)
	if position.distance_to(point) >= T.PLAYER_RADIUS + T.TETHER_HALF_WIDTH:
		return
	var normal := normal_between(position, point)
	if position == point:
		normal = a.position.direction_to(b.position).orthogonal()
	if parry_active > 0.0:
		parry(null, normal, 0.0, true)
	elif contact_iframe == 0.0:
		velocity = -normal * T.TETHER_KICK
		record_hit(null, normal, T.TETHER_LOSS * core_loss_mult(), T.BOSS_IFRAME, true)

func oil_traction(point: Vector2, radius: float, multiplier: float) -> float:
	for hazard in hazards:
		if hazard.kind == T.Hazard.OIL and point.distance_to(hazard.position) <= T.HAZARD_RADIUS[T.Hazard.OIL] + T.OIL_RADIUS_SHARE * radius:
			return multiplier
	return 1.0

func vent_phase(hazard: Dictionary) -> float:
	return fposmod(sim_time + float(hazard.offset), T.VENT_CYCLE)

static func pillar_kick(motion: Vector2, normal: Vector2, restitution: float, minimum: float) -> Vector2:
	var speed := motion.dot(normal)
	return motion + normal * (maxf(maxf(speed, -speed * restitution), minimum) - speed)

func tick_hazards(dt: float) -> void:
	for enemy in enemies:
		enemy.pillar_cd = countdown(enemy.pillar_cd, dt)
		enemy.vent_cd = countdown(enemy.vent_cd, dt)
	for hazard in hazards:
		hazard.pulse = countdown(hazard.pulse, dt)
		var point: Vector2 = hazard.position
		var radius: float = T.HAZARD_RADIUS[hazard.kind]
		var distance := position.distance_to(point)
		var outward := normal_between(point, position)
		match hazard.kind:
			T.Hazard.PILLAR:
				if distance < radius + T.PLAYER_RADIUS:
					position = point + outward * (radius + T.PLAYER_RADIUS)
					velocity = pillar_kick(velocity, outward, T.PILLAR_PLAYER_RESTITUTION, T.PILLAR_PLAYER_KICK)
					var hit_point := point + outward * radius
					impact.emit(hit_point)
					ricochet.emit(hit_point)
					hazard.pulse = T.PILLAR_PULSE_TIME
			T.Hazard.OIL:
				var sticky := distance <= radius + T.OIL_RADIUS_SHARE * T.PLAYER_RADIUS and velocity.length_squared() < T.OIL_STICKY_SPEED * T.OIL_STICKY_SPEED
				apply_floor_drain(hazard, T.OIL_SPIN_LOSS * dt if sticky else 0.0)
			T.Hazard.MAGNET:
				hazard.pulling = distance > T.MAGNET_DEAD_ZONE and distance < radius + T.PLAYER_RADIUS
				if hazard.pulling:
					velocity -= outward * T.MAGNET_PLAYER_PULL * dt
				var in_core := distance < T.MAGNET_CORE + 0.5 * T.PLAYER_RADIUS
				apply_floor_drain(hazard, T.MAGNET_SPIN_LOSS * dt if in_core else 0.0)
			T.Hazard.VENT:
				var eruption := vent_phase(hazard) >= T.VENT_ERUPTION
				if eruption and not hazard.erupting:
					nova.emit(point, radius, Color("#ff5722"))
					flame.emit(point, Vector2.UP, Color("#ff5722"))
				hazard.erupting = eruption
				if eruption and distance < radius + T.VENT_RADIUS_SHARE * T.PLAYER_RADIUS and parry_active == 0.0 and contact_iframe == 0.0:
					var vent_loss := T.VENT_SPIN_LOSS * core_loss_mult()
					contact_iframe = T.BOSS_IFRAME
					velocity = outward * T.VENT_PLAYER_KICK
					player_hit.emit(position, vent_loss)
					change_rpm(-vent_loss)
		if phase != T.Phase.PLAY:
			return
		for enemy in enemies.duplicate():
			if not enemies.has(enemy) or enemy.spawning():
				continue
			tick_enemy_hazard(enemy, hazard, point, radius, dt)

func apply_floor_drain(hazard: Dictionary, loss: float) -> void:
	var before := rpm
	if loss > 0.0:
		change_rpm(-loss * core_loss_mult())
	var draining := rpm < before
	if draining and not hazard.get("draining", false):
		hazard_spin_loss.emit(position)
	hazard.draining = draining

func tick_enemy_hazard(enemy: Enemy, hazard: Dictionary, point: Vector2, radius: float, dt: float) -> void:
	var distance := enemy.position.distance_to(point)
	var outward := normal_between(point, enemy.position)
	match hazard.kind:
		T.Hazard.PILLAR:
			if distance < radius + enemy.radius:
				var speed := enemy.velocity.length()
				enemy.position = point + outward * (radius + enemy.radius)
				enemy.velocity = pillar_kick(enemy.velocity, outward, T.PILLAR_ENEMY_RESTITUTION, T.PILLAR_ENEMY_KICK)
				hazard.pulse = T.PILLAR_PULSE_TIME
				var hit_point := point + outward * radius
				impact.emit(hit_point)
				ricochet.emit(hit_point)
				if speed >= T.PILLAR_DAMAGE_SPEED and enemy.pillar_cd == 0.0:
					enemy.pillar_cd = T.PILLAR_COOLDOWN
					hurt(enemy, roundf(T.PILLAR_DAMAGE[0] + T.PILLAR_DAMAGE[1] * rpm), NO_WEAPON, false, false, false, true)
		T.Hazard.MAGNET:
			if distance > T.MAGNET_DEAD_ZONE and distance < radius + enemy.radius:
				enemy.velocity -= outward * (T.MAGNET_BOSS_PULL if enemy.is_boss() else T.MAGNET_ENEMY_PULL) * dt
		T.Hazard.VENT:
			if hazard.erupting and distance < radius + T.VENT_RADIUS_SHARE * enemy.radius and enemy.vent_cd == 0.0:
				enemy.vent_cd = T.VENT_COOLDOWN
				enemy.velocity = outward * T.VENT_ENEMY_KICK * knockback(enemy)
				enemy.burn = T.VENT_BURN_TIME
				enemy.burn_dps = T.VENT_BURN_MULT * weapon_base()
				hurt(enemy, roundf(T.VENT_DAMAGE[0] + T.VENT_DAMAGE[1] * rpm), NO_WEAPON, false, false, false, true)
