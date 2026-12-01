extends RefCounted

const T := preload("res://scripts/tuning.gd")

var kind: int
var position: Vector2
var velocity := Vector2.ZERO
var radius: float
var hp: float
var age := 0.0
var slow := 0.0
var slow_speed := 1.0
var hooked := 0.0
var corrosion := 0.0
var corrosion_dps := 0.0
var vulnerability := 0.0
var burn := 0.0
var burn_dps := 0.0
var status_damage := 0.0
var status_popup_cd := 0.0
var body_cd := 0.0
var blade_cd: Array[float] = []
var saw_clock := T.SAW_PERIOD
var angle := 0.0
var pillar_cd := 0.0
var vent_cd := 0.0
var saw_ring_down := 0.0
var summon_clock := T.REGENT_FIRST_SUMMON
var burst_clock := 0.0
var unbound := false
var twin_side := 1.0

func is_boss() -> bool:
	return kind >= T.Enemy.REGENT

func ring_armed() -> bool:
	return kind == T.Enemy.GOLIATH and saw_ring_down == 0.0

func clash_radius() -> float:
	return T.RING_RADIUS if ring_armed() else radius

func _init(type: int, point: Vector2, wave := 0) -> void:
	kind = type
	position = point
	radius = T.ENEMY_RADIUS[kind]
	hp = T.ENEMY_HP[wave][kind] if kind < T.Enemy.SKULL else T.SPECIAL_HP[kind - T.Enemy.SKULL]
	if is_boss():
		saw_clock = charge_period()
	blade_cd.resize(T.SOCKETS.size())
	blade_cd.fill(0.0)

func spawning() -> bool:
	return age < T.SPAWN_GRACE

func telegraphing() -> bool:
	return (kind == T.Enemy.SAW or is_boss()) and saw_clock <= charge_warning()

func enraged() -> bool:
	return is_boss() and hp <= T.SPECIAL_HP[kind - T.Enemy.SKULL] * T.BOSS_HALF_HP

func charge_period() -> float:
	if not is_boss():
		return T.SAW_PERIOD
	return T.BOSS_CHARGE_PERIOD[kind - T.Enemy.REGENT][charge_phase()]

func charge_warning() -> float:
	return T.BOSS_CHARGE_WARNING[kind - T.Enemy.REGENT] if is_boss() else T.SAW_TELEGRAPH

func charge_speed() -> float:
	if not is_boss():
		return T.SAW_LUNGE
	return T.BOSS_CHARGE_SPEED[kind - T.Enemy.REGENT][charge_phase()]

func charge_phase() -> int:
	return int(unbound if kind == T.Enemy.GEMINI else enraged())

func move_toward_player(target: Vector2, dt: float, traction := 1.0, charge_target := Vector2.INF) -> void:
	age += dt
	body_cd = maxf(0.0, body_cd - dt)
	slow = maxf(0.0, slow - dt)
	for slot in blade_cd.size():
		blade_cd[slot] = maxf(0.0, blade_cd[slot] - dt)
	var speed: float = T.UNBOUND_SPEED if unbound else T.ENEMY_SPEED[kind]
	if slow > 0.0:
		speed *= slow_speed
	var heading := position.direction_to(target)
	if velocity.length_squared() > speed * speed:
		velocity *= exp(-T.ENEMY_EXCESS_DRAG * dt * traction)
	else:
		velocity = (velocity + heading * float(T.ENEMY_ACCEL[kind]) * dt).limit_length(speed)
	if kind == T.Enemy.SAW or (is_boss() and not spawning()):
		saw_clock -= dt
		if saw_clock <= 0.0:
			saw_clock += charge_period()
			velocity = (heading if charge_target == Vector2.INF else position.direction_to(charge_target)) * charge_speed()
			if kind == T.Enemy.GOLIATH:
				burst_clock = T.CRUCIBLE_BURST_DELAY + dt
			elif unbound:
				burst_clock = T.UNBOUND_BURST_DELAY + dt
	position += velocity * dt
	angle = fposmod(angle + (T.SPIN_MAX if kind == T.Enemy.SAW else T.SPIN_MIN) * dt, TAU)

func apply_slow(duration := T.TESLA_SLOW_TIME, multiplier := T.TESLA_SPEED_MULT, replace := false) -> void:
	var speed: float = T.UNBOUND_SPEED if unbound else T.ENEMY_SPEED[kind]
	if is_boss():
		multiplier = lerpf(1.0, multiplier, T.BOSS_SLOW_STRENGTH)
	if slow == 0.0 and velocity.length_squared() <= speed * speed:
		velocity *= multiplier
	if slow == 0.0 or multiplier <= slow_speed or replace:
		slow_speed = multiplier
		slow = duration
