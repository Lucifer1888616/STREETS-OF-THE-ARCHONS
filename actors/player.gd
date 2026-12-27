class_name Player
extends CharacterBody3D
## Moshe Reed: on-foot movement, swimming, climbing, combat and camera.

var world: Node
var fig: Humanoid
var cam: Camera3D
var cam_yaw := 0.0
var cam_pitch := -0.22
var vehicle: Vehicle
var lock: NPC
var stamina := 100.0
var breath := 100.0
var swimming := false
var crouching := false
var meditating := false
var climbing := 0.0
var cooldown := 0.0
var shake := 0.0
var entering = null            # {car, t, phase, from}
var roll_t := 0.0
var _roll_dir := Vector3.ZERO
var combo := 0
var _combo_t := 0.0
var blocking := false
var wheel_open := false
var wheel_vec := Vector2.ZERO
var _wheel_held := -1.0
var _auto_lock := false
var cinematic := false    # a cutscene owns the camera
var parachute := false   # carried: granted on leaving an aircraft
var falling := false     # free fall or under canopy
var canopy: Node3D
var _idle_look := 10.0
var _fall := 0.0
var look: Dictionary = {}
var frozen := false
var _climb_from := Vector3.ZERO
var _climb_to := Vector3.ZERO
var _cam_dist := 4.2
var pace := 0.0       # planar speed on the ground, which builds and bleeds off
var heading := 0.0    # direction of travel, which turns in arcs at speed
var air_t := 0.0
var land_t := 0.0
var _out_t := 0.0
var _out_from := Vector3.ZERO
const WALK := 1.9
const JOG := 4.8
const SPRINT := 7.6

func setup(w: Node) -> void:
	world = w
	collision_layer = 2
	collision_mask = 1 | 4 | 8
	floor_snap_length = 0.35
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.88
	cs.name = "Shape"
	add_child(cs)
	fig = Humanoid.new()
	add_child(fig)
	wear(Game.outfit)
	cam = Camera3D.new()
	cam.fov = 68.0
	cam.far = 2200.0
	cam.top_level = true
	add_child(cam)
	cam.current = true

const OUTFITS := {
	"street": {"name": "Grove streetwear", "cost": 0, "top": "1f7a48", "pants": "2b3548", "style": "cap", "cut": "tee"},
	"linen": {"name": "Ceremonial linen", "cost": 300, "top": "ede9dc", "pants": "ddd8c8", "style": "short", "cut": "robe"},
	"gold": {"name": "Emerald and gold", "cost": 700, "top": "0f5c38", "pants": "12241c", "style": "bandana", "shoes": "d8b23a", "cut": "tank"},
	"shadow": {"name": "Night watch", "cost": 450, "top": "1b1d22", "pants": "15161a", "style": "hood", "shoes": "222222", "cut": "hoodie"},
}

func wear(id: String) -> void:
	var chosen: Dictionary = OUTFITS.get(id, OUTFITS.street).duplicate()
	chosen.merge({"skin": "8a5a3c", "accent": "d8b23a", "beard": true, "build": body_build()})
	look = chosen
	fig.dress(look)

## Muscle and fat show on the body.
func body_build() -> float:
	return snappedf(1.02 + Game.stats.get("muscle", 10.0) * 0.0022 + maxf(0.0, Game.stats.get("fat", 10.0) - 10.0) * 0.004, 0.04)

func refresh_body() -> void:
	if not is_equal_approx(look.get("build", 0.0), body_build()):
		wear(Game.outfit)

func drop_from(height_velocity: Vector3) -> void:
	falling = true
	parachute = true
	velocity = height_velocity

func open_chute() -> void:
	if not falling or not parachute or canopy != null:
		return
	parachute = false
	var k := MeshKit.new()
	var m := Mats.vcol()
	for i in 8:
		var a := -0.9 + 1.8 * i / 8.0
		var b := -0.9 + 1.8 * (i + 1) / 8.0
		var p := func(x: float, z: float) -> Vector3: return Vector3(sin(x) * 3.2, 3.2 + cos(x) * 1.6, z)
		var col := Color(0.1, 0.55, 0.32) if i % 2 == 0 else Color(0.93, 0.9, 0.8)
		k.cquad(m, p.call(a, 1.2), p.call(b, 1.2), p.call(b, -1.2), p.call(a, -1.2), col)
		k.cquad(m, p.call(a, -1.2), p.call(b, -1.2), p.call(b, 1.2), p.call(a, 1.2), col.darkened(0.3))
	for x in [-0.85, -0.3, 0.3, 0.85]:
		k.tube(m, Vector3(0, 1.5, 0), Vector3(sin(x) * 3.2, 3.2 + cos(x) * 1.6, 0), 0.012, Color(0.1, 0.1, 0.1), 3)
	canopy = Node3D.new()
	add_child(canopy)
	k.attach(canopy, false)
	Audio.sfx("skid", -4.0)

func fold_chute() -> void:
	if canopy != null:
		canopy.queue_free()
		canopy = null
	falling = false
	parachute = false

func _skydive(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Basis(Vector3.UP, cam_yaw) * Vector3(input.x, 0, input.y)
	if Input.is_action_just_pressed("jump"):
		open_chute()
	var glide := 11.0 if canopy != null else 6.0
	velocity.x = move_toward(velocity.x, dir.x * glide, delta * 8.0)
	velocity.z = move_toward(velocity.z, dir.z * glide, delta * 8.0)
	velocity.y = move_toward(velocity.y, -5.0 if canopy != null else -45.0, delta * (30.0 if canopy != null else 20.0))
	var impact := -velocity.y
	move_and_slide()
	var ground := maxf(MapData.height(global_position.x, global_position.z), MapData.WATER_Y - 1.0)
	if is_on_floor() or global_position.y <= ground + 0.05:
		if canopy == null and impact > 13.0 and ground > MapData.WATER_Y:
			world.damage(self, (impact - 13.0) * 7.0, null)
		fold_chute()
		_fall = 0.0
		velocity = Vector3.ZERO
	if velocity.length() > 0.5:
		rotation.y = lerp_angle(rotation.y, cam_yaw, minf(1.0, delta * 4.0))
	fig.animate(delta, 0.0, "hang" if canopy != null else "freefall")
	_camera(delta)

func in_vehicle() -> bool:
	return vehicle != null

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode >= KEY_1 and e.physical_keycode <= KEY_6:
		var want: String = Arsenal.ORDER[e.physical_keycode - KEY_1]
		if Game.weapons.has(want):
			Game.weapon = Game.weapons.find(want)
		return
	if wheel_open and e is InputEventMouseMotion:
		wheel_vec = (wheel_vec + e.relative * 0.012).limit_length(1.0)
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam_yaw -= e.relative.x * 0.0028 * Settings.mouse_sens
		cam_pitch = clampf(cam_pitch - e.relative.y * 0.0022 * Settings.mouse_sens, -1.2, 0.6)
		_idle_look = 0.0

func forward() -> Vector3:
	return Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))

func teleport(p: Vector3) -> void:
	global_position = p
	fold_chute()
	entering = null
	roll_t = 0.0
	_fall = 0.0
	velocity = Vector3.ZERO
	pace = 0.0
	air_t = 0.0
	land_t = 0.0
	climbing = 0.0
	_out_t = 0.0
	fig.position = Vector3.ZERO

## Visual only: the figure slides from the seat to where it now stands.
func step_out(seat: Vector3) -> void:
	_out_t = 0.35
	_out_from = seat - global_position

func _physics_process(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	_idle_look += delta
	_combo_t -= delta
	if _combo_t <= 0.0:
		combo = 0
	_weapon_wheel(delta)
	if entering != null:
		_climb_in(delta)
		_camera(delta)
		return
	shake = move_toward(shake, 0.0, delta * 1.8)
	if vehicle != null:
		global_position = vehicle.global_position
		fig.animate(delta, 0.0, "sit")
		if not frozen:
			_driveby()
		_camera(delta)
		return
	var input := Vector2.ZERO if frozen else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if climbing > 0.0:
		_climbing(delta)
		return
	if _out_t > 0.0:
		_out_t = maxf(0.0, _out_t - delta)
		fig.global_position = global_position + _out_from * (_out_t / 0.35)
		if _out_t <= 0.0:
			fig.position = Vector3.ZERO
	if roll_t > 0.0:
		_rolling(delta)
		return
	if falling:
		_skydive(delta)
		return
	var basis_y := Basis(Vector3.UP, cam_yaw)
	var dir := basis_y * Vector3(input.x, 0, input.y)
	var sprinting := Input.is_action_pressed("sprint") and stamina > 1.0 and input.length() > 0.1
	crouching = Input.is_action_pressed("crouch") and not swimming and not frozen
	var aiming := Input.is_action_pressed("aim") and not frozen
	var ground := MapData.height(global_position.x, global_position.z)
	swimming = global_position.y < MapData.WATER_Y - 0.55 and ground < MapData.WATER_Y - 1.1
	var walking := Input.is_action_pressed("walk")
	var speed := WALK if walking else JOG
	if sprinting:
		speed = SPRINT + Game.stats.stamina * 0.02 - maxf(0.0, Game.stats.fat - 40.0) * 0.03
		Game.train("fat", -delta * 0.08)
		stamina = maxf(0.0, stamina - delta * 14.0 * (1.0 - Game.stats.stamina * 0.006))
		Game.train("stamina", delta * 0.12)
	else:
		stamina = minf(100.0, stamina + delta * 12.0)
	if crouching:
		speed = 2.0
	if aiming:
		speed = 2.4
	if swimming:
		speed = 2.2 + Game.stats.swimming * 0.025 + (1.0 if sprinting else 0.0)
		if input.length() > 0.1:
			Game.train("swimming", delta * 0.3)
	if input.length() > 0.1:
		meditating = false
	land_t = maxf(0.0, land_t - delta)
	var push := clampf(input.length(), 0.0, 1.0)  # a gentle stick walks, a full one jogs
	var strafing := aiming or lock != null or crouching or swimming
	var planar := Vector3(velocity.x, 0, velocity.z)
	if not is_on_floor() and not swimming:
		# committed to the jump: only a little steering
		if push > 0.1:
			planar = planar.move_toward(dir.normalized() * maxf(planar.length(), 2.0), delta * 4.0)
		pace = planar.length()
	elif strafing:
		planar = planar.move_toward(dir * speed, delta * 32.0)
		pace = planar.length()
		if pace > 0.2:
			heading = atan2(planar.x, planar.z)
	elif push > 0.1:
		var target := atan2(dir.x, dir.z)
		if pace < 0.6:
			heading = target
		var diff := angle_difference(heading, target)
		if absf(diff) > 2.3 and pace > 5.5:  # plant a foot and turn right round
			pace = 1.5
			heading = target
			Audio.sfx("skid", -16.0)
		var turn := delta * (6.0 if pace > 6.0 else 14.0)
		heading += clampf(angle_difference(heading, target), -turn, turn)
		var goal := speed * push * (0.6 if land_t > 0.0 else 1.0)
		pace = move_toward(pace, goal, delta * (15.0 if goal > pace else 20.0))
		planar = Vector3(sin(heading), 0, cos(heading)) * pace
	else:
		pace = move_toward(pace, 0.0, delta * 24.0)
		planar = Vector3(sin(heading), 0, cos(heading)) * pace
	velocity.x = planar.x
	velocity.z = planar.z
	if swimming:
		var vy := 0.0
		if Input.is_action_pressed("jump"):
			vy = 2.5
		elif Input.is_action_pressed("crouch"):
			vy = -2.5
		elif global_position.y < MapData.WATER_Y - 1.25:
			vy = 1.6
		velocity.y = vy
		if global_position.y > MapData.WATER_Y - 1.2 and vy > 0:
			velocity.y = 0
		var under := global_position.y < MapData.WATER_Y - 2.0
		breath = clampf(breath + delta * (-6.0 if under else 30.0), 0.0, 100.0)
		if breath <= 0.0:
			world.damage(self, delta * 10.0, null)
	else:
		breath = 100.0
		if is_on_floor():
			velocity.y = 0.0
			if Input.is_action_just_pressed("jump") and not frozen and (lock != null or aiming):
				start_roll(dir if dir.length() > 0.1 else -forward())
			elif Input.is_action_just_pressed("jump") and not frozen:
				if not _try_climb():
					velocity.y = 6.4
		else:
			velocity.y -= 18.0 * delta
	blocking = aiming and lock == null and Arsenal.get_def(Game.current_weapon()).get("melee", false)
	move_and_slide()
	# a wall takes the speed out of you
	pace = minf(pace, Vector2(get_real_velocity().x, get_real_velocity().z).length() + 1.5)
	# catch a ledge out of a jump
	if not is_on_floor() and not swimming and velocity.y < 2.5 and air_t > 0.1 and input.y < -0.5 and not frozen:
		if _try_climb():
			return
	# a long drop hurts
	if is_on_floor() or swimming:
		if air_t > 0.35 and not swimming:  # landing
			if _fall < -9.0 and pace > 3.0:
				start_roll(Vector3(velocity.x, 0, velocity.z))
			else:
				land_t = 0.22
		air_t = 0.0
		if _fall < -13.0 and not swimming:
			world.damage(self, (-_fall - 13.0) * 7.0, null)
			shake = 0.6
			Audio.sfx("crash", -6.0)
		_fall = 0.0
	else:
		air_t += delta
		_fall = minf(_fall, velocity.y)
	if global_position.y < ground - 1.0:
		global_position.y = ground + 0.1
		velocity.y = 0
	# facing
	if lock != null and (not is_instance_valid(lock) or not lock.alive() or lock.global_position.distance_to(global_position) > 35.0):
		lock = null
	var face := Vector3.ZERO
	if lock != null:
		face = lock.global_position - global_position
		cam_yaw = lerp_angle(cam_yaw, atan2(-face.x, -face.z), minf(1.0, delta * 5.0))
	elif aiming:
		face = forward()
	elif pace > 0.4:
		face = Vector3(velocity.x, 0, velocity.z)
	elif dir.length() > 0.1:
		face = dir
	var was := rotation.y
	if face.length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-face.x, -face.z), minf(1.0, delta * 14.0))
	# lean into turns; legs follow the way you are really going
	var turning := angle_difference(was, rotation.y) / maxf(delta, 0.001)
	fig.lean = lerpf(fig.lean, clampf(turning * pace * 0.008, -0.22, 0.22), minf(1.0, delta * 10.0))
	fig.move_angle = angle_difference(rotation.y, atan2(-velocity.x, -velocity.z)) if pace > 0.4 and strafing else 0.0
	# the camera drifts round behind you once you leave it alone
	if _idle_look > 1.2 and not strafing and pace > 3.0 and input.y < -0.3 and absf(input.x) > 0.15:
		cam_yaw = lerp_angle(cam_yaw, atan2(-velocity.x, -velocity.z), minf(1.0, delta * 1.3))
	if not frozen:
		var gun: bool = not Arsenal.get_def(Game.current_weapon()).get("melee", false)
		if Input.is_action_just_pressed("aim") and gun and lock == null:
			var t: NPC = world.nearest_target(global_position, forward(), 32.0)
			if t != null and forward().dot((t.global_position - global_position).normalized()) > 0.93:
				lock = t
				_auto_lock = true
		if _auto_lock and not Input.is_action_pressed("aim"):
			lock = null
			_auto_lock = false
		if Input.is_action_just_pressed("lock_on"):
			lock = null if lock != null else world.nearest_target(global_position, forward(), 25.0)
		var held: bool = Arsenal.get_def(Game.current_weapon()).get("auto", false) and Input.is_action_pressed("attack")
		if Input.is_action_just_pressed("attack") or held:
			attack(aiming)
	var id := Game.current_weapon()
	var armed: bool = not Arsenal.get_def(id).get("melee", false)
	fig.set_weapon(id)
	fig.gun.visible = id != "fists"
	var mode := "walk"
	if blocking:
		mode = "block"
	elif cinematic:
		mode = "talk" if world.cutscene.speaker == self else "walk"
	elif meditating:
		mode = "meditate"
	elif swimming:
		mode = "swim"
	elif not is_on_floor() and air_t > 0.08:
		mode = "jump"
	elif land_t > 0.0:
		mode = "land"
	elif crouching:
		mode = "crouch"
	elif armed and (aiming or lock != null or cooldown > 0.0):
		mode = "aim2" if id in ["rifle", "shotgun", "smg"] else "aim"
	fig.animate(delta, Vector2(velocity.x, velocity.z).length(), mode)
	_camera(delta)

func start_roll(dir: Vector3) -> void:
	if roll_t > 0.0 or swimming:
		return
	roll_t = 0.5
	_roll_dir = Vector3(dir.x, 0, dir.z).normalized()
	rotation.y = atan2(-_roll_dir.x, -_roll_dir.z)

func _rolling(delta: float) -> void:
	roll_t = maxf(0.0, roll_t - delta)
	velocity.x = _roll_dir.x * 8.0
	velocity.z = _roll_dir.z * 8.0
	velocity.y = -2.0 if is_on_floor() else velocity.y - 18.0 * delta
	move_and_slide()
	fig.roll = 1.0 - roll_t / 0.5
	fig.animate(delta, 0.0, "roll" if roll_t > 0.0 else "walk")
	_camera(delta)

## Where the driver's door is, in the world.
func _door_of(v: Vehicle) -> Vector3:
	var at := v.global_transform * Vector3(-(v.spec.w * 0.5 + 0.5), 0.0, -0.2)
	at.y = global_position.y
	return at

func begin_entry(v: Vehicle) -> void:
	entering = {"car": v, "t": 0.0, "phase": "walk", "from": global_position}
	lock = null
	meditating = false
	velocity = Vector3.ZERO
	v.held = 2.5

## Walk to the door, haul out whoever is there, and slide into the seat.
func _climb_in(delta: float) -> void:
	var v = entering.car
	if not is_instance_valid(v) or v.wrecked or global_position.distance_to(v.global_position) > 10.0:
		entering = null
		return
	entering.t += delta
	var door := _door_of(v)
	if entering.phase == "walk":
		var to := door - global_position
		to.y = 0
		if to.length() < 0.3 or entering.t > 1.3:
			entering.phase = "in"
			entering.t = 0.0
			entering.from = global_position
			v.held = 1.5
			if v.driver == "ai":
				world.jack(v)
			world.swing_door(v)
			get_node("Shape").disabled = true
		else:
			var step := to.normalized() * minf(5.5 * delta, to.length())
			global_position += step
			rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 12.0))
			fig.animate(delta, 5.5, "walk")
		return
	var k := clampf(entering.t / 0.45, 0.0, 1.0)
	var seat: Vector3 = v.global_transform * v.seat
	global_position = (entering.from as Vector3).lerp(seat, k)
	rotation.y = lerp_angle(rotation.y, v.rotation.y, minf(1.0, delta * 10.0))
	if v.cls() == "bike":  # swing a leg over the saddle
		fig.roll = k
		fig.animate(delta, 0.0, "mount")
	else:
		fig.animate(delta, 0.0, "crouch" if k < 0.6 else "drive")
	if k >= 1.0:
		entering = null
		world.enter_vehicle(v)

## Tap to cycle; hold for the wheel, which slows time while you choose.
func _weapon_wheel(delta: float) -> void:
	var usable := not frozen and entering == null
	if usable and Input.is_action_just_pressed("weapon_next"):
		_wheel_held = 0.0
	if _wheel_held < 0.0:
		return
	if usable and Input.is_action_pressed("weapon_next"):
		_wheel_held += delta / maxf(Engine.time_scale, 0.1)
		if _wheel_held > 0.22 and not wheel_open and Game.weapons.size() > 1:
			wheel_open = true
			wheel_vec = Vector2.ZERO
			Engine.time_scale = 0.3
		var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
		if wheel_open and stick.length() > 0.4:
			wheel_vec = stick.limit_length(1.0)
		return
	if wheel_open:
		if wheel_vec.length() > 0.3:
			Game.weapon = wheel_sector(wheel_vec, Game.weapons.size())
		wheel_open = false
		Engine.time_scale = 1.0
	else:
		Game.weapon = (Game.weapon + 1) % Game.weapons.size()
	_wheel_held = -1.0

## Which of n slots a direction points at; slot 0 is at twelve o'clock.
static func wheel_sector(dir: Vector2, n: int) -> int:
	return posmod(roundi((dir.angle() + PI * 0.5) / (TAU / n)), n)

func _climbing(delta: float) -> void:
	climbing = maxf(0.0, climbing - delta * 1.6)
	var t := 1.0 - climbing
	var grip := maxf(_climb_from.y, _climb_to.y - 1.35)  # hands on the edge
	if t < 0.45:
		global_position = Vector3(_climb_from.x, lerpf(_climb_from.y, grip, t / 0.45), _climb_from.z)
		fig.animate(delta, 0.0, "hang")
	else:
		var k := (t - 0.45) / 0.55
		global_position = Vector3(lerpf(_climb_from.x, _climb_to.x, k * k), lerpf(grip, _climb_to.y, minf(1.0, k * 1.5)), lerpf(_climb_from.z, _climb_to.z, k * k))
		fig.animate(delta, 2.0, "crouch")
	_camera(delta)

func _try_climb() -> bool:
	var f := Vector3(-sin(rotation.y), 0, -cos(rotation.y))
	var space := get_world_3d().direct_space_state
	var low := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.6, 0), global_position + Vector3(0, 0.6, 0) + f * 0.9, 1)
	if space.intersect_ray(low).is_empty():
		return false
	var probe := global_position + f * 1.0 + Vector3(0, 2.7, 0)
	var down := PhysicsRayQueryParameters3D.create(probe, probe + Vector3(0, -2.2, 0), 1)
	var hit := space.intersect_ray(down)
	if hit.is_empty() or hit.position.y - global_position.y < 0.6 or hit.position.y - global_position.y > 2.6:
		return false
	_climb_from = global_position
	_climb_to = hit.position + Vector3(0, 0.05, 0)
	climbing = 1.0
	velocity = Vector3.ZERO
	return true

func attack(aiming: bool) -> void:
	if cooldown > 0.0 or swimming:
		return
	meditating = false
	var id := Game.current_weapon()
	var w := Arsenal.get_def(id)
	if w.get("melee", false):
		cooldown = w.rate
		var flying := pace > 6.0 and id == "fists"
		var best: NPC = lock if lock != null and lock.global_position.distance_to(global_position) < w.range else world.nearest_target(global_position, forward(), w.range)
		combo = combo % 3 + 1
		_combo_t = 0.9
		if flying or (combo == 3 and id == "fists"):
			fig.kick()
		else:
			fig.punch(combo == 2)
		if best != null:
			Audio.sfx("punch")
			var to := best.global_position - global_position
			rotation.y = atan2(-to.x, -to.z)
			var hit: float = w.damage + Game.stats.strength * 0.2 + Game.stats.combat * 0.15
			if flying:
				hit *= 1.6
				cooldown = 0.9
				best.knock = Vector3(to.x, 0, to.z).normalized() * 11.0
				shake = 0.3
			if combo == 3:  # the finisher sends them sprawling
				hit *= 1.9
				cooldown = w.rate * 1.6
				best.knock = Vector3(to.x, 0, to.z).normalized() * 9.0
				shake = 0.25
			world.puff(best.global_position + Vector3(0, 1.2, 0))
			world.damage(best, hit, self)
			Game.train("combat", 0.4)
			Game.train("strength", 0.1)
		return
	var from := global_position + Vector3(0, 1.45, 0)
	var to: Vector3 = from + forward() * w.range
	if lock != null:
		to = lock.global_position + Vector3(0, 1.1, 0)
	elif aiming:
		to = cam.global_position - cam.global_transform.basis.z * w.range
	else:
		var t: NPC = world.nearest_target(global_position, forward(), minf(w.range, 30.0))
		if t != null:
			to = t.global_position + Vector3(0, 1.1, 0)
	fire(id, from, to, [get_rid()])

## One trigger pull: ammunition, pellets, spread, hits and the noise it makes.
func fire(id: String, from: Vector3, to: Vector3, exclude: Array) -> bool:
	var w := Arsenal.get_def(id)
	if Game.rounds(id) <= 0:
		if cooldown <= 0.0:
			Game.say("Out of ammunition. Watchman Supply sells more.")
			cooldown = 0.6
		return false
	Game.ammo[id] = Game.rounds(id) - 1
	var level := Game.skill_level(id)
	cooldown = w.rate * (1.0 - level * 0.08)
	Audio.sfx("shot", -4.0 if w.get("auto", false) else 0.0)
	var aim_dir := (to - from).normalized()
	var spread: float = w.spread * (1.0 - Game.stats.combat * 0.004) * (1.0 - level * 0.28)
	for i in int(w.get("pellets", 1)):
		var d := (aim_dir + Vector3(randf_range(-spread, spread), randf_range(-spread, spread) * 0.6, randf_range(-spread, spread))).normalized()
		if i == 0 and lock != null:
			d = aim_dir
		var end: Vector3 = from + d * w.range
		var q := PhysicsRayQueryParameters3D.create(from, end, 1 | 4 | 8, exclude)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			end = hit.position
			world.puff(end)
			if hit.collider.has_meta("core"):
				world.missions.hit_core(hit.collider.get_meta("core"), w.damage + Game.stats.combat * 0.15)
			elif hit.collider is NPC or hit.collider is Vehicle:
				world.damage(hit.collider, w.damage + Game.stats.combat * 0.15, self)
				Game.practise(id, 0.5)
		world.tracer(from, end)
	world.muzzle_flash(from + aim_dir * 0.8)
	world.crime("gunfire", global_position, 0.35 if not w.get("auto", false) else 0.08)
	world.panic(global_position, 35.0)
	Game.train("combat", 0.1)
	Game.practise(id, 0.1)
	return true

## Shooting from the wheel: whoever the camera is pointing at, out to the side or ahead.
func _driveby() -> void:
	if vehicle.cls() == "space":  # the craft has its own light to throw
		if Input.is_action_pressed("attack") or Input.is_action_pressed("aim"):
			world.sky_war.fire(vehicle)
		return
	var id := Game.current_weapon()
	var w := Arsenal.get_def(id)
	if not w.get("driveby", false):
		return
	var held: bool = w.get("auto", false) and Input.is_action_pressed("attack")
	if not (Input.is_action_just_pressed("attack") or held) or cooldown > 0.0:
		return
	var dir := forward()
	var from: Vector3 = vehicle.global_position + Vector3(0, 1.3, 0) + dir * (vehicle.spec.w * 0.5)
	var to: Vector3 = from + dir * 40.0
	var t: NPC = world.nearest_target(vehicle.global_position, dir, 30.0)
	if t != null:
		to = t.global_position + Vector3(0, 1.0, 0)
	fire(id, from, to, [get_rid(), vehicle.get_rid()])

func _camera(delta: float) -> void:
	if cinematic:
		return
	cooldown = maxf(0.0, cooldown - delta) if vehicle != null else cooldown
	var joy := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if joy.length() > 0.2:
		cam_yaw -= joy.x * delta * 2.6 * Settings.mouse_sens
		cam_pitch = clampf(cam_pitch - joy.y * delta * 1.8, -1.2, 0.6)
	var aiming := Input.is_action_pressed("aim") and vehicle == null
	var dist := 4.2
	var focus := global_position + Vector3(0, 1.55, 0)
	if vehicle != null:
		dist = vehicle.cam_distance()
		focus = vehicle.global_position + Vector3(0, 1.4, 0)
		# swing back behind the car once the player stops looking around
		var shooting := Input.is_action_pressed("attack") or Input.is_action_pressed("aim")
		if joy.length() > 0.2:
			_idle_look = 0.0
		if absf(vehicle.speed) > 4.0 and _idle_look > 1.4 and not shooting:
			cam_yaw = lerp_angle(cam_yaw, vehicle.rotation.y + (PI if vehicle.speed < -2.0 else 0.0), minf(1.0, delta * 2.2))
	elif aiming:
		dist = 2.0
		focus += Basis(Vector3.UP, cam_yaw) * Vector3(0.6, 0.1, 0)
	_cam_dist = lerpf(_cam_dist, dist, minf(1.0, delta * 6.0))
	var rot := Basis(Vector3.UP, cam_yaw) * Basis(Vector3.RIGHT, cam_pitch)
	var want := focus + rot * Vector3(0, 0, _cam_dist)
	var q := PhysicsRayQueryParameters3D.create(focus, want, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		want = focus.lerp(hit.position, 0.92)
	want.y = maxf(want.y, MapData.height(want.x, want.z) + 0.25)
	if shake > 0.0:
		want += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake * 0.18
	var rush := 0.0
	if vehicle != null:
		rush = clampf((absf(vehicle.speed) - 12.0) / 30.0, 0.0, 1.0) * 11.0
	elif pace > 5.5:
		rush = 7.0
	cam.fov = lerpf(cam.fov, 68.0 + rush, minf(1.0, delta * 4.0))
	cam.global_position = want
	cam.global_transform.basis = rot
