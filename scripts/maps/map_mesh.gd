class_name MapMesh
extends RefCounted


static func road_along(center: TrackGeometry, half_width: float, y: float = 0.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := center.points.size()
	for i in range(n - 1):
		var a: Vector3 = center.points[i]
		var b: Vector3 = center.points[i + 1]
		var fwd := (b - a)
		if fwd.length() < 1e-5:
			continue
		fwd = fwd.normalized()
		# UP.cross(fwd) points left of travel (same as TrackGeometry.right). Do not flip it.
		var left := Vector3.UP.cross(fwd).normalized() * half_width
		var a_r := Vector3(a.x, y, a.z) - left
		var a_l := Vector3(a.x, y, a.z) + left
		var b_r := Vector3(b.x, y, b.z) - left
		var b_l := Vector3(b.x, y, b.z) + left
		# Godot front faces are clockwise. Keep custom +Y normals; do not regenerate.
		_quad(st, a_r, a_l, b_l, b_r, Vector3.UP)
	return st.commit()


static func box_mesh(size: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var p := [
		Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz),
		Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz),
	]
	_quad(st, p[0], p[1], p[2], p[3], Vector3(0, 0, -1))
	_quad(st, p[5], p[4], p[7], p[6], Vector3(0, 0, 1))
	_quad(st, p[4], p[0], p[3], p[7], Vector3(-1, 0, 0))
	_quad(st, p[1], p[5], p[6], p[2], Vector3(1, 0, 0))
	_quad(st, p[3], p[2], p[6], p[7], Vector3(0, 1, 0))
	_quad(st, p[4], p[5], p[1], p[0], Vector3(0, -1, 0))
	st.generate_normals()
	return st.commit()


static func grid_plane(xmin: float, xmax: float, zmin: float, zmax: float, step: float, height: Callable, up_bias: float = 0.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xs: Array[float] = []
	var zs: Array[float] = []
	var x := xmin
	while x <= xmax + 1e-6:
		xs.append(x)
		x += step
	var z := zmin
	while z <= zmax + 1e-6:
		zs.append(z)
		z += step
	for iz in range(zs.size() - 1):
		for ix in range(xs.size() - 1):
			var p00 := Vector3(xs[ix], height.call(xs[ix], zs[iz]) + up_bias, zs[iz])
			var p10 := Vector3(xs[ix + 1], height.call(xs[ix + 1], zs[iz]) + up_bias, zs[iz])
			var p01 := Vector3(xs[ix], height.call(xs[ix], zs[iz + 1]) + up_bias, zs[iz + 1])
			var p11 := Vector3(xs[ix + 1], height.call(xs[ix + 1], zs[iz + 1]) + up_bias, zs[iz + 1])
			_quad(st, p00, p10, p11, p01, Vector3.UP)
	st.generate_normals()
	return st.commit()


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	st.set_normal(n)
	st.set_uv(Vector2(0, 0))
	st.add_vertex(a)
	st.set_uv(Vector2(1, 0))
	st.add_vertex(b)
	st.set_uv(Vector2(1, 1))
	st.add_vertex(c)
	st.set_uv(Vector2(0, 0))
	st.add_vertex(a)
	st.set_uv(Vector2(1, 1))
	st.add_vertex(c)
	st.set_uv(Vector2(0, 1))
	st.add_vertex(d)


static func ring_strip(center: Vector3, r_in: float, r_out: float, y: float, segs: int, x_neg_mat: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segs:
		var a0 := float(i) / float(segs) * TAU
		var a1 := float(i + 1) / float(segs) * TAU
		var mid_x := (cos(a0) + cos(a1)) * 0.5
		var use := (mid_x < 0.0) if x_neg_mat else (mid_x >= 0.0)
		if not use:
			continue
		var i0 := Vector3(center.x + cos(a0) * r_in, y, center.z + sin(a0) * r_in)
		var i1 := Vector3(center.x + cos(a1) * r_in, y, center.z + sin(a1) * r_in)
		var o0 := Vector3(center.x + cos(a0) * r_out, y, center.z + sin(a0) * r_out)
		var o1 := Vector3(center.x + cos(a1) * r_out, y, center.z + sin(a1) * r_out)
		_quad(st, o0, i0, i1, o1, Vector3.UP)
	return st.commit()


static func strip_along(center: TrackGeometry, offset: float, width: float, y: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := center.points.size()
	for i in range(n - 1):
		var a: Vector3 = center.points[i]
		var b: Vector3 = center.points[i + 1]
		var fwd := (b - a)
		if fwd.length() < 1e-5:
			continue
		fwd = fwd.normalized()
		var left := Vector3.UP.cross(fwd).normalized()
		var a0 := Vector3(a.x, y, a.z) + left * (offset - width * 0.5)
		var a1 := Vector3(a.x, y, a.z) + left * (offset + width * 0.5)
		var b0 := Vector3(b.x, y, b.z) + left * (offset - width * 0.5)
		var b1 := Vector3(b.x, y, b.z) + left * (offset + width * 0.5)
		_quad(st, a0, a1, b1, b0, Vector3.UP)
	return st.commit()


static func make_visual(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	return mi


static func make_body(mesh: Mesh, mat: Material, layer: int = 1) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	body.add_child(mi)
	var col := CollisionShape3D.new()
	if mesh is ArrayMesh:
		var faces := mesh.get_faces()
		if faces.size() >= 3:
			var shp := ConcavePolygonShape3D.new()
			shp.set_faces(faces)
			col.shape = shp
	body.add_child(col)
	return body


static func solid(color: Color, rough: float = 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = 0.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	return m
