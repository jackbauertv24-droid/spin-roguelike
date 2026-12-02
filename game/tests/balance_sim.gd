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
const BOWL_ONE_SEED_COUNT := 40
const BOWL_ONE_POLICIES := ["novice", "average", "skilled"]
const BOWL_ONE_FRAME_LIMIT := 240 * T.HZ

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

static func drive(sim: Sim) -> bool:
	var nearest: Enemy
	var best := INF
	for enemy in sim.enemies:
		if enemy.spawning():
			continue
		if sim.parry_cd <= 0.0 and (enemy.kind == T.Enemy.SAW or enemy.is_boss()) and BowlOneBot.incoming_lunge(sim, enemy):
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
				if BowlOneBot.incoming_lunge(sim, enemy) or (not lethal and (offset - relative * eta).length() < reach + 3.0):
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

class BowlOneSim extends Sim:
	var death_cause := "passive drain"
	var whiffs := 0

	func record_hit(enemy: Enemy, normal: Vector2, loss: float, iframe: float, beam := false) -> void:
		super.record_hit(enemy, normal, loss, iframe, beam)
		if phase == T.Phase.TOPPLING:
			record_contact_death(enemy)

	func change_rpm(amount: float, purchase := false) -> void:
		super.change_rpm(amount, purchase)
		# A lethal Regent hit can defer toppling until the parry grace expires.
		if phase == T.Phase.TOPPLING and amount == 0.0 and recent_enemy != null:
			record_contact_death(recent_enemy)

	func apply_floor_drain(hazard: Dictionary, loss: float) -> void:
		super.apply_floor_drain(hazard, loss)
		if phase == T.Phase.TOPPLING and loss > 0.0:
			death_cause = "oil drain"

	func record_contact_death(enemy: Enemy) -> void:
		death_cause = ["Pot contact", "Saw contact", "Skull contact", "Regent contact"][enemy.kind]

	func record_parry_feedback(result: StringName, _point: Vector2) -> void:
		if result == &"whiff":
			whiffs += 1
			if phase == T.Phase.TOPPLING:
				death_cause = "parry whiff"

class BowlOneBot:
	const REACTION_TIME := 0.150
	const CONTACT_LOOKAHEAD := 0.10
	const MISTIMED_DELAY := 0.40

	var policy: String
	var rng := RandomNumberGenerator.new()
	var noticed := {}
	var late_tap_at := INF
	var taps := 0

	func _init(bot: String, seed: int) -> void:
		policy = bot
		rng.seed = seed + 104729

	func drive_bowl(sim: BowlOneSim) -> void:
		if sim.launch_cd <= 0.0:
			var target := launch_target(sim)
			if target != null:
				sim.launch(sim.position.direction_to(target.position), 1.0)
		if policy != "novice" and sim.phase == T.Phase.PLAY:
			look_for_parry(sim)

	func launch_target(sim: BowlOneSim) -> Enemy:
		var target: Enemy
		var best := INF
		var skull_first := false
		for enemy in sim.enemies:
			if enemy.spawning():
				continue
			var skull := policy != "novice" and enemy.kind == T.Enemy.SKULL
			var distance := sim.position.distance_squared_to(enemy.position)
			if (skull and not skull_first) or (skull == skull_first and distance < best):
				target = enemy
				best = distance
				skull_first = skull
		return target

	func look_for_parry(sim: BowlOneSim) -> void:
		for enemy in noticed.keys():
			if not sim.enemies.has(enemy):
				noticed.erase(enemy)
		if sim.sim_time >= late_tap_at:
			late_tap_at = INF
			if sim.parry_cd <= 0.0:
				tap(sim)
		for enemy in sim.enemies:
			if enemy.spawning() or (enemy.kind != T.Enemy.SAW and not enemy.is_boss()):
				continue
			# Read the windup, then time the tap against the actual approach.
			if enemy.telegraphing():
				if not noticed.has(enemy) or not noticed[enemy].warning:
					noticed[enemy] = {"time": sim.sim_time, "warning": true, "responded": false}
				continue
			if not noticed.has(enemy):
				continue
			var cue: Dictionary = noticed[enemy]
			cue.warning = false
			if cue.responded or sim.sim_time - cue.time < REACTION_TIME or sim.parry_cd > 0.0 or late_tap_at < INF:
				continue
			if not incoming_lunge(sim, enemy) or not predicts_contact(sim, enemy):
				continue
			cue.responded = true
			# The roll selects input timing. Only the live collision can land a parry.
			var on_time_chance := 0.30 if policy == "average" else 0.95
			if rng.randf() < on_time_chance:
				tap(sim)
			else:
				late_tap_at = sim.sim_time + MISTIMED_DELAY

	func tap(sim: BowlOneSim) -> void:
		taps += 1
		sim.tap()

	static func incoming_lunge(sim: Sim, enemy: Enemy) -> bool:
		var offset := enemy.position - sim.position
		return offset.length_squared() <= PARRY_DISTANCE * PARRY_DISTANCE and enemy.velocity.dot(-offset.normalized()) >= LUNGE_SPEED

	func predicts_contact(sim: BowlOneSim, enemy: Enemy) -> bool:
		var offset := enemy.position - sim.position
		var relative := sim.velocity - enemy.velocity
		var closest_time := clampf(offset.dot(relative) / maxf(1.0, relative.length_squared()), 0.0, CONTACT_LOOKAHEAD)
		return (offset - relative * closest_time).length() <= T.PLAYER_RADIUS + enemy.clash_radius()

static func run_bowl_one() -> Dictionary:
	var win_rates := {}
	print("Bowl 1 | Bot | Runs | Reached | Wins (% of starts) | Mean TTK (s) | Mean arrival RPM | Deaths by stage/cause | Timeouts | Parries/taps | Whiffs")
	for policy in BOWL_ONE_POLICIES:
		var reached := 0
		var wins := 0
		var total_rpm := 0.0
		var total_ttk := 0.0
		var deaths := {}
		var timeouts := 0
		var taps := 0
		var parries := 0
		var whiffs := 0
		for seed in range(1, BOWL_ONE_SEED_COUNT + 1):
			var row := finish_bowl_one(seed, policy)
			reached += int(row.reached)
			wins += int(row.win)
			total_rpm += row.arrival_rpm
			total_ttk += row.ttk
			taps += row.taps
			parries += row.parries
			whiffs += row.whiffs
			if row.cause == "timeout":
				timeouts += 1
			elif not row.win:
				deaths[row.cause] = deaths.get(row.cause, 0) + 1
		win_rates[policy] = float(wins) / BOWL_ONE_SEED_COUNT
		var mean_ttk := "%.2f" % (total_ttk / wins) if wins > 0 else "n/a"
		var mean_rpm := "%d" % roundi(total_rpm / reached) if reached > 0 else "n/a"
		print("Bowl 1 | %s | %d | %d | %d (%.1f%%) | %s | %s | %s | %d | %d/%d | %d" % [
			policy, BOWL_ONE_SEED_COUNT, reached, wins, 100.0 * wins / BOWL_ONE_SEED_COUNT,
			mean_ttk, mean_rpm, deaths, timeouts, parries, taps, whiffs])
	return win_rates

static func finish_bowl_one(seed: int, policy: String) -> Dictionary:
	var sim := BowlOneSim.new(seed)
	var bot := BowlOneBot.new(policy, seed)
	sim.parry_feedback.connect(sim.record_parry_feedback)
	var arrival_rpm := 0.0
	var boss_start := -1.0
	for frame in BOWL_ONE_FRAME_LIMIT:
		if sim.phase == T.Phase.DRAFT:
			sim.pick(sim.draft_hand[0])
		if sim.hitstop == 0.0:
			bot.drive_bowl(sim)
		sim.frame(DT)
		if boss_start < 0.0 and sim.boss_active:
			boss_start = sim.sim_time
			arrival_rpm = sim.rpm
		if sim.bosses_slain > 0 or sim.phase == T.Phase.TOPPLING:
			break
	var win := sim.bosses_slain > 0
	var reached := boss_start >= 0.0
	var cause := ""
	if sim.phase == T.Phase.TOPPLING:
		cause = ("%s: " % ("duel" if reached else "horde")) + sim.death_cause
	elif not win:
		cause = "timeout"
	return {"win": win, "reached": reached, "arrival_rpm": arrival_rpm,
		"ttk": sim.sim_time - boss_start if win else 0.0, "cause": cause,
		"taps": bot.taps, "parries": sim.parries, "whiffs": sim.whiffs}
