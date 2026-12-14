extends Polygon2D

# Each strip inherits the motion of the one above through a damped spring.
# Integrate along the cloth arc so lifting the hem does not stretch the silk.
var angles := PackedFloat32Array()
var rates := PackedFloat32Array()
var spec: Dictionary
var rows: int
var cols: int
var points := PackedVector2Array()
var clock := 0.0

func bind(panel: Sprite2D, settings: Dictionary) -> void:
	spec = settings
	rows = int(spec.rows)
	cols = int(spec.columns)
	texture = panel.texture
	position = panel.offset
	angles.resize(rows)
	rates.resize(rows)
	var coords := PackedVector2Array()
	var faces := []
	for y in rows + 1:
		for x in cols + 1:
			var i := coords.size()
			coords.append(Vector2(float(x) / cols, float(y) / rows) * texture.get_size())
			if y < rows and x < cols:
				faces.append(PackedInt32Array([i, i+1, i+cols+2, i+cols+1]))
	points = coords.duplicate()
	polygon = points
	uv = coords
	polygons = faces

func advance(dt: float, speed: float, side: bool) -> void:
	var remaining := clampf(dt, 0.0, 0.2)
	var wind := clampf(speed * float(spec.wind), 0.0, 0.65)
	while remaining > 0:
		var step := minf(remaining, 1.0 / 90.0)
		clock += step
		remaining -= step
		for i in rows:
			var t := float(i+1) / rows
			var gust := sin(clock * 4.4 - t * 5.8) * (0.12 + wind * 0.48)
			var target := wind + gust + sin(clock * 2.3 - t * 3.0) * 0.09
			if i > 0:
				target = lerpf(target, angles[i-1], 0.38)
			rates[i] += ((target - angles[i]) * float(spec.stiffness) - rates[i] * float(spec.drag)) * step
			angles[i] += rates[i] * step
	var size := texture.get_size()
	var center := Vector3.ZERO
	for y in rows + 1:
		var t := float(y) / rows
		if y > 0:
			var tilt := angles[y-1]
			var trailing := sin(tilt)
			var drift := sin(clock*3.0-t*4.0)*0.09
			center += Vector3(-trailing, cos(tilt), drift).normalized() * size.y / rows
		for x in cols + 1:
			var u := float(x) / cols
			var fold := sin(clock*4.4 - t*6.0 + u*3.5)
			var width := u * size.x
			var lift := t*t * fold * (6.0 + wind*13.0)
			if side:
				points[y*(cols+1)+x] = Vector2(width + center.x, center.y + lift)
			else:
				points[y*(cols+1)+x] = Vector2(width + center.z + t*size.x*(float(spec.anchor)-0.5), center.y + center.x*0.14 + lift)
	polygon = points
