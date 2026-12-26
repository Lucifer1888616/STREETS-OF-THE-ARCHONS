class_name SkyCycle
extends Node3D
## Day/night, weather, fog and the PS2-era sky gradient.

var env: Environment
var sun: DirectionalLight3D
var sky_mat: ShaderMaterial
var rain: CPUParticles3D
var backdrop: Backdrop
var floaters: Floaters
var turf := Color(0, 0, 0, 0)   # eases toward the colour of whoever holds this ground
const TIME_SCALE := 1.0 / 60.0  # one game hour per real minute

# hour, sky top, horizon, sun colour, sun energy, ambient
const KEYS := [
	[0.0, Color(0.09, 0.07, 0.32), Color(0.22, 0.18, 0.52), Color(0.55, 0.65, 1.0), 0.45, Color(0.34, 0.4, 0.66)],
	[5.0, Color(0.16, 0.1, 0.42), Color(0.62, 0.3, 0.56), Color(0.7, 0.6, 1.0), 0.5, Color(0.36, 0.38, 0.62)],
	[7.0, Color(0.12, 0.42, 0.7), Color(1.0, 0.62, 0.45), Color(1.0, 0.82, 0.6), 0.95, Color(0.55, 0.48, 0.5)],
	[8.2, Color(0.02, 0.38, 0.72), Color(0.58, 0.88, 0.84), Color(1.0, 0.92, 0.78), 1.0, Color(0.6, 0.58, 0.6)],
	[12.0, Color(0.02, 0.4, 0.74), Color(0.55, 0.9, 0.86), Color(1.0, 0.96, 0.86), 1.05, Color(0.62, 0.62, 0.66)],
	[17.0, Color(0.14, 0.25, 0.62), Color(1.0, 0.7, 0.2), Color(1.0, 0.76, 0.42), 1.0, Color(0.6, 0.48, 0.45)],
	[19.0, Color(0.26, 0.07, 0.46), Color(1.0, 0.3, 0.24), Color(1.0, 0.5, 0.28), 0.8, Color(0.46, 0.3, 0.42)],
	[21.0, Color(0.1, 0.07, 0.34), Color(0.3, 0.2, 0.56), Color(0.55, 0.65, 1.0), 0.48, Color(0.36, 0.4, 0.66)],
	[24.0, Color(0.09, 0.07, 0.32), Color(0.22, 0.18, 0.52), Color(0.55, 0.65, 1.0), 0.45, Color(0.34, 0.4, 0.66)],
]

func _ready() -> void:
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://gfx/shaders/sky.gdshader")
	var noise := FastNoiseLite.new()
	noise.seed = 2004
	noise.frequency = 0.018
	noise.fractal_octaves = 4
	var img := noise.get_seamless_image(256, 256)
	img.generate_mipmaps()
	sky_mat.set_shader_parameter("clouds", ImageTexture.create_from_image(img))
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_sky_affect = 0.15
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 55.0
	add_child(sun)
	rain = CPUParticles3D.new()
	rain.amount = 700
	rain.lifetime = 0.9
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(22, 0.5, 22)
	rain.direction = Vector3.DOWN
	rain.spread = 2.0
	rain.initial_velocity_min = 22.0
	rain.initial_velocity_max = 28.0
	rain.gravity = Vector3.ZERO
	var drop := BoxMesh.new()
	drop.size = Vector3(0.015, 0.6, 0.015)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.65, 0.72, 0.85)
	drop.material = m
	rain.mesh = drop
	rain.emitting = false
	add_child(rain)
	backdrop = Backdrop.new()
	add_child(backdrop)
	floaters = Floaters.new()
	add_child(floaters)
	apply()

func tick(delta: float, focus: Vector3) -> void:
	Game.advance_time(delta * TIME_SCALE)
	rain.global_position = focus + Vector3(0, 14, 0)
	backdrop.follow(focus)
	floaters.follow(focus, delta)
	var want := turf_colour(focus)
	turf = turf.lerp(want, minf(1.0, delta * 0.8))
	rain.emitting = Game.weather == "rain" and not Vault.contains(focus)
	if randf() < delta / 240.0:
		var roll := randf()
		Game.weather = "clear" if roll < 0.6 else ("haze" if roll < 0.8 else "rain")
	apply()

func apply() -> void:
	var h := Game.clock
	var i := 0
	while i < KEYS.size() - 2 and h >= KEYS[i + 1][0]:
		i += 1
	var a: Array = KEYS[i]
	var b: Array = KEYS[i + 1]
	var t := clampf((h - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	var top: Color = a[1].lerp(b[1], t)
	var hor: Color = a[2].lerp(b[2], t)
	var overcast := 0.7 if Game.weather == "rain" else (0.3 if Game.weather == "haze" else 0.0)
	var grey := Color(0.42, 0.45, 0.5) * clampf(hor.get_luminance() * 1.6, 0.15, 1.0)
	top = top.lerp(grey, overcast)
	hor = hor.lerp(grey, overcast)
	sun.light_color = a[3].lerp(b[3], t)
	sun.light_energy = lerpf(a[4], b[4], t) * (1.0 - overcast * 0.5)
	env.ambient_light_color = a[5].lerp(b[5], t)
	env.ambient_light_energy = 0.9
	# sun by day, moon by night: always above the horizon
	var day_t := fposmod(h - 6.0, 12.0) / 12.0
	sun.rotation = Vector3(-deg_to_rad(12.0 + sin(day_t * PI) * 55.0), deg_to_rad(-90.0 + day_t * 180.0), 0)
	var far: int = Streamer.FAR[Settings.draw_distance]
	var dark := night_factor()
	var sm := sky_mat
	sm.set_shader_parameter("top_color", top)
	sm.set_shader_parameter("horizon_color", hor)
	sm.set_shader_parameter("sun_dir", sun.global_transform.basis.z)
	sm.set_shader_parameter("sun_color", sun.light_color)
	sm.set_shader_parameter("night", dark)
	sm.set_shader_parameter("cloud_cover", {"rain": 0.85, "haze": 0.6}.get(Game.weather, 0.42))
	# hazy, smog-warmed horizon by day
	var warm := (1.0 - dark) * (1.0 - overcast)
	hor = hor.lerp(Color(1.0, 0.72, 0.48), 0.06 * warm)
	sm.set_shader_parameter("horizon_color", hor)
	RenderingServer.global_shader_parameter_set("grade_tint", Color(1.0, 1.0, 1.0).lerp(Color(0.97, 0.98, 1.08), dark))
	# the sky takes the colour of whoever holds the ground
	# mix toward a clean, bright version of the gang colour so it never turns to mud
	var banner := Color.from_hsv(turf.h, clampf(turf.s * 1.1, 0.0, 0.85), lerpf(1.0, 0.45, dark))
	hor = hor.lerp(banner, turf.a * 0.72)
	top = top.lerp(Color.from_hsv(turf.h, 0.8, lerpf(0.55, 0.22, dark)), turf.a * 0.62)
	sm.set_shader_parameter("top_color", top)
	sm.set_shader_parameter("horizon_color", hor)
	backdrop.colours(hor, top, dark, overcast)
	env.fog_light_color = hor
	env.fog_depth_begin = 80.0 if overcast > 0 else 140.0
	env.fog_depth_end = far * MapData.CHUNK * (0.95 - overcast * 0.4)
	RenderingServer.global_shader_parameter_set("night_factor", night_factor())

static func night_factor() -> float:
	var h := Game.clock
	if h < 6.0 or h >= 20.0:
		return 1.0
	if h < 7.0:
		return 7.0 - h
	if h >= 18.5:
		return (h - 18.5) / 1.5
	return 0.0

static func turf_colour(at: Vector3) -> Color:
	var d := MapData.district_at(at.x, at.z)
	var owner: String = Game.territories.get(d.get("id", ""), {}).get("owner", "")
	if owner == "" or not Game.factions.has(owner):
		return Color(0, 0, 0, 0)
	return Color(Game.factions[owner].color)
