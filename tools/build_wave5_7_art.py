"""Cuts the supplied Golem, Shadow Wolf, Fire Wraith and poison-bar art into game files.

Run from the project root:  python tools/build_wave5_7_art.py
Nothing is redrawn: frames are cropped, the black background keyed out, scaled, and
anchored at the feet. Writes <name>_sheet.png + <name>_frames.tres next to the art.
"""
import math
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage as ndi


def key(img: Image.Image, thr: int) -> np.ndarray:
	"""RGBA with the dark background (connected to the image border) transparent."""
	a = np.array(img.convert("RGBA"))
	dark = a[..., :3].max(axis=2) < thr
	lab, _ = ndi.label(dark)
	edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
	a[..., 3] = np.where(np.isin(lab, list(edge)), 0, 255)
	return a


def crop(a: np.ndarray, sel: np.ndarray) -> Image.Image:
	out = a.copy()
	out[..., 3] = np.where(sel, out[..., 3], 0)
	im = Image.fromarray(out.astype(np.uint8))
	bb = im.getbbox()
	return im.crop(bb) if bb else im


def write_frames(path_png: str, path_tres: str, frames: list, scale: float, anims: dict) -> tuple:
	"""Lays frames in equal cells, feet at the bottom centre. anims: name -> (frame list, fps, loop)."""
	small = [f.resize((max(1, round(f.size[0] * scale)), max(1, round(f.size[1] * scale))), Image.LANCZOS) for f in frames]
	cw = max(s.size[0] for s in small) + 4
	ch = max(s.size[1] for s in small) + 4
	sheet = Image.new("RGBA", (cw * len(small), ch), (0, 0, 0, 0))
	for i, s in enumerate(small):
		sheet.paste(s, (i * cw + (cw - s.size[0]) // 2, ch - 2 - s.size[1]), s)
	sheet.save(path_png)
	res = "res://" + path_png
	lines = ['[gd_resource type="SpriteFrames" format=3]', "", f'[ext_resource type="Texture2D" path="{res}" id="1_sheet"]', ""]
	for i in range(len(small)):
		lines += [f'[sub_resource type="AtlasTexture" id="F{i}"]', 'atlas = ExtResource("1_sheet")', f"region = Rect2({i * cw}, 0, {cw}, {ch})", ""]
	entries = []
	for name, (idx, fps, loop) in anims.items():
		fr = ", ".join('{"duration": 1.0, "texture": SubResource("F%d")}' % i for i in idx)
		entries.append('{\n"frames": [%s],\n"loop": %s,\n"name": &"%s",\n"speed": %s\n}' % (fr, "true" if loop else "false", name, float(fps)))
	lines += ["[resource]", "animations = [" + ", ".join(entries) + "]", ""]
	open(path_tres, "w").write("\n".join(lines))
	return cw, ch


# ---------------- Golem: 4 x 3 grid, rubble -> standing -> idle -> charged ----------------
def put_out_core(im: Image.Image, red: bool) -> Image.Image:
	"""The same frame with every glowing pixel (core, veins, aura) turned to dull rock."""
	a = np.array(im).astype(int)
	r, g, b = a[..., 0], a[..., 1], a[..., 2]
	glow = ((r > g + 45) & (r > b + 30)) if red else ((b > r + 35) & (g > r + 15))
	white_hot = (a[..., :3].min(axis=2) > 175) # the core's white centre
	glow = ndi.binary_dilation(glow | white_hot, iterations=2) & (a[..., 3] > 0) & (glow | white_hot | (a[..., :3].max(axis=2) > 110) & ((b > r + 15) if not red else (r > g + 20)))
	grey = (a[..., :3].mean(axis=2) * 0.28 + 14).astype(int)
	for k, tint in enumerate((0, 0, 4)):
		a[..., k] = np.where(glow, grey + tint, a[..., k])
	return Image.fromarray(a.astype(np.uint8))


# The supplied walking panels, per golem: file, background threshold, rows to use.
# walking2 = grey wave 5 golem (one row of 8); walking1 = blue wave 6 golem (its first,
# front-walking row of 5; the second row turns sideways with a much bigger aura);
# walking3 = red wave 7 golem (both rows of 6).
WALKS = {
	"wave5": ("walking2.webp", 11, (0,)),
	"wave6": ("walking1 (1).webp", 24, (0,)),
	"wave7": ("walking3.webp", 24, (0, 1)),
}


def median_light(im: Image.Image) -> float:
	px = np.array(im).astype(float)
	return float(np.median(px[..., :3].mean(axis=2)[px[..., 3] > 200]))


def match_light(im: Image.Image, target: float) -> Image.Image:
	"""Gamma-lifts a frame until its typical pixel is as bright as `target`, so a dim
	walking panel doesn't turn the golem dark every time it takes a step."""
	px = np.array(im).astype(float)
	now = max(2.0, median_light(im))
	gamma = np.log(target / 255.0) / np.log(now / 255.0)
	px[..., :3] = 255.0 * (px[..., :3] / 255.0) ** min(1.0, gamma)
	return Image.fromarray(px.astype(np.uint8))


def walk_frames(name: str, idle_height: float, idle_light: float) -> list:
	"""The walk cycle in sheet order, scaled to the standing golem's height and padded so
	the chest core sits in the middle of every frame (so the body doesn't slide about)."""
	file, thr, rows = WALKS[name]
	src = Image.open(f"assets/golem_sprites/{file}")
	a = key(src, thr)
	m = a[..., 3] > 0
	lab, _ = ndi.label(ndi.binary_dilation(m, iterations=3))
	found = []
	for i, sl in enumerate(ndi.find_objects(lab)):
		sel = m & (lab == i + 1)
		if sel.sum() > 4000:
			found.append(((sl[0].start + sl[0].stop) // 2, sl[1].start, sel))
	middles = sorted({0 if f[0] < src.size[1] * 0.55 else 1 for f in found})
	picked = [f for f in found if (0 if len(middles) == 1 or f[0] < src.size[1] * 0.55 else 1) in rows]
	picked.sort(key=lambda f: (0 if len(middles) == 1 or f[0] < src.size[1] * 0.55 else 1, f[1]))
	crops = []
	for f in picked:
		# the golem's own deep shadows are nearly background black: close the cut-out
		# round them so no holes are punched in the legs
		# (only small ones: the real gaps between arms and body stay see-through)
		shut = ndi.binary_closing(np.pad(f[2], 8), iterations=3)
		holes, count = ndi.label(ndi.binary_fill_holes(shut) & ~shut)
		sizes = ndi.sum(holes > 0, holes, range(1, count + 1))
		body = (shut | np.isin(holes, [i + 1 for i, s in enumerate(sizes) if s < 200]))[8:-8, 8:-8]
		solid = a.copy()
		solid[..., 3] = np.where(body, 255, 0)
		crops.append(crop(solid, body))
	scale = idle_height / float(np.median([c.size[1] for c in crops]))
	out = []
	for c in crops:
		c = c.resize((round(c.size[0] * scale), round(c.size[1] * scale)), Image.LANCZOS)
		if median_light(c) < idle_light * 0.75:
			c = match_light(c, idle_light)
		px = np.array(c).astype(int)
		r, g, b, al = (px[..., k] for k in range(4))
		core = (al > 0) & (((r > g + 70) & (r > 150)) if name == "wave7" else ((b > r + 70) & (g > 150)))
		core[:, : c.size[0] // 4] = False  # not the glowing fists
		core[:, -c.size[0] // 4:] = False
		cx = int(np.median(np.where(core)[1])) if core.any() else c.size[0] // 2
		half = max(cx, c.size[0] - cx)
		pad = Image.new("RGBA", (half * 2, c.size[1]), (0, 0, 0, 0))
		pad.paste(c, (half - cx, 0))
		out.append(pad)
	print(name, "walk frames", len(out), "scale %.2f" % scale)
	return out


def golem(name: str) -> None:
	src = Image.open(f"assets/golem_sprites/{name}.webp")
	a = key(src, 26)
	h = src.size[1] / 3
	frames = []
	m = a[..., 3] > 0
	# the frames are not on an even grid: split each row into its 4 figures at the
	# 3 emptiest columns between them
	for r in range(3):
		y0, y1 = int(r * h), int((r + 1) * h)
		occupancy = m[y0:y1].sum(axis=0).astype(float)
		occupancy = np.convolve(occupancy, np.ones(9) / 9, mode="same")
		w = src.size[0]
		cuts = [0]
		for k in (1, 2, 3):
			lo, hi = int(w * (k / 4 - 0.09)), int(w * (k / 4 + 0.09))
			cuts.append(lo + int(np.argmin(occupancy[lo:hi])))
		cuts.append(w)
		for c in range(4):
			box = np.zeros(m.shape, bool)
			box[y0:y1, cuts[c]:cuts[c + 1]] = True
			frames.append(crop(a, box & m))
	# only frames in which the chest core is lit: idle/walk/hurt must never blink it off
	idle = [6, 7, 8, 9] if name == "wave5" else [4, 5, 6, 7]
	# (wave 5's last frame sits on a round teal disc, which reads as an attack circle)
	charged = [10] if name == "wave5" else [8, 9, 10, 11]
	# frames 12-15: the assembly frames with the core and its glowing veins put out
	frames += [put_out_core(frames[i], red=(name == "wave7")) for i in (0, 1, 2, 3)]
	# frames 16 onwards: the supplied walk cycle
	steps = walk_frames(name, float(np.median([frames[i].size[1] for i in idle])),
			float(np.median([median_light(frames[i]) for i in idle])))
	walk = list(range(len(frames), len(frames) + len(steps)))
	frames += steps
	anims = {
		"spawn": ([0, 1, 2, 3], 5, False), # rocks assemble: spawn and regeneration
		"idle": (idle, 5, True), "walk_side": (walk, 8, True), "walk_up": (walk, 8, True), "walk_down": (walk, 8, True),
		"charge": (charged, 8, True), # glowing earthquake wind-up
		"slam": ([idle[0]], 1, False), "hurt": ([idle[0]], 1, False),
		"crumble": ([15, 14, 13, 12], 5, False), # breaks back into rubble, core gone: first defeat and death
		"death": ([12], 1, False), "attack": ([idle[0]], 1, False),
	}
	cw, ch = write_frames(f"assets/golem_sprites/golem_{name}_sheet.png", f"assets/golem_sprites/golem_{name}_frames.tres", frames, 0.82, anims)
	print(name, "golem cell", cw, ch, "sprite y", 14 - ch / 2)


# ---------------- Shadow Wolf: 6 irregular rows ----------------
WOLF_ROWS = [(7, 211), (218, 380), (392, 535), (548, 733), (733, 893), (893, 1024)]


def key_checker(img: Image.Image) -> np.ndarray:
	"""RGBA from art flattened onto a light "transparency" checkerboard: the pale grey and
	white squares become transparent, including those showing between legs and tail."""
	a = np.array(img.convert("RGBA")).astype(int)
	rgb = a[..., :3]
	pale = (rgb.min(axis=2) > 188) & (rgb.max(axis=2) - rgb.min(axis=2) < 16)
	lab, n = ndi.label(pale)
	sizes = ndi.sum(pale, lab, range(1, n + 1))
	bg = np.isin(lab, [i + 1 for i, s in enumerate(sizes) if s > 60])
	# then creep a few pixels into greyer squares (the soft shadows under the paws)
	grey = (rgb.min(axis=2) > 112) & (rgb.max(axis=2) - rgb.min(axis=2) < 18)
	bg = ndi.binary_dilation(bg, iterations=7, mask=bg | grey)
	keep = ~bg
	lab, n = ndi.label(keep)
	sizes = ndi.sum(keep, lab, range(1, n + 1))
	keep = np.isin(lab, [i + 1 for i, s in enumerate(sizes) if s > 14])  # drop speckle
	a[..., 3] = np.where(keep, 255, 0)
	return a.astype(np.uint8)


def clarify(a: np.ndarray) -> np.ndarray:
	"""Lifts the mid tones of very dark art and sharpens it, so fur, face and claws
	separate from the dungeon floor. Black stays black; nothing is recoloured."""
	rgb = 255.0 * (a[..., :3] / 255.0) ** 0.8
	sharp = Image.fromarray(rgb.astype(np.uint8)).filter(ImageFilter.UnsharpMask(radius=2.0, percent=120, threshold=2))
	out = a.copy()
	out[..., :3] = np.array(sharp)
	return out


def wolf(name: str) -> None:
	if name == "wolf_black":
		# ref.webp is the same black wolf sheet on a light checkerboard: cut from that,
		# the dark body comes out whole (against black, parts of it were keyed away)
		a = clarify(key_checker(Image.open("assets/wolf_sprites/ref.webp")))
	else:
		a = key(Image.open(f"assets/wolf_sprites/{name}.webp"), 28)
	m = a[..., 3] > 0
	frames = []
	counts = []
	for y0, y1 in WOLF_ROWS:
		sub = np.zeros(m.shape, bool)
		sub[y0:y1] = m[y0:y1]
		lab, _ = ndi.label(ndi.binary_dilation(sub, iterations=4))
		objs = []
		for i, sl in enumerate(ndi.find_objects(lab)):
			sel = sub & (lab == i + 1)
			if sel.sum() > 1500:
				objs.append((sl[1].start, sel))
		objs.sort(key=lambda o: o[0])
		counts.append(len(objs))
		frames += [crop(a, sel) for _, sel in objs]
	start = np.cumsum([0] + counts)
	row = lambda r, *idx: [int(start[r] + i) for i in idx]
	anims = {
		"spawn": (row(0, 0, 1, 2, 3, 4, 5, 6), 9, False), # rises out of shadow smoke
		"idle": (row(1, 3, 4, 5), 4, True),
		"walk_side": (row(1, 3, 4, 5, 6, 7, 8), 9, True), "walk_up": (row(1, 3, 4, 5, 6, 7, 8), 9, True),
		"walk_down": (row(1, 3, 4, 5, 6, 7, 8), 9, True),
		"run": (row(2, 0, 1, 2, 3, 4, 5), 12, True),
		"crouch": (row(3, 0), 1, False),
		"leap": (row(3, 1, 2), 8, False),
		"bite": (row(3, 3, 4, 5, 6), 12, False), # bite with the poison breath
		"howl": (row(4, 3), 1, False), # no howl frame supplied: a snarling stance, head raised in code
		"revive": (row(4, 0, 1, 2, 3), 6, False), # re-forms out of the smoke
		"hurt": (row(4, 5), 1, False),
		"death": (row(5, 0, 1, 2, 3, 4, 5, 6), 9, False), # collapses into smoke
		"attack": (row(3, 3), 1, False),
	}
	cw, ch = write_frames(f"assets/wolf_sprites/{name}_sheet.png", f"assets/wolf_sprites/{name}_frames.tres", frames, 0.72, anims)
	print(name, "rows", counts, "cell", cw, ch, "sprite y", 12 - ch / 2)


# ---------------- Fire Wraith (the "wisp"): 8 x 8 grid; wave6.webp is red, wave7.webp green ----------------
def wraith(name: str) -> None:
	"""Kept at the sheet's own 256 px per frame (no downscale), with the black background
	removed softly so flame edges stay smooth, then lifted and sharpened so the armour
	and flame stand out at gameplay zoom. Nothing is redrawn."""
	src = Image.open(f"assets/wisp_sprites/{name}.webp").convert("RGB")
	rgb = np.array(src).astype(float)
	top = rgb.max(axis=2)
	solid = ndi.binary_opening(top > 46, iterations=1)
	body = ndi.binary_fill_holes(ndi.binary_closing(solid, iterations=2))
	# outside the figure only real light survives, fading in with its brightness
	glow = np.clip((top - 22) * 7.0, 0, 255)
	alpha = np.where(body, 255.0, glow)
	lifted = 255.0 * (rgb / 255.0) ** 0.86
	sharp = Image.fromarray(lifted.astype(np.uint8)).filter(ImageFilter.UnsharpMask(radius=1.4, percent=80, threshold=3))
	# The power-up row (row 3) also draws a tiny second wisp beside the body, left over
	# from the removed summoning: clear that corner and anything loose to the right.
	for c in range(7):
		cell = alpha[3 * 256:4 * 256, c * 256:(c + 1) * 256]
		cell[:128, 196:] = 0
		lab, n = ndi.label(cell > 30)
		if n:
			main = 1 + int(np.argmax(ndi.sum(cell > 30, lab, range(1, n + 1))))
			for i, sl in enumerate(ndi.find_objects(lab)):
				if i + 1 != main and sl[1].start > 180 and sl[0].start < 160:
					cell[lab == i + 1] = 0
	im = Image.fromarray(np.dstack([np.array(sharp), alpha]).astype(np.uint8))
	im.save(f"assets/wisp_sprites/wraith_{name}_sheet.png")
	# the flying fireball on its own (row 4, last cell) for the projectile
	im.crop((7 * 256, 4 * 256, 8 * 256, 5 * 256)).save(f"assets/wisp_sprites/wraith_{name}_bolt.png")
	res = f"res://assets/wisp_sprites/wraith_{name}_sheet.png"
	lines = ['[gd_resource type="SpriteFrames" format=3]', "", f'[ext_resource type="Texture2D" path="{res}" id="1_sheet"]', ""]
	for r in range(8):
		for c in range(8):
			lines += [f'[sub_resource type="AtlasTexture" id="F{r}_{c}"]', 'atlas = ExtResource("1_sheet")', f"region = Rect2({c * 256}, {r * 256}, 256, 256)", ""]
	cells = lambda r, n: [(r, c) for c in range(n)]
	anims = {
		"spawn": (cells(0, 8), 10, False), "idle": (cells(1, 8), 8, True),
		"walk_side": (cells(2, 8), 10, True), "walk_up": (cells(2, 8), 10, True), "walk_down": (cells(2, 8), 10, True),
		"powerup": (cells(3, 7), 7, False), "cast": (cells(4, 7), 12, False),
		"burst": (cells(5, 7), 9, False), "hurt": (cells(6, 4), 12, False), "death": (cells(7, 7), 9, False),
		"attack": (cells(4, 7), 12, False),
	}
	entries = []
	for nm, (idx, fps, loop) in anims.items():
		fr = ", ".join('{"duration": 1.0, "texture": SubResource("F%d_%d")}' % rc for rc in idx)
		entries.append('{"frames": [%s], "loop": %s, "name": &"%s", "speed": %s}' % (fr, "true" if loop else "false", nm, float(fps)))
	lines += ["[resource]", "animations = [" + ", ".join(entries) + "]", ""]
	open(f"assets/wisp_sprites/wraith_{name}_frames.tres", "w").write(chr(10).join(lines))
	print(name, "wraith sheet done")


# ---------------- Poison bar ----------------
def quake_cracks() -> None:
	"""Ground-crack branches cut from the supplied earthquake map. That map is the arena
	with cracks added, so its difference from the arena isolates exactly the artwork
	(fissures, embers, broken slabs) with no background of its own. Each of the four
	crack systems is saved as one branch running left to right from the point of impact,
	for the game to lay out irregularly round a slam."""
	cracked = Image.open("assets/golem_sprites/earthquake.webp").convert("RGB")
	plain = Image.open("assets/arena_map.png").convert("RGB").resize(cracked.size, Image.LANCZOS)
	c = np.array(cracked).astype(int)
	# the two images are a pixel or two out of register, which would leave ghost lines
	# along every floor joint: a pixel counts as changed only if no nearby shift of the
	# plain floor explains it
	base = np.array(plain).astype(int)
	raw = np.min([np.abs(c - np.roll(base, (dy, dx), axis=(0, 1))).sum(axis=2)
			for dy in range(-3, 4) for dx in range(-3, 4)], axis=0)
	d = ndi.gaussian_filter(raw.astype(float), 0.8)
	m = d > 40
	lab, n = ndi.label(ndi.binary_dilation(m, iterations=7))
	sizes = ndi.sum(m, lab, range(1, n + 1))
	h, w = m.shape
	found = []
	for i in np.argsort(sizes)[::-1]:
		ys, xs = np.where(lab == i + 1)
		if ys.min() > h * 0.015 and ys.max() < h * 0.985 and xs.min() > w * 0.015 and xs.max() < w * 0.985 and sizes[i] > 1200:
			found.append(i + 1)
		if len(found) == 4:
			break
	for k, i in enumerate(found):
		sel = m & (lab == i)
		alpha = np.clip((d - 26) * 7, 0, 255) * ndi.binary_dilation(sel, iterations=2)
		piece = Image.fromarray(np.dstack([c, alpha]).astype(np.uint8))
		ys, xs = np.where(sel)
		# the branch starts at its tip nearest the arena centre and runs to the farthest point
		start = np.hypot(xs - w / 2, ys - h / 2).argmin()
		px, py = int(xs[start]), int(ys[start])
		end = np.hypot(xs - px, ys - py).argmax()
		angle = math.degrees(math.atan2(ys[end] - py, xs[end] - px))
		big = Image.new("RGBA", (2 * w, 2 * h), (0, 0, 0, 0))
		big.paste(piece, (w - px, h - py))
		big = big.rotate(angle, resample=Image.BICUBIC, center=(w, h))
		box = big.getbbox()
		half = max(h - box[1], box[3] - h)
		branch = big.crop((w - 6, h - half, box[2], h + half))
		branch.save(f"assets/golem_sprites/quake_branch_{k}.png")
		print("quake branch", k, branch.size)


def poison_bar() -> None:
	src = Image.open("assets/wolf_sprites/poison.png").convert("RGBA")
	a = np.array(src).astype(int)
	bb = Image.fromarray(a.astype(np.uint8)).getbbox()
	a = a[bb[1]:bb[3], bb[0]:bb[2]]
	r, g, b = a[..., 0], a[..., 1], a[..., 2]
	h, w = a.shape[:2]
	green = (g > 150) & (r < 170) & (g > b + 60) & (a[..., 3] > 200)
	# the fill is the longest green run along the bar's middle row, right of the badge
	mid = int(h * 0.47)
	best, run_start, f0, f1 = 0, None, 0, 0
	line = green[mid] | (green[mid - 6]) | (green[mid + 6])
	for x in range(int(w * 0.15), w):
		if line[x] and run_start is None:
			run_start = x
		if (not line[x] or x == w - 1) and run_start is not None:
			if x - run_start > best:
				best, f0, f1 = x - run_start, run_start, x - 1
			run_start = None
	rows = np.where(green[:, (f0 + f1) // 2])[0]
	r0, r1 = rows.min(), rows.max()
	# the dark trough right of the fill: sample its colours for the empty bar
	empty_x = min(w - 1, f1 + 30)
	under = a.copy()
	fill = np.zeros_like(a)
	trough_end = f1
	col = a[:, empty_x]
	for x in range(f0, w):
		if a[(r0 + r1) // 2, x, :3].max() < 60:
			trough_end = x
	for x in range(f0, trough_end + 1):
		under[r0:r1 + 1, x, :3] = col[r0:r1 + 1, :3] if x > f1 else a[r0:r1 + 1, empty_x, :3]
		under[r0:r1 + 1, x, 3] = 255
		src_x = min(x, f1 - 4)
		fill[r0:r1 + 1, x] = a[r0:r1 + 1, src_x]
	out_w = 150
	size = (out_w, max(4, round(h * out_w / w)))
	Image.fromarray(under.astype(np.uint8)).resize(size, Image.LANCZOS).save("assets/wolf_sprites/poison_under.png")
	Image.fromarray(fill.astype(np.uint8)).resize(size, Image.LANCZOS).save("assets/wolf_sprites/poison_fill.png")
	print("poison bar", size, "fill", f0, trough_end, r0, r1)


# ---------------- Wisp-Golem hybrid sub-boss ----------------
# Frame boundaries on the supplied sheet (it is 1536x1024; the big portrait at the top
# left is not a frame). Each row: (top, bottom, x boundaries).
HYBRID_ROWS = {
	"idle": (108, 292, [390, 535, 685, 835, 987, 1137, 1285, 1428]),
	"walk": (326, 500, [390, 535, 685, 835, 987, 1137, 1285, 1428]),
	"attack": (527, 698, [0, 161, 320, 476, 637, 796, 947, 1110, 1280]),
	"comet": (527, 698, [1280, 1536]),
	"hurt": (723, 870, [198, 346, 489, 634, 776, 920, 1062, 1210]),
	"death": (877, 1006, [198, 346, 489, 630, 766, 896, 1030, 1165, 1286]),
}


def hybrid() -> None:
	src = Image.open("assets/sub_boss/sub_boss.webp").convert("RGBA")
	rows = {}
	for name, (y0, y1, xs) in HYBRID_ROWS.items():
		cells = [src.crop((xs[i], y0, xs[i + 1], y1)) for i in range(len(xs) - 1)]
		if name == "comet":
			comet = cells[0].crop(cells[0].getbbox())
			comet.save("assets/sub_boss/hybrid_comet.png")
			continue
		rows[name] = cells
	frames = []
	index = {}
	for name, cells in rows.items():
		index[name] = list(range(len(frames), len(frames) + len(cells)))
		for cell in cells:
			# keep each frame centred in its slot (the figure stays put while rocks orbit),
			# trimmed only top and bottom so the feet sit on the floor line
			box = cell.getbbox()
			frames.append(cell.crop((0, box[1], cell.size[0], box[3])))
	die = index["death"]
	anims = {
		"appear": (die[::-1], 4, False), # the death played backwards: rocks and fire gather
		"idle": (index["idle"], 7, True),
		"walk_side": (index["walk"], 8, True), "walk_up": (index["walk"], 8, True), "walk_down": (index["walk"], 8, True),
		"attack": (index["attack"], 10, False),
		"hurt": (index["hurt"], 14, False),
		"death": (die, 6, False),
	}
	cw, ch = write_frames("assets/sub_boss/hybrid_sheet.png", "assets/sub_boss/hybrid_frames.tres", frames, 1.0, anims)
	print("hybrid cell", cw, ch, {k: len(v) for k, v in index.items()})


def hybrid_bar() -> None:
	"""The supplied boss bar, split into the frame with an empty (charcoal) channel and
	the red fill on its own, so the fill can follow the real health."""
	a = np.array(Image.open("assets/sub_boss/hp_bar.png").convert("RGBA")).astype(int)
	r, g, b, al = (a[..., k] for k in range(4))
	red = (al > 200) & (r > 130) & (g < 45) & (b < 45)
	mid_row = int(np.median(np.where(red)[0]))
	run = np.where(red[mid_row])[0]
	# the fill is the one long unbroken red run (the lava accents at the ends are short)
	parts = np.split(run, np.where(np.diff(run) > 3)[0] + 1)
	fill = max(parts, key=len)
	x0, x1 = int(fill[0]), int(fill[-1])
	column = np.where(red[:, (x0 + x1) // 2])[0]
	y0, y1 = int(column.min()), int(column.max())
	channel = (slice(y0, y1 + 1), slice(x0, x1 + 1))
	only = np.zeros_like(a)
	only[channel] = a[channel]
	under = a.copy()
	under[channel][..., :3] = (34, 28, 30)
	under[y0:y0 + (y1 - y0) // 4, x0:x1 + 1, :3] = (46, 38, 40)
	box = Image.fromarray(a.astype(np.uint8)).getbbox()
	size = (240, round((box[3] - box[1]) * 240 / (box[2] - box[0])))
	for name, data in (("hp_under", under), ("hp_fill", only)):
		Image.fromarray(data.astype(np.uint8)).crop(box).resize(size, Image.LANCZOS).save(f"assets/sub_boss/{name}.png")
	print("hybrid bar", size, "channel", x0, x1, y0, y1)


if __name__ == "__main__":
	hybrid()
	hybrid_bar()
	for n in ("wave5", "wave6", "wave7"):
		golem(n)
	for n in ("wolf_black", "wolf_white"):
		wolf(n)
	for n in ("wave6", "wave7"):
		wraith(n)
	quake_cracks()
	poison_bar()
