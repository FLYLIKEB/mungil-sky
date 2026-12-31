extends SceneTree
## Original vs Godot image diff (no extra installs).
##   godot --headless --path . --script res://tools/imgdiff.gd -- a.png b.png [out-prefix] [WxH]
## Both images are resized to WxH (default: a's size). Prints one JSON line:
## mean absolute error (0-255), share of pixels off by more than 8 and 24, PSNR.
## With out-prefix it writes <prefix>-pair.png (a | b) and <prefix>-diff.png (|a-b| × 4).


func _init() -> void:
	var argv := OS.get_cmdline_user_args()
	var a := Image.load_from_file(argv[0])
	var b := Image.load_from_file(argv[1])
	var size := a.get_size()
	if argv.size() > 3:
		var wh := argv[3].split("x")
		size = Vector2i(int(wh[0]), int(wh[1]))
	for img: Image in [a, b]:
		img.convert(Image.FORMAT_RGB8)
		if img.get_size() != size:
			img.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	var pa := a.get_data()
	var pb := b.get_data()
	var sum := 0.0
	var sq := 0.0
	var off8 := 0
	var off24 := 0
	var diff := PackedByteArray()
	diff.resize(pa.size())
	for i in range(0, pa.size(), 3):
		var worst := 0
		for k in 3:
			var d := absi(pa[i + k] - pb[i + k])
			sum += d
			sq += d * d
			worst = maxi(worst, d)
			diff[i + k] = mini(255, d * 4)
		if worst > 8:
			off8 += 1
		if worst > 24:
			off24 += 1
	var n := pa.size() / 3
	var mse := sq / pa.size()
	var psnr := 99.0 if mse == 0.0 else 10.0 * log(255.0 * 255.0 / mse) / log(10.0)
	print(JSON.stringify({"w": size.x, "h": size.y, "mae": snappedf(sum / pa.size(), 0.01), "off8": snappedf(100.0 * off8 / n, 0.1), "off24": snappedf(100.0 * off24 / n, 0.1), "psnr": snappedf(psnr, 0.01)}))
	if argv.size() > 2 and argv[2] != "":
		var pair := Image.create(size.x * 2, size.y, false, Image.FORMAT_RGB8)
		pair.blit_rect(a, Rect2i(Vector2i.ZERO, size), Vector2i.ZERO)
		pair.blit_rect(b, Rect2i(Vector2i.ZERO, size), Vector2i(size.x, 0))
		pair.save_png(argv[2] + "-pair.png")
		Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGB8, diff).save_png(argv[2] + "-diff.png")
	quit()
