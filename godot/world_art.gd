class_name WorldArt
extends RefCounted
## The baked pictures of the nine worlds that used to be drawn as flat placeholders: the six leaning
## mixed colors' worlds, the Verdant Overgrowth, the Amber Hearth and the Violet Hospice. Each has a sky, a far layer, a
## middle layer and the level itself (art/<world>_*.png), painted by docs/studio/tools/bake-worlds.js
## from the world's own json. main.gd calls these from its backdrop code; what moves or changes in
## play (rust, combs, curtains, springs, barges, stars, vines, seeds, wicks, gates) is still drawn
## by main.gd on top.

const WORLDS := ["vermilion", "amber", "lime", "teal", "indigo", "magenta", "green", "orange", "purple"]


## Whether this stage has baked pictures in the atlas.
static func has_art(stage: String, atlas: Dictionary) -> bool:
	return WORLDS.has(stage) and atlas.has(stage)


## The sky, then the far and middle layers, as the camera's slides move them.
static func paint_back(m, c: CanvasItem) -> void:
	var art: Dictionary = m.atlas[m.stage]
	var sky: Dictionary = art.sky
	c.draw_texture(m._texture(sky.file),
		Vector2(-roundf(m.eye_cam.x * float(sky.slide)), -float(sky.rise) - roundf(m.eye_cam.y * 0.1)))
	for layer: String in ["far", "mid"]:
		var d: Dictionary = art[layer]
		var up := float(d.get("up", 0))
		m._tiled(c, d.file, int(d.w), float(d.slide), -up - roundf(m.eye_cam.y * float(d.slide)), Color.WHITE)


## The road: floor, pits, blocks, ledges and what stands on them.
static func paint_level(m, c: CanvasItem) -> void:
	var lv: Dictionary = m.atlas[m.stage].level
	c.draw_texture(m._texture(lv.file), m._screen(0.0, float(lv.top)))
