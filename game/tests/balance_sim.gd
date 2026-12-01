extends RefCounted

const T := preload("res://scripts/tuning.gd")
const Sim := preload("res://scripts/physics_sim.gd")
const Enemy := preload("res://scripts/enemy.gd")
const SEEDS := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]
const DT := 1.0 / T.HZ
const POLICIES := ["idle", "simple", "skilled"]
const PARRY_DISTANCE := 185.0
const LUNGE_SPEED := 350.0
const REFORGE_RPM := 4500.0

static func run() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	print("Seed | Bot | Win | Active (s) | Peak RPM | Overdrive (s) | Kills | Fusion | Alloy | Boss 1 reached | Bosses slain | Fight times (s)")
	for seed in SEEDS:
		for bot in POLICIES:
			var row := finish(Sim.new(seed), bot)
			rows.append(row)
			var elapsed := "%.2f" % row.elapsed
			print("%d | %s | %s | %s | %d | %.2f | %d | %d | %d | %s | %d | %s" % [
				seed, bot, "yes" if row.survived else "no", elapsed, roundi(row.peak),
				row.overdrive, row.kills, row.fusion, row.alloy, row.boss_one, row.bosses, row.fight_times])
	return rows

static func run_core(core_id: int, policies := ["idle", "skilled"]) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var core_name: String = T.CORE_SHORT_NAMES[core_id]
	for seed in SEEDS:
		for bot in policies:
			var row := finish(Sim.new(seed, core_id), bot)
			rows.append(row)
			print("%s | %d | %s | %s | %.2f | %d | %.2f | %d | %d | %d | %s | %d" % [
				core_name, seed, bot, "yes" if row.survived else "no", row.elapsed,
				roundi(row.peak), row.overdrive, row.kills, row.fusion, row.alloy,
				row.boss_one, row.bosses])
	return rows

static func finish(sim: Sim, bot: String) -> Dictionary:
	var overdrive_ticks := 0
	var launches := 0
	var boss_one := false
	var fight_times: Array[float] = []
	var fight_start := 0.0
	var max_frames := 240 * T.HZ
	for frame in max_frames:
		if sim.phase == T.Phase.DRAFT:
			if bot == "skilled":
				draft_skilled(sim)
			else:
				sim.pick(sim.draft_hand[0])
		if sim.phase != T.Phase.PLAY:
			break
		var was_boss := sim.boss_active
		var slain := sim.bosses_slain
		if sim.hitstop == 0.0:
			if bot == "simple" and drive(sim):
				launches += 1
			elif bot == "skilled" and drive_skilled(sim):
				launches += 1
		var previous_tick := sim.ticks
		sim.frame(DT)
		if not was_boss and sim.boss_active:
			fight_start = sim.sim_time
			boss_one = boss_one or sim.wave == 0
		if sim.bosses_slain > slain:
			fight_times.append(sim.sim_time - fight_start)
		if sim.rpm >= T.OVERDRIVE_RPM:
			overdrive_ticks += sim.ticks - previous_tick
	return {
		"core": sim.core, "bot": bot, "survived": sim.won, "elapsed": sim.sim_time,
		"boss_one": boss_one, "bosses": sim.bosses_slain, "fight_times": fight_times,
		"peak": sim.peak, "overdrive": overdrive_ticks * DT, "kills": sim.kills,
		"launches": launches, "fusion": sim.socket_tier.count(2),
		"alloy": sim.alloy_strength.size() - sim.alloy_strength.count(0.0),
		"finished": sim.won or sim.phase == T.Phase.TOPPLING,
	}

static func staged(seed: int, wave: int) -> Dictionary:
	var sim := Sim.new(seed)
	sim.enemies.clear()
	for index in wave * 2:
		if index % 2 == 1:
			sim.start_boss()
			for boss in sim.live_bosses():
				sim.hurt(boss, boss.hp)
			sim.resolve_boss_clear()
		else:
			sim.open_draft()
		sim.pick(sim.draft_hand[0])
	sim.rpm = T.START_RPM
	sim.peak = T.START_RPM
	return finish(sim, "idle")

static func draft_skilled(sim: Sim) -> void:
	var choice := best_pick(sim)
	if choice.priority == 0 and sim.rpm > REFORGE_RPM:
		sim.reforge()
		choice = best_pick(sim)
	sim.select_socket(choice.slot)
	sim.pick(choice.kind)

static func best_pick(sim: Sim) -> Dictionary:
	var choice := {"priority": -1, "imbalance": INF, "slot": sim.target_socket, "kind": sim.draft_hand[0]}
	for kind in sim.draft_hand:
		var owned := sim.weapons.has(kind)
		for slot in T.SOCKETS:
			if sim.weapons[slot] != Sim.NO_WEAPON:
				continue
			var priority := 2 if owned else int(sim.preview_alloy(kind, slot) >= 0)
			var imbalance := sim.preview_imbalance(kind, slot).length()
			if priority > choice.priority or (priority == choice.priority and imbalance < choice.imbalance):
				choice = {"priority": priority, "imbalance": imbalance, "slot": slot, "kind": kind}
	return choice

static func incoming_lunge(sim: Sim, enemy: Enemy) -> bool:
	var offset := enemy.position - sim.position
	return offset.length_squared() <= PARRY_DISTANCE * PARRY_DISTANCE and enemy.velocity.dot(-offset.normalized()) >= LUNGE_SPEED

static func drive(sim: Sim) -> bool:
	var nearest: Enemy
	var best := INF
	for enemy in sim.enemies:
		if enemy.spawning():
			continue
		if sim.parry_cd <= 0.0 and (enemy.kind == T.Enemy.SAW or enemy.is_boss()) and incoming_lunge(sim, enemy):
			sim.tap()
		var distance := sim.position.distance_squared_to(enemy.position)
		if distance < best:
			best = distance
			nearest = enemy
	return nearest != null and sim.launch(sim.position.direction_to(nearest.position), 1.0)

static func drive_skilled(sim: Sim) -> bool:
	var closest_saw: Enemy
	var kill_direction := Vector2.ZERO
	var best := INF
	var launch_speed := Sim.launch_speed(sim.rpm, 1.0, sim.core)
	var dynamo := sim.weapons.find(T.Weapon.DYNAMO)
	if dynamo >= 0:
		launch_speed *= 1.0 + float(T.DYNAMO_LAUNCH[sim.socket_tier[dynamo] - 1])
	var drag := lerpf(T.FRICTION_LOW, T.FRICTION_HIGH, sim.rpm / T.MAX_RPM)
	var ready := sim.launch_cd <= 0.0
	var recent := sim.recent_enemy
	if sim.parry_cd <= 0.0 and (sim.recent_tether or (recent != null and (recent.kind == T.Enemy.SAW or recent.is_boss()))) and sim.sim_time - sim.recent_time <= T.PARRY_GRACE:
		sim.tap()
	if sim.tether_live() and sim.parry_cd <= 0.0:
		var idols := sim.live_bosses()
		var projected := sim.position + sim.velocity * 0.10
		var beam := Geometry2D.get_closest_point_to_segment(projected, idols[0].position, idols[1].position)
		if projected.distance_to(beam) < T.PLAYER_RADIUS + 14.0:
			sim.tap()
	for enemy in sim.enemies:
		if enemy.spawning():
			continue
		var offset := enemy.position - sim.position
		var distance := offset.length()
		var direction := offset.normalized()
		var reach := T.PLAYER_RADIUS + enemy.clash_radius()
		if enemy.kind == T.Enemy.SAW or enemy.is_boss():
			if closest_saw == null or distance < sim.position.distance_to(closest_saw.position):
				closest_saw = enemy
			if sim.parry_cd <= 0.0:
				var relative := sim.velocity - enemy.velocity
				var eta := clampf(offset.dot(relative) / maxf(1.0, relative.length_squared()), 0.0, 0.20)
				var lethal := Sim.body_damage(sim.rpm, relative.length(), sim.core) * (1.0 + (enemy.vulnerability if enemy.corrosion > 0.0 else 0.0)) >= enemy.hp and enemy.body_cd <= eta
				if incoming_lunge(sim, enemy) or (not lethal and (offset - relative * eta).length() < reach + 3.0):
					sim.tap()
		if not ready or distance >= best:
			continue
		var travel := maxf(0.0, distance - reach)
		var impact_speed := maxf(0.0, launch_speed - drag * travel)
		var estimated := Sim.body_damage(sim.rpm, (direction * impact_speed - enemy.velocity).length(), sim.core)
		estimated *= 1.0 + (enemy.vulnerability if enemy.corrosion > 0.0 else 0.0)
		if impact_speed > 0.0 and estimated >= enemy.hp and enemy.body_cd <= travel / launch_speed + DT:
			if clear_runway(sim, enemy, direction, travel, launch_speed):
				best = distance
				kill_direction = direction
	if not ready:
		return false
	if kill_direction != Vector2.ZERO:
		return sim.launch(kill_direction, 1.0)
	if closest_saw != null:
		if closest_saw.is_boss() and sim.parry_cd <= 0.0:
			return sim.launch(sim.position.direction_to(closest_saw.position), 1.0)
		var offset := closest_saw.position - sim.position
		var reach := T.PLAYER_RADIUS + closest_saw.clash_radius()
		# Aim just outside core contact to let the rim weapons graze the Saw.
		var skew := asin(clampf((reach + 8.0) / maxf(reach, offset.length()), 0.0, 0.95))
		var aim := offset.normalized().rotated(skew)
		var other := offset.normalized().rotated(-skew)
		if (sim.position + other * reach).distance_squared_to(T.CENTER) < (sim.position + aim * reach).distance_squared_to(T.CENTER):
			aim = other
		return sim.launch(aim, 1.0)
	return false

static func clear_runway(sim: Sim, target: Enemy, direction: Vector2, travel: float, speed: float) -> bool:
	for hazard in sim.hazards:
		if hazard.kind != T.Hazard.PILLAR:
			continue
		var point: Vector2 = hazard.position
		var closest := Geometry2D.get_closest_point_to_segment(point, sim.position, sim.position + direction * travel)
		if point.distance_to(closest) < T.PLAYER_RADIUS + T.HAZARD_RADIUS[T.Hazard.PILLAR]:
			return false
	for enemy in sim.enemies:
		if enemy == target or (enemy.kind != T.Enemy.SAW and not enemy.is_boss()) or enemy.spawning():
			continue
		var offset := enemy.position - sim.position
		var along := clampf(offset.dot(direction), 0.0, travel)
		var future := offset + enemy.velocity * (along / speed)
		var closest := direction * clampf(future.dot(direction), 0.0, travel)
		if future.distance_to(closest) < T.PLAYER_RADIUS + enemy.clash_radius():
			return false
	return true
