extends SceneTree

const T := preload("res://scripts/tuning.gd")
const Sim := preload("res://scripts/physics_sim.gd")
const Enemy := preload("res://scripts/enemy.gd")
const Gesture := preload("res://scripts/input_controller.gd")
const Balance := preload("res://tests/balance_sim.gd")
const Main := preload("res://scenes/main.tscn")
const RunSeed := preload("res://scripts/run_seed.gd")
const DT := 1.0 / T.HZ

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	test_gestures()
	test_seed_selection()
	test_seed_replay()
	test_qa_hooks()
	test_launch_and_bounce()
	test_parry()
	test_weapons()
	test_spawns_and_waves()
	test_hazards()
	test_hazard_hints()
	test_hazard_rpm_spacing()
	test_boss_mechanics()
	test_builds()
	test_new_weapons()
	test_alloy_effects()
	test_scene_flow()
	test_tutorial()
	test_share_fallback_status()
	test_draft_badges()
	test_cores_and_meta()
	test_game_feel_and_pools()
	test_aim_forecast()
	test_opening_assist()
	test_life_feedback()
	test_aim_markers()
	test_onboarding_and_end_cores()
	test_balance()
	var bowl_one_rates := Balance.run_bowl_one()
	expect(Balance.BOWL_ONE_SEED_COUNT >= 30, "Bowl 1 difficulty runs at least 30 seeds")
	expect(bowl_one_rates.average >= 0.70 and bowl_one_rates.average <= 0.85,
		"average bot clears Bowl 1 on 70–85% of seeds")
	expect(bowl_one_rates.novice >= 0.25 and bowl_one_rates.novice <= 0.40,
		"novice bot clears Bowl 1 on 25–40% of seeds")
	test_multi_core_balance()
	test_idle_after_drafts()
	print("T28 tests: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", message)

func expect_frozen_ticks(sim: Sim, count: int, action: String) -> void:
	var tick := sim.ticks
	var rpm := sim.rpm
	for index in count:
		sim.frame(DT)
		expect(sim.ticks == tick and sim.rpm == rpm, "%s freezes tick %d" % [action, index + 1])
	sim.frame(DT)
	expect(sim.ticks == tick + 1, "%s resumes after %d frozen ticks" % [action, count])

func fresh() -> Sim:
	var sim := Sim.new(42)
	sim.hazards.clear()
	sim.enemies.clear()
	sim.weapons.fill(Sim.NO_WEAPON)
	sim.socket_tier.fill(0)
	sim.refresh_build()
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
	expect(is_equal_approx(sim.rpm, 3800.0 - T.DRAIN[0] * DT), "shatter-through grants RPM and skips contact damage")
	sim = fresh()
	pot = Enemy.new(T.Enemy.POT, T.CENTER + Vector2.UP * T.INITIAL_RING)
	pot.age = T.SPAWN_GRACE
	sim.enemies.append(pot)
	sim.launch(Vector2.UP, 1.0)
	for tick in T.HZ:
		sim.frame(DT)
		if pot.hp < T.ENEMY_HP[0][T.Enemy.POT]:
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
	expect(sim.parry_active == 0.0 and is_equal_approx(sim.rpm, 3300.0 - 17 * DT * T.DRAIN[0]), "unspent window charges 200 RPM once")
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
	expect_frozen_ticks(sim, 3, "standard Spark-Parry")

	for elapsed in [0.06, 0.06001]:
		sim = fresh()
		saw = Enemy.new(T.Enemy.SAW, T.CENTER + Vector2(75, 0))
		sim.enemies.append(saw)
		sim.clash(saw)
		expect(sim.rpm == 2950.0 and sim.contact_iframe == 0.38, "unparried Saw contact costs 550 RPM")
		sim.sim_time = elapsed
		sim.tap()
		if elapsed == 0.06:
			expect(sim.parries == 1 and sim.rpm == 4400.0, "inclusive grace restores loss and adds parry reward")
		else:
			expect(sim.parries == 0 and sim.rpm == 2950.0 and sim.parry_active > 0.0, "a late tap starts a new active window")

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
		expect(sim.kills == 1 and sim.launch_cd == 0.0 and sim.rpm == 3800.0 + bonus, "weapon %d kills, awards RPM and refunds launch" % kind)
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
			(300.0 + bonus) * T.PASSIVE_WEAPON_REWARD_MULT),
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
	expect(near.hp < 240.0 and far.hp == T.ENEMY_HP[0][T.Enemy.SAW] and near.slow == 0.20 and is_equal_approx(near.velocity.length(), 150.0), "Tesla picks nearest and applies 40% slow")

func test_spawns_and_waves() -> void:
	var sim := Sim.new(42)
	var mirror := Sim.new(42)
	for index in 120:
		sim.frame(DT)
		mirror.frame(DT)
	expect(sim.rpm == mirror.rpm and sim.position == mirror.position
		and sim.enemies[0].position == mirror.enemies[0].position, "same seed and inputs produce identical simulation")
	sim = Sim.new(42)
	expect(sim.enemies.size() == 3 and sim.weapons.count(Sim.NO_WEAPON) == 5, "run begins with three Pots and one weapon")
	for wave in T.WAVE_COUNT:
		sim = fresh()
		sim.wave = wave
		sim.frame(DT)
		expect(is_equal_approx(sim.rpm, 3500.0 - float(T.DRAIN[wave]) * DT), "wave %d drains at configured rate" % (wave + 1))
	expect(Sim.drain_rate(0, 10000.0) == 135.0 and Sim.drain_rate(0, 10001.0) == 295.0, "extra bleed applies strictly above 10,000 RPM")
	sim = fresh()
	for tick in [96, 192, 288]:
		sim.ticks = tick
		sim.process_spawns()
	expect(sim.enemies.size() == 4, "every third Wave 1 Pot event doubles")
	sim.ticks = 539
	sim.process_spawns()
	expect(sim.enemies.size() == 4, "no Saw before 9 seconds")
	sim.ticks = 540
	sim.process_spawns()
	expect(sim.enemies.size() == 5 and sim.enemies.back().kind == T.Enemy.SAW, "first Saw spawns at 9 seconds")
	sim = fresh()
	sim.position += Vector2(250, 0)
	for index in 20:
		sim.spawn(T.Enemy.SAW)
	expect(sim.enemies.size() == 5, "Saw cap")
	for index in 20:
		sim.spawn(T.Enemy.POT)
	expect(sim.enemies.size() == 16, "global enemy cap")
	var legal := true
	for enemy in sim.enemies:
		var ring := minf(T.SPAWN_RING, T.BOWL_RADIUS - enemy.radius)
		legal = legal and is_equal_approx(enemy.position.distance_to(T.CENTER), ring)
		legal = legal and enemy.position.distance_to(sim.position) >= 140.0 and enemy.spawning()
	expect(legal, "spawn ring, player exclusion and spawn grace")
	for wave in T.WAVE_COUNT:
		sim = fresh()
		sim.wave = wave
		for kind in [T.Enemy.POT, T.Enemy.SAW]:
			sim.spawn(kind)
			expect(sim.enemies.back().hp == T.ENEMY_HP[wave][kind], "new enemies use current wave HP")

	sim = Sim.new(42)
	var picks := 1
	for bowl in T.WAVE_COUNT:
		expect(sim.wave == bowl and sim.stage_ticks == 0 and sim.position == T.CENTER, "descent centers the player and starts the bowl clock")
		expect(sim.hazards.size() == T.HAZARD_LAYOUT[bowl].size(), "bowl has its curated hazards")
		expect(sim.enemies.size() == 3 and sim.enemies[0].hp == T.ENEMY_HP[bowl][T.Enemy.POT], "bowl starts with three stage-scaled Pots")
		sim.stage_ticks = T.MID_BOWL_TICK - 1
		sim.frame(DT)
		expect(sim.phase == T.Phase.DRAFT, "mid-bowl draft opens at twelve seconds")
		var pot_tick := sim.next_pot_tick
		var spin := sim.rpm
		var tick := sim.ticks
		sim.frame(DT)
		expect(sim.ticks == tick and sim.rpm == spin, "draft pauses simulation and drain")
		sim.pick(sim.draft_hand[0])
		picks += 1
		expect(is_equal_approx(sim.rpm, spin + T.DRAFT_RPM) and sim.contact_iframe >= T.DRAFT_GRACE, "draft gives RPM and grace")
		expect(sim.next_pot_tick == pot_tick, "mid-bowl draft preserves spawn clock")
		sim.stage_ticks = T.WAVE_TIME * T.HZ - 1
		var kills := sim.kills
		sim.frame(DT)
		var bosses := sim.live_bosses()
		expect(sim.boss_active and not sim.won and sim.kills == kills, "boss entrance clears horde without credit")
		expect(bosses.size() == (2 if bowl == 2 else 1) and bosses.size() == sim.enemies.size(), "only signature bosses remain")
		for boss in bosses:
			sim.hurt(boss, boss.hp)
			sim.resolve_boss_clear()
			if bowl == 2 and boss == bosses[0]:
				expect(sim.boss_active and not sim.won and bosses[1].unbound, "first Idol death unbinds the survivor")
		expect(sim.bosses_slain == bowl + 1, "only the full boss encounter counts as slain")
		if bowl < 2:
			expect(sim.post_boss_draft and sim.phase == T.Phase.DRAFT, "boss death opens descent draft")
			sim.pick(sim.draft_hand[0])
			picks += 1
	expect(sim.phase == T.Phase.END and sim.won and sim.enemies.is_empty() and picks == 6,
		"three boss clears win and the run grants exactly six acquisitions")

func test_scene_flow() -> void:
	var game := Main.instantiate()
	root.add_child(game)
	expect(game.hud.timer_label.text == "BOSS IN 0:24" and game.sim.enemies.size() == 3, "main scene drops directly into play")
	# Feed events through the viewport so GUI routing is exercised as well.
	touch(Vector2(300, 990), true)
	touch(Vector2(350, 990), false)
	expect(game.sim.weapon_reward_time == T.ACTIVE_WEAPON_REWARD_WINDOW and game.sim.velocity.x < 0.0, "viewport touch launches")
	game.sim.stage_ticks = T.MID_BOWL_TICK - 1
	game._physics_process(DT)
	game.refresh(0.0)
	expect(game.hud.draft.visible, "mid-bowl opens draft")
	expect(not game.hud.wave_label.visible and not game.hud.timer_label.visible and not game.hud.score_label.visible,
		"draft hides the top HUD behind its title")
	var selected := T.BLUEPRINT_CENTER + Sim.local_direction(5) * T.BLUEPRINT_RADIUS
	touch(selected, true)
	touch(selected, false)
	expect(game.sim.target_socket == 5, "blueprint tap selects empty wraparound socket")
	touch(T.REFORGE_RECT.get_center(), true)
	touch(T.REFORGE_RECT.get_center(), false)
	expect(game.sim.draft_rerolled, "modal reforge button routes through touch")
	var choice: int = game.sim.draft_hand[1]
	var owned: int = game.sim.weapons.find(choice)
	touch(Vector2(360, 600), true)
	touch(Vector2(360, 600), false)
	expect(game.sim.wave == 0 and (game.sim.socket_tier[owned] == 2 if owned >= 0 else game.sim.weapons[5] == choice),
		"weapon card tap fuses or equips in the chosen socket")
	game.refresh(0.0)
	expect(game.hud.wave_label.visible and game.hud.timer_label.visible and game.hud.score_label.visible,
		"top HUD returns after the draft pick")
	game.sim.start_boss()
	game.refresh(0.0)
	expect(game.hud.boss_label.text == "BONE REGENT" and game.hud.boss_bar.value == 1.0
		and game.hud.boss_bar.visible and not game.hud.timer_label.visible, "duel replaces the timer with the boss health bar")
	game.sim.change_rpm(-T.MAX_RPM)
	for index in 22:
		game._physics_process(DT)
	game.refresh(0.0)
	expect(game.hud.end_screen.visible and game.hud.end_title.text == "TOPPLED!", "defeat animates into end screen")
	expect(game.hud.end_seed.text == "SEED  %d" % game.sim.run_seed, "end screen shows its run seed")
	expect(not game.hud.wave_label.visible and not game.hud.timer_label.visible and not game.hud.score_label.visible
		and not game.hud.boss_bar.visible and not game.hud.boss_label.visible, "end modal hides the top HUD")
	var stats: Rect2 = game.hud.end_stats.get_global_rect()
	var title: Rect2 = game.hud.end_title.get_global_rect()
	var clear := title.end.y < stats.position.y
	var sockets := 0
	for child in game.hud.end_icons.get_children():
		if child is Button:
			sockets += 1
			clear = clear and child.get_global_rect().position.y >= stats.end.y + 10.0
	expect(sockets == T.SOCKETS.size() and clear, "end stats fit between the title and all six sockets")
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

func test_draft_badges() -> void:
	var game := Main.instantiate()
	root.add_child(game)
	for pair in T.ALLOYS:
		var sim := fresh()
		sim.add_weapon(pair[0])
		sim.open_draft()
		var unrelated := (int(pair[0]) + 1) % T.Weapon.size()
		if unrelated == pair[1]:
			unrelated = (unrelated + 1) % T.Weapon.size()
		sim.draft_hand.assign([pair[0], pair[1], unrelated])
		game.hud.update_draft(sim, game.art)
		expect(game.hud.cards[0].badge.text.begins_with("* FUSE"), "duplicate offer shows a fusion badge")
		expect(game.hud.cards[1].badge.text.begins_with("+ "), "adjacent partner offer shows an Alloy badge")
		expect(not game.hud.cards[2].badge.visible, "unrelated offer hides the badge")
		for index in [0, 1]:
			var badge: Label = game.hud.cards[index].badge
			var font := badge.get_theme_font("font")
			var supported := true
			for character in badge.text:
				supported = supported and font.has_char(character.unicode_at(0))
			expect(supported, "badge text uses glyphs present in the default font")
			expect(badge.get_minimum_size().x <= T.CARD_BADGE.size.x, "badge text fits its card")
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
	var wins := {"idle": 0, "simple": 0, "skilled": 0}
	var overdrive := 0
	var simple_boss_one := 0
	var fight_totals := [0.0, 0.0, 0.0]
	var fight_counts := [0, 0, 0]
	var fusion := 0
	var alloy := 0
	for row in Balance.run():
		expect(row.finished, "balance run reached victory or defeat")
		wins[row.bot] += int(row.survived)
		if row.bot == "idle":
			expect(row.bosses == 0, "idle never kills Boss 1")
			expect(row.peak < T.OVERDRIVE_RPM and row.overdrive == 0.0, "idle never reaches Overdrive")
		else:
			expect(row.launches > 0, "combat bot launched")
		if row.bot == "simple":
			simple_boss_one += int(row.boss_one)
		if row.bot == "skilled":
			expect(row.fight_times.size() == row.bosses, "every slain boss has an active duration")
			for index in row.fight_times.size():
				fight_totals[index] += row.fight_times[index]
				fight_counts[index] += 1
			expect(not row.survived or row.bosses == 3, "skilled wins require three boss kills")
			overdrive += int(row.peak >= T.OVERDRIVE_RPM)
			fusion += int(row.fusion > 0)
			alloy += int(row.alloy > 0)
	expect(wins.idle == 0, "idle clears 0/12")
	expect(wins.simple <= 6, "simple clears at most 6/12")
	expect(wins.skilled >= 9, "skilled clears at least 9/12")
	expect(wins.skilled >= wins.simple + 4, "skilled wins at least four more seeds than simple")
	expect(simple_boss_one >= 8, "simple reaches Boss 1 in at least eight seeds")
	for index in T.WAVE_COUNT:
		expect(fight_counts[index] > 0 and fight_totals[index] / fight_counts[index] >= 3.5,
			"skilled Boss %d fights average at least 3.5 seconds" % (index + 1))
	expect(overdrive >= 6, "skilled reaches Overdrive on at least six seeds")
	expect(fusion >= 8, "skilled fuses on at least eight seeds")
	expect(alloy >= 8, "skilled forges an Alloy on at least eight seeds")

	var sim := fresh()
	var saw := target(sim, Vector2(110, 0))
	saw.velocity = Vector2.LEFT * T.SAW_LUNGE
	expect(Balance.drive(sim) and sim.parry_active == T.PARRY_WINDOW,
		"simple policy launches and taps against a nearby incoming Saw")
	for frame in ceili(T.PARRY_WINDOW * T.HZ):
		sim.frame(DT)
	expect(sim.parries == 1, "simple policy parries the incoming Saw")

func test_idle_after_drafts() -> void:
	for wave in range(1, T.WAVE_COUNT):
		var defeats := 0
		for seed in Balance.SEEDS:
			var row := Balance.staged(seed, wave)
			expect(row.finished and row.peak < T.OVERDRIVE_RPM,
				"staged idle Bowl %d never reaches Overdrive (seed %d)" % [wave + 1, seed])
			defeats += int(row.finished and not row.survived)
		print("Staged idle Bowl %d: %d/%d toppled" % [wave + 1, defeats, Balance.SEEDS.size()])
		expect(defeats >= 10, "staged idle Bowl %d topples in at least ten seeds" % (wave + 1))

func target(sim: Sim, offset: Vector2, hp := 500.0) -> Enemy:
	var enemy := Enemy.new(T.Enemy.SAW, sim.position + offset)
	enemy.age = T.SPAWN_GRACE
	enemy.hp = hp
	sim.enemies.append(enemy)
	return enemy

func fuse(sim: Sim, kind: int) -> void:
	sim.open_draft()
	sim.draft_hand[0] = kind
	sim.pick(kind)

func test_builds() -> void:
	var sim := fresh()
	sim.add_weapon(T.Weapon.SCYTHE, 0)
	sim.add_weapon(T.Weapon.TESLA, 3)
	expect(sim.balanced_gyro and sim.eccentricity == 0.0 and sim.drain_multiplier() == 0.85,
		"opposite equal weapons activate Balanced Gyro")
	fuse(sim, T.Weapon.SCYTHE)
	expect(sim.balanced_gyro and sim.weapons[0] == T.Weapon.SCYTHE and sim.socket_tier[0] == 2,
		"fusing in place preserves the 0.50 mass threshold")
	for attempt in 20:
		expect(not sim.roll_hand().has(T.Weapon.SCYTHE), "Tier II weapon retires from the pool")
	sim.open_draft()
	expect(sim.target_socket == 1 and sim.draft_hand.size() == 3
		and sim.draft_hand.count(sim.draft_hand[0]) == 1 and sim.draft_hand[1] != sim.draft_hand[2], "draft offers distinct cards and targets lowest empty socket")
	var hand := sim.draft_hand.duplicate()
	hand.sort()
	sim.rpm = T.REFORGE_FLOOR
	sim.reforge()
	expect(sim.rpm == T.REFORGE_FLOOR and not sim.draft_rerolled, "Reforge requires RPM strictly above the floor")
	sim.rpm = T.START_RPM
	sim.reforge()
	sim.reforge()
	var current := sim.draft_hand.duplicate()
	current.sort()
	expect(current != hand and sim.rpm == T.START_RPM - T.REFORGE_COST, "Reforge changes offer set once")
	for alloy in T.ALLOYS.size():
		sim = fresh()
		var pair: Array = T.ALLOYS[alloy]
		sim.add_weapon(pair[0], 0)
		sim.add_weapon(pair[1], 5)
		expect(sim.alloy_edges[5] == alloy and sim.alloy_strength[alloy] == 1.0,
			"alloy %d activates across socket wrap" % alloy)
		fuse(sim, pair[0])
		fuse(sim, pair[1])
		expect(sim.alloy_strength[alloy] == T.MASTERWORK, "alloy %d becomes Masterwork" % alloy)
	sim = fresh()
	sim.add_weapon(T.Weapon.ANCHOR)
	sim.add_weapon(T.Weapon.CLEAVER)
	expect(sim.eccentricity > 0.0 and sim.drain_multiplier() > 1.0 and sim.weapon_base() > 40.5,
		"stacking mass increases eccentricity, drain and weapon damage")
	sim.frame(DT)
	expect(sim.velocity.length() > 0.0, "imbalance applies precession acceleration")
	sim = fresh()
	for slot in T.SOCKETS:
		sim.open_draft()
		sim.draft_hand[0] = slot
		sim.pick(slot)
	expect(sim.weapons == [0, 1, 2, 3, 4, 5], "six distinct weapons fill the whole rim")

func test_new_weapons() -> void:
	var sim := fresh()
	sim.add_weapon(T.Weapon.ANCHOR)
	var saw := target(sim, Vector2(T.WEAPON_OFFSET[T.Weapon.ANCHOR], 0))
	sim.velocity = Vector2.RIGHT * T.ANCHOR_SPEED
	var damage := sim.weapon_base() * 2.20
	sim.check_weapons(DT)
	expect(is_equal_approx(saw.hp, 500.0 - damage) and saw.velocity.x > 540.0, "Anchor scales with speed and mass")
	sim = fresh()
	sim.add_weapon(T.Weapon.HOOK)
	fuse(sim, T.Weapon.HOOK)
	saw = target(sim, Vector2(80, 0))
	sim.check_weapons(DT)
	expect(saw.velocity.x == -420 and saw.slow == 0.25, "fused Hook pulls inward and slows")
	sim = fresh()
	sim.add_weapon(T.Weapon.BUCKLER)
	saw = target(sim, Vector2(54, 0))
	sim.parry_cd = 0.4
	sim.check_weapons(DT)
	expect(sim.rpm == 3518.0 and is_equal_approx(sim.parry_cd, 0.25) and saw.velocity.x == 480.0,
		"Buckler grants reduced passive RPM, cuts parry cooldown and deflects")
	sim = fresh()
	sim.add_weapon(T.Weapon.FROST)
	sim.check_weapons(DT)
	expect(sim.socket_cd[0] == 0.0, "Frost waits for a target")
	fuse(sim, T.Weapon.FROST)
	saw = target(sim, Vector2(150, 0))
	sim.check_weapons(DT)
	expect(saw.slow == 0.95 and saw.slow_speed == 0.35 and saw.hp < 500.0, "fused Frost pulses and slows")
	sim = fresh()
	sim.add_weapon(T.Weapon.CENSER)
	saw = target(sim, Vector2(68, 0))
	sim.check_weapons(DT)
	var hp := saw.hp
	sim.hurt(saw, 10.0)
	expect(saw.hp == hp - 12.0 and saw.corrosion == 2.5, "Corrosion amplifies body damage")
	sim.tick_statuses(DT)
	expect(saw.hp < hp - 12.0, "Corrosion ticks for damage")
	sim = fresh()
	sim.add_weapon(T.Weapon.INFERNO)
	saw = target(sim, Vector2(90, 0))
	sim.check_weapons(DT)
	expect(is_equal_approx(saw.hp, 500.0 - sim.weapon_damage(T.Weapon.INFERNO)),
		"overlapping Inferno circles hit once")
	sim = fresh()
	sim.add_weapon(T.Weapon.CHAKRAM)
	sim.check_weapons(DT)
	var shot := sim.projectiles[0]
	shot.position = T.CENTER + Vector2.RIGHT * (T.BOWL_RADIUS - shot.radius)
	shot.velocity = Vector2.RIGHT * T.CHAKRAM_SPEED
	sim.move_projectiles(DT)
	expect(shot.bounces == 0 and is_equal_approx(shot.velocity.x, -486.0), "Chakram ricochets with 0.90 restitution")
	sim = fresh()
	sim.add_weapon(T.Weapon.MORTAR)
	saw = target(sim, Vector2(100, 0))
	var second := target(sim, Vector2(70, 80))
	sim.check_weapons(DT)
	sim.move_projectiles(DT)
	expect(sim.projectiles.is_empty() and saw.hp < 500.0 and second.hp < 500.0, "Mortar detonates on contact and deals area damage")
	sim = fresh()
	sim.add_weapon(T.Weapon.DYNAMO)
	saw = target(sim, Vector2(-75, 0))
	sim.launch(Vector2.RIGHT, 1.0)
	expect(is_equal_approx(sim.velocity.x, Sim.launch_speed(T.START_RPM, 1.0) * 1.18) and saw.hp < 500.0,
		"Dynamo boosts Launch and blasts behind player")
	sim.parry(saw, Vector2.LEFT)
	expect(sim.rpm == T.START_RPM + T.PARRY_GAIN + 250.0, "Dynamo grants full bonus on parry")

func test_alloy_effects() -> void:
	var sim := fresh()
	sim.add_weapon(T.Weapon.SCYTHE, 0)
	sim.add_weapon(T.Weapon.CENSER, 5)
	var victim := target(sim, Vector2(110, 0), 1.0)
	var nearby := target(sim, Vector2(190, 0))
	var collateral := target(sim, Vector2(150, 0), 1.0)
	sim.corrode(victim, 0, 1.0)
	sim.corrode(collateral, 0, 1.0)
	var nova_count := [0]
	sim.nova.connect(func(_point: Vector2, _radius: float, _color: Color) -> void: nova_count[0] += 1)
	sim.hurt(victim, 10.0)
	expect(nova_count[0] == 1 and nearby.corrosion > 0.0 and sim.kills == 2
		and sim.rpm == T.START_RPM + T.ENEMY_REWARD[T.Enemy.SAW] * 1.2 + 20.0,
		"Reaper spreads Corrosion, grants gated RPM, and blocks recursive novas")
	sim = fresh()
	sim.add_weapon(T.Weapon.CLEAVER, 0)
	sim.add_weapon(T.Weapon.MORTAR, 1)
	sim.check_weapons(DT)
	expect(sim.projectiles.size() == 2, "Volcanic Barrage fires two shells")
	sim.socket_cd[1] = 1.0
	target(sim, Vector2(64, 0))
	sim.check_contact_weapon(0, T.CENTER + Vector2(64, 0))
	expect(is_equal_approx(sim.socket_cd[1], 0.70), "Cleaver shaves Mortar cooldown")
	sim = fresh()
	sim.add_weapon(T.Weapon.TESLA, 0)
	sim.add_weapon(T.Weapon.FROST, 1)
	var targets: Array[Enemy] = []
	for index in 5:
		targets.append(target(sim, Vector2(152 + index * 10, 0)))
		if index > 0:
			targets.back().apply_slow()
	sim.zap(0, Vector2(426, 600))
	expect(targets[0].hp < 500.0 and targets[1].hp < targets[0].hp and targets[3].hp < 500.0
		and targets[4].hp == 500.0 and targets[1].slow_speed == 0.45, "Superconductor chains and shatters")
	sim = fresh()
	sim.add_weapon(T.Weapon.HOOK, 0)
	sim.add_weapon(T.Weapon.ANCHOR, 5)
	var hooked := target(sim, Vector2(92, 0))
	sim.check_contact_weapon(0, T.CENTER + Vector2(92, 0))
	expect(hooked.hooked == 1.5, "Keelhaul Hook marks enemies")
	hooked.hp = sim.weapon_damage(T.Weapon.ANCHOR) * 1.5
	sim.check_contact_weapon(5, hooked.position)
	expect(sim.kills == 1 and sim.rpm == T.START_RPM + T.ENEMY_REWARD[T.Enemy.SAW],
		"Keelhaul Anchor executes for full RPM outside the reward window")
	sim = fresh()
	sim.add_weapon(T.Weapon.BUCKLER, 0)
	sim.add_weapon(T.Weapon.DYNAMO, 1)
	var saw := target(sim, Vector2(125, 0))
	sim.launch_cd = 0.5
	sim.parry(null, Vector2.UP)
	expect(sim.launch_cd == 0.0 and saw.hp < 500.0, "Solar Aegis triggers a shockwave on parry")
	sim.launch_cd = 0.5
	target(sim, Vector2(54, 0))
	var before := saw.hp
	sim.check_contact_weapon(0, T.CENTER + Vector2(54, 0))
	expect(sim.launch_cd == 0.0 and saw.hp < before, "Solar Aegis triggers on Buckler contact")
	sim = fresh()
	sim.add_weapon(T.Weapon.INFERNO, 0)
	sim.add_weapon(T.Weapon.CHAKRAM, 1)
	sim.check_weapons(DT)
	var ignited := sim.projectiles[0]
	expect(ignited.bounces == 2 and ignited.burn_dps > 0.0 and is_equal_approx(sim.socket_cd[1],
		sim.scaled_period(T.CHAKRAM_PERIOD) * 0.70), "Blazing Cyclone upgrades projectile and cadence")
	saw = target(sim, ignited.position - sim.position)
	sim.move_projectiles(DT)
	expect(saw.burn == 2.0, "ignited Chakram applies Burn")
	saw.position = sim.position + Vector2(90, 0)
	before = saw.hp
	sim.inferno(0, Vector2.RIGHT)
	expect(is_equal_approx(before - saw.hp, sim.weapon_damage(T.Weapon.INFERNO) * 1.40),
		"Inferno deals bonus damage to burning targets")

func test_hazards() -> void:
	var sim := Sim.new(42)
	sim.enemies.clear()
	var pillar := sim.hazards[0]
	var point: Vector2 = pillar.position
	sim.position = point + Vector2(50, 0)
	sim.velocity = Vector2.LEFT * 400.0
	sim.tick_hazards(DT)
	expect(is_equal_approx(sim.velocity.x, 460.0) and sim.rpm == T.START_RPM and pillar.pulse == 0.10,
		"pillar reflects the player with no RPM loss")
	var saw := target(sim, point + Vector2(50, 0) - sim.position)
	saw.velocity = Vector2.LEFT * 410.0
	sim.tick_hazards(DT)
	expect(saw.hp == 451.0 and saw.pillar_cd == 0.25 and is_equal_approx(saw.velocity.x, 389.5),
		"fast enemies take pinball damage and rebound")
	saw.position = point + Vector2(50, 0)
	sim.tick_hazards(DT)
	expect(saw.hp == 451.0, "pillar damage has a per-enemy cooldown")
	var shot := Sim.Projectile.new()
	shot.kind = T.Weapon.CHAKRAM
	shot.position = point + Vector2(32, 0)
	shot.velocity = Vector2.LEFT * 400.0
	shot.radius = 12.0
	shot.bounces = 2
	shot.ttl = 1.0
	expect(not sim.step_projectile(shot, DT) and shot.velocity.x > 0.0 and shot.bounces == 1,
		"Chakram spends a bounce on a pillar")
	shot.kind = T.Weapon.MORTAR
	shot.position = point + Vector2(32, 0)
	shot.velocity = Vector2.LEFT * 400.0
	shot.tier = 1
	expect(sim.step_projectile(shot, DT), "Mortar detonates on a pillar")

	sim.enemies.clear()
	sim.position = sim.hazards[2].position
	sim.velocity = Vector2.ZERO
	sim.tick_hazards(DT)
	expect(is_equal_approx(sim.rpm, T.START_RPM - 110.0 * DT)
		and sim.oil_traction(sim.position, T.PLAYER_RADIUS, 0.15) == 0.15, "oil reduces traction and taxes slow spin")
	sim.velocity = Vector2.RIGHT * 250.0
	var spin := sim.rpm
	sim.tick_hazards(DT)
	expect(sim.rpm == spin, "fast tops hydroplane without the tar penalty")

	sim = Sim.new(42)
	sim.wave = 2
	sim.clear_arena()
	sim.start_bowl()
	sim.enemies.clear()
	point = sim.hazards[0].position
	sim.position = point + Vector2(45, 0)
	saw = target(sim, point + Vector2(30, 0) - sim.position)
	sim.tick_hazards(DT)
	expect(is_equal_approx(sim.velocity.x, -210.0 * DT) and is_equal_approx(saw.velocity.x, -165.0 * DT)
		and is_equal_approx(sim.rpm, T.START_RPM - 180.0 * DT), "magnet pulls both tops and drains RPM in the core")
	var vent := sim.hazards[2]
	point = vent.position
	sim.position = point + Vector2(0, 20)
	saw.position = point + Vector2(0, -20)
	sim.sim_time = 1.8
	spin = sim.rpm
	sim.tick_hazards(DT)
	expect(not vent.erupting and sim.rpm == spin and saw.hp == 500.0, "vent warning precedes damage")
	sim.sim_time = 2.4
	sim.tick_hazards(DT)
	expect(vent.erupting and sim.rpm == spin - 320.0 and sim.velocity == Vector2.DOWN * 420.0
		and saw.hp < 500.0 and saw.burn == 1.5 and saw.velocity == Vector2.UP * 260.0, "vent eruption damages, burns and repels")
	spin = sim.rpm
	sim.tick_hazards(DT)
	expect(sim.rpm == spin and saw.vent_cd > 0.0, "vent repeat hits respect cooldowns")

func test_boss_mechanics() -> void:
	var sim := fresh()
	sim.start_boss()
	var boss := sim.enemies[0]
	var dt := DT / T.SUBSTEPS
	for index in roundi(0.6 / dt):
		sim.tick_boss(boss, dt)
	expect(sim.count_kind(T.Enemy.SKULL) == 3, "Regent summons three Skull-Tops after 0.6 seconds")
	var skull: Enemy = sim.enemies.back()
	sim.launch_cd = T.LAUNCH_COOLDOWN
	sim.hurt(skull, Sim.body_damage(2200.0, 650.0))
	expect(sim.rpm == T.START_RPM + 240.0 and sim.launch_cd == 0.0, "Skull shatter refunds launch and awards 240 RPM")
	boss.hp *= 0.5
	boss.summon_clock = dt
	sim.tick_boss(boss, dt)
	expect(sim.count_kind(T.Enemy.SKULL) == 5 and boss.summon_clock == 3.4,
		"enraged Regent summons faster and caps the active pack")
	boss.age = T.SPAWN_GRACE
	boss.saw_clock = dt
	boss.move_toward_player(sim.position, dt)
	expect(is_equal_approx(boss.velocity.length(), 660.0) and boss.saw_clock == 2.4, "enraged charge uses its new speed and period")

	sim = fresh()
	sim.wave = 1
	sim.start_boss()
	boss = sim.enemies[0]
	boss.position = sim.position + Vector2(120, 0)
	sim.hurt(boss, 100.0, T.Weapon.CLEAVER)
	expect(boss.hp == 13945.0, "armed Goliath mitigates weapon damage")
	sim.rpm = 600.0
	sim.contact_iframe = 0.0
	sim.clash(boss)
	expect(boss.hp == 13945.0 and sim.rpm == 0.0 and sim.phase == T.Phase.PLAY, "armed ring blocks body damage and leaves lethal grace")
	sim.sim_time = T.PARRY_GRACE
	sim.tap()
	expect(sim.rpm == 1800.0 and sim.hitstop == T.BOSS_HIT_STOP and boss.saw_ring_down == 3.2
		and sim.velocity.x == -420.0 and sim.weapon_reward_time == 0.75, "grace Spark-Parry breaks the ring and recovers spin")
	expect_frozen_ticks(sim, 4, "boss Spark-Parry")
	var hp := boss.hp
	sim.hurt(boss, 100.0, T.Weapon.CLEAVER)
	expect(is_equal_approx(boss.hp, hp - 130.0), "exposed Goliath is vulnerable to all damage")
	boss.saw_ring_down = 0.0
	boss.age = T.SPAWN_GRACE
	boss.saw_clock = dt
	boss.move_toward_player(sim.position, dt)
	expect(is_equal_approx(boss.velocity.length(), 580.0), "Crucible Charge starts a rush")
	for index in roundi(T.CRUCIBLE_BURST_DELAY / dt):
		sim.tick_boss(boss, dt)
	expect(boss.ring_armed(), "ring stays armed through the charge delay")
	sim.tick_boss(boss, dt)
	expect(boss.saw_ring_down == 1.8, "Crucible Overheat retracts the saw ring")

	sim = fresh()
	sim.wave = 2
	sim.start_boss()
	var idols := sim.live_bosses()
	for index in idols.size():
		idols[index].position = sim.position + Vector2(-110 + index * 220, 0)
		idols[index].age = T.SPAWN_GRACE
	sim.contact_iframe = 0.0
	sim.check_tether()
	expect(sim.rpm == T.START_RPM - 480.0 and is_equal_approx(sim.velocity.length(), 320.0), "tether taxes and knocks back on contact")
	sim.tap()
	expect(sim.rpm == T.START_RPM + 1200.0 and sim.tether_down == 3.0
		and idols[0].hp < 11500.0 and idols[0].hp == idols[1].hp, "grace Spark-Parry severs and damages both Idols")
	sim.hurt(idols[0], idols[0].hp, T.Weapon.MORTAR)
	expect(idols[1].unbound and not sim.tether_live() and sim.rpm == T.START_RPM + 1900.0,
		"first Idol awards 700 RPM and the survivor enters Soul Unbound")

func test_seed_selection() -> void:
	var midnight := Time.get_unix_time_from_datetime_string("2026-12-01T00:00:00")
	var before := RunSeed.utc_day(midnight - 1)
	var day := RunSeed.utc_day(midnight)
	expect(before == "2026-11-30" and day == "2026-12-01", "UTC day rolls over at midnight")
	expect(RunSeed.utc_day(midnight + 86399) == day, "all times in the same UTC day share a date")
	expect(RunSeed.resolve("", before) == 20261130 and RunSeed.resolve("", day) == 20261201,
		"daily seed is the UTC date")
	expect(RunSeed.resolve("?ref=play&%73eed=%30%34%32", day) == 42, "seed and digits can be percent encoded")
	expect(RunSeed.resolve("?seed=0", day) == 0 and RunSeed.resolve("?seed=4294967295", day) == 4294967295,
		"seed accepts both unsigned 32-bit endpoints")
	for query in ["?seed=", "?seed", "?seed=-1", "?seed=+1", "?seed=1.0", "?seed=1e2", "?seed=4%202",
		"?seed=12=34", "?seed=%G0", "?seed=4294967296", "?seed=999999999999999999999999",
		"?seed=12&seed=34", "?seed=12&%73eed=12", "?ref=seed%3D15", "?seed=12%00junk", "?seed=12%FF"]:
		expect(RunSeed.resolve(query, day) == 20261201, "invalid query falls back to daily seed: " + query)

func test_seed_replay() -> void:
	var seed := RunSeed.resolve("?seed=20261201", "2026-12-02")
	var first := Sim.new(seed)
	var replay := Sim.new(seed)
	expect(first.run_seed == seed and replay.run_seed == seed and first.weapons == replay.weapons,
		"challenge replays share the starter across UTC days")
	for frame in 740:
		for sim in [first, replay]:
			if sim.phase == T.Phase.DRAFT:
				continue
			if frame % 60 == 0:
				sim.launch(Vector2.from_angle(frame * 0.01), 1.0)
			sim.frame(DT)
	expect(first.phase == T.Phase.DRAFT and replay.phase == T.Phase.DRAFT,
		"seed replay reaches the same scheduled draft")
	expect(first.ticks == replay.ticks and first.rpm == replay.rpm and first.position == replay.position
		and first.hazards == replay.hazards and first.draft_hand == replay.draft_hand,
		"seed replay matches the clock, player, hazards, and draft")
	expect(first.enemies.size() == replay.enemies.size(), "seed replay spawns the same enemy count")
	for index in mini(first.enemies.size(), replay.enemies.size()):
		expect(first.enemies[index].position == replay.enemies[index].position
			and first.enemies[index].kind == replay.enemies[index].kind, "seed replay reproduces enemy positions and kinds")
	first = Sim.new(seed)
	replay = Sim.new(seed)
	for index in 5:
		first.spawn(T.Enemy.POT)
	first.open_draft()
	replay.open_draft()
	expect(first.draft_hand == replay.draft_hand, "spawn draws do not change the draft")
	first.reforge()
	replay.reforge()
	expect(first.draft_hand == replay.draft_hand, "same-seed reforges reproduce the same hand")

func test_qa_hooks() -> void:
	var defaults := {"bowl": 0, "boss": false, "god": false, "fps": false, "core": RunSeed.NO_CORE, "unlock": false, "hints": -1, "tutorial": -1}
	expect(RunSeed.parse_qa("?seed=12") == defaults, "normal challenge URLs leave QA hooks off")
	expect(RunSeed.parse_qa("?qa_phase=boss") == defaults, "boss phase requires a valid bowl")
	var full_encoded := defaults.duplicate()
	full_encoded.merge({"bowl": 2, "boss": true, "god": true, "fps": true, "core": T.Core.GLASS, "unlock": true, "hints": 1, "tutorial": 1}, true)
	expect(RunSeed.parse_qa("?qa_%62owl=%32&qa_phase=%62oss&qa_god=%31&qa_fps=%31&qa_core=%67lass&qa_unlock=%31&qa_hints=%31&qa_%74utorial=%31") ==
		full_encoded, "QA parameters accept percent encoding")
	var dup_bowl := defaults.duplicate()
	dup_bowl["god"] = true
	expect(RunSeed.parse_qa("?qa_bowl=2&qa_bowl=3&qa_phase=boss&qa_god=1") ==
		dup_bowl, "duplicates disable only the affected QA parameter")
	var dup_flags := defaults.duplicate()
	dup_flags["bowl"] = 3
	expect(RunSeed.parse_qa("?qa_bowl=3&qa_phase=boss&qa_phase=boss&qa_god=1&qa_god=1&qa_fps=1&qa_fps=1&qa_core=glass&qa_core=surge") ==
		dup_flags, "duplicated phase, god, fps, and core flags stay disabled")
	for query in ["?qa_bowl=0", "?qa_bowl=4", "?qa_bowl=2%00", "?qa_bowl=01", "?qa_bowl=",
		"?qa_god", "?qa_god=true", "?qa_god=0", "?qa_god=1%FF", "?qa_god%00=1", "?QA_GOD=1",
		"?qa_fps=0", "?qa_core=iron", "?qa_unlock=0", "?qa_hints=2", "?QA_FPS=1"]:
		expect(RunSeed.parse_qa(query) == defaults, "invalid QA query stays inactive: " + query)
	var fps_only := Sim.new(42)
	fps_only.apply_qa(RunSeed.parse_qa("?qa_fps=1&qa_hints=1"))
	expect(not fps_only.qa_run, "qa_fps and qa_hints alone do not mark the run as qa_run")
	var qa_core_sim := Sim.new(42)
	qa_core_sim.apply_qa(RunSeed.parse_qa("?qa_core=surge"))
	expect(qa_core_sim.qa_run and qa_core_sim.core == T.Core.SURGE, "qa_core forces core and marks qa_run")
	var qa_unlock_sim := Sim.new(42)
	qa_unlock_sim.apply_qa(RunSeed.parse_qa("?qa_unlock=1"))
	expect(qa_unlock_sim.qa_run and qa_unlock_sim.core == T.Core.BRASS, "qa_unlock marks qa_run without changing core")
	var base := Sim.new(42)
	var same := Sim.new(42)
	same.apply_qa(defaults)
	expect(not same.qa_run and base.weapons == same.weapons and base.hazards == same.hazards
		and base.next_pot_tick == same.next_pot_tick, "absent hooks preserve seeded startup")
	for bowl in range(1, 4):
		var sim := Sim.new(42)
		var query := "?seed=42&qa_bowl=%d&qa_phase=boss&qa_god=1" % bowl
		sim.apply_qa(RunSeed.parse_qa(query))
		var bosses := sim.live_bosses()
		expect(sim.qa_run and sim.qa_god and sim.wave == bowl - 1 and sim.boss_active
			and sim.stage_ticks == T.WAVE_TIME * T.HZ and sim.hazards.size() == T.HAZARD_LAYOUT[bowl - 1].size(),
			"QA jumps directly to the selected bowl's boss and hazards")
		expect(bosses.size() == (2 if bowl == 3 else 1) and bosses[0].kind == T.Enemy.REGENT + bowl - 1
			and sim.enemies.size() == bosses.size() and sim.bosses_slain == 0,
			"QA starts the correct encounter with no skipped boss credit")
		expect(RunSeed.resolve(query, "2026-12-01") == sim.run_seed and base.weapons == sim.weapons,
			"QA parameters do not change seed resolution or the starter")
		sim.rpm = 100.0
		sim.frame(DT)
		sim.record_hit(bosses[0], Vector2.RIGHT, 720.0, 0.45)
		expect(sim.rpm == 100.0 and sim.recent_loss == 0.0 and not sim.boss_grace_pending,
			"QA god mode protects against passive drain and lethal contact")
		sim.tap()
		var expected_gain := T.REGENT_PARRY_GAIN if bowl == 1 else T.BOSS_PARRY_GAIN
		expect(sim.rpm == 100.0 + expected_gain, "QA god mode preserves the parry reward without refunding damage")
	var horde := Sim.new(42)
	horde.apply_qa(RunSeed.parse_qa("?qa_bowl=2"))
	expect(horde.qa_run and not horde.qa_god and horde.wave == 1 and not horde.boss_active
		and horde.enemies.size() == 3, "QA bowl alone starts its horde")

func test_cores_and_meta() -> void:
	expect(RunSeed.parse_core("?seed=42") == RunSeed.NO_CORE, "missing core returns NO_CORE")
	expect(RunSeed.parse_core("?core=brass") == T.Core.BRASS
		and RunSeed.parse_core("?%63ore=%67lass") == T.Core.GLASS
		and RunSeed.parse_core("?core=bastion") == T.Core.BASTION
		and RunSeed.parse_core("?core=surge") == T.Core.SURGE, "parse_core resolves all 4 slugs and percent encoding")
	for bad in ["?core=", "?core", "?core=unknown", "?core=GLASS", "?core=glass&core=surge", "?core=glass%00"]:
		expect(RunSeed.parse_core(bad, T.Core.BASTION) == T.Core.BASTION, "invalid or duplicate core falls back: " + bad)

	expect(RunSeed.parse_meta("") == RunSeed.default_meta(), "empty meta returns default")
	expect(RunSeed.parse_meta("{bad json") == RunSeed.default_meta(), "corrupt JSON meta returns default")
	var roundtrip := RunSeed.parse_meta(RunSeed.serialize_meta({"version": 1, "unlocked": [3, 1], "selected": 3, "hints_done": true}))
	expect(roundtrip == {"version": 1, "unlocked": [0, 1, 3], "selected": 3, "hints_done": true, "hazards_seen": [], "tutorial_seen": false, "tutorial_done": false},
		"meta serializer preserves unlocked cores, ensures Brass, and keeps valid selection")
	var locked_sel := RunSeed.parse_meta('{"version":1,"unlocked":[0,1],"selected":2,"hints_done":false}')
	expect(int(locked_sel.selected) == 0, "locked selection falls back to Brass")

	var meta := RunSeed.default_meta()
	expect(RunSeed.evaluate_unlocks(meta, 5999.0, 24, 0, 4, 1).is_empty(), "below thresholds unlocks nothing")
	expect(RunSeed.evaluate_unlocks(meta, 6000.0, 0, 0, 0, 0) == [T.Core.GLASS], "6,000 Peak RPM unlocks Glass Idol")
	var meta_kills := RunSeed.default_meta()
	expect(RunSeed.evaluate_unlocks(meta_kills, 3500.0, 25, 0, 0, 0) == [T.Core.GLASS], "25 Kills unlocks Glass Idol")
	expect(RunSeed.evaluate_unlocks(meta, 3500.0, 0, 0, 5, 0) == [T.Core.BASTION], "5 Parries unlocks Bastion Idol")
	expect(RunSeed.evaluate_unlocks(meta, 3500.0, 0, 0, 0, 2) == [T.Core.SURGE], "2 Alloys unlocks Surge Idol")
	expect(meta.unlocked == [0, 1, 2, 3], "all four cores unlocked in order")

	# Opening 1-Shot Invariant across all 4 Cores.
	for core_id in T.CORE_SLUGS.size():
		var sim := fresh()
		sim.set_core(core_id)
		var pot := Enemy.new(T.Enemy.POT, T.CENTER + Vector2.UP * T.INITIAL_RING)
		pot.age = T.SPAWN_GRACE
		sim.enemies.append(pot)
		var dealt := [0.0]
		sim.damage_popup.connect(func(_pt: Vector2, amt: float, _od: bool) -> void: dealt[0] = amt)
		expect(sim.launch(Vector2.UP, 1.0), "core %d launches at tick 0" % core_id)
		for _tick in T.HZ:
			sim.frame(DT)
			if sim.kills > 0:
				break
		expect(sim.kills == 1 and dealt[0] >= 52.0 and sim.launch_cd == 0.0 and sim.hitstop == 0.0,
			"core %d 1-shots opening Bowl 1 Pot (>=52 dmg), refunds launch_cd, and triggers zero hitstop" % core_id)

	# Glass Idol 2x positive gains, 1.0x grace loss refund, 1.85x loss, 1.25x drain, flat Whiff/Reforge.
	var glass := fresh()
	glass.set_core(T.Core.GLASS)
	var pot_g := Enemy.new(T.Enemy.POT, T.CENTER + Vector2(68, 0))
	pot_g.age = T.SPAWN_GRACE
	glass.enemies.append(pot_g)
	glass.hurt(pot_g, 100.0)
	expect(is_equal_approx(glass.rpm, T.START_RPM + 600.0), "Glass Idol grants +600 RPM on Pot kill")
	glass.open_draft()
	glass.pick(glass.draft_hand[0])
	expect(is_equal_approx(glass.rpm, T.START_RPM + 600.0 + 700.0), "Glass Idol grants +700 RPM on Draft bolt")
	glass.weapons.fill(Sim.NO_WEAPON)
	glass.socket_tier.fill(0)
	glass.refresh_build()
	glass.rpm = T.START_RPM
	glass.contact_iframe = 0.0
	var saw_g := Enemy.new(T.Enemy.SAW, T.CENTER + Vector2(75, 0))
	glass.enemies.append(saw_g)
	glass.clash(saw_g)
	var expected_loss := 550.0 * 1.85
	expect(is_equal_approx(glass.rpm, T.START_RPM - expected_loss), "Glass Idol takes 1.85x contact RPM loss")
	glass.sim_time = 0.04
	glass.tap()
	expect(is_equal_approx(glass.rpm, T.START_RPM + 1800.0),
		"Glass Idol grace parry refunds 1.0x loss and adds 2.0x parry reward (+1,800 net)")
	glass.hitstop = 0.0
	glass.parry_cd = 0.0
	glass.rpm = T.START_RPM
	glass.tap()
	for _step in 17:
		glass.frame(DT)
	expect(is_equal_approx(glass.rpm, T.START_RPM - T.PARRY_WHIFF - 17 * DT * T.DRAIN[0] * 1.25),
		"Glass Idol drains at 1.25x and keeps Parry Whiff flat at -200 RPM")
	glass.open_draft()
	var before_reforge := glass.rpm
	glass.reforge()
	expect(is_equal_approx(glass.rpm, before_reforge - T.REFORGE_COST), "Reforge cost remains flat -300 RPM on Glass")

	# Bastion Idol stats.
	var bastion := fresh()
	bastion.set_core(T.Core.BASTION)
	bastion.tap()
	expect(is_equal_approx(bastion.parry_active, 0.32), "Bastion Idol opens a 0.32 s parry window")
	expect(is_equal_approx(Sim.launch_speed(3500.0, 1.0, T.Core.BASTION),
		Sim.launch_speed(3500.0, 1.0, T.Core.BRASS) * 0.90), "Bastion launch speed is 0.90x")
	var saw_b := Enemy.new(T.Enemy.SAW, T.CENTER + Vector2(75, 0))
	bastion.enemies.append(saw_b)
	bastion.clash(saw_b)
	expect(is_equal_approx(bastion.rpm, T.START_RPM + 900.0 * 0.80) and saw_b.hp < 220.0 - 95.0,
		"Bastion parry grants 0.80x RPM and deals 1.35x counter damage")

	# Surge Idol stats.
	var surge := fresh()
	surge.set_core(T.Core.SURGE)
	surge.add_weapon(T.Weapon.CLEAVER)
	expect(is_equal_approx(surge.weapon_damage(T.Weapon.CLEAVER),
		fresh_weapon_damage(T.Core.BRASS, T.Weapon.CLEAVER) * 1.20), "Surge boosts Rim Weapon damage by 1.20x")
	surge.launch(Vector2.RIGHT, 1.0)
	expect(is_equal_approx(surge.launch_cd, 0.55) and is_equal_approx(surge.weapon_reward_time, 1.00),
		"Surge uses 0.55 s launch cooldown and 1.00 s active weapon reward window")

func fresh_weapon_damage(core_id: int, kind: int) -> float:
	var sim := fresh()
	sim.set_core(core_id)
	sim.add_weapon(kind)
	return sim.weapon_damage(kind)

func test_game_feel_and_pools() -> void:
	var sim := fresh()
	var skull := Enemy.new(T.Enemy.SKULL, T.CENTER + Vector2(58, 0))
	skull.age = T.SPAWN_GRACE
	sim.enemies.append(skull)
	sim.velocity = Vector2.RIGHT * 800.0
	sim.clash(skull)
	expect(sim.kills == 1 and sim.hitstop == 0.0, "Skull-Top body-slam kill triggers zero hitstop")

	var saw := Enemy.new(T.Enemy.SAW, T.CENTER + Vector2(70, 0))
	saw.age = T.SPAWN_GRACE
	saw.hp = 20.0
	sim.enemies.append(saw)
	sim.velocity = Vector2.RIGHT * 800.0
	sim.clash(saw)
	expect(sim.kills == 2, "core slam kills the Crimson Saw-Top")
	expect_frozen_ticks(sim, 2, "Crimson Saw-Top core-slam kill")

	sim = fresh()
	sim.start_boss()
	var regent := sim.enemies[0]
	regent.age = T.SPAWN_GRACE
	regent.position = T.CENTER + Vector2(80, 0)
	sim.velocity = Vector2.RIGHT * 700.0
	sim.clash(regent)
	expect_frozen_ticks(sim, 2, "exposed Boss core slam")

	var game := Main.instantiate()
	root.add_child(game)
	expect(game.art.particle_pool.size() == T.PARTICLE_POOL_SIZE
		and game.art.label_pool.size() == T.LABEL_POOL_SIZE, "FX pools pre-allocate 72 Sprite2D and 24 Label nodes")
	var initial_children: int = game.art.effects.get_child_count()
	for idx in 30:
		game.art.shatter(T.Enemy.REGENT, T.CENTER)
	expect(game.art.active_fx_count() == T.PARTICLE_POOL_SIZE
		and game.art.effects.get_child_count() == initial_children,
		"particle pool recycles oldest slots at 72 cap with zero node allocations")
	expect(game.art.shake_px == T.SHAKE_MAX, "boss shatter clamps trauma shake at 10.0 px")
	game.refresh(DT)
	expect(game.art.bowl.position != T.CENTER and game.hud.position == Vector2.ZERO,
		"screen shake offsets arena bowl during PLAY while HUD stays at (0, 0)")
	game.sim.open_draft()
	game.refresh(DT)
	expect(game.art.shake_px == 0.0 and game.art.bowl.position == T.CENTER and game.art.dynamic.position == Vector2.ZERO,
		"screen shake snaps immediately to zero on modals")
	game.sim.pick(game.sim.draft_hand[0])

	# Popup coalescing within 0.06 s per enemy.
	var boss := Enemy.new(T.Enemy.REGENT, T.CENTER + Vector2(100, 0))
	game.sim.enemies.append(boss)
	for label_slot in game.art.label_pool:
		label_slot.active = false
		label_slot.node.visible = false
	game.art.popup_coalesce.clear()
	game.sim.hurt(boss, 30.0, T.Weapon.CLEAVER)
	game.sim.hurt(boss, 45.0, T.Weapon.SCYTHE)
	var active_labels := 0
	var summed_text := ""
	for label_slot in game.art.label_pool:
		if label_slot.active:
			active_labels += 1
			summed_text = label_slot.node.text
	expect(active_labels == 1 and summed_text == "75", "rapid multi-socket hits within 60 ms coalesce into one summed popup")

	# Launch refund flash on HUD.
	var low_pot := Enemy.new(T.Enemy.POT, T.CENTER + Vector2(60, 0))
	low_pot.hp = 10.0
	game.sim.enemies.append(low_pot)
	game.sim.launch_cd = 0.5
	game.sim.hurt(low_pot, 20.0)
	game.refresh(0.01)
	expect(game.hud.launch_label.text == "LAUNCH READY!", "kill while launch cooling flashes LAUNCH READY!")
	game.free()

func test_aim_markers() -> void:
	var game := Main.instantiate()
	root.add_child(game)
	game.gesture.press(0, Vector2.ZERO, 0.0)
	game.gesture.drag(0, Vector2(40, 0))
	game.refresh(DT)
	var chevrons: Array[Sprite2D] = game.art.chevrons
	var short_scale := chevrons[0].scale.x
	expect(chevrons.size() == T.AIM_PATH_COUNT and chevrons[0].visible, "pull uses the preallocated aim path")
	game.gesture.drag(0, Vector2(200, 0))
	game.refresh(DT)
	for marker in chevrons:
		if not marker.visible or marker.modulate.a < 1.0:
			continue
		var texture := marker.texture as AtlasTexture
		var pixels := texture.atlas.get_image().get_region(Rect2i(texture.region))
		var has_gold := false
		for y in pixels.get_height():
			for x in pixels.get_width():
				var color := pixels.get_pixel(x, y) * marker.modulate
				if color.a > 0.9 and color.r > 0.7 and color.r > color.g and color.g > color.b:
					has_gold = true
					break
			if has_gold:
				break
		expect(marker.visible and marker.scale.x > short_scale and has_gold,
			"full pull enlarges the marker and its modulated texture contains gold")
	game.gesture.drag(0, Vector2(27, 0))
	game.refresh(0.0)
	expect(not chevrons[0].visible and not game.art.aim_spark.visible, "returning inside 28 px hides the forecast")
	game.gesture.drag(0, Vector2(180, 0))
	game.sim.launch_cd = 0.1
	game.refresh(0.0)
	expect(chevrons[3].visible and not chevrons[4].visible and not game.art.aim_spark.visible
		and is_equal_approx(chevrons[0].modulate.a, T.AIM_DIM), "cooldown shows only the dim straight cue")
	game.gesture.release(0, Vector2(180, 0), 0.1, true)
	game.refresh(0.0)
	expect(not chevrons[0].visible, "canceling clears the aim")
	game.free()

func test_aim_forecast() -> void:
	var sim := fresh()
	var rng_state := sim.spawn_rng.state
	var rim := sim.forecast(Vector2.RIGHT, 1.0)
	var points: PackedVector2Array = rim.points
	var rim_index: int = rim.bounce_index
	expect(rim_index > 0 and is_equal_approx(points[rim_index].distance_to(T.CENTER), T.BOWL_RADIUS - T.PLAYER_RADIUS),
		"rim forecast reaches the player's collision boundary")
	expect(points[-1].x < points[rim_index].x and points[-1].distance_to(points[rim_index]) <= T.AIM_REBOUND + 0.01,
		"rim forecast turns inward and bounds rebound travel")
	expect(sim.position == T.CENTER and sim.velocity == Vector2.ZERO and sim.launches == 0
		and sim.spawn_rng.state == rng_state, "forecast leaves the live shot state and RNG untouched")

	var pillar_center := T.CENTER + Vector2.RIGHT * 150.0
	sim.hazards.append({"kind": T.Hazard.PILLAR, "position": pillar_center})
	var pillar := sim.forecast(Vector2.RIGHT, 1.0)
	points = pillar.points
	var pillar_index: int = pillar.bounce_index
	var radius: float = T.HAZARD_RADIUS[T.Hazard.PILLAR]
	expect(pillar_index > 0 and is_equal_approx(points[pillar_index].distance_to(pillar_center), radius + T.PLAYER_RADIUS)
		and pillar.spark == pillar_center + Vector2.LEFT * radius and points[-1].x < points[pillar_index].x,
		"pillar forecast shares the contact radius, surface spark and rebound direction")

	var pot := Enemy.new(T.Enemy.POT, T.CENTER + Vector2.RIGHT * 100.0)
	sim.enemies.append(pot)
	expect(sim.forecast(Vector2.RIGHT, 1.0).target == null, "spawn grace excludes forecast contacts")
	pot.age = T.SPAWN_GRACE
	var contact := sim.forecast(Vector2.RIGHT, 1.0)
	expect(contact.target == pot and contact.bounce_index == -1, "forecast stops at the first eligible body contact")
	var second := Enemy.new(T.Enemy.POT, T.CENTER + Vector2.LEFT * 100.0)
	second.age = T.SPAWN_GRACE
	sim.enemies.append(second)
	expect(sim.target_enemy(null) == pot and sim.target_enemy(second) == second,
		"target ties follow spawn order with hysteresis for an existing target")
	second.position.x += T.TARGET_SWITCH_DISTANCE
	expect(sim.target_enemy(pot) == second, "target switches when another enemy is exactly 32 px closer")
	sim.wave = 2
	sim.start_boss()
	var bosses := sim.live_bosses()
	sim.enemies.append(pot)
	expect(sim.target_enemy(pot) == bosses[0], "boss priority wins over the escort")
	sim.hurt(bosses[0], bosses[0].hp + 1.0)
	expect(sim.target_enemy(bosses[0]) == bosses[1], "Gemini target follows the surviving Idol")

func test_opening_assist() -> void:
	var sim := Sim.new(42)
	sim.configure_opening(false, -1)
	expect(sim.guide_pending and sim.opening_assist and sim.target_enemy(null).position == Vector2(360, 380),
		"fresh guide highlights the north opening pot")
	sim.enemies.clear()
	sim.next_pot_tick = -1
	for count in 3:
		sim.kills = count
		sim.ticks = sim.next_saw_tick
		var state := sim.spawn_rng.state
		sim.process_spawns()
		expect(sim.enemies.is_empty() and sim.spawn_rng.state == state and sim.next_saw_tick > sim.ticks,
			"guided Saw event %d is skipped without consuming spawn RNG" % count)
	sim.kills = 3
	sim.ticks = sim.next_saw_tick
	sim.process_spawns()
	expect(sim.count_kind(T.Enemy.SAW) == 1, "the next scheduled Saw event spawns after the third kill")

	sim = fresh()
	sim.configure_opening(false, -1)
	var gains: Array[float] = []
	sim.kill_gain.connect(func(_point: Vector2, credited: float) -> void: gains.append(credited))
	var pot := Enemy.new(T.Enemy.POT, T.CENTER + Vector2.UP * 170.0)
	sim.enemies.append(pot)
	sim.hurt(pot, pot.hp)
	expect(sim.guide_pending and gains == [350.0], "passive kill credits assisted pot RPM without dismissing the guide")
	sim.launch(Vector2.DOWN, 1.0)
	expect(sim.guide_pending, "launch without a kill leaves the guide on")
	sim.rpm = T.MAX_RPM - 85.0
	for _index in 2:
		pot = Enemy.new(T.Enemy.POT, T.CENTER + Vector2.UP * 170.0)
		sim.enemies.append(pot)
		sim.hurt(pot, pot.hp)
	expect(not sim.guide_pending and sim.active_opening_assist() and gains == [350.0, 85.0],
		"active kill clears only the guide and gain reflects cap, with no event at full life")

	sim = fresh()
	sim.configure_opening(false, -1)
	for _tick in T.WAVE_TIME * T.HZ:
		sim.frame(DT)
		sim.enemies.clear()
		if sim.phase == T.Phase.DRAFT:
			expect(not sim.guide_pending and sim.active_opening_assist(), "draft ends the prompt but keeps horde assist")
			sim.phase = T.Phase.PLAY
	expect(is_equal_approx(sim.rpm, 1700.0) and sim.boss_active and not sim.active_opening_assist()
		and sim.live_drain_rate() == T.DRAIN[0], "Brass drains to 1700 at 24 playable seconds and returns to standard tuning")
	sim = fresh()
	sim.configure_opening(true, -1)
	expect(not sim.guide_pending and sim.live_drain_rate() == T.DRAIN[0], "returning run uses standard tuning")
	sim.configure_opening(false, 0)
	expect(not sim.guide_pending and not sim.opening_assist, "QA zero suppresses guide and assist")
	sim.configure_opening(true, 1)
	expect(sim.guide_pending and sim.opening_assist, "QA one forces guide and assist")

func test_hazard_hints() -> void:
	var game := Main.instantiate()
	root.add_child(game)
	expect(game.hud.goal_panel.visible and game.art.player_marker.visible and not game.hud.hazard_hint.visible,
		"first frame preserves the goal and YOU before the floor hint")
	game.sim.sim_time = T.OPENING_OIL_HINT_TIME
	game.refresh(0.0)
	expect(game.hud.hazard_hint.visible and game.hud.hazard_hint_label.text == T.HAZARD_HINTS[T.Hazard.OIL],
		"the oil slick is explained during the opening even without movement")
	game.meta = RunSeed.parse_meta(RunSeed.serialize_meta(game.meta))
	game.restart()
	game.sim.sim_time = T.OPENING_OIL_HINT_TIME
	game.refresh(0.0)
	expect(not game.hud.hazard_hint.visible and game.meta.hazards_seen == [T.Hazard.OIL],
		"the oil hint stays seen across serialization and restart")
	game.sim.wave = 2
	game.sim.start_bowl()
	var first: Vector2 = game.sim.hazards[0].position
	var second: Vector2 = game.sim.hazards[1].position
	game.sim.position = first + Vector2.DOWN * 70.0
	game.sim.tick_hazards(DT)
	game.refresh(0.0)
	expect(game.hud.hazard_hint.visible and game.hud.hazard_hint_label.text == T.HAZARD_HINTS[T.Hazard.MAGNET]
		and game.art.drain_pull.visible, "the first magnetic encounter explains and shows its pull")
	var pops := [0]
	game.sim.hazard_spin_loss.connect(func(_point: Vector2) -> void: pops[0] += 1)
	game.sim.position = first
	game.sim.tick_hazards(DT)
	game.sim.tick_hazards(DT)
	expect(pops[0] == 1, "continuous magnetic spin loss emits just one pop")
	game.sim.position = second
	game.sim.tick_hazards(DT)
	game.refresh(T.HAZARD_HINT_TIME)
	expect((not game.hud.hazard_hint.visible or game.hud.hazard_hint_label.text != T.HAZARD_HINTS[T.Hazard.MAGNET])
		and pops[0] == 2,
		"a second drain still signals spin loss while its first-encounter label stays seen")
	game.free()

func test_hazard_rpm_spacing() -> void:
	var game := Main.instantiate()
	root.add_child(game)
	game.sim.sim_time = T.OPENING_OIL_HINT_TIME
	game.refresh(0.0)
	var hint: Control = game.hud.hazard_hint
	var gain: Label = game.hud.gain_label
	var impact := hint.get_global_rect().get_center()
	game.sim.kill_gain.emit(impact, 70.0)
	game.sim.hazard_spin_loss.emit(impact + Vector2.DOWN * 22.0)
	var loss: Label = game.art.label_pool[game.art.label_cursor].node
	game.refresh(0.0)
	expect(hint.visible and gain.visible and gain.text == "+70 RPM"
		and loss.visible and loss.text == "-RPM", "the oil hint and both RPM pops stay visible")
	expect(gain.get_global_rect().end.y <= hint.get_global_rect().position.y - 8.0
		and loss.get_global_rect().end.y <= hint.get_global_rect().position.y - 8.0,
		"overlapping pops clear the hint with room for the text outlines")
	var clear_during_flight := true
	for _frame in 48:
		game.refresh(DT)
		clear_during_flight = clear_during_flight and not gain.get_global_rect().intersects(hint.get_global_rect())
	expect(clear_during_flight and gain.visible and gain.position.y > hint.get_rect().end.y,
		"gain clears the oil hint throughout its flight and arrives at the life bar")
	var clear_impact := impact - Vector2(0.0, 150.0)
	game.sim.kill_gain.emit(clear_impact, 350.0)
	game.refresh(0.0)
	expect(gain.get_global_rect().get_center().is_equal_approx(clear_impact),
		"a gain whose natural position clears the hint stays at the impact")
	game.free()

func test_life_feedback() -> void:
	var game := Main.instantiate()
	game.query_override = "?qa_hints=1"
	root.add_child(game)
	var sim: Sim = game.sim
	expect(game.hud.goal_panel.visible and game.hud.goal_label.text == "SMASH ENEMIES TO KEEP SPINNING"
		and is_equal_approx(game.hud.rpm_fraction, 3500.0 / 15000.0), "fresh HUD shows the goal and starting life fill")
	sim.position += Vector2(20.0, 15.0)
	sim.sim_time = 5.5
	sim.rpm = T.DANGER_RPM
	game.refresh(0.0)
	expect(game.art.player_marker.visible and game.art.player_marker.position == game.art.top.position
		and is_equal_approx(game.art.player_marker.modulate.a, 0.5), "YOU tag follows the top and fades from five to six seconds")
	expect(game.hud.rpm_color == game.hud.RED and game.hud.low_spin_label.visible, "1500 RPM uses the red bar and LOW SPIN copy")
	sim.sim_time = 6.0
	sim.rpm += 1.0
	game.refresh(0.0)
	expect(not game.art.player_marker.visible and not game.hud.low_spin_label.visible
		and game.hud.rpm_color == game.hud.CYAN, "marker clears at six seconds and normal life styling returns above 1500 RPM")
	game.hud.on_kill_gain(Vector2(300, 400), 350.0)
	game.refresh(0.3)
	game.hud.on_kill_gain(Vector2(420, 500), 85.0)
	game.refresh(0.0)
	expect(game.hud.gain_label.text == "+435 RPM" and game.hud.gain_origin == Vector2(420, 500)
		and game.hud.gain_elapsed == 0.0, "credited gains sum and restart from the latest impact")
	sim.open_draft()
	game.refresh(0.0)
	expect(not game.hud.gain_label.visible and not game.hud.goal_panel.visible and game.art.highlighted == null,
		"opening cues, goal and gain clear on phase exit")
	sim.phase = T.Phase.END
	game.refresh(0.0)
	expect(game.hud.end_reason.text == "RPM HIT 0 BEFORE THE BOWL 1 BOSS."
		and game.hud.end_stats.get_minimum_size().y <= T.END_STATS.size.y, "horde loss reason and five stats fit the result layout")
	sim.boss_active = true
	sim.wave = 1
	expect(game.hud.result_reason(sim) == "RPM HIT 0 DURING THE BOWL 2 BOSS FIGHT.", "boss loss identifies the actual fight")
	sim.won = true
	expect(game.hud.result_reason(sim) == "YOU DEFEATED ALL 3 BOSS ENCOUNTERS.", "clear reason identifies three defeated encounters")
	game.free()

func test_onboarding_and_end_cores() -> void:
	var game := Main.instantiate()
	game.query_override = "?qa_fps=1"
	root.add_child(game)
	expect(game.art.atlas_count >= 30, "runtime sprite atlas packs available <= 256x256 sprites")
	expect(not game.sim.qa_run and game.hud.fps_panel.visible
		and game.hud.fps_label.text.begins_with("FPS ") and game.hud.fps_label.text.contains("/72"),
		"qa_fps=1 displays diagnostic strip without marking qa_run")
	expect(game.hud.guide_hint.visible and game.hud.guide_hint_label.text == "DRAG BACK AND RELEASE TO SMASH IT"
		and game.hud.guide_hint.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"fresh profile shows non-blocking Hint 1 at Bowl 1 start")
	# Drag directly across Hint 1's rect to prove touch pass-through.
	touch(Vector2(260, 150), true)
	var drag := InputEventScreenDrag.new()
	drag.position = Vector2(260, 320)
	root.push_input(drag, true)
	touch(Vector2(260, 320), false)
	expect(game.sim.launches == 1, "touch drag over Hint 1 passes straight through to launch")
	for _step in 15:
		game.refresh(0.02)
	expect(game.hud.guide_hint.visible, "guide persists until the first active-window kill")
	var opening_pot: Enemy = game.sim.opening_pot
	game.sim.hurt(opening_pot, opening_pot.hp)
	game.refresh(0.02)
	expect(not game.hud.guide_hint.visible and game.hud.gain_label.visible and game.hud.gain_label.text == "+350 RPM",
		"opening shatter clears the guide and shows the credited refill")

	game.sim.saw_spawned = true
	game.refresh(0.02)
	expect(game.hud.play_hint.visible and game.hud.play_hint_label.text == T.HINT_TEXTS[1],
		"Hint 2 appears on first Saw-Top spawn")
	game.sim.stage_ticks = T.MID_BOWL_TICK - 1
	game._physics_process(DT)
	game.refresh(0.02)
	expect(not game.hud.play_hint.visible and game.hud.draft_hint.visible
		and game.hud.draft_hint_label.text == T.HINT_TEXTS[2] and game.hud.fps_panel.visible,
		"Draft 1 dismisses Hint 2, shows Hint 3, and keeps FPS strip visible")
	touch(Vector2(360, 600), true)
	touch(Vector2(360, 600), false)
	game.refresh(0.02)
	expect(bool(game.meta.hints_done) and not game.hud.draft_hint.visible,
		"picking a Draft card sets hints_done = true")

	# End screen unlock + 4-Core selector layout & locked prompt.
	game.sim.peak = 6200.0
	game.sim.change_rpm(-T.MAX_RPM)
	for _index in 24:
		game._physics_process(DT)
	game.refresh(0.02)
	expect(game.hud.end_screen.visible and game.hud.fps_panel.visible, "End screen keeps FPS strip visible")
	expect(game.meta.unlocked.has(T.Core.GLASS)
		and game.hud.end_core_banner.text == "CORE UNLOCKED: GLASS IDOL!",
		"reaching 6,000 Peak RPM unlocks Glass Idol and shows gold unlock banner")
	expect(game.hud.end_core_info.get_global_rect().end.y < game.hud.end_title.get_global_rect().position.y,
		"End-screen 4-Core selector stays cleanly above END_TITLE")
	for _index in 24:
		game._physics_process(DT)
	# Tap locked Surge Core (slot 3) -> shows LOCKED condition without changing selection.
	var surge_pt: Vector2 = game.hud.core_rect(T.Core.SURGE).get_center()
	touch(surge_pt, true)
	touch(surge_pt, false)
	expect(game.equipped_core == T.Core.BRASS and game.hud.end_core_info.text == T.CORE_LOCKED_TEXT[T.Core.SURGE],
		"tapping a locked Core keeps current selection and displays its exact unlock requirement")
	# Tap newly unlocked Glass Core (slot 1) -> equips it and persists in meta.selected.
	var glass_pt: Vector2 = game.hud.core_rect(T.Core.GLASS).get_center()
	touch(glass_pt, true)
	touch(glass_pt, false)
	expect(game.equipped_core == T.Core.GLASS and int(game.meta.selected) == T.Core.GLASS
		and game.hud.end_core_cards[T.Core.GLASS].tag.text == "EQUIPPED",
		"tapping unlocked Glass Core marks it EQUIPPED")
	touch(T.RESTART_CENTER, true)
	touch(T.RESTART_CENTER, false)
	expect(game.sim.phase == T.Phase.PLAY and game.sim.core == T.Core.GLASS and not game.hud.play_hint.visible,
		"SPIN AGAIN starts Bowl 1 with Glass Idol equipped and completed hints hidden")
	# Idle 4.5 s nudge still triggers when launches == 0.
	game.sim.sim_time = 4.6
	game.refresh(0.02)
	expect(game.hud.play_hint.visible and game.hud.play_hint_label.text == T.HINT_TEXTS[0],
		"4.5 s with zero launches re-shows Hint 1 idle nudge")

	# Verify ?qa_unlock=1 unlocks all 4 in session without mutating meta.unlocked.
	game.meta = RunSeed.default_meta()
	game.core_chosen_in_session = false
	game.query_override = "?qa_unlock=1"
	game.restart()
	game.sim.change_rpm(-T.MAX_RPM)
	for _index in 48:
		game._physics_process(DT)
	game.refresh(0.02)
	touch(surge_pt, true)
	touch(surge_pt, false)
	expect(game.equipped_core == T.Core.SURGE and game.meta.unlocked == [0] and int(game.meta.selected) == 0,
		"qa_unlock allows equipping Surge for session without persisting to meta")
	touch(T.RESTART_CENTER, true)
	touch(T.RESTART_CENTER, false)
	expect(game.sim.core == T.Core.SURGE, "SPIN AGAIN under qa_unlock boots into chosen Surge Core")
	game.free()

func test_multi_core_balance() -> void:
	for core_id in [T.Core.GLASS, T.Core.BASTION, T.Core.SURGE]:
		var idle_wins := 0
		var skilled_wins := 0
		for row in Balance.run_core(core_id):
			expect(row.finished, "core %d balance run finished" % core_id)
			if row.bot == "idle":
				idle_wins += int(row.survived)
				expect(row.bosses == 0 and row.peak < T.OVERDRIVE_RPM and row.overdrive == 0.0,
					"core %d idle never slays Boss 1 or reaches Overdrive" % core_id)
			elif row.bot == "skilled":
				skilled_wins += int(row.survived and row.bosses == 3)
		expect(idle_wins == 0, "core %d idle clears 0/12" % core_id)
		expect(skilled_wins >= 8, "core %d skilled clears at least 8/12 (got %d)" % [core_id, skilled_wins])

func test_share_fallback_status() -> void:
	var game := Main.instantiate()
	root.add_child(game)
	game.sim.phase = T.Phase.END
	game.refresh(0.0)
	game.on_browser_finish([game.run_serial, "Select Copy to keep the challenge link."])
	expect(game.hud.share_status.text == "Select Copy to keep the challenge link.",
		"clipboard fallback sets copy instruction on the end screen")
	game.on_browser_finish([game.run_serial - 1, ""])
	expect(game.hud.share_status.text == "Select Copy to keep the challenge link.",
		"stale run serial does not clear active copy instruction")
	game.on_browser_finish([game.run_serial, ""])
	expect(game.hud.share_status.text == "",
		"closing the clipboard fallback panel clears the copy instruction")
	game.hud.share_status.text = "PNG download started."
	game.on_browser_finish([game.run_serial, ""])
	expect(game.hud.share_status.text == "PNG download started.",
		"empty fallback callback preserves unrelated share status")
	game.free()

	var output := []
	var code := OS.execute("node", [ProjectSettings.globalize_path("res://tests/result_share_test.mjs")], output, true)
	expect(code == 0, "browser share helper Node suite passes: " + "".join(output).strip_edges())

func test_tutorial() -> void:
	var game := Main.instantiate()
	root.add_child(game)
	game.meta = RunSeed.default_meta()
	game.restart(true)
	var sim: Sim = game.sim
	expect(sim.tutorial_mode and sim.tutorial_step == 1 and not game.hud.tutorial_skip.visible
		and game.meta.tutorial_seen and not game.meta.tutorial_done, "fresh storage forces the tutorial and records seen")
	expect(sim.core == T.Core.BRASS and sim.hazards.is_empty() and sim.weapons.count(Sim.NO_WEAPON) == 6,
		"training uses Brass with no starter or hazards")
	var pot := sim.enemies[0]
	for frame in 2600:
		game._physics_process(DT)
	expect(sim.rpm == T.TUTORIAL_MIN_RPM and sim.tutorial_step == 1 and pot.position == Vector2(360, 380),
		"idling reaches the spin floor and leaves the opening Pot stationary")
	tutorial_shot(game, pot)
	tutorial_wait(game, func() -> bool: return sim.tutorial_step == 2, 180)
	expect(sim.tutorial_step == 2 and sim.kills == 1 and sim.enemies.size() == 2, "smash unlocks the two Chain Pots")
	if sim.tutorial_step != 2:
		game.free()
		return
	var first := sim.enemies[0]
	if sim.position.distance_to(sim.enemies[1].position) < sim.position.distance_to(first.position):
		first = sim.enemies[1]
	tutorial_shot(game, first)
	tutorial_wait(game, func() -> bool: return sim.kills == 2, 90)
	expect(sim.kills == 2 and sim.launch_cd == 0.0 and game.hud.refund_flash == 0.65,
		"first Chain Pot grants the full launch refund and extended feedback")
	if sim.enemies.is_empty():
		game.free()
		return
	tutorial_shot(game, sim.enemies[0])
	tutorial_wait(game, func() -> bool: return sim.tutorial_step == 3, 180)
	expect(sim.tutorial_step == 3 and not sim.launch(Vector2.UP, 1.0) and sim.weapons.count(Sim.NO_WEAPON) == 6,
		"step 3 requires tapping and still has no weapon")
	var whiffs := [0]
	sim.parry_feedback.connect(func(result: StringName, _point: Vector2) -> void:
		if result == &"whiff":
			whiffs[0] += 1)
	sim.tap()
	tutorial_wait(game, func() -> bool: return sim.tutorial_cue, 220)
	expect(sim.tutorial_cue and whiffs[0] == 1 and sim.tutorial_step == 3, "early tap whiffs and the next cue waits for cooldown")
	var first_saw := sim.tutorial_target
	var before := sim.sim_time
	var spin := sim.rpm
	game._physics_process(DT)
	expect(is_equal_approx(sim.sim_time - before, DT * T.TUTORIAL_SLOWMO_SCALE) and sim.rpm == spin,
		"the cue slows simulation and suspends passive drain")
	tutorial_wait(game, func() -> bool: return sim.tutorial_target != first_saw, 220)
	expect(sim.tutorial_step == 3 and sim.parries == 0 and sim.tutorial_target != first_saw, "missing the Saw retries instead of advancing")
	tutorial_wait(game, func() -> bool: return sim.tutorial_cue, 220)
	sim.tap()
	tutorial_wait(game, func() -> bool: return sim.tutorial_step == 4, 220)
	game.refresh(0.0)
	expect(sim.tutorial_step == 4 and sim.parries == 1 and not sim.can_reforge()
		and sim.draft_hand == [T.Weapon.SCYTHE, T.Weapon.CLEAVER, T.Weapon.TESLA]
		and game.hud.tutorial_build.panel.visible and not game.hud.reforge_button.visible,
		"real Spark-Parry unlocks the fixed one-pick training draft")
	if sim.tutorial_step != 4:
		game.free()
		return
	var socket := T.BLUEPRINT_CENTER + Sim.local_direction(5) * T.BLUEPRINT_RADIUS
	touch(socket, true)
	touch(socket, false)
	touch(Vector2(360, 585), true)
	touch(Vector2(360, 585), false)
	game.refresh(0.0)
	expect(sim.tutorial_step == 5 and sim.weapons[5] == T.Weapon.CLEAVER
		and sim.tutorial_target.hp == T.TUTORIAL_REGENT_HP, "draft tap equips the selected socket and starts the mini-boss")
	var regent := sim.tutorial_target
	expect(not sim.hurt(regent, 9999.0) and regent.hp == T.TUTORIAL_REGENT_FLOOR, "mini-boss survives until its guided parry")
	tutorial_wait(game, func() -> bool: return sim.tutorial_summoned_at > -INF, 100)
	expect(sim.count_kind(T.Enemy.SKULL) == 3, "first decree summons three training Skull-Tops")
	for enemy in sim.enemies:
		if enemy.kind == T.Enemy.SKULL:
			expect(enemy.hp == T.TUTORIAL_SKULL_HP, "tutorial Skull uses training HP")
	tutorial_wait(game, func() -> bool: return sim.tutorial_cue, 360)
	expect(sim.tutorial_cue and sim.tutorial_launch_locked(), "Sovereign Charge reaches the guided tap window")
	tutorial_wait(game, func() -> bool: return not sim.tutorial_cue, 220)
	expect(not sim.tutorial_cue and not sim.tutorial_boss_parried and not sim.tutorial_launch_locked(),
		"missing the guided Regent restores speed and unlocks launch")
	tutorial_wait(game, func() -> bool: return sim.tutorial_cue, 260)
	tutorial_wait(game, func() -> bool: return sim.tutorial_clash_at > -INF, 100)
	sim.tap()
	tutorial_wait(game, func() -> bool: return sim.tutorial_boss_parried, 220)
	expect(sim.tutorial_boss_parried and not sim.tutorial_cue, "guided boss parry uses real contact and lifts the HP gate")
	if sim.enemies.has(regent):
		sim.hurt(regent, 9999.0)
		sim.resolve_boss_clear()
	game._physics_process(DT)
	game.refresh(0.0)
	expect(sim.tutorial_ready_timer > 0.0 and game.meta.tutorial_done and game.meta.hints_done
		and game.hud.goal_label.text == "YOU'RE READY!", "mini-boss kill starts the finale and records completion")
	tutorial_wait(game, func() -> bool: return not game.sim.tutorial_mode, 110)
	expect(not game.sim.tutorial_mode and game.sim.rpm == T.START_RPM and game.sim.hazards.size() == 3
		and game.sim.weapons.count(Sim.NO_WEAPON) == 5, "finale starts a fresh standard Bowl 1")
	game.restart(true)
	expect(not game.sim.tutorial_mode, "completed players skip automatic training")
	game.meta = RunSeed.default_meta()
	game.meta.tutorial_seen = true
	game.restart(true)
	expect(game.hud.tutorial_skip.visible, "a returning incomplete player can skip")
	touch(T.TUTORIAL_SKIP_RECT.get_center(), true)
	touch(T.TUTORIAL_SKIP_RECT.get_center(), false)
	expect(not game.sim.tutorial_mode and game.meta.tutorial_done and game.meta.hints_done, "skip persists completion")
	game.sim.phase = T.Phase.END
	game.refresh(0.0)
	touch(T.END_TUTORIAL_RECT.get_center(), true)
	touch(T.END_TUTORIAL_RECT.get_center(), false)
	expect(game.sim.tutorial_step == 1 and game.hud.tutorial_skip.visible, "End Screen replays skippable training")
	game.query_override = "?qa_tutorial=1"
	game.restart(true)
	expect(game.sim.tutorial_mode and game.hud.tutorial_skip.visible and not game.sim.qa_run, "QA forces skippable tutorial without marking gameplay QA")
	game.meta = RunSeed.default_meta()
	game.restart(true)
	touch(T.TUTORIAL_SKIP_RECT.get_center(), true)
	touch(T.TUTORIAL_SKIP_RECT.get_center(), false)
	expect(not game.meta.tutorial_seen and not game.meta.tutorial_done and not game.sim.tutorial_mode, "QA skip avoids writing training completion")
	for query in ["?qa_tutorial=0", "?qa_bowl=2", "?qa_hints=1"]:
		game.query_override = query
		game.restart(true)
		expect(not game.sim.tutorial_mode, "QA bypasses onboarding: " + query)
	game.free()
	expect(RunSeed.parse_qa("?qa_tutorial=0").tutorial == 0
		and RunSeed.parse_qa("?qa_tutorial=1&qa_tutorial=0").tutorial == -1
		and RunSeed.parse_qa("?qa_tutorial=01").tutorial == -1, "tutorial QA accepts one exact value")
	var training_meta := RunSeed.parse_meta(RunSeed.serialize_meta({"tutorial_seen": true, "tutorial_done": true}))
	expect(training_meta.tutorial_seen and training_meta.tutorial_done, "training flags survive meta serialization")

func tutorial_shot(game: Node, target: Enemy) -> void:
	var from := Vector2(360, 600)
	var release: Vector2 = from - game.sim.position.direction_to(target.position) * 178.0
	touch(from, true)
	touch(release, false)

func tutorial_wait(game: Node, completed: Callable, limit: int) -> void:
	for frame in limit:
		if completed.call():
			return
		game._physics_process(DT)
