class_name Geom
## Small geometry helpers shared by the world and the park keeper's cone.

## Shortest distance from `p` to the polyline through `pts`, measured against the
## segment itself rather than its infinite line: a point past the end of the trail
## must report its distance to the end, not to a phantom extension of it.
static func dist_to_polyline(pts: PackedVector2Array, p: Vector2) -> float:
	if pts.is_empty():
		return INF
	if pts.size() == 1:
		return p.distance_to(pts[0])
	var best := INF
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var ab := b - a
		var len2 := ab.length_squared()
		var t := 0.0 if len2 <= 0.0001 else clampf((p - a).dot(ab) / len2, 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best
