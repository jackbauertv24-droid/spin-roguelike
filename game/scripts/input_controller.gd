extends RefCounted

const T := preload("res://scripts/tuning.gd")
enum Action { NONE, TAP, LAUNCH }

var active_touch_id := -1
var origin := Vector2.ZERO
var position := Vector2.ZERO
var max_distance := 0.0
var pressed_at := 0.0

func press(id: int, point: Vector2, now: float) -> void:
	if active_touch_id != -1:
		return
	active_touch_id = id
	origin = point
	position = point
	max_distance = 0.0
	pressed_at = now

func drag(id: int, point: Vector2) -> void:
	if id != active_touch_id:
		return
	position = point
	max_distance = maxf(max_distance, origin.distance_to(point))

func release(id: int, point: Vector2, now: float, canceled := false) -> Action:
	if id != active_touch_id:
		return Action.NONE
	drag(id, point)
	reset()
	if canceled:
		return Action.NONE
	if max_distance >= T.PULL_LOCK:
		return Action.LAUNCH if origin.distance_to(position) >= T.PULL_DEAD else Action.NONE
	return Action.TAP if now - pressed_at <= T.TAP_MAX else Action.NONE

func reset() -> void:
	active_touch_id = -1

func aiming() -> bool:
	return active_touch_id != -1 and max_distance >= T.PULL_LOCK and origin.distance_to(position) >= T.PULL_DEAD

func direction() -> Vector2:
	return position.direction_to(origin)

func strength() -> float:
	return clampf((origin.distance_to(position) - T.PULL_DEAD) / (T.PULL_MAX - T.PULL_DEAD), 0.0, 1.0)
