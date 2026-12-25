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
	var P := Humanoid.part
	var w: float = spec.w
	var l: float = spec.l
	var h: float = spec.h
	var shape: String = spec.shape
	var glass := Color(0.16, 0.24, 0.34)
	var dark := Color(0.07, 0.07, 0.08)
	var chrome := Color(0.78, 0.8, 0.84)
	var R := body_root
	match shape:
		"bike", "pedal":
			P.call(R, Vector3(0.22, 0.25, l * 0.62), Vector3(0, 0.66, 0), color)
			P.call(R, Vector3(0.3, 0.3, l * 0.25), Vector3(0, 0.82, -l * 0.08), color if shape == "bike" else dark)
			P.call(R, Vector3(0.62, 0.05, 0.05), Vector3(0, 1.1, -l * 0.3), chrome)
			P.call(R, Vector3(0.07, 0.6, 0.07), Vector3(0, 0.75, -l * 0.33), chrome)
			for z in [-l * 0.38, l * 0.38]:
				_wheel(Vector3(0, 0.34, z), 0.34, 0.12)
		"boat":
			P.call(R, Vector3(w, h * 0.45, l * 0.8), Vector3(0, 0.25, l * 0.08), color, 0.0, 0.7)
			P.call(R, Vector3(w * 0.6, h * 0.4, l * 0.22), Vector3(0, 0.25, -l * 0.42), color, 0.0, 0.6)
			P.call(R, Vector3(w * 0.75, 0.4, l * 0.22), Vector3(0, 0.75, l * 0.02), glass, 0.0, 1.2)
			P.call(R, Vector3(w * 0.9, 0.08, l * 0.7), Vector3(0, 0.55, l * 0.1), chrome)
		"heli":
			P.call(R, Vector3(w, h * 0.6, l * 0.42), Vector3(0, h * 0.5, -l * 0.12), color, 0.0, 0.8)
			P.call(R, Vector3(w * 0.85, h * 0.3, l * 0.14), Vector3(0, h * 0.58, -l * 0.34), glass, 0.0, 1.2)
			P.call(R, Vector3(0.35, 0.35, l * 0.5), Vector3(0, h * 0.6, l * 0.32), color)
			P.call(R, Vector3(0.1, 1.2, 0.5), Vector3(0, h * 0.75, l * 0.55), color)
			for x in [-w * 0.45, w * 0.45]:
				P.call(R, Vector3(0.12, 0.1, l * 0.45), Vector3(x, 0.08, -l * 0.1), dark)
				P.call(R, Vector3(0.08, h * 0.3, 0.08), Vector3(x, h * 0.18, -l * 0.1), dark)
			rotor = Humanoid.joint(R, Vector3(0, h * 0.9, -l * 0.12))
			P.call(rotor, Vector3(l * 1.05, 0.04, 0.24), Vector3.ZERO, dark)
			P.call(rotor, Vector3(0.24, 0.04, l * 1.05), Vector3.ZERO, dark)
		"plane":
			P.call(R, Vector3(w * 0.16, h * 0.4, l), Vector3(0, h * 0.5, 0), color)
			P.call(R, Vector3(w * 1.25, 0.12, l * 0.2), Vector3(0, h * 0.58, -l * 0.1), color)
			P.call(R, Vector3(w * 0.45, 0.1, l * 0.12), Vector3(0, h * 0.55, l * 0.45), color)
			P.call(R, Vector3(0.1, h * 0.5, l * 0.13), Vector3(0, h * 0.85, l * 0.45), color)
			P.call(R, Vector3(w * 0.14, h * 0.18, l * 0.18), Vector3(0, h * 0.75, -l * 0.18), glass)
			rotor = Humanoid.joint(R, Vector3(0, h * 0.5, -l * 0.52))
			P.call(rotor, Vector3(1.9, 0.16, 0.05), Vector3.ZERO, dark)
			for x in [-0.9, 0.9]:
				_wheel(Vector3(x, 0.28, -l * 0.15), 0.28, 0.16)
			_wheel(Vector3(0, 0.2, l * 0.42), 0.2, 0.12)
		"saucer":
			P.call(R, Vector3(w, h * 0.22, w), Vector3(0, h * 0.45, 0), color, 0.1)
			P.call(R, Vector3(w * 0.7, h * 0.18, w * 0.7), Vector3(0, h * 0.28, 0), color, 0.0, 0.6)
			P.call(R, Vector3(w * 0.45, h * 0.28, w * 0.45), Vector3(0, h * 0.68, 0), Color(0.5, 0.9, 1.0), 0.5)
			P.call(R, Vector3(w * 1.05, 0.08, w * 0.5), Vector3(0, h * 0.45, 0), chrome, 0.2)
			P.call(R, Vector3(w * 0.3, 0.06, w * 0.3), Vector3(0, h * 0.16, 0), Color(0.3, 0.9, 1.0), 1.0)
		_:
			_car_body(w, l, h, shape, glass, dark, chrome)
	if spec.get("light_bar", false):
		P.call(R, Vector3(0.4, 0.14, 0.3), Vector3(-0.25, h + 0.1, 0), Color(1.0, 0.1, 0.1), 0.9)
		P.call(R, Vector3(0.4, 0.14, 0.3), Vector3(0.25, h + 0.1, 0), Color(0.15, 0.3, 1.0), 0.9)
	smoke = CPUParticles3D.new()
	smoke.amount = 14
	smoke.lifetime = 1.4
	smoke.direction = Vector3.UP
	smoke.spread = 20.0
	smoke.initial_velocity_min = 1.0
	smoke.initial_velocity_max = 2.0
	smoke.gravity = Vector3(0, 0.5, 0)
	var puff := BoxMesh.new()
	puff.size = Vector3(0.35, 0.35, 0.35)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.albedo_color = Color(0.2, 0.2, 0.2, 0.5)
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff.material = pm
	smoke.mesh = puff
	smoke.position = Vector3(0, h * 0.7, -l * 0.4)
	smoke.emitting = false
	add_child(smoke)

func _car_body(w: float, l: float, h: float, shape: String, glass: Color, dark: Color, chrome: Color) -> void:
	var P := Humanoid.part
	var R := body_root
	var wr: float = spec.get("wheel", 0.36)
	var base := wr + 0.1
	var body_h := h * 0.36
	if shape == "hover":
		base = 0.55
		P.call(R, Vector3(w * 0.8, 0.14, l * 0.8), Vector3(0, 0.3, 0), Color(0.3, 0.85, 1.0), 0.9)
		for x in [-w * 0.55, w * 0.55]:
			P.call(R, Vector3(0.14, 0.34, l * 0.4), Vector3(x, base + 0.1, l * 0.25), color)
	# lower body, hood and trunk
	P.call(R, Vector3(w, body_h, l), Vector3(0, base + body_h * 0.5, 0), color, 0.0, 0.94)
	P.call(R, Vector3(w * 1.02, 0.14, 0.18), Vector3(0, base + 0.08, -l * 0.5), chrome)
	P.call(R, Vector3(w * 1.02, 0.14, 0.18), Vector3(0, base + 0.08, l * 0.5), chrome)
	if shape in ["lowrider", "sedan", "muscle"]:
		P.call(R, Vector3(w * 1.015, 0.05, l * 0.96), Vector3(0, base + body_h * 0.55, 0), chrome)
	for x in [-w * 0.34, w * 0.34]:
		P.call(R, Vector3(0.3, 0.14, 0.05), Vector3(x, base + body_h * 0.65, -l * 0.5 - 0.02), Color(1.0, 0.95, 0.7), 0.8)
		P.call(R, Vector3(0.3, 0.12, 0.05), Vector3(x, base + body_h * 0.65, l * 0.5 + 0.02), Color(0.9, 0.08, 0.05), 0.6)
	var cab_h := h - body_h - base
	var cab_l: float = l * spec.get("cab", 0.46)
	var cab_z: float = l * spec.get("cab_z", 0.06)
	var cy := base + body_h + cab_h * 0.5
	match shape:
		"truck", "tow":
			cab_z = -l * 0.22
			cab_l = l * 0.3
			P.call(R, Vector3(0.1, 0.4, l * 0.5), Vector3(-w * 0.45, base + body_h + 0.2, l * 0.23), color)
			P.call(R, Vector3(0.1, 0.4, l * 0.5), Vector3(w * 0.45, base + body_h + 0.2, l * 0.23), color)
			P.call(R, Vector3(w, 0.4, 0.1), Vector3(0, base + body_h + 0.2, l * 0.48), color)
			if shape == "tow":
				P.call(R, Vector3(0.14, 1.3, 0.14), Vector3(0, base + body_h + 0.7, l * 0.3), Color(0.9, 0.7, 0.1))
		"bus", "van":
			cab_l = l * 0.86
			cab_z = l * 0.05
		"sports":
			cab_h *= 0.9
			P.call(R, Vector3(w * 0.95, 0.07, 0.3), Vector3(0, base + body_h + 0.22, l * 0.45), color)
			for x in [-w * 0.35, w * 0.35]:
				P.call(R, Vector3(0.08, 0.2, 0.1), Vector3(x, base + body_h + 0.1, l * 0.45), dark)
		"muscle":
			P.call(R, Vector3(0.55, 0.16, 0.8), Vector3(0, base + body_h + 0.06, -l * 0.27), dark)
	if shape == "open":
		P.call(R, Vector3(w * 0.9, 0.5, 0.06), Vector3(0, base + body_h + 0.25, -l * 0.12), glass)
		for x in [-w * 0.22, w * 0.22]:
			P.call(R, Vector3(0.45, 0.6, 0.18), Vector3(x, base + body_h + 0.2, l * 0.14), Color(0.55, 0.38, 0.22))
	else:
		# glass house with pillars and a roof
		P.call(R, Vector3(w * 0.92, cab_h, cab_l), Vector3(0, cy, cab_z), glass, 0.0, 1.12)
		P.call(R, Vector3(w * 0.84, 0.09, cab_l * 0.82), Vector3(0, cy + cab_h * 0.5, cab_z), color)
		var posts := [-0.4, 0.0, 0.4] if shape not in ["bus", "van"] else [-0.46, -0.23, 0.0, 0.23, 0.46]
		for z in posts:
			for x in [-w * 0.435, w * 0.435]:
				P.call(R, Vector3(0.07, cab_h, 0.09), Vector3(x, cy, cab_z + cab_l * z), color)
	if shape != "hover":
		var track := w * 0.5 - 0.06
		var axles := [-l * 0.32, l * 0.32]
		if shape == "bus" or spec.get("six", false):
			axles = [-l * 0.34, l * 0.2, l * 0.36]
		for z in axles:
			for x in [-track, track]:
				_wheel(Vector3(x, wr, z), wr, 0.26)

func _wheel(pos: Vector3, r: float, width: float) -> void:
	var j := Humanoid.joint(self, pos)
	var spin := Humanoid.joint(j, Vector3.ZERO)
	var k := MeshKit.new()
	var tyre := Mats.flat(Color(0.06, 0.06, 0.07))
	var hub := Mats.flat(Color(0.8, 0.82, 0.86), 0.1)
	for i in 8:
		var a0 := TAU * i / 8.0
		var a1 := TAU * (i + 1) / 8.0
		var p0 := Vector3(0, sin(a0), cos(a0))
		var p1 := Vector3(0, sin(a1), cos(a1))
		var h := Vector3(width * 0.5, 0, 0)
		k.quad(tyre, h + p0 * r, h + p1 * r, -h + p1 * r, -h + p0 * r)
		k.quad(tyre, -h + p0 * r, -h + p1 * r, h + p1 * r, h + p0 * r)
		for side in [-1.0, 1.0]:
			var c: Vector3 = h * side * 1.02
			var m := hub if i % 2 == 0 else tyre
			k.tri(tyre, c, c + p0 * r, c + p1 * r)
			k.tri(tyre, c, c + p1 * r, c + p0 * r)
			k.tri(m, c * 1.08, c * 1.08 + p0 * r * 0.55, c * 1.08 + p1 * r * 0.55)
			k.tri(m, c * 1.08, c * 1.08 + p1 * r * 0.55, c * 1.08 + p0 * r * 0.55)
	k.attach(spin, false)
	wheels.append(spin)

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

func set_rider(on: bool) -> void:
	var exposed: bool = spec.shape in ["bike", "pedal", "open"]
	if on and exposed and rider == null:
		rider = Humanoid.new()
		add_child(rider)
		rider.dress({"top": "1f7a48"} if driver == "player" else {"top": "8a8f99", "style": "short"})
		rider.position = Vector3(0, 0.25, 0.1)
		rider.animate(0.0, 0.0, "sit")
	elif not on and rider != null:
		rider.queue_free()
		rider = null

func hurt(amount: float) -> void:
	if wrecked:
		return
	health -= amount
	if health <= 0.0:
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
	if driver == "player" and not wrecked and not world.player.frozen:
		throttle = Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
		turn = Input.get_action_strength("move_left") - Input.get_action_strength("move_right")
		brake = Input.is_action_pressed("jump")
		up = Input.get_action_strength("jump") - Input.get_action_strength("crouch")
		if Input.is_action_just_pressed("hydraulics") and spec.shape == "lowrider" and hop == 0.0:
			hop_v = 4.2
			Game.say("")
			world.on_hop(self)
	elif driver == "ai" and not wrecked:
		world.population.drive(self, delta)
		_animate(delta)
		return
	drive(delta, throttle, turn, brake, up)
	_animate(delta)

## Arcade physics step; inputs in -1..1.
func drive(delta: float, throttle: float, turn: float, brake: bool, up: float) -> void:
	var top: float = spec.top
	var accel: float = spec.accel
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
		speed = move_toward(speed, 0.0, 26.0 * delta)
		grip *= 1.6
	var turn_scale := clampf(absf(speed) / 7.0, 0.0, 1.0) / (1.0 + absf(speed) * 0.018)
	if kind in ["heli", "space"]:
		turn_scale = 0.7
	rotation.y += steer * grip * turn_scale * delta * (signf(speed) if speed != 0.0 and kind not in ["heli", "space"] else 1.0)
	var fwd := -global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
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
			velocity.y = -0.5 if is_on_floor() else velocity.y - 18.0 * delta
			if wet and spec.shape != "hover" and p.y < MapData.WATER_Y - 0.6:
				speed = move_toward(speed, 0.0, 40.0 * delta)
				if driver != "":
					hurt(delta * 25.0)
			elif spec.shape == "hover" and wet and p.y < MapData.WATER_Y + 0.2:
				velocity.y = (MapData.WATER_Y + 0.3 - p.y) * 5.0
	var before := Vector2(velocity.x, velocity.z).length()
	move_and_slide()
	var after := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	if before - after > 9.0 and get_slide_collision_count() > 0:
		var impact := before - after
		hurt(impact * 1.2 * spec.get("fragile", 1.0))
		speed *= 0.25
		Audio.sfx("crash", -4.0)
		for i in get_slide_collision_count():
			var other := get_slide_collision(i).get_collider()
			if other is Vehicle:
				other.hurt(impact)
				if other.driver == "ai" and driver == "player":
					world.crime("reckless", global_position, 0.25)
	if global_position.y < ground - 1.0 and not wet:
		global_position.y = ground + 0.2
	if driver == "player" and absf(speed) > 6.0:
		var stat := "motorcycling" if kind == "bike" else ("flying" if kind in ["heli", "plane", "space"] else "driving")
		Game.train(stat, delta * 0.12)
		if kind in ["car", "bike"]:
			world.run_over(self)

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
	body_root.position.y = hop * 0.35
	body_root.rotation.x = hop * 0.22
	var lean := steer * clampf(absf(speed) / 20.0, 0.0, 1.0)
	body_root.rotation.z = lean * (-0.35 if cls() == "bike" else 0.05) * -1.0
	smoke.emitting = health < 45.0
