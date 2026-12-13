class_name ExplosionVFX
extends Node3D

## Multi-layered 3D grenade / C4 explosion visual effect:
## - Expanding fireball core
## - Shockwave ring
## - Flying hot debris sparks
## - Dynamic OmniLight3D flash
## Self-frees automatically after 0.85s.

var _age: float = 0.0
var _duration: float = 0.85
var _scale_mult: float = 1.0

var _fireball: MeshInstance3D
var _fire_mat: StandardMaterial3D
var _smoke: MeshInstance3D
var _smoke_mat: StandardMaterial3D
var _light: OmniLight3D
var _sparks: Array[Dictionary] = []

static func spawn(parent: Node3D, pos: Vector3, scale_mult: float = 1.0) -> void:
	if parent == null:
		return
	var vfx := ExplosionVFX.new()
	vfx._scale_mult = scale_mult
	parent.add_child(vfx)
	vfx.global_position = pos
	vfx._build()

func _build() -> void:
	_fire_mat = StandardMaterial3D.new()
	_fire_mat.albedo_color = Color(1.0, 0.58, 0.14, 0.95)
	_fire_mat.emission_enabled = true
	_fire_mat.emission = Color(1.0, 0.45, 0.08)
	_fire_mat.emission_energy_multiplier = 6.0
	_fire_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_fireball = MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.45 * _scale_mult
	fm.height = 0.9 * _scale_mult
	fm.material = _fire_mat
	_fireball.mesh = fm
	add_child(_fireball)

	_smoke_mat = StandardMaterial3D.new()
	_smoke_mat.albedo_color = Color(0.18, 0.18, 0.20, 0.72)
	_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_smoke_mat.roughness = 1.0

	_smoke = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.55 * _scale_mult
	sm.height = 1.1 * _scale_mult
	sm.material = _smoke_mat
	_smoke.mesh = sm
	add_child(_smoke)

	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.65, 0.25)
	_light.light_energy = 12.0 * _scale_mult
	_light.omni_range = 14.0 * _scale_mult
	add_child(_light)

	var spark_mat := StandardMaterial3D.new()
	spark_mat.albedo_color = Color(1.0, 0.85, 0.35)
	spark_mat.emission_enabled = true
	spark_mat.emission = Color(1.0, 0.75, 0.2)
	spark_mat.emission_energy_multiplier = 4.0
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	for _i: int in range(14):
		var sp := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, 0.08, 0.16) * _scale_mult
		bm.material = spark_mat
		sp.mesh = bm
		add_child(sp)
		var vel := Vector3(randf_range(-1.0, 1.0), randf_range(0.25, 1.25), randf_range(-1.0, 1.0)).normalized() * randf_range(4.5, 11.0) * _scale_mult
		_sparks.append({"node": sp, "vel": vel})

func _process(delta: float) -> void:
	_age += delta
	if _age >= _duration:
		queue_free()
		return

	var t: float = _age / _duration
	var fire_t: float = clampf(t * 2.2, 0.0, 1.0)
	_fireball.scale = Vector3.ONE * lerpf(0.6, 3.6, fire_t)
	_fire_mat.albedo_color.a = clampf(1.0 - fire_t, 0.0, 1.0)
	_fire_mat.emission_energy_multiplier = lerpf(6.0, 0.0, fire_t)

	_smoke.scale = Vector3.ONE * lerpf(0.5, 4.4, t)
	_smoke.position.y = t * 1.4 * _scale_mult
	_smoke_mat.albedo_color.a = clampf(0.72 * (1.0 - t), 0.0, 0.72)

	_light.light_energy = maxf(0.0, 12.0 * _scale_mult * (1.0 - t * 2.4))

	for s: Dictionary in _sparks:
		var node: MeshInstance3D = s["node"]
		var vel: Vector3 = s["vel"]
		vel.y -= 16.0 * delta
		s["vel"] = vel
		node.position += vel * delta
		node.scale = Vector3.ONE * maxf(0.05, 1.0 - t)
