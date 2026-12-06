class_name Art
extends RefCounted
## Loads the Planie pilot art from res://assets/pilot/.
## Frames are 160x160 cells; rows are down, left, right, up.

const ROOT := "res://assets/pilot/"
const DIRECTIONS: Array[String] = ["down", "left", "right", "up"]
const FRAME := Vector2i(160, 160)

static var _textures: Dictionary = {}


## Draw rect for a tree of the given collision radius, anchored on its art base.
## The park draws a tree once as scenery and again on the overlay that hides the
## player behind it, so the geometry has to come from one place or the two drift.
static func tree_rect(pos: Vector2, radius: float) -> Rect2:
	var ts := clampf(radius / 70.0, 0.45, 0.70)
	return Rect2(pos - Vector2(96, 175) * ts, Vector2(192, 192) * ts)


static func tex(rel: String) -> Texture2D:
	if _textures.has(rel):
		return _textures[rel] as Texture2D
	var path := ROOT + rel
	var res := load(path)
	if res == null:
		push_error("Missing art asset: %s" % path)
		return null
	_textures[rel] = res
	return res as Texture2D


static func atlas(rel: String, frame_size: Vector2i, col: int, row: int) -> AtlasTexture:
	var a := AtlasTexture.new()
	a.atlas = tex(rel)
	a.region = Rect2(col * frame_size.x, row * frame_size.y, frame_size.x, frame_size.y)
	return a


static func build_frames(spec: Dictionary) -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for state in spec.keys():
		var info: Dictionary = spec[state]
		var cols := int(info["cols"])
		var frame_size: Vector2i = info.get("frame_size", FRAME)
		var rel := String(info["path"])
		for row in DIRECTIONS.size():
			var anim := "%s_%s" % [state, DIRECTIONS[row]]
			sf.add_animation(anim)
			sf.set_animation_speed(anim, float(info.get("fps", 10.0)))
			sf.set_animation_loop(anim, true)
			for col in cols:
				sf.add_frame(anim, atlas(rel, frame_size, col, row))
	return sf


static func maxun_frames() -> SpriteFrames:
	return build_frames({
		"idle": {"path": "characters/maxun_idle.png", "cols": 2, "fps": 4.0},
		"walk": {"path": "characters/maxun_walk.png", "cols": 6, "fps": 10.0},
		"sneak": {"path": "characters/maxun_sneak.png", "cols": 4, "fps": 8.0},
	})


static func ranger_frames() -> SpriteFrames:
	return build_frames({
		"walk": {"path": "characters/ranger_walk.png", "cols": 4, "fps": 8.0},
		"alert": {"path": "characters/ranger_alert.png", "cols": 4, "fps": 12.0},
	})


static func dir_from(vec: Vector2, fallback := "down") -> String:
	if vec.length_squared() < 0.0001:
		return fallback
	if absf(vec.x) >= absf(vec.y) * 1.1:
		return "right" if vec.x > 0.0 else "left"
	return "down" if vec.y > 0.0 else "up"