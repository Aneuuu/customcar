class_name TrackGeometry
extends RefCounted

var points: PackedVector3Array = PackedVector3Array()
var length: float = 0.0
var closed_error: float = 0.0

var _pos: Vector2 = Vector2.ZERO
var _h: float = 0.0
var _pts: Array[Vector2] = []
var _step: float = 1.0


static func corner_centerline(step: float = 1.0) -> TrackGeometry:
	var g := TrackGeometry.new()
	g._step = step
	g._pos = Vector2.ZERO
	g._h = 0.0
	g._pts = [g._pos]
	g._straight(200.0)
	g._arc(60.0, 90.0, false)
	g._straight(80.0)
	g._arc(40.0, 90.0, true)
	g._straight(60.0)
	g._arc(20.0, 180.0, false)
	g._straight(60.0)
	g._arc(50.0, 30.0, true)
	g._arc(50.0, 60.0, false)
	g._arc(50.0, 30.0, true)
	g._straight(365.0)
	g._arc(35.0, 90.0, false)
	g._straight(135.0)
	g._arc(50.0, 90.0, false)
	g._straight(150.0)
	g.length = 0.0
	for i in range(g._pts.size()):
		var p: Vector2 = g._pts[i]
		g.points.append(Vector3(p.x, 0.0, p.y))
		if i > 0:
			g.length += g.points[i].distance_to(g.points[i - 1])
	if g.points.size() > 1:
		g.closed_error = g.points[0].distance_to(g.points[g.points.size() - 1])
	return g


func _dir(hh: float) -> Vector2:
	return Vector2(sin(hh), -cos(hh))


func _right(hh: float) -> Vector2:
	var d := _dir(hh)
	return Vector2(-d.y, d.x)


func _add(p: Vector2) -> void:
	if _pts.is_empty() or _pts[_pts.size() - 1].distance_to(p) > 0.01:
		_pts.append(p)


func _straight(L: float) -> void:
	var d := _dir(_h)
	var n := maxi(2, int(ceil(L / _step)))
	for i in range(1, n + 1):
		_add(_pos + d * L * float(i) / float(n))
	_pos = _pos + d * L


func _arc(R: float, deg: float, left: bool) -> void:
	var ang := deg_to_rad(deg)
	var rv := _right(_h)
	var c: Vector2 = _pos - rv * R if left else _pos + rv * R
	var sign := -1.0 if left else 1.0
	var n := maxi(8, int(ceil(R * ang / _step)))
	var h0 := _h
	for i in range(1, n + 1):
		var a := ang * float(i) / float(n)
		var hh := h0 + sign * a
		var r := _right(hh)
		var p: Vector2 = c + r * R if left else c - r * R
		_add(p)
	_h = h0 + sign * ang
	_pos = _pts[_pts.size() - 1]


func closest_s(pos: Vector3, hint: float = -1.0, window: float = -1.0, window_back: float = -1.0) -> float:
	if points.size() < 2:
		return 0.0
	var best_s := 0.0
	var best_d := 1.0e12
	var found := false
	var acc := 0.0
	var L := maxf(length, 0.001)
	var back := window if window_back < 0.0 else window_back
	var fwd := window
	for i in range(points.size() - 1):
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var ab := b - a
		var seg := ab.length()
		if seg < 1e-6:
			continue
		var p := Vector3(pos.x, a.y, pos.z)
		var t := clampf((p - a).dot(ab) / (seg * seg), 0.0, 1.0)
		var proj := a + ab * t
		var s_here := acc + seg * t
		if fwd > 0.0 and hint >= 0.0:
			var delta := fposmod(s_here - hint + L * 0.5, L) - L * 0.5
			if delta < -back or delta > fwd:
				acc += seg
				continue
		var d := Vector2(pos.x - proj.x, pos.z - proj.z).length_squared()
		if d < best_d:
			best_d = d
			best_s = s_here
			found = true
		acc += seg
	if found:
		return best_s
	if hint >= 0.0:
		return hint
	return 0.0


static func sample_at(g: TrackGeometry, s: float) -> Dictionary:
	if g.points.size() < 2:
		return {"pos": Vector3.ZERO, "fwd": Vector3(0, 0, -1), "right": Vector3(1, 0, 0)}
	var target := fposmod(s, maxf(g.length, 0.001))
	var dist := 0.0
	for i in range(g.points.size() - 1):
		var a: Vector3 = g.points[i]
		var b: Vector3 = g.points[i + 1]
		var seg := a.distance_to(b)
		if dist + seg >= target:
			var t := (target - dist) / maxf(seg, 1e-6)
			var pos := a.lerp(b, t)
			var fwd := (b - a).normalized()
			var right := Vector3.UP.cross(fwd).normalized()
			return {"pos": pos, "fwd": fwd, "right": right}
		dist += seg
	var fwd2 := (g.points[1] - g.points[0]).normalized()
	return {"pos": g.points[0], "fwd": fwd2, "right": Vector3.UP.cross(fwd2).normalized()}
