class_name Vehicle
extends CharacterBody3D
## Parametric vehicle with arcade handling for road, water and air classes.

var spec: Dictionary
var color := Color.WHITE
var world: Node
var driver := ""          # "", "player", "ai"
var speed := 0.0
var lift := 0.0
var steer := 0.0
var health := 100.0
var body_root: Node3D
var wheels: Array[Node3D] = []
var rotor: Node3D
var rider: Humanoid
var beam: MeshInstance3D
var bumper: MeshInstance3D
var cracks: MeshInstance3D
var on_fire := false
var flames: CPUParticles3D
var panic := 0.0
var held := 0.0            # AI waits while someone reaches for the door
var gunner := ""           # faction of an armed driver out looking for trouble
var _burst := 0.0
var mods := {}             # nitro, wheels, spoiler, neon, hydraulics
var nitro_t := 0.0
var shove := Vector3.ZERO  # pushed by a collision while on AI rails
var rider_look: Dictionary = {}
var _climb := 0.0
var _was_grounded := true
var _skid_t := 0.0
var seat := Vector3(0, 0.25, 0.1)  # where the driver sits
var wheelie := 0.0         # nose up (or, braking, tail up) on two wheels
var wheelie_m := 0.0
var hips := Vector3.ZERO      # where a car driver's hips rest
var wheel_at := Vector3.ZERO  # the steering wheel
var pedals: Array[Node3D] = []
var _crank := 0.0
var _posed := ""
var _foot_down := 1.0   # eases between resting on the ground and on the peg
var burnout := false
var tyre_smoke: CPUParticles3D
var _rider_rest := Vector3.ZERO
var _slope := Vector2.ZERO  # pitch and roll of the ground underneath
var _air_pitch := 0.0
var _sus := 0.0             # suspension travel and its speed
var _sus_v := 0.0
var _accel := 0.0
var _last_speed := 0.0
var _fall_v := 0.0
var _last_marks: Array = []
var smoke: CPUParticles3D
var wrecked := false
var ambient := false      # spawned by traffic/parking, may be despawned
var hop := 0.0
var hop_v := 0.0
# AI route state
var ai_dir := Vector2.ZERO
var ai_next := Vector2.ZERO
var ai_line := -1
var ai_index := 0
var ai_step := 1
var chase: Node3D

func setup(w: Node, s: Dictionary, c: Color) -> void:
	world = w
	spec = s
	color = c
	collision_layer = 8
	collision_mask = 1 | 8
	floor_snap_length = 0.5
	floor_max_angle = deg_to_rad(52)
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(spec.w * (0.2 if spec.shape == "plane" else 1.0), maxf(0.7, spec.h * 0.7), spec.l)
	cs.shape = b
	cs.position.y = b.size.y * 0.5 + 0.22
	add_child(cs)
	# rounded skid so kerbs and slopes do not snag the box
	var sk := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = minf(0.55, spec.w * 0.4)
	sk.shape = sph
	sk.position = Vector3(0, sph.radius, -spec.l * 0.35)
	add_child(sk)
	var sk2 := sk.duplicate()
	sk2.position.z = spec.l * 0.35
	add_child(sk2)
	body_root = Node3D.new()
	add_child(body_root)
	_model()

func cls() -> String:
	return spec.get("class", "car")

func cam_distance() -> float:
	return maxf(6.0, spec.l * 1.5 + 1.5) + (4.0 if cls() in ["heli", "plane", "space"] else 0.0)

func _model() -> void:
	var k := MeshKit.new()
	pedals.clear()
	hips = Vector3.ZERO
	wheel_at = Vector3.ZERO
	_posed = ""
	bumper = null
	cracks = null
	match spec.shape:
		"bike", "pedal":
			VehicleMesh.bike(k, self)
		"boat":
			VehicleMesh.boat(k, self)
		"heli":
			VehicleMesh.heli(k, self)
		"plane":
			VehicleMesh.plane(k, self)
		"saucer":
			VehicleMesh.saucer(k, self)
		_:
			VehicleMesh.car(k, self)
	if spec.get("light_bar", false):
		var roof: float = spec.h + 0.06
		k.cbox(Mats.vcol(), Vector3(0, roof, 0), Vector3(0.95, 0.07, 0.26), Color(0.12, 0.12, 0.14))
		k.cbox(Mats.vglow(), Vector3(-0.26, roof + 0.09, 0), Vector3(0.4, 0.12, 0.24), Color(1.0, 0.1, 0.1))
		k.cbox(Mats.vglow(), Vector3(0.26, roof + 0.09, 0), Vector3(0.4, 0.12, 0.24), Color(0.15, 0.3, 1.0))
	k.attach(body_root, false)
	beam = null
	if cls() in ["car", "bike"] and spec.shape != "pedal":
		var b := MeshKit.new()
		var z0: float = -spec.l * 0.5
		b.card(Mats.light_pool(), Vector3(-3.2, 0.14, z0 - 0.3), Vector3(3.2, 0.14, z0 - 0.3), Vector3(3.2, 0.14, z0 - 13.0), Vector3(-3.2, 0.14, z0 - 13.0))
		beam = b.attach(body_root, false)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.visible = false
	smoke = CPUParticles3D.new()
	smoke.amount = 14
	smoke.lifetime = 1.4
	smoke.direction = Vector3.UP
	smoke.spread = 20.0
	smoke.initial_velocity_min = 1.0
	smoke.initial_velocity_max = 2.0
	smoke.gravity = Vector3(0, 0.5, 0)
	var puff := SphereMesh.new()
	puff.radius = 0.2
	puff.height = 0.4
	puff.radial_segments = 7
	puff.rings = 3
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.albedo_color = Color(0.2, 0.2, 0.2, 0.5)
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff.material = pm
	smoke.mesh = puff
	smoke.position = Vector3(0, spec.h * 0.7, -spec.l * 0.4)
	smoke.emitting = false
	add_child(smoke)

## Wheels live on their own joints so that the front pair can steer and all can spin.
func add_wheel(pos: Vector3, r: float, width: float, style: String) -> void:
	var j := Humanoid.joint(self, pos)
	j.set_meta("rest", pos)
	var spin := Humanoid.joint(j, Vector3.ZERO)
	var mi := MeshInstance3D.new()
	mi.mesh = VehicleMesh.wheel(r, width, style)
	mi.visibility_range_end = 120.0  # a few pixels by then, and four draws a car
	spin.add_child(mi)
	wheels.append(spin)

func add_rotor(pos: Vector3) -> Node3D:
	rotor = Humanoid.joint(body_root, pos)
	return rotor

func repaint(c: Color) -> void:
	color = c
	for ch in body_root.get_children():
		ch.free()
	for wh in wheels:
		wh.get_parent().free()
	wheels.clear()
	rotor = null
	smoke.free()
	_model()

## A dying engine burns for a few seconds before it goes up: time to bail out.
func ignite() -> void:
	on_fire = true
	flames = CPUParticles3D.new()
	flames.amount = 26
	flames.lifetime = 0.6
	flames.direction = Vector3.UP
	flames.spread = 16.0
	flames.initial_velocity_min = 1.5
	flames.initial_velocity_max = 3.0
	flames.gravity = Vector3(0, 1.0, 0)
	flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flames.emission_box_extents = Vector3(spec.w * 0.3, 0.1, 0.3)
	var puff := SphereMesh.new()
	puff.radius = 0.16
	puff.height = 0.45
	puff.radial_segments = 6
	puff.rings = 2
	puff.material = Mats.flat(Color(1.0, 0.5, 0.08), 1.0)
	flames.mesh = puff
	flames.position = Vector3(0, spec.h * 0.62, -spec.l * 0.32)
	add_child(flames)
	if driver == "player":
		Game.say("The engine is on fire. Get out!")

func extinguish() -> void:
	on_fire = false
	if flames != null:
		flames.queue_free()
		flames = null

func set_rider(on: bool) -> void:
	# boats and aircraft keep their pilots out of sight
	var exposed: bool = cls() in ["car", "bike"]
	if on and exposed and rider == null:
		rider = Humanoid.new()
		add_child(rider)
		if driver == "player" and world != null:
			rider.dress(world.player.look)
		else:
			rider_look = Looks.make("police" if spec.category == "Emergency" else "civilian", "")
			rider.dress(rider_look)
		rider.position = seat
		if cls() == "bike":
			rider.position = Vector3(0, 0.25, 0.1)
		_rider_rest = rider.position
		_posed = ""
		pose_rider()
	elif not on and rider != null:
		rider.queue_free()
		rider = null

## Put the rider's hips on the seat, hands on the grips or wheel and feet where they belong.
func pose_rider() -> void:
	if rider == null or rider.skeleton == null:
		return
	var bike := cls() == "bike"
	var pedal: bool = spec.shape == "pedal"
	var key := "%.2f|%.2f|%.2f" % [steer, _foot_down, _crank]
	if key == _posed:
		return
	_posed = key
	var seat_hips: Vector3
	var hands: Array
	var feet: Array
	var lean := 0.08
	var knees := 0.25
	if bike:
		var l: float = spec.l
		var bar := Vector3(0, 1.12, -l * 0.38 + 0.3)
		hands = [bar + Vector3(-0.3, 0, 0), bar + Vector3(0.3, 0, 0)]
		if pedal:
			seat_hips = Vector3(0, 1.01, 0.24)
			feet = []
			for i in 2:
				var a := _crank + PI * i + PI * 0.5
				var at := Vector3((i * 2 - 1) * 0.16, 0.34 - sin(a) * 0.14, 0.05 + cos(a) * 0.14)
				if i < pedals.size():
					pedals[i].position = at
				feet.append(at + Vector3(0, 0.1, 0.03))
			lean = 0.45
		else:
			seat_hips = Vector3(0, 0.98, 0.24)
			feet = [Vector3(-0.25, 0.45, 0.06), Vector3(0.25, 0.45, 0.06)]
			# a foot down when stopped, knee still bent
			feet[0] = (feet[0] as Vector3).lerp(Vector3(-0.46, 0.14, -0.2), _foot_down)
			lean = 0.75 if spec.id == "falcon_superbike" else 0.3
			knees = 0.45
	else:
		seat_hips = hips
		var turn := Basis(Vector3.BACK, steer * 1.1)
		hands = [wheel_at + turn * Vector3(-0.16, 0.02, 0.02), wheel_at + turn * Vector3(0.16, 0.02, 0.02)]
		feet = [hips + Vector3(-0.12, -0.34, -0.66), hips + Vector3(0.12, -0.34, -0.66)]
	var to_rider := func(p: Vector3) -> Vector3: return (p - _rider_rest) / rider.scale.x
	rider.seat_pose(to_rider.call(seat_hips), lean, hands.map(to_rider), feet.map(to_rider), knees)

func hurt(amount: float) -> void:
	if wrecked:
		return
	health -= amount
	if health > 0.0 and health < 16.0 and not on_fire and cls() in ["car", "bike"]:
		ignite()
	if health <= 0.0:
		extinguish()
		wrecked = true
		speed = 0.0
		Audio.sfx("boom")
		world.explosion(global_position, self)
		for ch in body_root.get_children():
			if ch is MeshInstance3D:
				ch.material_override = Mats.flat(Color(0.08, 0.07, 0.06))

func _physics_process(delta: float) -> void:
	var throttle := 0.0
	var turn := 0.0
	var brake := false
	var up := 0.0
	panic = maxf(0.0, panic - delta)
	nitro_t = maxf(0.0, nitro_t - delta)
	if shove.length() > 0.1:
		move_and_collide(shove * delta)
		shove = shove.move_toward(Vector3.ZERO, delta * 14.0)
	if on_fire and not wrecked:
		hurt(delta * 3.0)
	if driver == "convoy" and not wrecked:  # moved along its route by the mission
		_animate(delta)
		return
	if driver == "player" and not wrecked and Input.is_action_just_pressed("horn"):
		world.honk(self)
	if driver == "player" and not wrecked and not world.player.frozen:
		throttle = Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
		turn = Input.get_action_strength("move_left") - Input.get_action_strength("move_right")
		brake = Input.is_action_pressed("jump")
		up = Input.get_action_strength("jump") - Input.get_action_strength("crouch")
		if Input.is_action_just_pressed("sprint") and int(mods.get("nitro", 0)) > 0 and nitro_t <= 0.0:
			fire_nitro()
		if Input.is_action_just_pressed("hydraulics") and has_hydraulics() and hop == 0.0:
			hop_v = 4.2
			Game.say("")
			world.on_hop(self)
	elif driver == "ai" and not wrecked:
		if held > 0.0:
			held -= delta
			speed = 0.0
			velocity = Vector3(0, -6.0, 0)
			move_and_slide()
			_animate(delta)
			return
		world.population.drive(self, delta)
		_animate(delta)
		return
	drive(delta, throttle, turn, brake, up)
	_animate(delta)

## Arcade physics step; inputs in -1..1.
func drive(delta: float, throttle: float, turn: float, brake: bool, up: float) -> void:
	var top: float = spec.top
	var accel: float = spec.accel
	if nitro_t > 0.0:
		top *= 1.45
		accel *= 2.4
	var kind := cls()
	var skill: float = Game.stats.motorcycling if kind == "bike" else (Game.stats.flying if kind in ["heli", "plane", "space"] else Game.stats.driving)
	var grip: float = spec.turn * (0.9 + skill * 0.003)
	steer = lerpf(steer, turn, minf(1.0, delta * 8.0))
	var p := global_position
	var ground := MapData.height(p.x, p.z)
	var wet := ground < MapData.WATER_Y - 0.3
	if throttle > 0.0:
		speed = move_toward(speed, top * throttle, accel * delta * (2.5 if speed < 0 else 1.0))
	elif throttle < 0.0:
		speed = move_toward(speed, -top * 0.3, accel * delta * (3.0 if speed > 0 else 1.0))
	else:
		speed = move_toward(speed, 0.0, accel * 0.45 * delta)
	if brake and kind in ["car", "bike", "boat"]:
		# straight: hard stop. Turning: the tail steps out and the car slides.
		var sliding := absf(turn) > 0.3 and absf(speed) > 9.0
		speed = move_toward(speed, 0.0, (9.0 if sliding else 26.0) * delta)
		grip *= 1.9 if sliding else 1.4
	var turn_scale := clampf(absf(speed) / 7.0, 0.0, 1.0) / (1.0 + absf(speed) * 0.018)
	if kind in ["heli", "space"]:
		turn_scale = 0.7
	rotation.y += steer * grip * turn_scale * delta * (signf(speed) if speed != 0.0 and kind not in ["heli", "space"] else 1.0)
	var fwd := -global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	if kind in ["car", "bike"]:
		# tyres pull the velocity round to the heading; less so with the handbrake on
		var hold: float = 1.8 if brake else 9.0 + float(spec.turn)
		var now := Vector2(velocity.x, velocity.z).lerp(Vector2(fwd.x, fwd.z) * speed, minf(1.0, hold * delta))
		velocity.x = now.x
		velocity.z = now.y
		_skid_t -= delta
		if driver == "player" and is_on_floor() and _skid_t <= 0.0 and now.length() > 8.0 and absf(now.normalized().dot(Vector2(fwd.x, fwd.z))) < 0.93:
			_skid_t = 0.22
			Audio.sfx("skid", -8.0)
	else:
		velocity.x = fwd.x * speed
		velocity.z = fwd.z * speed
	match kind:
		"heli", "space":
			var ceiling := 220.0 if kind == "heli" else 500.0
			velocity.y = up * (9.0 if kind == "heli" else 24.0)
			if p.y > ceiling and velocity.y > 0:
				velocity.y = 0
		"plane":
			if absf(speed) > top * 0.45:
				velocity.y = up * 10.0
			else:
				velocity.y = 0.0 if is_on_floor() else velocity.y - 9.0 * delta
			if p.y > 260.0 and velocity.y > 0:
				velocity.y = 0
		"boat":
			if wet:
				velocity.y = (MapData.WATER_Y - 0.15 - p.y) * 4.0
			else:
				speed = move_toward(speed, 0.0, 30.0 * delta)
				velocity.y = 0.0 if is_on_floor() else velocity.y - 18.0 * delta
		_:
			var grounded := is_on_floor()
			if grounded:
				velocity.y = -0.5
			elif _was_grounded and _climb > 1.5:
				velocity.y = _climb  # keep the climb rate off the lip of a ramp
			else:
				velocity.y -= 18.0 * delta
			_was_grounded = grounded
			if wet and spec.shape != "hover" and p.y < MapData.WATER_Y - 0.6:
				speed = move_toward(speed, 0.0, 40.0 * delta)
				if driver != "":
					hurt(delta * 25.0)
			elif spec.shape == "hover" and wet and p.y < MapData.WATER_Y + 0.2:
				velocity.y = (MapData.WATER_Y + 0.3 - p.y) * 5.0
	var land := driver == "player" and kind in ["car", "bike"]
	var was_burning := burnout
	burnout = land and brake and throttle > 0.5 and absf(speed) < 3.0 and is_on_floor()
	if burnout:  # wheels spin, car stays; steering swings it round in its own length
		speed = 0.0
		velocity.x = 0.0
		velocity.z = 0.0
		rotation.y += turn * delta * 2.3
	elif was_burning and not brake and throttle > 0.5:
		speed = minf(top, 7.0)
	_two_wheels(delta, throttle, brake, land and kind == "bike")
	if land and not is_on_floor():  # tilt in the air
		_air_pitch = clampf(_air_pitch - throttle * delta * 1.3, -0.9, 0.9)
	else:
		_air_pitch = move_toward(_air_pitch, 0.0, delta * 5.0)
	var heading := Vector3(velocity.x, 0, velocity.z)
	var fall := velocity.y
	var was_air := not is_on_floor()
	move_and_slide()
	if was_air and is_on_floor() and fall < -3.0:
		_sus_v = maxf(-2.6, fall * 0.22)
	if kind in ["car", "bike"]:
		_tyres(delta, brake, fwd)
	# impact is the speed driven straight into whatever was hit
	var impact := 0.0
	for i in get_slide_collision_count():
		var normal := get_slide_collision(i).get_normal()
		if absf(normal.y) < 0.6:
			impact = maxf(impact, -heading.dot(normal))
	if is_on_floor():
		_climb = get_real_velocity().y
	if impact > 9.0:
		hurt(impact * 1.2 * spec.get("fragile", 1.0))
		speed *= 0.25
		Audio.sfx("crash", -4.0)
		if driver == "player":
			world.crashed(self, impact)
			if kind == "bike" and impact > 11.0:
				world.call_deferred("throw_rider", self, impact)
		for i in get_slide_collision_count():
			var other := get_slide_collision(i).get_collider()
			if other is Vehicle:
				other.hurt(impact)
				other.shove = -get_slide_collision(i).get_normal() * minf(9.0, impact * 0.5)
				other.shove.y = 0.0
				if other.driver == "ai" and driver == "player":
					other.panic = 6.0
					world.crime("reckless", global_position, 0.25)
					world.road_rage(other, impact)
	if global_position.y < ground - 1.0 and not wet:
		global_position.y = ground + 0.2
	if driver == "player" and absf(speed) > 6.0:
		var stat := "motorcycling" if kind == "bike" else ("flying" if kind in ["heli", "plane", "space"] else "driving")
		Game.train(stat, delta * 0.12)
		if kind in ["car", "bike"]:
			world.run_over(self)

## Crouch lifts the front of a bike; hard braking lifts the back.
func _two_wheels(delta: float, throttle: float, brake: bool, bike: bool) -> void:
	var up := bike and throttle > 0.0 and speed > 3.0 and is_on_floor() and Input.is_action_pressed("crouch")
	if up:
		wheelie = move_toward(wheelie, 0.6, delta * 1.5)
		wheelie_m += speed * delta
		return
	if wheelie_m > 25.0:
		var reward := int(wheelie_m / 5.0)
		Game.money += reward
		Game.say("Wheelie: %d m  +$%d" % [int(wheelie_m), reward])
	wheelie_m = 0.0
	var stoppie := bike and brake and speed > 12.0 and is_on_floor()
	wheelie = move_toward(wheelie, -0.32 if stoppie else 0.0, delta * 2.2)

## Smoke from the back tyres and marks on the road when they are not rolling cleanly.
func _tyres(delta: float, brake: bool, fwd: Vector3) -> void:
	var flat := Vector2(velocity.x, velocity.z)
	var sideways := flat.length() > 8.0 and absf(flat.normalized().dot(Vector2(fwd.x, fwd.z))) < 0.94
	var locked := brake and flat.length() > 9.0
	var on := driver == "player" and is_on_floor() and (burnout or sideways or locked)
	if on and tyre_smoke == null:
		tyre_smoke = CPUParticles3D.new()
		tyre_smoke.amount = 24
		tyre_smoke.lifetime = 0.9
		tyre_smoke.local_coords = false
		tyre_smoke.direction = Vector3.UP
		tyre_smoke.spread = 40.0
		tyre_smoke.initial_velocity_min = 0.5
		tyre_smoke.initial_velocity_max = 1.8
		tyre_smoke.gravity = Vector3(0, 0.6, 0)
		tyre_smoke.scale_amount_min = 0.6
		tyre_smoke.scale_amount_max = 1.6
		tyre_smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		tyre_smoke.emission_box_extents = Vector3(spec.w * 0.45, 0.05, 0.2)
		var puff := SphereMesh.new()
		puff.radius = 0.24
		puff.height = 0.48
		puff.radial_segments = 7
		puff.rings = 3
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.86, 0.86, 0.9, 0.35)
		puff.material = m
		tyre_smoke.mesh = puff
		tyre_smoke.position = Vector3(0, 0.25, spec.l * 0.36)
		add_child(tyre_smoke)
	if tyre_smoke != null:
		tyre_smoke.emitting = on
	if not on:
		_last_marks.clear()
		return
	var marks: Array = []
	var side: Vector3 = global_transform.basis.x * (0.0 if cls() == "bike" else float(spec.w) * 0.42)
	var back: Vector3 = global_position - fwd * (float(spec.l) * 0.33)
	for x in ([0.0] if cls() == "bike" else [-1.0, 1.0]):
		marks.append(back + side * x)
	if burnout:  # a scorched patch under each wheel
		for m in marks:
			world.skids.lay(m - fwd * 0.35, m + fwd * 0.35)
	elif _last_marks.size() == marks.size():
		if _last_marks[0].distance_to(marks[0]) < 0.5:
			return
		for i in marks.size():
			world.skids.lay(_last_marks[i], marks[i])
	_last_marks = marks

## Weight: squat, dive, roll, slope, wheelie and suspension, all on the body and wheels.
func _weigh(delta: float) -> void:
	_accel = lerpf(_accel, clampf((speed - _last_speed) / maxf(delta, 0.001), -30.0, 30.0), minf(1.0, delta * 8.0))
	_last_speed = speed
	var road := cls() in ["car", "bike"]
	var want := Vector2.ZERO
	if road and is_on_floor():
		var n := get_floor_normal()
		want = Vector2(asin(clampf(-n.dot(-global_transform.basis.z), -0.7, 0.7)), asin(clampf(-n.dot(global_transform.basis.x), -0.5, 0.5)))
	_slope = _slope.lerp(want, minf(1.0, delta * (10.0 if road and is_on_floor() else 2.0)))
	_sus_v += (-_sus * 130.0 - _sus_v * 11.0) * delta
	_sus = clampf(_sus + _sus_v * delta, -0.16, 0.12)
	var pace := clampf(absf(speed) / 18.0, 0.0, 1.0)
	var lean := steer * pace * (0.42 if cls() == "bike" else -0.085)
	var squat := clampf(_accel * 0.0032, -0.07, 0.055) if road and cls() != "bike" else 0.0
	var tilt := _slope.x + _air_pitch
	# a wheelie turns about the wheel that stays down
	var pivot: float = float(spec.l) * (0.36 if wheelie > 0.0 else -0.36)
	body_root.position.y = hop * 0.35 + _sus + pivot * sin(wheelie)
	body_root.rotation.x = hop * 0.22 + tilt + wheelie + squat
	body_root.rotation.z = lean + _slope.y
	for spin in wheels:
		var joint: Node3D = spin.get_parent()
		var rest: Vector3 = joint.get_meta("rest")
		joint.position.y = rest.y - rest.z * sin(tilt) + (pivot - rest.z) * sin(wheelie) + rest.x * sin(_slope.y)
		joint.rotation.z = lean if cls() == "bike" else _slope.y
	if rider != null:  # the rider goes wherever the body goes
		rider.transform = body_root.transform * Transform3D(Basis().scaled(rider.scale), _rider_rest)
		_foot_down = move_toward(_foot_down, 1.0 if absf(speed) < 0.6 and wheelie == 0.0 else 0.0, delta * 4.0)
		if spec.shape == "pedal":
			_crank = fposmod(_crank + speed * delta * 1.4, TAU)
		pose_rider()

func _animate(delta: float) -> void:
	for i in wheels.size():
		wheels[i].rotation.x -= speed * delta / 0.36
		if i < 2 and wheels.size() >= 4:
			wheels[i].get_parent().rotation.y = steer * 0.45
	if rotor != null and (driver != "" or cls() == "space"):
		if cls() == "plane":
			rotor.rotation.z += delta * 30.0
		else:
			rotor.rotation.y += delta * 18.0
	if hop_v != 0.0 or hop > 0.0:
		hop_v -= 16.0 * delta
		hop = maxf(0.0, hop + hop_v * delta)
		if hop == 0.0:
			hop_v = -hop_v * 0.4 if hop_v < -2.0 else 0.0
	_weigh(delta)
	if beam != null:
		beam.visible = driver != "" and not wrecked
	var battered := health < 60.0
	if cracks != null:
		cracks.visible = battered
	if bumper != null:
		bumper.rotation.z = 0.16 if battered else 0.0
		bumper.rotation.y = 0.06 if health < 35.0 else 0.0
	smoke.emitting = health < 45.0

func has_hydraulics() -> bool:
	return spec.shape == "lowrider" or mods.get("hydraulics", false)

func fire_nitro() -> void:
	mods["nitro"] = int(mods.nitro) - 1
	nitro_t = 3.0
	speed = maxf(speed, speed + 6.0 * signf(speed))
	Audio.sfx("boom", -10.0)
	var p := CPUParticles3D.new()
	p.amount = 24
	p.lifetime = 0.25
	p.direction = Vector3.BACK
	p.spread = 6.0
	p.initial_velocity_min = 5.0
	p.initial_velocity_max = 8.0
	p.gravity = Vector3.ZERO
	var m := BoxMesh.new()
	m.size = Vector3(0.1, 0.1, 0.1)
	m.material = Mats.flat(Color(0.35, 0.65, 1.0), 1.0)
	p.mesh = m
	p.position = Vector3(spec.w * 0.28, 0.35, spec.l * 0.5 + 0.1)
	add_child(p)
	get_tree().create_timer(3.0).timeout.connect(func(): if is_instance_valid(p): p.queue_free())

func set_mod(key: String, value) -> void:
	mods[key] = value
	repaint(color)
