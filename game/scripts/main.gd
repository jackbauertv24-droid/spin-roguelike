extends Control

const T := preload("res://scripts/tuning.gd")
const Sim := preload("res://scripts/physics_sim.gd")
const InputState := preload("res://scripts/input_controller.gd")
const Art := preload("res://scripts/art.gd")
const Hud := preload("res://scripts/hud.gd")
const RunSeed := preload("res://scripts/run_seed.gd")
const ResultCard := preload("res://scripts/result_card.gd")
const COPY_FALLBACK_STATUS := "Select Copy to keep the challenge link."

var sim: Sim
var run_day := ""
var run_serial := 0
var card_bytes := PackedByteArray()
var card_requested := false
var browser_actions: JavaScriptObject
var browser_finish: JavaScriptObject
var previous_accumulated_input := true
var direct_end_input := false
var gesture := InputState.new()
var art := Art.new()
var hud := Hud.new()
var topple := 0.0
var end_guard := 0.0
var modal_target := Hud.NO_TARGET
var pointer_phase := T.Phase.PLAY

func _ready() -> void:
	var stamp := "dev"
	if FileAccess.file_exists("res://version.txt"):
		stamp = FileAccess.get_file_as_string("res://version.txt").strip_edges()
	print("BUILD ", stamp)
	add_child(art)
	add_child(hud)
	hud.configure(stamp, art)
	if OS.has_feature("web"):
		JavaScriptBridge.eval(FileAccess.get_file_as_string("res://scripts/result_share.js"), true)
		browser_actions = JavaScriptBridge.get_interface("deadspinResultShare")
		browser_finish = JavaScriptBridge.create_callback(on_browser_finish)
	restart()

func restart() -> void:
	restore_input_mode()
	run_serial += 1
	if browser_actions != null:
		browser_actions.reset(run_serial)
	card_bytes.clear()
	card_requested = false
	run_day = RunSeed.utc_day(int(Time.get_unix_time_from_system()))
	var query := ""
	if OS.has_feature("web"):
		var window := JavaScriptBridge.get_interface("window")
		query = str(window.location.search)
	sim = Sim.new(RunSeed.resolve(query, run_day))
	sim.apply_qa(RunSeed.parse_qa(query))
	art.reset(sim)
	hud.reset()
	sim.parry_feedback.connect(hud.parry_feedback)
	topple = 0.0
	end_guard = 0.0
	gesture.reset()
	modal_target = Hud.NO_TARGET
	refresh(0.0)

func _physics_process(delta: float) -> void:
	var previous_phase := sim.phase
	match sim.phase:
		T.Phase.PLAY:
			sim.frame(delta)
		T.Phase.TOPPLING:
			topple = minf(T.TOPPLE_TIME, topple + delta)
			if topple >= T.TOPPLE_TIME:
				sim.phase = T.Phase.END
		T.Phase.END:
			end_guard = Sim.countdown(end_guard, delta)
	if sim.phase == T.Phase.END and previous_phase != T.Phase.END:
		end_guard = T.END_GUARD

func _process(delta: float) -> void:
	refresh(delta)

func refresh(delta: float) -> void:
	var squash := smoothstep(0.0, T.TOPPLE_TIME, topple)
	art.sync(sim, gesture, delta, squash)
	hud.sync(sim, delta, end_guard, art)
	if sim.phase == T.Phase.END and not card_requested:
		card_requested = true
		if not sim.qa_run:
			if OS.has_feature("web"):
				previous_accumulated_input = Input.use_accumulated_input
				Input.use_accumulated_input = false
				direct_end_input = true
			prepare_card(run_serial)

func _exit_tree() -> void:
	restore_input_mode()

func restore_input_mode() -> void:
	if direct_end_input:
		Input.use_accumulated_input = previous_accumulated_input
		direct_end_input = false

func prepare_card(serial: int) -> void:
	var png := await ResultCard.render(self, sim, run_day, art)
	if serial != run_serial:
		return
	card_bytes = png
	hud.set_card_ready(not png.is_empty())
	if png.is_empty() and DisplayServer.get_name() != "headless":
		hud.share_status.text = "Could not generate the PNG."

func on_browser_finish(args: Array) -> void:
	if int(args[0]) != run_serial or sim.phase != T.Phase.END:
		return
	var status := str(args[1])
	if not status.is_empty() or hud.share_status.text == COPY_FALLBACK_STATUS:
		hud.share_status.text = status

func end_action(target: int) -> void:
	var filename := "deadspin-%d.png" % sim.run_seed
	match target:
		Hud.RESTART:
			restart()
		Hud.SHARE_CARD:
			hud.share_status.text = "Opening share sheet..."
			if browser_actions == null:
				hud.share_status.text = "Sharing unavailable. Use Save PNG."
				return
			browser_actions.share(Marshalls.raw_to_base64(card_bytes), filename, browser_finish, run_serial)
		Hud.SAVE_CARD:
			if browser_actions != null:
				browser_actions.dismiss()
			if OS.has_feature("web"):
				JavaScriptBridge.download_buffer(card_bytes, filename, "image/png")
				hud.share_status.text = "PNG download started."
			else:
				var file := FileAccess.open("user://" + filename, FileAccess.WRITE)
				if file == null:
					hud.share_status.text = "Could not save the PNG."
					return
				file.store_buffer(card_bytes)
				hud.share_status.text = "Saved to the game's user data folder." if file.get_error() == OK else "Could not save the PNG."
		Hud.COPY_LINK:
			hud.share_status.text = "Copying challenge link..."
			if browser_actions == null:
				hud.share_status.text = "Could not open the challenge link."
				return
			browser_actions.copy(str(sim.run_seed), browser_finish, run_serial)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		gesture.drag(event.index, event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch:
		handle_touch(event)
		get_viewport().set_input_as_handled()

func handle_touch(event: InputEventScreenTouch) -> void:
	var now := Time.get_ticks_usec() / 1000000.0
	if event.pressed:
		if gesture.active_touch_id != -1 or not Rect2(Vector2.ZERO, T.VIEW).has_point(event.position):
			return
		gesture.press(event.index, event.position, now)
		pointer_phase = sim.phase
		modal_target = hud.target_at(event.position, sim, end_guard)
		return
	if event.index != gesture.active_touch_id:
		return
	var action := gesture.release(event.index, event.position, now, event.canceled)
	if pointer_phase != sim.phase or event.canceled:
		return
	if sim.phase == T.Phase.PLAY:
		if action == InputState.Action.LAUNCH:
			var direction := gesture.direction()
			if not sim.launch(direction, gesture.strength()):
				art.blocked_launch(direction)
		elif action == InputState.Action.TAP:
			sim.tap()
			if sim.phase == T.Phase.END:
				end_guard = T.END_GUARD
		return
	if modal_target == Hud.NO_TARGET or hud.target_at(event.position, sim, end_guard) != modal_target:
		return
	if sim.phase == T.Phase.DRAFT:
		if modal_target == Hud.REFORGE:
			sim.reforge()
		elif modal_target >= Hud.SOCKET_TARGET:
			sim.select_socket(modal_target - Hud.SOCKET_TARGET)
		else:
			sim.pick(sim.draft_hand[modal_target])
	elif sim.phase == T.Phase.END:
		end_action(modal_target)
