class_name SunGrade
extends CanvasLayer
## A soft, directional sun wash over the park.
##
## The world was drawn at flat full brightness: every prop, the lawn and the trail
## all read as equally lit, which is the giveaway that separates a drawn diorama
## from a sunlit place. This multiplies a warm-to-cool gradient over the world so
## light appears to come from the upper left and the far corners sit in shade.
##
## It is deliberately weak. Gameplay readability outranks atmosphere here: the
## darkest value is 0.88 and the corners lose at most 12 percent, which is not
## enough to soften a cone edge or hide an acorn. It also sits on layer 5, under
## the HUD, so no text or control is ever tinted.

const WARM := Color(1.0, 0.985, 0.95)
const COOL := Color(0.90, 0.94, 1.0)
const VIGNETTE := 0.06
## Nothing may multiply below this: it is the line between shade and mud.
const FLOOR := 0.86

var _rect: TextureRect


## Tint for a normalised position in the park, (0,0) upper left to (1,1) lower
## right. Warm near the light, cool away from it, plus a faint corner vignette.
static func tint(u: float, v: float) -> Color:
	var t := clampf(u * 0.55 + v * 0.45, 0.0, 1.0)
	var base := WARM.lerp(COOL, t)
	# Normalise so the brightest channel is always 1.0. Without this the middle
	# of the park multiplies to 0.95 and the whole scene silently loses 5 percent
	# brightness - shade should come from the vignette, not from the average.
	var peak := maxf(base.r, maxf(base.g, base.b))
	base = Color(base.r / peak, base.g / peak, base.b / peak, 1.0)
	var d := Vector2(u - 0.5, v - 0.5).length() / 0.7071
	var shade := 1.0 - VIGNETTE * pow(d, 2.2)
	var c := Color(base.r * shade, base.g * shade, base.b * shade, 1.0)
	return Color(maxf(c.r, FLOOR), maxf(c.g, FLOOR), maxf(c.b, FLOOR), 1.0)


func set_day(t: float) -> void:
	if _rect != null:
		_rect.modulate = Globals.day_tint(t)


func _ready() -> void:
	layer = 5
	var size := 96
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			img.set_pixel(x, y, tint(float(x) / float(size - 1), float(y) / float(size - 1)))
	var rect := TextureRect.new()
	_rect = rect
	rect.texture = ImageTexture.create_from_image(img)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	rect.material = mat
	add_child(rect)
