class_name BulletTracer
extends Node3D

## Lightweight 3D bullet trajectory tracer, impact spark flash, and persistent
## bullet-hole decals (ring-buffered to 64 max; parented to moving RigidBody3D props).

const MAX_BULLET_HOLES: int = 64
static var _hole_mat: StandardMaterial3D = null
static var _hole_mesh: QuadMesh = null
static var _active_holes: Array[MeshInstance3D] = []

var _lifetime: float = 0.09
var _age: float = 0.0
var _mat: StandardMaterial3D

static func spawn_bullet_hole(target_parent: Node3D, hit_pos: Vector3, hit_normal: Vector3) -> void:
	if target_parent == null or not is_instance_valid(target_parent) or hit_normal.length_squared() < 0.1:
		return
	_ensure_hole_assets()
	var n: Vector3 = hit_normal.normalized()
	var hole := MeshInstance3D.new()
	hole.mesh = _hole_mesh
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	target_parent.add_child(hole)

	var world_pos: Vector3 = hit_pos + n * 0.008
	var up_ref: Vector3 = Vector3.UP if absf(n.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	var basis_z: Vector3 = n
	var basis_x: Vector3 = up_ref.cross(basis_z).normalized()
	var basis_y: Vector3 = basis_z.cross(basis_x).normalized()
	var hole_basis := Basis(basis_x, basis_y, basis_z).rotated(basis_z, randf_range(0.0, TAU))
	hole.global_transform = Transform3D(hole_basis, world_pos)

	_active_holes.append(hole)
	while _active_holes.size() > MAX_BULLET_HOLES:
		var oldest: MeshInstance3D = _active_holes.pop_front()
		if oldest != null and is_instance_valid(oldest):
			oldest.queue_free()

static func _ensure_hole_assets() -> void:
	if _hole_mesh != null:
		return
	var sz: int = 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var center := Vector2(sz * 0.5, sz * 0.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	for y: int in range(sz):
		for x: int in range(sz):
			var d: float = Vector2(x + 0.5, y + 0.5).distance_to(center) / (sz * 0.5)
			var jitter: float = rng.randf_range(-0.08, 0.08)
			var r: float = d + jitter
			if r < 0.36:
				img.set_pixel(x, y, Color(0.04, 0.04, 0.04, 0.96))
			elif r < 0.64:
				var t: float = (r - 0.36) / 0.28
				img.set_pixel(x, y, Color(0.16, 0.15, 0.14, lerpf(0.82, 0.35, t)))
			elif r < 0.88:
				var t2: float = (r - 0.64) / 0.24
				img.set_pixel(x, y, Color(0.28, 0.26, 0.24, lerpf(0.30, 0.0, t2)))
			else:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
	var tex := ImageTexture.create_from_image(img)
	_hole_mat = StandardMaterial3D.new()
	_hole_mat.albedo_texture = tex
	_hole_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hole_mat.roughness = 0.95
	_hole_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_hole_mesh = QuadMesh.new()
	_hole_mesh.size = Vector2(0.11, 0.11)
	_hole_mesh.material = _hole_mat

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
