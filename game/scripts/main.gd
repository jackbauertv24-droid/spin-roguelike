extends Control

const T := preload("res://scripts/tuning.gd")
const Sim := preload("res://scripts/physics_sim.gd")
const InputState := preload("res://scripts/input_controller.gd")
const Art := preload("res://scripts/art.gd")
const Hud := preload("res://scripts/hud.gd")

var sim: Sim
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
	restart()

func restart() -> void:
	sim = Sim.new(randi())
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
		restart()
