extends SceneTree
func _init():
	var s := 256
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	for y in s:
		for x in s:
			var d := Vector2(x - 127.5, y - 127.5).length()
			var a := clampf(120.0 - d, 0.0, 1.0)
			var t := float(y) / s
			var c := Color(0.16, 0.22, 0.42).lerp(Color(0.62, 0.45, 0.55), smoothstep(0.1, 0.6, t)).lerp(Color(1.0, 0.68, 0.38), smoothstep(0.55, 0.85, t))
			if y > 196: c = Color(0.05, 0.05, 0.07).lerp(c, 0.25)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	# a swirl of birds
	for k in 900:
		var u := rng.randf()
		var ang := u * 5.2 + rng.randfn() * 0.18
		var rr := 30.0 + u * 55.0 + rng.randfn() * 7.0
		var p := Vector2(128 + cos(ang) * rr * 1.2, 112 + sin(ang) * rr * 0.55 - u * 20.0)
		for oy in 2:
			for ox in 2:
				var q := Vector2i(int(p.x) + ox, int(p.y) + oy)
				if q.x >= 0 and q.y >= 0 and q.x < s and q.y < s and img.get_pixelv(q).a > 0.5:
					img.set_pixelv(q, Color(0.04, 0.035, 0.05, 1))
	img.save_png("res://icon.png")
	quit()
