extends SceneTree
## Makes the game's pictures from Kenney's free Top-down Shooter pack.
## godot --headless --path project --script <this file> -- <unzipped pack> <project/art> <card.png>

const PEOPLE := {"hero_gun": [2, 6], "hero_machine": [3, 6], "hero_silencer": [5, 6], "zombie": [1, 4], "robot": [2, 7], "boss": [3, 7], "soldier": [3, 5], "friend_gun": [2, 0], "friend_machine": [3, 0], "friend_silencer": [5, 0], "captain": [3, 8]}


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var pack := a[0]
	var out := a[1]
	DirAccess.make_dir_recursive_absolute(out)
	var sheet := Image.new()
	# The characters are drawn 4 times bigger so they look sharp on phones.
	sheet.load_svg_from_string(FileAccess.get_file_as_string(pack + "/Vector/vector_characters.svg"), 4.0)
	var pics := {}
	for n: String in PEOPLE:
		var im := sheet.get_region(Rect2i(240 * PEOPLE[n][0] + 38, 240 * PEOPLE[n][1] + 6, 240, 240))
		im.save_png(out + "/" + n + ".png")
		im.convert(Image.FORMAT_RGBA8)
		pics[n] = im
	var tiles := Image.load_from_file(pack + "/Tilesheet/tilesheet_complete_2X.png")
	tiles.save_png(out + "/tiles.png")
	_card(tiles, pics, a[2])
	quit()


## The picture for the game's card on the MAJIK GAMES site.
func _card(tiles: Image, pics: Dictionary, path: String) -> void:
	tiles.convert(Image.FORMAT_RGBA8)
	var card := Image.create(768, 448, false, Image.FORMAT_RGBA8)
	for y in 4:
		for x in 6:
			card.blit_rect(tiles, Rect2i(((x + y * 3) % 4) * 128, 0, 128, 128), Vector2i(x, y) * 128)
	for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		card.blend_rect(tiles, Rect2i(768, 896, 128, 128), c * 128)
	card.blend_rect(tiles, Rect2i(2560, 512, 128, 128), Vector2i(290, 330))
	card.blend_rect(tiles, Rect2i(2304, 1408, 128, 128), Vector2i(600, 0))
	card.blend_rect(pics["hero_machine"], Rect2i(0, 0, 240, 240), Vector2i(130, 110))
	for i in 3:
		card.fill_rect(Rect2i(385 + i * 48, 262, 28, 7), Color("ffe08a"))
	var left: Image = pics["zombie"].duplicate()
	left.flip_x()
	for p: Vector2i in [Vector2i(400, 120), Vector2i(545, 20), Vector2i(540, 215)]:
		card.blend_rect(left, Rect2i(0, 0, 240, 240), p)
	card.save_png(path)
