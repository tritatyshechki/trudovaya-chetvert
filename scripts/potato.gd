class_name Potato
extends RigidBody3D

signal peeled_changed(percentage: float, is_defect: bool)

const MASK_SIZE: int = 128
const GRID_SIZE: int = 16
const CELL_PIXELS: int = 8
const SEGS_U: int = 24
const SEGS_V: int = 12
const LAYER_WORLD: int = 1
const LAYER_POTATO: int = 4
const LAYER_PEEL_TARGET: int = 8
const MASK_POTATO_DEFAULT: int = 5 # World(1) + Potato(4)
const PEEL_SHADER: Shader = preload("res://shaders/potato_peel.gdshader")

@onready var mesh_instance: MeshInstance3D = $MeshInstance3D
@onready var body_shape: CollisionShape3D = $CollisionShape3D
@onready var peel_target: AnimatableBody3D = $PeelTarget
@onready var peel_shape: CollisionShape3D = $PeelTarget/PeelShape
@onready var peel_particles: CPUParticles3D = $PeelParticles
@onready var peel_audio: AudioStreamPlayer3D = $PeelAudio

var weight_grams: float = 200.0
var initial_weight_grams: float = 200.0
var is_defect: bool = false
var is_held: bool = false
var potato_seed: int = 1
var table_rest_time: float = 0.0
var submitted: bool = false

var _mdt: MeshDataTool = MeshDataTool.new()
var _mask_image: Image = null
var _mask_texture: ImageTexture = null
var _mask_bytes: PackedByteArray = PackedByteArray()
var _texel_weights: PackedFloat32Array = PackedFloat32Array()
var _dirty_cell_counts: PackedInt32Array = PackedInt32Array()
var _total_weight: float = 1.0
var _peeled_weight: float = 0.0
var _is_mask_dirty: bool = false
var _material: ShaderMaterial = null
var _has_prev_uv: bool = false
var _prev_uv: Vector2 = Vector2.ZERO
var _scrape_streams: Array[AudioStreamWAV] = []
var _audio_cooldown: float = 0.0

func configure(p_weight: float, p_seed: int, scrape_streams: Array[AudioStreamWAV]) -> void:
	weight_grams = clampf(p_weight, 140.0, 260.0)
	initial_weight_grams = weight_grams
	potato_seed = p_seed
	_scrape_streams = scrape_streams

func _ready() -> void:
	scale = Vector3.ONE
	collision_layer = LAYER_POTATO
	collision_mask = MASK_POTATO_DEFAULT
	contact_monitor = true
	max_contacts_reported = 2
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC

	peel_target.sync_to_physics = false
	peel_target.collision_layer = LAYER_PEEL_TARGET
	peel_target.collision_mask = 0
	peel_shape.disabled = true

	_setup_mask_arrays()
	_generate_potato_mesh()
	_setup_material()
	_setup_particles()

func _process(delta: float) -> void:
	if _audio_cooldown > 0.0:
		_audio_cooldown = maxf(0.0, _audio_cooldown - delta)
	if _is_mask_dirty and _mask_image != null and _mask_texture != null:
		_mask_image.set_data(MASK_SIZE, MASK_SIZE, false, Image.FORMAT_R8, _mask_bytes)
		_mask_texture.update(_mask_image)
		_is_mask_dirty = false

func _setup_mask_arrays() -> void:
	var total_px: int = MASK_SIZE * MASK_SIZE
	_mask_bytes.resize(total_px)
	_mask_bytes.fill(0)
	_texel_weights.resize(total_px)

	var total_cells: int = GRID_SIZE * GRID_SIZE
	_dirty_cell_counts.resize(total_cells)
	_dirty_cell_counts.fill(0)

	_total_weight = 0.0
	_peeled_weight = 0.0
	for py: int in range(MASK_SIZE):
		var v: float = (float(py) + 0.5) / float(MASK_SIZE)
		var w: float = maxf(sin(v * PI), 0.01)
		var cy: int = int(float(py) / float(CELL_PIXELS))
		for px: int in range(MASK_SIZE):
			var idx: int = py * MASK_SIZE + px
			_texel_weights[idx] = w
			_total_weight += w
			var cx: int = int(float(px) / float(CELL_PIXELS))
			var cidx: int = cy * GRID_SIZE + cx
			_dirty_cell_counts[cidx] += 1
	if _total_weight <= 0.0001:
		_total_weight = 1.0

	_mask_image = Image.create_empty(MASK_SIZE, MASK_SIZE, false, Image.FORMAT_R8)
	_mask_image.set_data(MASK_SIZE, MASK_SIZE, false, Image.FORMAT_R8, _mask_bytes)
	_mask_texture = ImageTexture.create_from_image(_mask_image)

func _generate_potato_mesh() -> void:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = potato_seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 1.65

	# Bake tuber size from weight directly into vertex positions (never scale node!)
	var weight_ratio: float = pow(weight_grams / 200.0, 1.0 / 3.0)
	var rx: float = 0.088 * weight_ratio
	var ry: float = 0.068 * weight_ratio
	var rz: float = 0.118 * weight_ratio

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stride: int = SEGS_U + 1
	var grid_pos: PackedVector3Array = PackedVector3Array()
	var grid_uv: PackedVector2Array = PackedVector2Array()
	grid_pos.resize((SEGS_V + 1) * stride)
	grid_uv.resize((SEGS_V + 1) * stride)

	for iv: int in range(SEGS_V + 1):
		var v: float = float(iv) / float(SEGS_V)
		var theta: float = v * PI
		var sin_t: float = sin(theta)
		var cos_t: float = cos(theta)
		for iu: int in range(stride):
			var u: float = float(iu) / float(SEGS_U)
			var phi: float = 0.0 if iu == SEGS_U else u * TAU
			var dir: Vector3 = Vector3(sin_t * cos(phi), cos_t, sin_t * sin(phi))
			var n: float = noise.get_noise_3d(dir.x, dir.y, dir.z)
			var bump: float = 1.0 + n * 0.16
			if iv == 0 or iv == SEGS_V:
				dir = Vector3(0.0, 1.0 if iv == 0 else -1.0, 0.0)
				n = noise.get_noise_3d(dir.x, dir.y, dir.z)
				bump = 1.0 + n * 0.12
			var idx_g: int = iv * stride + iu
			grid_pos[idx_g] = Vector3(dir.x * rx * bump, dir.y * ry * bump, dir.z * rz * bump)
			grid_uv[idx_g] = Vector2(u, clampf(v, 0.002, 0.998))

	# North cap non-degenerate triangles (CW winding for Godot outward faces)
	var north_pos: Vector3 = grid_pos[0]
	for iu: int in range(SEGS_U):
		var i1: int = stride + iu
		var i2: int = stride + iu + 1
		var u_mid: float = (float(iu) + 0.5) / float(SEGS_U)
		st.set_uv(Vector2(u_mid, 0.002))
		st.add_vertex(north_pos)
		st.set_uv(grid_uv[i1])
		st.add_vertex(grid_pos[i1])
		st.set_uv(grid_uv[i2])
		st.add_vertex(grid_pos[i2])

	# Middle rings
	for iv: int in range(1, SEGS_V - 1):
		for iu: int in range(SEGS_U):
			var k00: int = iv * stride + iu
			var k10: int = k00 + 1
			var k01: int = k00 + stride
			var k11: int = k01 + 1

			st.set_uv(grid_uv[k00])
			st.add_vertex(grid_pos[k00])
			st.set_uv(grid_uv[k01])
			st.add_vertex(grid_pos[k01])
			st.set_uv(grid_uv[k10])
			st.add_vertex(grid_pos[k10])

			st.set_uv(grid_uv[k10])
			st.add_vertex(grid_pos[k10])
			st.set_uv(grid_uv[k01])
			st.add_vertex(grid_pos[k01])
			st.set_uv(grid_uv[k11])
			st.add_vertex(grid_pos[k11])

	# South cap non-degenerate triangles
	var south_pos: Vector3 = grid_pos[SEGS_V * stride]
	for iu: int in range(SEGS_U):
		var j1: int = (SEGS_V - 1) * stride + iu
		var j2: int = j1 + 1
		var u_mid_s: float = (float(iu) + 0.5) / float(SEGS_U)
		st.set_uv(grid_uv[j1])
		st.add_vertex(grid_pos[j1])
		st.set_uv(Vector2(u_mid_s, 0.998))
		st.add_vertex(south_pos)
		st.set_uv(grid_uv[j2])
		st.add_vertex(grid_pos[j2])

	st.generate_normals()
	var array_mesh: ArrayMesh = st.commit()
	mesh_instance.mesh = array_mesh

	_mdt.create_from_surface(array_mesh, 0)

	# Smooth Sphere/Convex collision for dynamic RigidBody3D stability
	var convex: ConvexPolygonShape3D = array_mesh.create_convex_shape()
	body_shape.shape = convex

	# Build ConcavePolygonShape3D explicitly from MeshDataTool to guarantee 1:1 face_index alignment
	var face_count: int = _mdt.get_face_count()
	var faces: PackedVector3Array = PackedVector3Array()
	faces.resize(face_count * 3)
	for f: int in range(face_count):
		var v0: int = _mdt.get_face_vertex(f, 0)
		var v1: int = _mdt.get_face_vertex(f, 1)
		var v2: int = _mdt.get_face_vertex(f, 2)
		faces[f * 3 + 0] = _mdt.get_vertex(v0)
		faces[f * 3 + 1] = _mdt.get_vertex(v1)
		faces[f * 3 + 2] = _mdt.get_vertex(v2)
	var trimesh: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	trimesh.set_faces(faces)
	peel_shape.shape = trimesh

func _setup_material() -> void:
	_material = ShaderMaterial.new()
	_material.shader = PEEL_SHADER
	_material.set_shader_parameter("peel_mask", _mask_texture)
	_material.set_shader_parameter("highlight_remaining", 0.0)
	_material.set_shader_parameter("defect_tint", 0.0)
	mesh_instance.material_override = _material

func _setup_particles() -> void:
	var flake_mesh: BoxMesh = BoxMesh.new()
	flake_mesh.size = Vector3(0.014, 0.005, 0.022)
	var flake_mat: StandardMaterial3D = StandardMaterial3D.new()
	flake_mat.albedo_color = Color(0.62, 0.44, 0.24)
	flake_mat.roughness = 0.85
	flake_mesh.material = flake_mat
	peel_particles.mesh = flake_mesh
	peel_particles.amount = 18
	peel_particles.lifetime = 0.42
	peel_particles.one_shot = true
	peel_particles.explosiveness = 0.78
	peel_particles.direction = Vector3(0.0, 1.0, 0.0)
	peel_particles.spread = 58.0
	peel_particles.initial_velocity_min = 0.65
	peel_particles.initial_velocity_max = 1.65
	peel_particles.gravity = Vector3(0.0, -6.5, 0.0)
	peel_particles.emitting = false

func set_held(held: bool) -> void:
	is_held = held
	_has_prev_uv = false
	if held:
		freeze = true
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		collision_mask = 0
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		peel_shape.disabled = false
		table_rest_time = 0.0
	else:
		peel_shape.disabled = true
		collision_mask = MASK_POTATO_DEFAULT
		freeze = false

func set_highlight_remaining(enabled: bool) -> void:
	if _material != null:
		_material.set_shader_parameter("highlight_remaining", 1.0 if enabled else 0.0)

func reset_stroke() -> void:
	_has_prev_uv = false

func get_peeled_percentage() -> float:
	return clampf((_peeled_weight / _total_weight) * 100.0, 0.0, 100.0)

func get_nearest_dirty_local_point(ref_local: Vector3) -> Vector3:
	# Uses coarse 16x16 grid (max 256 checks) instead of scanning 128x128!
	var best_dist_sq: float = 1e9
	var best_uv: Vector2 = Vector2(0.5, 0.5)
	var found: bool = false
	var ref_dir: Vector3 = ref_local.normalized()
	for cy: int in range(GRID_SIZE):
		var v: float = (float(cy) + 0.5) / float(GRID_SIZE)
		var theta: float = v * PI
		var sin_t: float = sin(theta)
		var cos_t: float = cos(theta)
		for cx: int in range(GRID_SIZE):
			if _dirty_cell_counts[cy * GRID_SIZE + cx] <= 0:
				continue
			var u: float = (float(cx) + 0.5) / float(GRID_SIZE)
			var phi: float = u * TAU
			var cell_dir: Vector3 = Vector3(sin_t * cos(phi), cos_t, sin_t * sin(phi))
			var d_sq: float = cell_dir.distance_squared_to(ref_dir)
			if d_sq < best_dist_sq:
				best_dist_sq = d_sq
				best_uv = Vector2(u, v)
				found = true
	if not found:
		return ref_local
	var t: float = best_uv.y * PI
	var p: float = best_uv.x * TAU
	var target_dir: Vector3 = Vector3(sin(t) * cos(p), cos(t), sin(t) * sin(p))
	return target_dir * 0.1

func peel_at_global(point: Vector3, face_index: int, radius_px: int, damage_mult: float, is_continuous: bool) -> float:
	if face_index < 0 or face_index >= _mdt.get_face_count():
		return get_peeled_percentage()

	var local_pt: Vector3 = to_local(point)
	var i0: int = _mdt.get_face_vertex(face_index, 0)
	var i1: int = _mdt.get_face_vertex(face_index, 1)
	var i2: int = _mdt.get_face_vertex(face_index, 2)

	var a: Vector3 = _mdt.get_vertex(i0)
	var b: Vector3 = _mdt.get_vertex(i1)
	var c: Vector3 = _mdt.get_vertex(i2)
	var bary: Vector3 = _barycentric(local_pt, a, b, c)

	var uv0: Vector2 = _mdt.get_vertex_uv(i0)
	var uv1: Vector2 = _mdt.get_vertex_uv(i1)
	var uv2: Vector2 = _mdt.get_vertex_uv(i2)
	var uv: Vector2 = uv0 * bary.x + uv1 * bary.y + uv2 * bary.z
	uv.x = fposmod(uv.x, 1.0)
	uv.y = clampf(uv.y, 0.0, 1.0)

	var newly_peeled: int = 0
	var hit_already_peeled: int = 0

	if is_continuous and _has_prev_uv:
		var du: float = uv.x - _prev_uv.x
		# Shortest delta across UV seam 0/1
		if du > 0.5:
			du -= 1.0
		elif du < -0.5:
			du += 1.0
		var dv: float = uv.y - _prev_uv.y
		var dist_px: float = Vector2(du * float(MASK_SIZE), dv * float(MASK_SIZE)).length()
		var steps: int = clampi(int(ceil(dist_px / maxf(1.0, float(radius_px) * 0.45))), 1, 18)
		for s: int in range(1, steps + 1):
			var frac: float = float(s) / float(steps)
			var interp_uv: Vector2 = Vector2(fposmod(_prev_uv.x + du * frac, 1.0), clampf(_prev_uv.y + dv * frac, 0.0, 1.0))
			var stats: Vector2i = _stamp_brush(interp_uv, radius_px)
			newly_peeled += stats.x
			hit_already_peeled += stats.y
	else:
		var stats0: Vector2i = _stamp_brush(uv, radius_px)
		newly_peeled += stats0.x
		hit_already_peeled += stats0.y

	_prev_uv = uv
	_has_prev_uv = true

	if hit_already_peeled > 0 and newly_peeled == 0:
		# Over-peel flesh penalty (0.08 * damage_mult scaled softly per stroke)
		var dmg: float = 0.08 * damage_mult * minf(float(hit_already_peeled) / 14.0, 2.0)
		weight_grams = maxf(initial_weight_grams * 0.5, weight_grams - dmg)
		if weight_grams <= initial_weight_grams * 0.501 and not is_defect:
			is_defect = true
			if _material != null:
				_material.set_shader_parameter("defect_tint", 1.0)

	if newly_peeled > 0:
		_is_mask_dirty = true
		peel_particles.global_position = point
		peel_particles.restart()
		peel_particles.emitting = true
		_play_scrape_sound()
		peeled_changed.emit(get_peeled_percentage(), is_defect)
	elif hit_already_peeled > 0:
		_play_scrape_sound()
		peeled_changed.emit(get_peeled_percentage(), is_defect)

	return get_peeled_percentage()

func _stamp_brush(uv: Vector2, radius_px: int) -> Vector2i:
	var cx_px: int = int(uv.x * float(MASK_SIZE)) % MASK_SIZE
	var cy_px: int = clampi(int(uv.y * float(MASK_SIZE)), 0, MASK_SIZE - 1)
	var v_norm: float = (float(cy_px) + 0.5) / float(MASK_SIZE)
	var polar_stretch: float = clampf(1.0 / maxf(sin(v_norm * PI), 0.25), 1.0, 4.0)
	var rx: int = int(ceil(float(radius_px) * polar_stretch))
	var ry: int = maxi(1, radius_px)
	var rx_f: float = maxf(1.0, float(rx))
	var ry_f: float = maxf(1.0, float(ry))

	var newly_peeled: int = 0
	var already_clean: int = 0

	for dy: int in range(-ry, ry + 1):
		var py: int = cy_px + dy
		if py < 0 or py >= MASK_SIZE:
			continue
		var ny: float = float(dy) / ry_f
		var gy: int = int(float(py) / float(CELL_PIXELS))
		for dx: int in range(-rx, rx + 1):
			var nx: float = float(dx) / rx_f
			if nx * nx + ny * ny > 1.0:
				continue
			var px: int = (cx_px + dx + MASK_SIZE * 4) % MASK_SIZE
			var idx: int = py * MASK_SIZE + px
			var prev_val: int = _mask_bytes[idx]
			if prev_val < 128:
				_mask_bytes[idx] = 255
				_peeled_weight += _texel_weights[idx]
				newly_peeled += 1
				var gx: int = int(float(px) / float(CELL_PIXELS))
				var cidx: int = gy * GRID_SIZE + gx
				_dirty_cell_counts[cidx] = maxi(0, _dirty_cell_counts[cidx] - 1)
			else:
				already_clean += 1

	return Vector2i(newly_peeled, already_clean)

func _play_scrape_sound() -> void:
	if _audio_cooldown > 0.0 or _scrape_streams.is_empty():
		return
	var idx: int = randi() % _scrape_streams.size()
	peel_audio.stream = _scrape_streams[idx]
	peel_audio.pitch_scale = randf_range(0.88, 1.18)
	peel_audio.play()
	_audio_cooldown = 0.095

func _barycentric(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var v0: Vector3 = b - a
	var v1: Vector3 = c - a
	var v2: Vector3 = p - a
	var d00: float = v0.dot(v0)
	var d01: float = v0.dot(v1)
	var d11: float = v1.dot(v1)
	var d20: float = v2.dot(v0)
	var d21: float = v2.dot(v1)
	var denom: float = d00 * d11 - d01 * d01
	if absf(denom) < 0.0000001:
		return Vector3(1.0, 0.0, 0.0)
	var v: float = (d11 * d20 - d01 * d21) / denom
	var w: float = (d00 * d21 - d01 * d20) / denom
	var u: float = 1.0 - v - w
	return Vector3(clampf(u, 0.0, 1.0), clampf(v, 0.0, 1.0), clampf(w, 0.0, 1.0))
