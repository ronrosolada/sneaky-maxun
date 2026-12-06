class_name Geom
## Small geometry helpers shared by the world and the park keeper's cone.

## Shortest distance from `p` to the polyline through `pts`, measured against the
## segment itself rather than its infinite line: a point past the end of the trail
## must report its distance to the end, not to a phantom extension of it.
static func dist_to_polyline(pts: PackedVector2Array, p: Vector2) -> float:
	return dist_to_polyline_range(pts, p, 0, pts.size() - 1)


## Same answer as dist_to_polyline, restricted to the segments [lo, hi]. A guard
## only needs the stretch of trail near its own cone, and scanning all 770
## smoothed points 245 times a frame is the hot path on a phone.
static func dist_to_polyline_range(pts: PackedVector2Array, p: Vector2, lo: int, hi: int) -> float:
	if pts.is_empty():
		return INF
	lo = maxi(lo, 0)
	hi = mini(hi, pts.size() - 1)
	if hi < lo:
		return INF
	if lo == hi:
		return p.distance_to(pts[lo])
	var best := INF
	for i in range(lo, hi):
		var a := pts[i]
		var b := pts[i + 1]
		var ab := b - a
		var len2 := ab.length_squared()
		var t := 0.0 if len2 <= 0.0001 else clampf((p - a).dot(ab) / len2, 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best
