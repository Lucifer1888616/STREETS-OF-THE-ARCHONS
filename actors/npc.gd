class_name NPC
extends CharacterBody3D
## Pedestrians, gang members, police, companions and named characters.

var fig: Humanoid
var kind := "civilian"    # civilian, vendor, pilgrim, musician, worker, tourist, alien, gang, police, ally, story
var faction := ""
var health := 60.0
var state := "walk"       # walk, idle, flee, fight, follow, down
var target: Node3D
var home := Vector3.ZERO
var loop: Array = []      # patrol points
var loop_i := 0
var speed := 1.4
var cooldown := 0.0
var down_time := 0.0
var armed := false
var weapon := "pistol"
var stun := 0.0
var talking := false
var pose := ""            # idle business: talk, bench, dance
var full := 0.0          # health when first hurt, for the target marker
var knock := Vector3.ZERO
var _blocked := 0.0
var angry := false
var ride: Vehicle
var ride_slot := 0
var _strafe := 1.0
var _strafe_t := 0.0
var damage := 7.0
var mission_tag := ""
var label_name := ""
var lines: Array = []
var world: Node

signal knocked_out(who: NPC)

func setup(w: Node, look: Dictionary, k: String, f := "") -> void:
	world = w
	kind = k
	faction = f
	collision_layer = 4
	collision_mask = 1 | 8
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.88
	add_child(cs)
	fig = Humanoid.new()
	add_child(fig)
	fig.dress(look)

var _stuck := 0.0

var phantom := false   # seen but not there: harmless, shadowless, gone at a touch
var _flicker := 2.0

func make_phantom() -> void:
	phantom = true
	damage = 0.0
	health = 1.0
	_flicker = randf_range(0.5, 4.0)
	for mi in fig.skeleton.get_children():
		if mi is MeshInstance3D:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Now and then a false thing stutters; a discerning eye catches it more often.
func _stutter(delta: float) -> void:
	_flicker -= delta
	fig.visible = _flicker > 0.09 or _flicker < 0.0
	if _flicker < 0.0:
		_flicker = randf_range(2.0, 6.0) * (1.0 - clampf(Game.stats.get("discernment", 10.0), 0.0, 90.0) / 130.0)

func name_tag(text: String, col := Color(1.0, 0.85, 0.35)) -> void:
	label_name = text
	var l := Label3D.new()
	l.text = text
	l.font_size = 40
	l.outline_size = 12
	l.pixel_size = 0.006
	l.modulate = col
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 2.25
	l.visibility_range_end = 25.0
	add_child(l)

func alive() -> bool:
	return state != "down"

func engage(t: Node3D) -> void:
	if state == "down":
		return
	target = t
	state = "fight"

func hurt(amount: float, from: Node3D) -> void:
	if state == "down" or kind == "story":
		return
	full = maxf(full, health)
	health -= amount
	cooldown = maxf(cooldown, 0.3)  # flinch
	if health <= 0.0:
		state = "down"
		down_time = 0.0
		collision_layer = 0
		knocked_out.emit(self)
		return
	if kind in ["gang", "police", "ally"] and from != null:
		engage(from)
		if kind == "gang":
			world.alert_gang(faction, global_position, from)
	else:
		state = "flee"
		target = from

func _physics_process(delta: float) -> void:
	if world == null:
		return
	if phantom:
		_stutter(delta)
	cooldown = maxf(0.0, cooldown - delta)
	var want := Vector3.ZERO
	var mode := "walk"
	if stun > 0.0 and state != "down":  # picking themselves up off the road
		stun -= delta
		velocity = Vector3(0, -6.0, 0)
		move_and_slide()
		fig.animate(delta, 0.0, "down" if stun > 0.5 else "crouch")
		if stun <= 0.0:
			fig.rotation.x = 0.0
			if angry and target != null and is_instance_valid(target):
				state = "fight"
		return
	if state == "ride":
		_ride(delta)
		return
	match state:
		"down":
			down_time += delta
			mode = "down"
			if down_time > 20.0 and mission_tag == "":
				queue_free()
				return
		"walk":
			if loop.is_empty():
				state = "idle"
			else:
				var to: Vector3 = loop[loop_i] - global_position
				to.y = 0
				if to.length() < 1.0:
					loop_i = (loop_i + 1) % loop.size()
				want = to.normalized() * speed
		"idle":
			pass
		"flee":
			if target == null or not is_instance_valid(target) or global_position.distance_to(target.global_position) > 45.0:
				state = "walk"
			else:
				var away := global_position - target.global_position
				away.y = 0
				want = away.normalized() * 5.0
		"follow":
			var p: Node3D = world.player
			if p.in_vehicle() and world.board(self, p.vehicle):
				return
			var foe: NPC = world.nearest_hostile(global_position, 12.0)
			if foe != null and not p.in_vehicle():
				engage(foe)
			var to := p.global_position - global_position
			if to.length() > 40.0 or (p.in_vehicle() and to.length() > 5.0):
				global_position = p.global_position + Vector3(1.5, 0.5, 1.5)
			to.y = 0
			# wedged behind a pillar or a car: catch up
			_stuck = _stuck + delta if to.length() > 4.0 and get_real_velocity().length() < 0.6 and not p.in_vehicle() else 0.0
			if _stuck > 2.0:
				_stuck = 0.0
				global_position = p.global_position - p.forward() * 0.9 + Vector3(0, 0.2, 0)
			if to.length() > 3.0:
				want = to.normalized() * (6.5 if to.length() > 8.0 else 3.0)
			visible = not p.in_vehicle()
		"fight":
			if target == null or not is_instance_valid(target) or (target is NPC and not target.alive()):
				state = "follow" if kind == "ally" else ("walk" if not loop.is_empty() else "idle")
				target = null
			else:
				var to := target.global_position - global_position
				to.y = 0
				var dist := to.length()
				var reach := 1.5 if not armed else (9.0 if weapon == "shotgun" else 16.0)
				if dist > 60.0:
					target = null
				elif dist > reach:
					want = to.normalized() * (4.6 if kind != "police" else 5.6)
				else:
					rotation.y = atan2(-to.x, -to.z)
					mode = "aim" if armed else "walk"
					if armed:  # shuffle sideways rather than stand still
						_strafe_t -= delta
						if _strafe_t <= 0.0:
							_strafe_t = randf_range(0.6, 1.8)
							_strafe = [-1.0, 0.0, 1.0][randi() % 3]
						want = Vector3(-to.z, 0, to.x).normalized() * _strafe * 1.8
					if cooldown <= 0.0:
						_strike(dist)
	velocity.x = want.x + knock.x
	velocity.z = want.z + knock.z
	knock = knock.move_toward(Vector3.ZERO, delta * 22.0)
	velocity.y = 0.0 if is_on_floor() else velocity.y - 20.0 * delta
	if state != "down":
		if want.length() > 0.1 and not (armed and state == "fight"):
			rotation.y = lerp_angle(rotation.y, atan2(-want.x, -want.z), minf(1.0, delta * 8.0))
		move_and_slide()
		# never fall through terrain that has not streamed in yet
		var ground := MapData.height(global_position.x, global_position.z)
		if global_position.y < ground - 0.5:
			global_position.y = ground
			velocity.y = 0
	if armed:
		fig.set_weapon(weapon)
	fig.gun.visible = armed and state == "fight"
	if state == "idle" and mode == "walk":
		if talking:
			mode = "talk"
		elif pose != "":
			mode = pose
			if pose == "talk" and fmod(fig.phase, 9.0) > 4.5:
				mode = "walk"  # listen for a while
	fig.animate(delta, Vector2(want.x, want.z).length(), mode)

func _strike(dist: float) -> void:
	if target == null:
		return
	if armed:
		cooldown = randf_range(0.25, 0.5) if weapon == "smg" else randf_range(1.0, 1.7)
		Audio.sfx("shot", -8.0)
		var muzzle := global_position + Vector3(0, 1.4, 0)
		var aim_at: Vector3 = world.aim_point(target)
		var hit_cover: Vector3 = world.cover_between(muzzle, aim_at, target)
		world.tracer(muzzle, hit_cover)
		if hit_cover.distance_to(aim_at) > 0.05:
			_strafe_t = 0.0  # no clear shot: shift position
		elif randf() < clampf(0.75 - dist * 0.025, 0.15, 0.75):
			world.damage(target, damage, self)
	else:
		cooldown = 0.9
		fig.punch()
		Audio.sfx("punch", -6.0)
		world.damage(target, damage, self)

const SEATS := [Vector3(0.22, 0.0, -0.05), Vector3(-0.22, 0.0, 0.8), Vector3(0.22, 0.0, 0.8)]

## Sit in the passenger seats and shoot back at anyone attacking.
func _ride(delta: float) -> void:
	var p: Node3D = world.player
	if ride == null or not is_instance_valid(ride) or p.vehicle != ride:
		leave_ride()
		return
	var slot: Vector3 = SEATS[ride_slot]
	var local := Vector3(slot.x * ride.spec.w, ride.seat.y, ride.seat.z + slot.z)
	if ride.cls() == "bike":
		local = Vector3(0, 0.3, 0.55)
	global_transform = Transform3D(Basis(Vector3.UP, ride.rotation.y), ride.global_transform * local)
	_sit(local)
	cooldown = maxf(0.0, cooldown - delta)
	var foe: NPC = world.nearest_hostile(global_position, 28.0)
	fig.gun.visible = foe != null and armed
	if foe != null and armed and cooldown <= 0.0:
		cooldown = randf_range(0.5, 1.1)
		Audio.sfx("shot", -8.0)
		world.tracer(global_position + Vector3(0, 1.2, 0), foe.global_position + Vector3(0, 1.1, 0))
		if randf() < 0.5:
			world.damage(foe, damage + 6.0, self)

## Passengers: arms round the rider on a motorcycle, hands in the lap in a car.
func _sit(local: Vector3) -> void:
	var seat_hips: Vector3
	var hands: Array
	var feet: Array
	if ride.cls() == "bike":
		seat_hips = Vector3(0, 1.01, 0.54)
		hands = [Vector3(-0.17, 1.2, 0.3), Vector3(0.17, 1.2, 0.3)]
		feet = [Vector3(-0.24, 0.5, 0.48), Vector3(0.24, 0.5, 0.48)]
	else:
		seat_hips = Vector3(local.x, ride.hips.y, local.z)
		hands = [seat_hips + Vector3(-0.14, 0.08, -0.3), seat_hips + Vector3(0.14, 0.08, -0.3)]
		feet = [seat_hips + Vector3(-0.12, -0.34, -0.56), seat_hips + Vector3(0.12, -0.34, -0.56)]
	var to_fig := func(p: Vector3) -> Vector3: return (p - local) / fig.scale.x
	fig.gun.visible = fig.gun.visible and ride.cls() != "bike"
	fig.seat_pose(to_fig.call(seat_hips), 0.12 if ride.cls() == "bike" else 0.04, hands.map(to_fig), feet.map(to_fig), 0.4)

func board_ride(v: Vehicle, slot: int) -> void:
	ride = v
	ride_slot = slot
	state = "ride"
	collision_layer = 0
	collision_mask = 0
	visible = true

func leave_ride() -> void:
	var at := global_position
	if ride != null and is_instance_valid(ride):
		at = ride.global_position + ride.global_transform.basis.x * (ride.spec.w * 0.5 + 0.9 + ride_slot * 0.4)
	ride = null
	state = "follow" if kind == "ally" else "walk"
	collision_layer = 4
	collision_mask = 1 | 8
	global_position = at + Vector3(0, 0.3, 0)
	rotation = Vector3(0, rotation.y, 0)

## Thrown out of a car.
func tumble(seconds: float, at_who: Node3D, fights: bool) -> void:
	stun = seconds
	target = at_who
	angry = fights
	state = "idle" if fights else "flee"
