extends SceneTree
## Generates the procedural surface textures in assets/textures (albedo + normal map
## per surface). They tile seamlessly and are mostly light gray so a material's
## albedo_color still tints them (rooms keep their colour, Dungeon themes still apply).
## Placeholders until real art lands: swap the PNGs and keep the file names.
##   godot --headless --path . -s tools/gen_textures.gd

const SIZE := 512
const OUT := "res://assets/textures/"


func _init() -> void:
	_save("tiles", _tiles())
	_save("bricks", _bricks())
	_save("planks", _planks())
	_save("grass", _grass())
	_save("dirt", _dirt())
	_save("bark", _bark())
	_save("rock", _rock())
	print("textures written to ", OUT)
	quit()


# --- helpers -----------------------------------------------------------------

func _noise(seed_value: int, freq: float, octaves: int = 4, kind := FastNoiseLite.TYPE_SIMPLEX_SMOOTH) -> PackedFloat32Array:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.noise_type = kind
	n.frequency = freq
	n.fractal_octaves = octaves
	var img := n.get_seamless_image(SIZE, SIZE, false, false, 0.1, true)
	var out := PackedFloat32Array()
	out.resize(SIZE * SIZE)
	for y in SIZE:
		for x in SIZE:
			out[y * SIZE + x] = img.get_pixel(x, y).r
	return out


func _hash(a: int, b: int, s: int = 0) -> float:
	return float(posmod(hash(Vector3i(a, b, s)), 10000)) / 10000.0


## Height in 0..1 for a rectangular cell: 1 in the middle, sloping to 0 at the mortar.
func _bevel(u: float, v: float, w: float, h: float, gap: float, bevel: float) -> float:
	var d := minf(minf(u, w - u), minf(v, h - v))
	return clampf((d - gap) / bevel, 0.0, 1.0)


func _save(name: String, maps: Array) -> void:
	var albedo: Image = maps[0]
	var height: PackedFloat32Array = maps[1]
	var strength: float = maps[2]
	albedo.save_png(OUT + name + ".png")
	_normal_map(height, strength).save_png(OUT + name + "_n.png")


## Tangent-space normal map (OpenGL convention, as Godot expects) with wrap-around
## sampling so it tiles like the albedo.
func _normal_map(h: PackedFloat32Array, strength: float) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var l := h[y * SIZE + posmod(x - 1, SIZE)]
			var r := h[y * SIZE + posmod(x + 1, SIZE)]
			var u := h[posmod(y - 1, SIZE) * SIZE + x]
			var d := h[posmod(y + 1, SIZE) * SIZE + x]
			var n := Vector3((l - r) * strength, (d - u) * strength, 1.0).normalized()
			img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	return img


# --- surfaces ----------------------------------------------------------------

## Square flagstones, 4 x 4 per texture, each a slightly different shade.
func _tiles() -> Array:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var h := PackedFloat32Array()
	h.resize(SIZE * SIZE)
	var n := _noise(11, 0.02)
	var fine := _noise(12, 0.12, 2)
	var cell := SIZE / 4.0
	for y in SIZE:
		for x in SIZE:
			var cx := int(x / cell)
			var cy := int(y / cell)
			var b := _bevel(fmod(x, cell), fmod(y, cell), cell, cell, 3.0, 7.0)
			var shade := 0.82 + _hash(cx, cy) * 0.16
			var i := y * SIZE + x
			var v := shade * (0.88 + n[i] * 0.14) + (fine[i] - 0.5) * 0.06
			var c := lerpf(0.45, v, b)
			img.set_pixel(x, y, Color(c, c, c * 1.02))
			h[i] = b * 0.8 + n[i] * 0.15 + fine[i] * 0.05
	return [img, h, 6.0]


## Running-bond bricks: 8 rows, 4 bricks a row, every other row shifted half a brick.
func _bricks() -> Array:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var h := PackedFloat32Array()
	h.resize(SIZE * SIZE)
	var n := _noise(21, 0.03)
	var fine := _noise(22, 0.15, 2)
	var bh := SIZE / 8.0
	var bw := SIZE / 4.0
	for y in SIZE:
		var row := int(y / bh)
		var shift := bw * 0.5 if row % 2 == 1 else 0.0
		for x in SIZE:
			var xs := fposmod(x + shift, SIZE)
			var col := int(xs / bw)
			var b := _bevel(fmod(xs, bw), fmod(y, bh), bw, bh, 2.5, 5.0)
			var shade := 0.8 + _hash(col, row, 2) * 0.2
			var i := y * SIZE + x
			var v := shade * (0.86 + n[i] * 0.16) + (fine[i] - 0.5) * 0.08
			var c := lerpf(0.5, v, b)
			img.set_pixel(x, y, Color(c, c * 0.98, c * 0.97))
			h[i] = b * 0.75 + n[i] * 0.15 + fine[i] * 0.1
	return [img, h, 5.0]


## Wooden boards running along V, with grain and staggered butt joints.
func _planks() -> Array:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var h := PackedFloat32Array()
	h.resize(SIZE * SIZE)
	var grain := FastNoiseLite.new()
	grain.seed = 31
	grain.frequency = 0.004
	grain.fractal_octaves = 3
	var gimg := grain.get_seamless_image(SIZE, SIZE, false, false, 0.1, true)
	var fine := _noise(32, 0.2, 2)
	var pw := SIZE / 5.0
	for y in SIZE:
		for x in SIZE:
			var col := int(x / pw)
			var joint := _hash(col, 7, 3) * SIZE
			var seg := 0 if fposmod(y - joint, SIZE) < SIZE * 0.5 else 1
			var local_y := fposmod(y - joint, SIZE * 0.5)
			var b := _bevel(fmod(x, pw), local_y, pw, SIZE * 0.5, 1.5, 3.0)
			var i := y * SIZE + x
			# stretched grain: sample the noise squashed along the board
			var g := gimg.get_pixel(int(fposmod(x * 4.0 + col * 37, SIZE)), y).r
			var rings := 0.5 + 0.5 * sin(g * 40.0)
			var shade := 0.78 + _hash(col, seg, 4) * 0.2
			var v := shade * (0.85 + rings * 0.15) + (fine[i] - 0.5) * 0.05
			var c := lerpf(0.35, v, b)
			img.set_pixel(x, y, Color(c, c * 0.96, c * 0.93))
			h[i] = b * 0.7 + rings * 0.2 + fine[i] * 0.1
	return [img, h, 4.0]


## Lawn: mottled greens with blade speckles. Coloured, so use it with a white albedo.
func _grass() -> Array:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var h := PackedFloat32Array()
	h.resize(SIZE * SIZE)
	var big := _noise(41, 0.008, 3)
	var mid := _noise(42, 0.04, 3)
	var blades := _noise(43, 0.45, 1, FastNoiseLite.TYPE_CELLULAR)
	var dark := Color(0.2, 0.42, 0.14)
	var light := Color(0.45, 0.68, 0.24)
	var dry := Color(0.6, 0.62, 0.3)
	for y in SIZE:
		for x in SIZE:
			var i := y * SIZE + x
			var t := clampf(mid[i] * 0.6 + blades[i] * 0.4, 0.0, 1.0)
			var c := dark.lerp(light, t)
			c = c.lerp(dry, clampf((big[i] - 0.62) * 2.5, 0.0, 0.5))
			img.set_pixel(x, y, c)
			h[i] = blades[i] * 0.7 + mid[i] * 0.3
	return [img, h, 3.0]


## Packed earth with pebbles. Coloured.
func _dirt() -> Array:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var h := PackedFloat32Array()
	h.resize(SIZE * SIZE)
	var n := _noise(51, 0.02, 4)
	var peb := _noise(52, 0.08, 1, FastNoiseLite.TYPE_CELLULAR)
	var a := Color(0.36, 0.27, 0.2)
	var b := Color(0.55, 0.43, 0.32)
	for y in SIZE:
		for x in SIZE:
			var i := y * SIZE + x
			var stone := clampf((0.25 - peb[i]) * 6.0, 0.0, 1.0)
			var c := a.lerp(b, n[i]).lerp(Color(0.62, 0.6, 0.56), stone * 0.7)
			img.set_pixel(x, y, c)
			h[i] = n[i] * 0.5 + stone * 0.5
	return [img, h, 4.0]


## Tree bark: deep vertical furrows. Gray, tint it brown.
func _bark() -> Array:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var h := PackedFloat32Array()
	h.resize(SIZE * SIZE)
	var n := FastNoiseLite.new()
	n.seed = 61
	n.frequency = 0.01
	n.fractal_octaves = 4
	var nimg := n.get_seamless_image(SIZE, SIZE, false, false, 0.1, true)
	for y in SIZE:
		for x in SIZE:
			var i := y * SIZE + x
			var v := nimg.get_pixel(int(fposmod(x * 3.0, SIZE)), y).r
			var furrow := absf(sin(v * 18.0))
			var c := 0.55 + furrow * 0.4
			img.set_pixel(x, y, Color(c, c, c))
			h[i] = furrow
	return [img, h, 5.0]


## Rough natural stone (pit floor, boulders). Gray.
func _rock() -> Array:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var h := PackedFloat32Array()
	h.resize(SIZE * SIZE)
	var n := _noise(71, 0.015, 5)
	var cr := _noise(72, 0.05, 1, FastNoiseLite.TYPE_CELLULAR)
	for y in SIZE:
		for x in SIZE:
			var i := y * SIZE + x
			var crack := clampf((0.12 - cr[i]) * 8.0, 0.0, 1.0)
			var c := (0.72 + n[i] * 0.28) * (1.0 - crack * 0.35)
			img.set_pixel(x, y, Color(c, c, c))
			h[i] = n[i] * 0.8 - crack * 0.3
	return [img, h, 4.0]
