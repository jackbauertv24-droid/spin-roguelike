extends RefCounted

const T := preload("res://scripts/tuning.gd")

var kind: int
var position: Vector2
var velocity := Vector2.ZERO
var radius: float
var hp: float
var age := 0.0
var slow := 0.0
var body_cd := 0.0
var blade_cd: Array[float] = []
var saw_clock := T.SAW_PERIOD
var angle := 0.0

func _init(type: int, point: Vector2) -> void:
	kind = type
	position = point
	radius = T.ENEMY_RADIUS[kind]
	hp = T.ENEMY_HP[kind]
	blade_cd.resize(T.SOCKETS.size())
	blade_cd.fill(0.0)

func spawning() -> bool:
	return age < T.SPAWN_GRACE

func telegraphing() -> bool:
	return kind == T.Enemy.SAW and saw_clock <= T.SAW_TELEGRAPH

func move_toward_player(target: Vector2, dt: float) -> void:
	age += dt
	body_cd = maxf(0.0, body_cd - dt)
	slow = maxf(0.0, slow - dt)
	for slot in blade_cd.size():
		blade_cd[slot] = maxf(0.0, blade_cd[slot] - dt)
	var speed: float = T.ENEMY_SPEED[kind]
	if slow > 0.0:
		speed *= T.TESLA_SPEED_MULT
	var heading := position.direction_to(target)
	if velocity.length_squared() > speed * speed:
		velocity *= exp(-T.ENEMY_EXCESS_DRAG * dt)
	else:
		velocity = (velocity + heading * float(T.ENEMY_ACCEL[kind]) * dt).limit_length(speed)
	if kind == T.Enemy.SAW:
		saw_clock -= dt
		if saw_clock <= 0.0:
			saw_clock += T.SAW_PERIOD
			velocity = heading * T.SAW_LUNGE
	position += velocity * dt
	angle = fposmod(angle + (T.SPIN_MAX if kind == T.Enemy.SAW else T.SPIN_MIN) * dt, TAU)

func apply_slow() -> void:
	var speed: float = T.ENEMY_SPEED[kind]
	if slow == 0.0 and velocity.length_squared() <= speed * speed:
		velocity *= T.TESLA_SPEED_MULT
	slow = T.TESLA_SLOW_TIME
