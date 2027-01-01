extends SceneTree

## Builds reusable animated prop scenes from the imported Winlu character sheets.
## Does not place anything on a map.

const PROP_SCRIPT := preload("res://scripts/winlu_animated_prop.gd")
const CHARACTER_DIR := "res://assets/tiles/winlu/characters"
const OUT_DIR := "res://scenes/props/winlu"
const PROP_FPS := 6.0
const DRAWBRIDGE_FPS := 4.0


func _initialize() -> void:
	call_deferred("_build")


func _build() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var written := 0
	written += _build_dollar_loops("!$Waterwheel.png", "waterwheel", ["plain", "rim", "dark", "wide"])
	written += _build_dollar_loops("!$Waterwheel_vertical.png", "waterwheel_vertical", ["left", "right", "left_alt", "right_alt"])
	written += _build_dollar_loops("!$Glowing_tree.png", "glowing_tree", ["gold", "cyan", "blue", "pink"])
	written += _build_dollar_loops("!$Smith.png", "smith", ["slate", "open", "blue", "grey"])
	written += _build_drawbridge("!$Big_drawbridge_animated.png", "big_drawbridge")
	written += _build_drawbridge("!$Bigger_drawbridge_animated.png", "bigger_drawbridge")
	written += _build_bang_sheet("!waterfall_animation.png", "waterfall_foam")
	written += _build_bang_sheet("!lamp.png", "lamp")
	written += _build_bang_sheet("!Flags_banner.png", "banner")
	written += _build_bang_sheet("!diagonal_water.png", "diagonal_water")
	written += _build_bang_sheet("!Fantasy_chimney.png", "chimney")
	written += _build_bang_sheet("!Statue.png", "statue")
	written += _build_bang_sheet("!Roof_Windows.png", "roof_window")
	written += _build_bang_sheet("!Decoration.png", "decoration")
	written += _build_bang_sheet("!Signs.png", "sign")
	print("Wrote %d animated prop scenes to %s" % [written, OUT_DIR])
	quit()


func _build_dollar_loops(file_name: String, prefix: String, row_names: Array) -> int:
	var texture := _load_sheet(file_name)
	if texture == null:
		return 0
	var image := texture.get_image()
	var cell := Vector2i(image.get_width() / 3, image.get_height() / 4)
	var written := 0
	for row in range(4):
		var frames := _row_frames(image, texture, row, cell, 3)
		if frames.size() < 2:
			continue
		var label: String = row_names[row] if row < row_names.size() else str(row)
		if _save_scene("%s_%s" % [prefix, label], frames, PROP_FPS, true):
			written += 1
	return written


func _build_drawbridge(file_name: String, prefix: String) -> int:
	var texture := _load_sheet(file_name)
	if texture == null:
		return 0
	var image := texture.get_image()
	var cell := Vector2i(image.get_width() / 3, image.get_height() / 4)
	var written := 0
	# Columns are lowered, moving, and raised. Rows are the raise/lower sequence,
	# so they play once instead of looping as an idle cycle.
	var lowered := _cell_frame(texture, Vector2i(0, 0), cell)
	var raised := _cell_frame(texture, Vector2i(2, 0), cell)
	var sequence: Array[AtlasTexture] = []
	for row in range(4):
		sequence.append(_cell_frame(texture, Vector2i(0, row), cell))
	if _save_scene("%s_lowered" % prefix, [lowered], 1.0, false):
		written += 1
	if _save_scene("%s_raised" % prefix, [raised], 1.0, false):
		written += 1
	if _save_scene("%s_lowering" % prefix, sequence, DRAWBRIDGE_FPS, false):
		written += 1
	return written


func _build_bang_sheet(file_name: String, prefix: String) -> int:
	var texture := _load_sheet(file_name)
	if texture == null:
		return 0
	var image := texture.get_image()
	var cell := Vector2i(image.get_width() / 12, image.get_height() / 8)
	var written := 0
	for character in range(8):
		var origin_col := (character % 4) * 3
		var origin_row := int(character / 4) * 4
		for direction in range(4):
			var frames: Array[AtlasTexture] = []
			for frame in range(3):
				var atlas := _cell_frame(texture, Vector2i(origin_col + frame, origin_row + direction), cell)
				if _texture_opaque(image, atlas.region):
					frames.append(atlas)
			if frames.size() < 2 or not _frames_differ(image, frames):
				continue
			var scene_name := "%s_%d_%d" % [prefix, character, direction]
			if _save_scene(scene_name, frames, PROP_FPS, true):
				written += 1
	return written


func _row_frames(image: Image, texture: Texture2D, row: int, cell: Vector2i, columns: int) -> Array[AtlasTexture]:
	var frames: Array[AtlasTexture] = []
	for column in range(columns):
		var atlas := _cell_frame(texture, Vector2i(column, row), cell)
		if _texture_opaque(image, atlas.region):
			frames.append(atlas)
	return frames


func _cell_frame(texture: Texture2D, cell_coords: Vector2i, cell: Vector2i) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = Rect2(cell_coords.x * cell.x, cell_coords.y * cell.y, cell.x, cell.y)
	atlas.filter_clip = true
	return atlas


func _save_scene(scene_name: String, frames: Array, fps: float, loop: bool) -> bool:
	var sprite_frames := SpriteFrames.new()
	if not sprite_frames.has_animation("default"):
		sprite_frames.add_animation("default")
	sprite_frames.set_animation_speed("default", fps)
	sprite_frames.set_animation_loop("default", loop)
	for frame in frames:
		sprite_frames.add_frame("default", frame)
	var sprite := AnimatedSprite2D.new()
	sprite.name = scene_name
	sprite.set_script(PROP_SCRIPT)
	sprite.sprite_frames = sprite_frames
	sprite.animation = "default"
	sprite.autoplay = "default"
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = false
	var packed := PackedScene.new()
	var pack_error := packed.pack(sprite)
	sprite.free()
	if pack_error != OK:
		push_error("Failed to pack %s" % scene_name)
		return false
	var path := "%s/%s.tscn" % [OUT_DIR, scene_name]
	var save_error := ResourceSaver.save(packed, path)
	if save_error != OK:
		push_error("Failed to save %s" % path)
		return false
	print("Wrote ", path)
	return true


func _load_sheet(file_name: String) -> Texture2D:
	var path := "%s/%s" % [CHARACTER_DIR, file_name]
	var texture: Texture2D = load(path)
	if texture == null:
		push_error("Missing prop sheet: " + path)
	return texture


func _texture_opaque(image: Image, region: Rect2) -> bool:
	var opaque := 0
	var x0 := int(region.position.x)
	var y0 := int(region.position.y)
	for y in range(int(region.size.y)):
		for x in range(int(region.size.x)):
			if image.get_pixel(x0 + x, y0 + y).a > 0.08:
				opaque += 1
				if opaque >= 12:
					return true
	return false


func _frames_differ(image: Image, frames: Array[AtlasTexture]) -> bool:
	if frames.size() < 2:
		return false
	var first := frames[0].region
	for index in range(1, frames.size()):
		if _region_diff(image, first, frames[index].region) > 8:
			return true
	return false


func _region_diff(image: Image, a: Rect2, b: Rect2) -> int:
	var changed := 0
	for y in range(int(a.size.y)):
		for x in range(int(a.size.x)):
			var pa := image.get_pixel(int(a.position.x) + x, int(a.position.y) + y)
			var pb := image.get_pixel(int(b.position.x) + x, int(b.position.y) + y)
			if abs(pa.r - pb.r) + abs(pa.g - pb.g) + abs(pa.b - pb.b) + abs(pa.a - pb.a) > 0.08:
				changed += 1
				if changed > 8:
					return changed
	return changed
