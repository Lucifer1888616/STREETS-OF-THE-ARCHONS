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
var _idle_look := 10.0
var _fall := 0.0
var look: Dictionary = {}
var frozen := false
var _climb_from := Vector3.ZERO
var _climb_to := Vector3.ZERO
var _cam_dist := 4.2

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
	chosen.merge({"skin": "8a5a3c", "accent": "d8b23a", "beard": true, "build": 1.08})
	look = chosen
	fig.dress(look)

func in_vehicle() -> bool:
	return vehicle != null

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam_yaw -= e.relative.x * 0.0028 * Settings.mouse_sens
		cam_pitch = clampf(cam_pitch - e.relative.y * 0.0022 * Settings.mouse_sens, -1.2, 0.6)
		_idle_look = 0.0

func forward() -> Vector3:
	return Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))

func teleport(p: Vector3) -> void:
	global_position = p
	_fall = 0.0
	velocity = Vector3.ZERO

func _physics_process(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	_idle_look += delta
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
		climbing = maxf(0.0, climbing - delta * 2.2)
		var t := 1.0 - climbing
		global_position = _climb_from.lerp(_climb_to, t)
		global_position.y = lerpf(_climb_from.y, _climb_to.y, minf(1.0, t * 1.6))
		fig.animate(delta, 2.0, "crouch")
		_camera(delta)
		return
	var basis_y := Basis(Vector3.UP, cam_yaw)
	var dir := basis_y * Vector3(input.x, 0, input.y)
	var sprinting := Input.is_action_pressed("sprint") and stamina > 1.0 and input.length() > 0.1
	crouching = Input.is_action_pressed("crouch") and not swimming and not frozen
	var aiming := Input.is_action_pressed("aim") and not frozen
	var ground := MapData.height(global_position.x, global_position.z)
	swimming = global_position.y < MapData.WATER_Y - 0.55 and ground < MapData.WATER_Y - 1.1
	var speed := 4.3
	if sprinting:
		speed = 7.2 + Game.stats.stamina * 0.02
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
	velocity.x = move_toward(velocity.x, dir.x * speed, delta * 45.0)
	velocity.z = move_toward(velocity.z, dir.z * speed, delta * 45.0)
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
			if Input.is_action_just_pressed("jump") and not frozen:
				if not _try_climb():
					velocity.y = 6.4
		else:
			velocity.y -= 18.0 * delta
	move_and_slide()
	# a long drop hurts
	if is_on_floor() or swimming:
		if _fall < -13.0 and not swimming:
			world.damage(self, (-_fall - 13.0) * 7.0, null)
			shake = 0.6
			Audio.sfx("crash", -6.0)
		_fall = 0.0
	else:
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
	elif dir.length() > 0.1:
		face = dir
	if face.length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-face.x, -face.z), minf(1.0, delta * 14.0))
	if not frozen:
		if Input.is_action_just_pressed("lock_on"):
			lock = null if lock != null else world.nearest_target(global_position, forward(), 25.0)
		var held: bool = Arsenal.get_def(Game.current_weapon()).get("auto", false) and Input.is_action_pressed("attack")
		if Input.is_action_just_pressed("attack") or held:
			attack(aiming)
		if Input.is_action_just_pressed("weapon_next"):
			Game.weapon = (Game.weapon + 1) % Game.weapons.size()
	var id := Game.current_weapon()
	var armed: bool = not Arsenal.get_def(id).get("melee", false)
	fig.set_weapon(id)
	fig.gun.visible = id != "fists"
	var mode := "walk"
	if meditating:
		mode = "meditate"
	elif swimming:
		mode = "swim"
	elif crouching:
		mode = "crouch"
	elif armed and (aiming or lock != null or cooldown > 0.0):
		mode = "aim"
	fig.animate(delta, Vector2(velocity.x, velocity.z).length(), mode)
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
		fig.punch()
		var best: NPC = lock if lock != null and lock.global_position.distance_to(global_position) < w.range else world.nearest_target(global_position, forward(), w.range)
		if best != null:
			Audio.sfx("punch")
			var to := best.global_position - global_position
			rotation.y = atan2(-to.x, -to.z)
			world.damage(best, w.damage + Game.stats.strength * 0.2 + Game.stats.combat * 0.15, self)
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
	cooldown = w.rate
	Audio.sfx("shot", -4.0 if w.get("auto", false) else 0.0)
	var aim_dir := (to - from).normalized()
	var spread: float = w.spread * (1.0 - Game.stats.combat * 0.005)
	for i in int(w.get("pellets", 1)):
		var d := (aim_dir + Vector3(randf_range(-spread, spread), randf_range(-spread, spread) * 0.6, randf_range(-spread, spread))).normalized()
		if i == 0 and lock != null:
			d = aim_dir
		var end: Vector3 = from + d * w.range
		var q := PhysicsRayQueryParameters3D.create(from, end, 1 | 4 | 8, exclude)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			end = hit.position
			if hit.collider is NPC or hit.collider is Vehicle:
				world.damage(hit.collider, w.damage + Game.stats.combat * 0.15, self)
		world.tracer(from, end)
	world.muzzle_flash(from + aim_dir * 0.8)
	world.crime("gunfire", global_position, 0.35 if not w.get("auto", false) else 0.08)
	world.panic(global_position, 35.0)
	Game.train("combat", 0.1)
	return true

## Shooting from the wheel: whoever the camera is pointing at, out to the side or ahead.
func _driveby() -> void:
	if Input.is_action_just_pressed("weapon_next"):
		Game.weapon = (Game.weapon + 1) % Game.weapons.size()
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
	cam.global_position = want
	cam.global_transform.basis = rot
