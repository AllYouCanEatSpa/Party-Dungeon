class_name UiSkin
extends StyleBox
## A nine-patch StyleBox for the painted UI art in assets/ui (made by tools/gen_ui.py).
## The art is drawn at 2x and shown at half size, so it stays sharp when the 1280x720
## canvas is stretched up. `expand` lets soft shadows and glows spill outside the box.

const SCALE := 0.5

var texture: Texture2D
## Corner size in texture pixels.
var margin := 32.0
## How far the art reaches outside the control's rect, in UI units.
var expand := 0.0
var tint := Color.WHITE
## Panels repeat their centre both ways; buttons and bars have a top-to-bottom gradient,
## so they only repeat sideways.
var tile_v := false


static func make(art: String, corner: float, spill: float, pad_x: float, pad_y: float) -> UiSkin:
	var s := UiSkin.new()
	s.texture = load("res://assets/ui/%s.png" % art)
	s.margin = corner
	s.expand = spill
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


func tinted(c: Color) -> UiSkin:
	var s: UiSkin = duplicate()
	s.texture = texture
	s.margin = margin
	s.expand = expand
	s.tint = c
	s.tile_v = tile_v
	return s


## Moves the content down (a pressed button's label follows its face).
func nudged(dy: float) -> UiSkin:
	content_margin_top += dy
	content_margin_bottom -= dy
	return self


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if texture == null:
		return
	var r := rect.grow(expand)
	var m := Vector2(margin, margin)
	var inner := r.size / SCALE
	# never let the corners overlap on tiny controls
	var squeeze := minf(1.0, minf(inner.x, inner.y) / (margin * 2.0))
	var k := SCALE * squeeze
	RenderingServer.canvas_item_add_set_transform(to_canvas_item, Transform2D(0.0, Vector2(k, k), 0.0, r.position))
	RenderingServer.canvas_item_add_nine_patch(to_canvas_item, Rect2(Vector2.ZERO, r.size / k),
		Rect2(Vector2.ZERO, texture.get_size()), texture.get_rid(), m, m,
		RenderingServer.NINE_PATCH_TILE, RenderingServer.NINE_PATCH_TILE if tile_v else RenderingServer.NINE_PATCH_STRETCH, true, tint)
	RenderingServer.canvas_item_add_set_transform(to_canvas_item, Transform2D())


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow(expand)
