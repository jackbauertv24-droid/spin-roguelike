extends RefCounted

const T := preload("res://scripts/tuning.gd")
const Sim := preload("res://scripts/physics_sim.gd")
const Enemy := preload("res://scripts/enemy.gd")
const SEEDS := [1, 2, 3, 4, 5, 6, 7, 8, 9]
const DT := 1.0 / T.HZ
const PARRY_DISTANCE := 185.0
const LUNGE_SPEED := 350.0

static func run() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	print("Seed | Bot | Survived | Death (s) | Peak RPM | Overdrive (s) | Kills")
	for seed in SEEDS:
		for active in [false, true]:
			var row := play(seed, active)
			rows.append(row)
			var death := "-" if row.survived else "%.2f" % row.elapsed
			print("%d | %s | %s | %s | %d | %.2f | %d" % [
				seed, "active" if active else "idle", "yes" if row.survived else "no",
				death, roundi(row.peak), row.overdrive, row.kills])
	return rows

static func play(seed: int, active: bool) -> Dictionary:
	return finish(Sim.new(seed), active)

static func finish(sim: Sim, active: bool) -> Dictionary:
	var overdrive_ticks := 0
	var first_overdrive_wave := 0
	var launches := 0
	var max_frames := T.WAVE_TIME * T.WAVE_COUNT * T.HZ * 2
	for frame in max_frames:
		if sim.phase == T.Phase.DRAFT:
			sim.pick(T.Weapon.CLEAVER)
		if sim.phase != T.Phase.PLAY:
			break
		if active and sim.hitstop == 0.0 and drive(sim):
			launches += 1
		if sim.rpm >= T.OVERDRIVE_RPM and first_overdrive_wave == 0:
			first_overdrive_wave = sim.wave + 1
		var previous_tick := sim.ticks
		sim.frame(DT)
		if sim.rpm >= T.OVERDRIVE_RPM:
			if first_overdrive_wave == 0:
				first_overdrive_wave = sim.wave + 1
			overdrive_ticks += sim.ticks - previous_tick
	return {
		"active": active, "survived": sim.won, "elapsed": sim.ticks * DT,
		"peak": sim.peak, "overdrive": overdrive_ticks * DT,
		"first_overdrive_wave": first_overdrive_wave,
		"kills": sim.kills, "launches": launches,
		"finished": sim.won or sim.phase == T.Phase.TOPPLING,
	}

static func drive(sim: Sim) -> bool:
	var nearest: Enemy
	var best := INF
	var parry_ready := sim.parry_cd <= 0.0
	for enemy in sim.enemies:
		if enemy.spawning():
			continue
		var offset := enemy.position - sim.position
		var distance := offset.length_squared()
		if parry_ready and enemy.kind == T.Enemy.SAW and distance <= PARRY_DISTANCE * PARRY_DISTANCE:
			if enemy.velocity.dot(-offset.normalized()) >= LUNGE_SPEED:
				sim.tap()
				parry_ready = false
		if distance < best:
			best = distance
			nearest = enemy
	return nearest != null and sim.launch(sim.position.direction_to(nearest.position), 1.0)
