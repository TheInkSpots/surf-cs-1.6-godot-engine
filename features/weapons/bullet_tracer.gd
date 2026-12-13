class_name BulletTracer
extends Node3D

## Lightweight 3D bullet trajectory tracer + impact spark flash.
## Self-cleans automatically after lifetime expires.

var _lifetime: float = 0.09
var _age: float = 0.0
var _mat: StandardMaterial3D

static func spawn(parent: Node3D, from_pos: Vector3, to_pos: Vector3, color: Color = Color(1.0, 0.88, 0.42), hit_normal: Vector3 = Vector3.ZERO) -> void:
	if parent == null or from_pos.distance_squared_to(to_pos) < 0.04:
		return
	var tracer := BulletTracer.new()
	parent.add_child(tracer)
	tracer._setup(from_pos, to_pos, color, hit_normal)

func _setup(from_pos: Vector3, to_pos: Vector3, color: Color, hit_normal: Vector3) -> void:
	var delta: Vector3 = to_pos - from_pos
	var dist: float = delta.length()
	var mid: Vector3 = (from_pos + to_pos) * 0.5

	_mat = StandardMaterial3D.new()
	_mat.albedo_color = color
	_mat.emission_enabled = true
	_mat.emission = color
	_mat.emission_energy_multiplier = 3.2
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var beam := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.018, 0.018, dist)
	box.material = _mat
	beam.mesh = box
	beam.global_position = mid
	add_child(beam)

	var dir: Vector3 = delta / maxf(dist, 0.001)
	var up_ref: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	beam.look_at(to_pos, up_ref)

	# Impact spark flash
	if hit_normal.length_squared() > 0.1:
		var spark := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.055
		sm.height = 0.11
		sm.material = _mat
		spark.mesh = sm
		spark.global_position = to_pos + hit_normal * 0.03
		add_child(spark)

func _process(delta: float) -> void:
	_age += delta
	if _age >= _lifetime:
		queue_free()
		return
	var alpha: float = clampf(1.0 - (_age / _lifetime), 0.0, 1.0)
	if _mat != null:
		_mat.albedo_color.a = alpha
