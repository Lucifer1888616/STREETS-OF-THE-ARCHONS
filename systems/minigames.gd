class_name Minigames
extends Node
## Timed button games: the lowrider bounce contest and the bench press.

const ARROWS := ["move_forward", "move_back", "move_left", "move_right"]
const LOWRIDER_FEE := 100
const LOWRIDER_PRIZE := 400
const LOWRIDER_BEATS := 16
const BEAT := 0.9
const WINDOW := 0.28
const PRESS_TIME := 12.0

var world: Node
var kind := ""
var t := 0.0
var notes: Array = []    # [time, arrow index, state]  state: 0 waiting, 1 hit, -1 missed
var score := 0
var reps := 0
var effort := 0.0
var _side := 0

func stop() -> void:
	if kind != "":
		world.player.frozen = false
	kind = ""
	notes.clear()

func start_lowrider() -> bool:
	var v: Vehicle = world.player.vehicle
	if kind != "" or v == null or not v.has_hydraulics() or not Game.pay(LOWRIDER_FEE):
		return false
	kind = "lowrider"
	t = 0.0
	score = 0
	v.speed = 0.0
	notes.clear()
	for i in LOWRIDER_BEATS:
		notes.append([1.8 + i * BEAT, randi() % 4, 0])
	world.player.frozen = true
	Game.say("Hit each arrow as it reaches the line.")
	return true

func start_bench() -> bool:
	if kind != "" or not Game.pay(25):
		return false
	kind = "bench"
	t = 0.0
	reps = 0
	effort = 0.0
	_side = 0
	world.player.frozen = true
	Game.say("Alternate Left and Right to lift.")
	return true

func press(arrow: int) -> bool:
	for n in notes:
		if n[2] == 0 and absf(n[0] - t) < WINDOW:
			if n[1] == arrow:
				n[2] = 1
				score += 1
				if world.player.vehicle != null:
					world.player.vehicle.hop_v = 4.6
				Audio.sfx("pickup", -6.0)
				return true
			n[2] = -1
			return false
	return false

func lift(side: int) -> void:
	if side == _side:
		return
	_side = side
	effort += 0.18 * (1.0 + Game.stats.strength * 0.004)
	if effort >= 1.0:
		effort = 0.0
		reps += 1
		Audio.sfx("punch", -8.0)

func tick(delta: float) -> void:
	if kind == "":
		return
	t += delta
	if kind == "lowrider":
		if world.player.vehicle == null:
			stop()
			return
		for i in 4:
			if Input.is_action_just_pressed(ARROWS[i]):
				press(i)
		for n in notes:
			if n[2] == 0 and t > n[0] + WINDOW:
				n[2] = -1
		if t > notes.back()[0] + 1.0:
			_finish_lowrider()
	else:
		if Input.is_action_just_pressed("move_left"):
			lift(-1)
		if Input.is_action_just_pressed("move_right"):
			lift(1)
		effort = maxf(0.0, effort - delta * 0.12)
		if t > PRESS_TIME:
			_finish_bench()

func _finish_lowrider() -> void:
	var percent := score * 100 / notes.size()
	stop()
	if percent >= 70:
		Game.money += LOWRIDER_PRIZE
		Game.train("reputation", 6.0)
		Audio.sfx("pass")
		world.hud.banner("YOU WIN", "%d%% on the beat    +$%d    RESPECT +" % [percent, LOWRIDER_PRIZE], Color(0.98, 0.8, 0.3))
	else:
		Audio.sfx("fail")
		world.hud.banner("OUT-BOUNCED", "%d%% on the beat. You need 70%%." % percent, Color(0.95, 0.4, 0.3))

func _finish_bench() -> void:
	var done := reps
	stop()
	Game.train("muscle", done * 0.8)
	Game.train("strength", done * 0.5)
	Game.train("fat", -done * 0.3)
	Game.advance_time(1.0)
	world.player.refresh_body()
	world.hud.banner("BENCH PRESS", "%d reps" % done, Color(0.6, 1.0, 0.7), 2.5)
