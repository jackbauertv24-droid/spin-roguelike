extends SceneTree

const T := preload("res://scripts/tuning.gd")
const Sim := preload("res://scripts/physics_sim.gd")
const Enemy := preload("res://scripts/enemy.gd")
const Gesture := preload("res://scripts/input_controller.gd")
const Balance := preload("res://tests/balance_sim.gd")
const Main := preload("res://scenes/main.tscn")
const DT := 1.0 / T.HZ

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	test_gestures()
	test_launch_and_bounce()
	test_parry()
	test_weapons()
	test_spawns_and_waves()
	test_scene_flow()
	test_balance()
	test_idle_after_drafts()
	print("M1 tests: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", message)

func fresh() -> Sim:
	var sim := Sim.new(42)
	sim.enemies.clear()
	sim.weapons.clear()
	sim.zap_cd.clear()
	return sim

func test_gestures() -> void:
	var input := Gesture.new()
	input.press(3, Vector2.ZERO, 0.0)
	input.press(4, Vector2.LEFT, 0.0)
	input.drag(4, Vector2(100, 0))
	expect(input.release(4, Vector2.ZERO, 0.0) == Gesture.Action.NONE, "extra pointer is ignored")
	expect(input.release(3, Vector2(23.99, 0), 0.25) == Gesture.Action.TAP, "tap duration is inclusive")
	input.press(3, Vector2.ZERO, 0.0)
	expect(input.release(3, Vector2.ZERO, 0.25001) == Gesture.Action.NONE, "long hold does nothing")
	input.press(3, Vector2.ZERO, 0.0)
	input.drag(3, Vector2(24, 0))
	expect(input.release(3, Vector2.ZERO, 0.1) == Gesture.Action.NONE, "24 px locks pull even after returning")
	input.press(3, Vector2.ZERO, 0.0)
	input.drag(3, Vector2(50, 0))
	expect(input.release(3, Vector2(27.99, 0), 0.1) == Gesture.Action.NONE, "below 28 px cancels")
	input.press(3, Vector2.ZERO, 0.0)
	input.drag(3, Vector2(28, 0))
	expect(input.aiming(), "28 px shows aim")
	expect(input.release(3, Vector2(28, 0), 0.8) == Gesture.Action.LAUNCH, "28 px launches")
	expect(input.strength() == 0.0 and input.direction() == Vector2.LEFT, "minimum pull has zero strength and reverses drag")
	input.press(3, Vector2.ZERO, 0.0)
	input.drag(3, Vector2(200, 0))
	expect(input.strength() == 1.0, "strength caps at 180 px")
	expect(input.release(3, Vector2(200, 0), 0.1, true) == Gesture.Action.NONE, "system cancellation consumes pull")

func test_launch_and_bounce() -> void:
	var sim := fresh()
	var pot := Enemy.new(T.Enemy.POT, T.CENTER + Vector2(71, 0))
	pot.age = T.SPAWN_GRACE
	sim.enemies.append(pot)
	expect(Sim.body_damage(3500.0, Sim.launch_speed(3500.0, 1.0)) == 81.0, "full starting launch deals 81 damage on immediate impact")
	expect(sim.launch(Vector2.RIGHT, 1.0) and not sim.launch(Vector2.RIGHT, 1.0), "launch starts cooldown")
	sim.frame(DT)
	expect(sim.kills == 1 and sim.enemies.is_empty(), "starting full launch shatters a nearby Pot")
	expect(sim.launch_cd == 0.0 and sim.launch(Vector2.UP, 1.0), "kill makes launch immediately available")
	expect(is_equal_approx(sim.rpm, 3850.0 - 140.0 * DT), "shatter-through grants RPM and skips contact damage")
	sim = fresh()
	pot = Enemy.new(T.Enemy.POT, T.CENTER + Vector2.UP * T.INITIAL_RING)
	pot.age = T.SPAWN_GRACE
	sim.enemies.append(pot)
	sim.launch(Vector2.UP, 1.0)
	for tick in T.HZ:
		sim.frame(DT)
		if pot.hp < T.ENEMY_HP[T.Enemy.POT]:
			break
	expect(sim.kills == 1 and sim.launch_cd == 0.0,
		"starting full launch from center shatters a Pot at the initial spawn radius")
	var wall := Sim.bounce(T.CENTER + Vector2(320, 0), Vector2(500, 17), 38.0, 0.82)
	expect(is_equal_approx(wall[0].distance_to(T.CENTER) + 38.0, 296.0), "wall clamps the full player circle")
	expect(wall[1].is_equal_approx(Vector2(-410, 17)), "wall reflects normal velocity and keeps tangent")
	wall = Sim.bounce(T.CENTER + Vector2(295, 0), Vector2(-20, 0), 42.0, 0.70)
	expect(wall[0].distance_to(T.CENTER) <= 254.0 and wall[1] == Vector2(-20, 0), "inbound Saw clamps without reflection")

func test_parry() -> void:
	var sim := fresh()
	sim.tap()
	expect(sim.parry_active == 0.28 and sim.parry_cd == 0.65, "tap starts the 0.28 s active window")
	for index in 16:
		sim.frame(DT)
	expect(sim.parry_active > 0.0 and sim.rpm > 3400.0, "window stays open after 16 frames")
	sim.frame(DT)
	expect(sim.parry_active == 0.0 and is_equal_approx(sim.rpm, 3300.0 - 17 * DT * 140.0), "unspent window charges 200 RPM once")
	var rpm := sim.rpm
	sim.tap()
	expect(sim.rpm == rpm and sim.parry_active == 0.0, "cooldown tap costs nothing")

	sim = fresh()
	var saw := Enemy.new(T.Enemy.SAW, T.CENTER + Vector2(75, 0))
	sim.enemies.append(saw)
	sim.tap()
	sim.clash(saw)
	expect(sim.parries == 1 and sim.rpm == 4400.0 and sim.parry_cd == 0.20, "active clash grants 900 RPM and cuts cooldown")
	expect(saw.velocity.is_equal_approx(Vector2(620, 0)) and sim.velocity.is_equal_approx(Vector2(-260, 0)), "parry knocks both tops apart")
	var tick := sim.ticks
	for index in 3:
		sim.frame(DT)
	expect(sim.hitstop == 0.0 and sim.ticks == tick and sim.rpm == 4400.0, "50 ms hit-stop freezes the clock and drain")

	for elapsed in [0.06, 0.06001]:
		sim = fresh()
		saw = Enemy.new(T.Enemy.SAW, T.CENTER + Vector2(75, 0))
		sim.enemies.append(saw)
		sim.clash(saw)
		expect(sim.rpm == 2850.0 and sim.contact_iframe == 0.38, "unparried Saw contact costs 650 RPM")
		sim.sim_time = elapsed
		sim.tap()
		if elapsed == 0.06:
			expect(sim.parries == 1 and sim.rpm == 4400.0, "inclusive grace restores loss and adds parry reward")
		else:
			expect(sim.parries == 0 and sim.rpm == 2850.0 and sim.parry_active > 0.0, "a late tap starts a new active window")

func test_weapons() -> void:
	for kind in [T.Weapon.SCYTHE, T.Weapon.CLEAVER, T.Weapon.TESLA]:
		var sim := fresh()
		var pot := Enemy.new(T.Enemy.POT, T.CENTER + Vector2(float(T.WEAPON_OFFSET[kind]), 0))
		pot.hp = 1.0
		pot.age = T.SPAWN_GRACE
		sim.enemies.append(pot)
		sim.add_weapon(kind)
		sim.launch(Vector2.UP, 1.0)
		sim.check_weapons(DT)
		var bonus := 120.0 if kind == T.Weapon.SCYTHE else 0.0
		expect(sim.kills == 1 and sim.launch_cd == 0.0 and sim.rpm == 3850.0 + bonus, "weapon %d kills, awards RPM and refunds launch" % kind)
		sim.frame(DT)
		sim.enemies.clear()
		for tick in ceili(T.ACTIVE_WEAPON_REWARD_WINDOW * T.HZ):
			sim.frame(DT)
		pot.hp = 1.0
		pot.position = sim.position + sim.socket_direction(0) * float(T.WEAPON_OFFSET[kind])
		pot.blade_cd[0] = 0.0
		sim.enemies.append(pot)
		var rpm := sim.rpm
		sim.check_weapons(DT)
		expect(sim.kills == 2 and is_equal_approx(sim.rpm - rpm,
			(350.0 + bonus) * T.PASSIVE_WEAPON_REWARD_MULT),
			"weapon %d awards reduced RPM after the window expires" % kind)
	var tesla := fresh()
	var near := Enemy.new(T.Enemy.SAW, T.CENTER + Vector2(150, 0))
	var far := Enemy.new(T.Enemy.SAW, T.CENTER + Vector2(170, 0))
	for enemy in [far, near]:
		enemy.age = T.SPAWN_GRACE
		tesla.enemies.append(enemy)
	near.velocity = Vector2(250, 0)
	tesla.add_weapon(T.Weapon.TESLA)
	tesla.check_weapons(DT)
	expect(near.hp < 240.0 and far.hp == 240.0 and near.slow == 0.20 and is_equal_approx(near.velocity.length(), 150.0), "Tesla picks nearest and applies 40% slow")

func test_spawns_and_waves() -> void:
	var sim := Sim.new(42)
	var mirror := Sim.new(42)
	for index in 120:
		sim.frame(DT)
		mirror.frame(DT)
	expect(sim.rpm == mirror.rpm and sim.position == mirror.position
		and sim.enemies[0].position == mirror.enemies[0].position, "same seed and inputs produce identical simulation")
	sim = Sim.new(42)
	expect(sim.enemies.size() == 3 and sim.weapons.size() == 1, "run begins with three Pots and one weapon")
	for wave in T.WAVE_COUNT:
		sim = fresh()
		sim.wave = wave
		sim.frame(DT)
		expect(is_equal_approx(sim.rpm, 3500.0 - float(T.DRAIN[wave]) * DT), "wave %d drains at configured rate" % (wave + 1))
	expect(Sim.drain_rate(0, 10000.0) == 140.0 and Sim.drain_rate(0, 10001.0) == 260.0, "extra bleed applies strictly above 10,000 RPM")
	sim = fresh()
	for tick in [96, 192, 288]:
		sim.ticks = tick
		sim.process_spawns()
	expect(sim.enemies.size() == 4, "every third Wave 1 Pot event doubles")
	sim.ticks = 599
	sim.process_spawns()
	expect(sim.enemies.size() == 4, "no Saw before 10 seconds")
	sim.ticks = 600
	sim.process_spawns()
	expect(sim.enemies.size() == 5 and sim.enemies.back().kind == T.Enemy.SAW, "first Saw spawns at 10 seconds")
	sim = fresh()
	sim.position += Vector2(250, 0)
	for index in 20:
		sim.spawn(T.Enemy.SAW)
	expect(sim.enemies.size() == 4, "Saw cap")
	for index in 20:
		sim.spawn(T.Enemy.POT)
	expect(sim.enemies.size() == 14, "global enemy cap")
	var legal := true
	for enemy in sim.enemies:
		var ring := minf(T.SPAWN_RING, T.BOWL_RADIUS - enemy.radius)
		legal = legal and is_equal_approx(enemy.position.distance_to(T.CENTER), ring)
		legal = legal and enemy.position.distance_to(sim.position) >= 140.0 and enemy.spawning()
	expect(legal, "spawn ring, player exclusion and spawn grace")

	sim = Sim.new(42)
	for wave in T.WAVE_COUNT:
		for index in T.WAVE_TIME * T.HZ:
			# Keep the integration run alive while leaving normal spawning and combat active.
			sim.change_rpm(T.MAX_RPM)
			while sim.hitstop > 0.0:
				sim.frame(DT)
			sim.frame(DT)
		expect(sim.ticks == (wave + 1) * 1800, "wave %d ends on its exact tick" % (wave + 1))
		if wave < 2:
			var rpm := sim.rpm
			sim.frame(DT)
			expect(sim.phase == T.Phase.DRAFT and sim.rpm == rpm, "draft pauses simulation and drain")
			sim.rpm = 3000.0
			sim.pick(sim.weapons[0])
			expect(sim.phase == T.Phase.PLAY and sim.weapons.size() == wave + 2
				and sim.rpm == 3500.0 and sim.contact_iframe >= 0.35, "draft accepts duplicate and gives RPM and grace")
	expect(sim.phase == T.Phase.END and sim.won and sim.enemies.is_empty(), "victory shatters survivors")

func test_scene_flow() -> void:
	var game := Main.instantiate()
	root.add_child(game)
	expect(game.hud.timer_label.text == "1:30" and game.sim.enemies.size() == 3, "main scene drops directly into play")
	# Feed events through the viewport so GUI routing is exercised as well.
	touch(Vector2(300, 990), true)
	touch(Vector2(350, 990), false)
	expect(game.sim.launch_cd == T.LAUNCH_COOLDOWN and game.sim.velocity.x < 0.0, "viewport touch launches")
	game.sim.ticks = 1799
	game._physics_process(DT)
	game.refresh(0.0)
	expect(game.hud.draft.visible, "wave boundary opens draft")
	touch(Vector2(360, 600), true)
	touch(Vector2(360, 600), false)
	expect(game.sim.wave == 1 and game.sim.weapons[1] == T.Weapon.CLEAVER, "modal intercepts tap and equips center card")
	game.sim.change_rpm(-T.MAX_RPM)
	for index in 22:
		game._physics_process(DT)
	game.refresh(0.0)
	expect(game.hud.end_screen.visible and game.hud.end_title.text == "TOPPLED!", "defeat animates into end screen")
	touch(T.RESTART_CENTER, true)
	touch(T.RESTART_CENTER, false)
	expect(game.sim.phase == T.Phase.END, "guard blocks immediate restart")
	for index in 22:
		game._physics_process(DT)
	touch(T.RESTART_CENTER, true)
	touch(T.RESTART_CENTER, false)
	expect(game.sim.phase == T.Phase.PLAY and game.sim.ticks == 0
		and game.sim.rpm == 3500.0 and game.sim.enemies.size() == 3, "restart resets in the same input event")
	mouse_button(MOUSE_BUTTON_RIGHT, true)
	mouse_button(MOUSE_BUTTON_RIGHT, false)
	expect(game.sim.parry_active == 0.0, "right mouse click is ignored")
	mouse_button(MOUSE_BUTTON_LEFT, true)
	mouse_button(MOUSE_BUTTON_LEFT, false)
	expect(game.sim.parry_active == T.PARRY_WINDOW, "left mouse click becomes a tap")
	game.free()

func touch(point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.pressed = down
	root.push_input(event, true)

func mouse_button(button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	event.position = root.get_final_transform() * Vector2(100, 100)
	event.global_position = event.position
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func test_balance() -> void:
	var idle_defeats := 0
	var active_wins := 0
	var late_overdrive := 0
	for row in Balance.run():
		expect(row.finished, "balance run reached victory or defeat")
		if row.active:
			expect(row.launches > 0, "active bot launched")
			active_wins += int(row.survived)
			if row.first_overdrive_wave >= 2:
				late_overdrive += 1
		else:
			expect(row.peak < T.OVERDRIVE_RPM and row.overdrive == 0.0, "idle bot never reaches Overdrive")
			idle_defeats += int(not row.survived and row.elapsed < T.WAVE_TIME * T.WAVE_COUNT)
	expect(idle_defeats * 2 > Balance.SEEDS.size(), "idle topples before 90 seconds in most seeds")
	expect(active_wins * 2 > Balance.SEEDS.size(), "active bot wins in most seeds")
	expect(late_overdrive > 0, "active play can first reach Overdrive during waves 2–3")

	var sim := fresh()
	var saw := Enemy.new(T.Enemy.SAW, T.CENTER + Vector2(110, 0))
	saw.age = T.SPAWN_GRACE
	saw.velocity = Vector2.LEFT * T.SAW_LUNGE
	sim.enemies.append(saw)
	expect(Balance.drive(sim) and sim.parry_active == T.PARRY_WINDOW,
		"active policy launches and taps against a nearby incoming Saw")
	for frame in ceili(T.PARRY_WINDOW * T.HZ):
		sim.frame(DT)
	expect(sim.parries == 1, "active policy parries the incoming Saw in a controlled encounter")

func test_idle_after_drafts() -> void:
	for draft in range(1, T.WAVE_COUNT):
		var defeats := 0
		for seed in Balance.SEEDS:
			var sim := Sim.new(seed)
			sim.enemies.clear()
			# Stage a starting-RPM draft entry with the normal starter and earlier picks.
			for wave in draft:
				sim.ticks = (wave + 1) * T.WAVE_TIME * T.HZ
				sim.phase = T.Phase.DRAFT
				sim.rpm = T.START_RPM
				sim.pick(T.Weapon.CLEAVER)
			var row := Balance.finish(sim, false)
			expect(row.finished and row.peak < T.OVERDRIVE_RPM,
				"idle after draft %d never reaches Overdrive (seed %d)" % [draft, seed])
			defeats += int(row.finished and not row.survived)
		print("Idle after draft %d: %d/%d toppled" % [draft, defeats, Balance.SEEDS.size()])
		expect(defeats * 2 > Balance.SEEDS.size(), "idle after draft %d topples in most seeds" % draft)
