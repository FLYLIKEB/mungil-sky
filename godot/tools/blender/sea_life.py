# sea-look: real sea life of Korea's southern coast for the underwater view (no original function).
# Blender --background --python tools/blender/sea_life.py -- <out dir>
#   -> <out>/sea_life.glb (one mesh per object, named) and tools/blender/blend/sea_life.blend
# Metres, Blender Z up (glTF turns it to +Y up). Vertex colour rgb = linear albedo,
# alpha = how much the part bends (plants: 0 at the root, 1 at the tips; fish:
# 0 at the head, 1 at the tail). The game lights them (render/sea/sea_life.gdshader).
# Fish face +X. Plants stand on z = 0.
#   seagrass  잘피 (Zostera marina) clump         kelp     감태 (Ecklonia cava)
#   softcoral 연산호 (Dendronephthya, Jeju)        seafan   해송류 부채꼴 산호 (gorgonian)
#   rock_a / rock_b  바위 (algae on top, barnacles) urchin   보라성게
#   starfish  별불가사리                           turban   소라 (Turbo sazae)   scallop 가리비
#   fish_jack 전갱이 (school)   fish_perch 돌돔 (seven bands)   fish_damsel 자리돔
import bpy, bmesh, math, sys, os, random
from mathutils import Vector, Matrix, noise

out = sys.argv[sys.argv.index("--") + 1]
os.makedirs(out, exist_ok=True)
BLEND = os.path.join(os.path.dirname(os.path.abspath(__file__)), "blend")
os.makedirs(BLEND, exist_ok=True)
open(os.path.join(BLEND, ".gdignore"), "w").close()
TAU = math.tau
random.seed(1407)


def lin(h):
	h = h.lstrip("#")
	c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
	return Vector([x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c])


class Part:
	"""Triangles with a colour and bend weight per corner, turned into one object."""

	def __init__(self, name):
		self.name = name
		self.bm = bmesh.new()
		self.col = self.bm.loops.layers.float_color.new("Col")

	def face(self, pts, cols, flex):
		vs = [self.bm.verts.new(p) for p in pts]
		try:
			f = self.bm.faces.new(vs)
		except ValueError:
			return
		for l, c, k in zip(f.loops, cols, flex):
			l[self.col] = (c.x, c.y, c.z, k)

	def quad(self, a, b, c, d, ca, cb, cc, cd, fa, fb, fc, fd):
		self.face([a, b, c], [ca, cb, cc], [fa, fb, fc])
		self.face([a, c, d], [ca, cc, cd], [fa, fc, fd])

	def tube(self, path, radius, color, flex, sides=6, cap=True):
		"""path: points; radius, color, flex: callables of u in 0..1."""
		rings = []
		n = len(path)
		for i, p in enumerate(path):
			u = i / (n - 1)
			t = (path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized()
			a = t.orthogonal().normalized()
			b = t.cross(a)
			r = radius(u)
			rings.append([p + (a * math.cos(TAU * k / sides) + b * math.sin(TAU * k / sides)) * r for k in range(sides)])
		for i in range(n - 1):
			u0, u1 = i / (n - 1), (i + 1) / (n - 1)
			for k in range(sides):
				k1 = (k + 1) % sides
				self.quad(rings[i][k], rings[i][k1], rings[i + 1][k1], rings[i + 1][k], color(u0), color(u0), color(u1), color(u1), flex(u0), flex(u0), flex(u1), flex(u1))
		if cap:
			c = color(1.0)
			for k in range(sides):
				self.face([rings[-1][k], rings[-1][(k + 1) % sides], path[-1]], [c, c, c], [flex(1.0)] * 3)

	def blob(self, center, r, color, flex, sub=1, squash=(1, 1, 1), jitter=0.0, seed=0, tint=None):
		tmp = bmesh.new()
		bmesh.ops.create_icosphere(tmp, subdivisions=sub, radius=1.0)
		for f in tmp.faces:
			pts = []
			for v in f.verts:
				d = v.co.normalized()
				j = 1.0 + jitter * noise.noise(d * 2.3 + Vector((seed, seed * 0.7, 0)))
				pts.append(center + Vector((d.x * squash[0], d.y * squash[1], d.z * squash[2])) * r * j)
			cs = [tint(p - center) if tint else color for p in pts]
			self.face(pts, cs, [flex(p) for p in pts] if callable(flex) else [flex] * 3)
		tmp.free()

	def done(self):
		me = bpy.data.meshes.new(self.name)
		bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=1e-5)
		self.bm.normal_update()
		self.bm.to_mesh(me)
		self.bm.free()
		me.color_attributes.active_color_name = "Col"
		me.color_attributes.render_color_index = 0
		for p in me.polygons:
			p.use_smooth = True
		o = bpy.data.objects.new(self.name, me)
		bpy.context.scene.collection.objects.link(o)
		m = bpy.data.materials.get("sea_life") or bpy.data.materials.new("sea_life")
		me.materials.append(m)
		return o


def ribbon(part, root, height, width, lean, twist, c0, c1, segs=7, phase=0.0, ruffle=0.0):
	"""A flat blade from root up: lean = (dx, dy) at the tip, width tapers, both faces drawn."""
	prev = None
	for i in range(segs + 1):
		u = i / segs
		bend = u * u
		centre = root + Vector((lean[0] * bend, lean[1] * bend, height * u))
		ang = twist * u + phase
		side = Vector((math.cos(ang), math.sin(ang), 0))
		w = width * (0.35 + 0.65 * math.sin(math.pi * min(1.0, u * 1.15 + 0.08))) * (1 - 0.9 * u ** 4)
		w *= 1.0 + ruffle * math.sin(u * 23 + phase * 3)
		l, r = centre - side * w, centre + side * w
		c = c0.lerp(c1, u ** 1.3)
		if prev:
			pl, pr, pc, pu = prev
			part.quad(pl, pr, r, l, pc, pc, c, c, pu ** 1.5, pu ** 1.5, u ** 1.5, u ** 1.5)
		prev = (l, r, c, u)


def seagrass():
	p = Part("seagrass")
	for i in range(16):
		a = random.uniform(0, TAU)
		r = random.uniform(0.0, 0.12)
		root = Vector((math.cos(a) * r, math.sin(a) * r, 0))
		h = random.uniform(0.55, 1.05)
		lean = (math.cos(a) * h * 0.35 + random.uniform(-0.1, 0.1), math.sin(a) * h * 0.35 + random.uniform(-0.1, 0.1))
		ribbon(p, root, h, 0.02, lean, random.uniform(-0.6, 0.6), lin("3f6b2c"), lin(random.choice(["8fae4a", "7fa446", "a3b85a"])), segs=7, phase=a)
	return p.done()


def kelp():
	p = Part("kelp")
	brown, olive, tip = lin("5a4a22"), lin("7d6a2c"), lin("a68f3e")
	stipe = [Vector((0.02 * math.sin(i), 0.0, 0.08 * i)) for i in range(8)]
	p.tube(stipe, lambda u: 0.028 * (1 - 0.4 * u), lambda u: brown, lambda u: 0.25 * u, sides=5, cap=False)
	top = stipe[-1]
	for k in range(7):
		a = TAU * k / 7 + random.uniform(-0.2, 0.2)
		h = random.uniform(0.7, 1.15)
		lean = (math.cos(a) * h * 0.55, math.sin(a) * h * 0.55)
		ribbon(p, top - Vector((0, 0, 0.04)), h, 0.075, lean, 0.3, olive, tip, segs=7, phase=a + math.pi / 2, ruffle=0.18)
	for f in p.bm.faces:  # blades start at the stipe top: keep the stipe stiff, blades bend
		for l in f.loops:
			c = l[p.col]
			l[p.col] = (c[0], c[1], c[2], min(1.0, 0.25 + c[3]) if c[3] > 0.0 or l.vert.co.z > 0.5 else c[3])
	return p.done()


def softcoral():
	"""Dendronephthya: a pale translucent trunk that forks, polyp clusters on every tip (white: tinted per instance)."""
	p = Part("softcoral")
	trunk = lin("e8e0d6")
	polyp = lin("ffffff")

	def branch(base, d, length, r, depth):
		pts = [base + d * length * u + Vector((0, 0, 0.05 * math.sin(u * 3))) for u in [i / 4 for i in range(5)]]
		z0 = base.z
		p.tube(pts, lambda u: r * (1 - 0.45 * u), lambda u: trunk, lambda u: min(1, (z0 + 0.5 * u * length) / 0.55) ** 2 * 0.6, sides=5, cap=False)
		end = pts[-1]
		if depth == 0:
			for k in range(3):
				o = Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-0.2, 1))).normalized() * 0.045
				p.blob(end + o, 0.048, polyp, lambda q: min(1, q.z / 0.55) ** 2 * 0.7, sub=1, jitter=0.18, seed=k)
			return
		for k in range(3 if depth > 1 else 2):
			a = random.uniform(0, TAU)
			nd = (d + Vector((math.cos(a), math.sin(a), 0)) * 0.75).normalized()
			branch(end, nd, length * 0.66, r * 0.62, depth - 1)

	branch(Vector((0, 0, 0)), Vector((0, 0, 1)), 0.2, 0.05, 3)
	return p.done()


def seafan():
	"""A flat red-brown gorgonian fan in the XZ plane."""
	p = Part("seafan")
	base, tip = lin("7a2e22"), lin("c4553a")

	def branch(a, ang, length, r, depth):
		b = a + Vector((math.sin(ang), 0, math.cos(ang))) * length
		p.tube([a, (a + b) / 2 + Vector((0, 0.01, 0)), b], lambda u: r, lambda u: base.lerp(tip, min(1, b.z / 0.7)), lambda u: min(1, (a.z + (b.z - a.z) * u) / 0.75) ** 2 * 0.35, sides=4, cap=False)
		if depth:
			for s in (-1, 1):
				branch(b, ang + s * random.uniform(0.25, 0.5), length * 0.78, r * 0.78, depth - 1)

	branch(Vector((0, 0, 0)), 0.0, 0.2, 0.02, 4)
	return p.done()


def rock(name, seed, squash):
	p = Part(name)
	stone, dark, algae, barnacle = lin("7d766a"), lin("4f4a44"), lin("5f6a3c"), lin("cfc6b0")

	def tint(d):
		n = d.normalized()
		c = dark.lerp(stone, 0.5 + 0.5 * n.z)
		if n.z > 0.62 + 0.15 * noise.noise(d * 4 + Vector((seed, 0, 0))):
			c = algae.lerp(lin("7a7a46"), 0.5 + 0.5 * noise.noise(d * 9))
		elif noise.noise(d * 17 + Vector((0, seed, 0))) > 0.42:
			c = barnacle
		return c

	p.blob(Vector((0, 0, 0)), 0.5, stone, 0.0, sub=3, squash=squash, jitter=0.32, seed=seed, tint=tint)
	return p.done()


def urchin():
	p = Part("urchin")
	body, spine = lin("2a1a2e"), lin("4a2c52")
	p.blob(Vector((0, 0, 0.05)), 0.06, body, 0.0, sub=2, squash=(1, 1, 0.75))
	for k in range(60):
		z = 1 - (k + 0.5) / 60 * 1.4
		if z < -0.2:
			continue
		r = math.sqrt(max(0, 1 - z * z))
		a = k * 2.399963
		d = Vector((math.cos(a) * r, math.sin(a) * r, z)).normalized()
		c = Vector((0, 0, 0.05)) + Vector((d.x, d.y, d.z * 0.75)) * 0.055
		tipp = c + d * 0.09
		o = d.orthogonal().normalized() * 0.007
		o2 = d.cross(o)
		p.face([c + o, c - o, tipp], [spine, spine, spine * 1.6], [0, 0, 0])
		p.face([c + o2, c - o2, tipp], [spine, spine, spine * 1.6], [0, 0, 0])
	return p.done()


def starfish():
	p = Part("starfish")
	body, tip, dot = lin("c8642e"), lin("e08a45"), lin("f2c27a")
	centre = Vector((0, 0, 0.025))
	for k in range(5):
		a0, a1 = TAU * k / 5, TAU * (k + 0.5) / 5
		for s in (-1, 1):
			a = a0
			b = a0 + s * TAU / 10
			arm = Vector((math.cos(a), math.sin(a), 0)) * 0.13 + Vector((0, 0, 0.004))
			root = Vector((math.cos(b), math.sin(b), 0)) * 0.035 + Vector((0, 0, 0.012))
			cs = [body, tip, body]
			tri = [centre, arm, root] if s > 0 else [centre, root, arm]
			p.face(tri, cs if s > 0 else [body, body, tip], [0, 0, 0])
			base = [arm, root, Vector((root.x, root.y, 0))] if s > 0 else [root, arm, Vector((root.x, root.y, 0))]
			p.face(base, [tip, body, body * 0.6], [0, 0, 0])
		for j in range(3):
			q = Vector((math.cos(a0), math.sin(a0), 0)) * (0.04 + 0.03 * j) + Vector((0, 0, 0.022 - 0.005 * j))
			p.blob(q, 0.006, dot, 0.0, sub=0)
	return p.done()


def turban():
	"""소라: a spiral cone, spines on the shoulders, pale mouth."""
	p = Part("turban")
	shell, band, mouth = lin("6f5a3e"), lin("9a8458"), lin("e6d7b0")
	pts = []
	for i in range(30):
		u = i / 29
		a = u * TAU * 2.6
		r = 0.07 * (1 - u) + 0.006
		pts.append(Vector((math.cos(a) * r * 0.45, math.sin(a) * r * 0.45, 0.02 + u * 0.11)))
	p.tube(pts, lambda u: 0.055 * (1 - u) + 0.006, lambda u: shell if int(u * 12) % 2 else band, lambda u: 0.0, sides=7)
	p.blob(pts[0] + Vector((0.04, 0, -0.005)), 0.03, mouth, 0.0, sub=1, squash=(1, 0.8, 0.6))
	for i in range(2, 14, 2):
		c = pts[i]
		d = Vector((c.x, c.y, 0)).normalized() if c.length > 1e-3 else Vector((1, 0, 0))
		o = Vector((0, 0, 0.008))
		p.face([c + d * 0.04 - o, c + d * 0.04 + o, c + d * 0.075], [band, band, shell], [0, 0, 0])
	return p.done()


def scallop():
	p = Part("scallop")
	a, b = lin("c86a4a"), lin("e8b07a")
	hinge = Vector((0, -0.05, 0.01))
	n = 14
	for i in range(n):
		t0, t1 = -1.15 + 2.3 * i / n, -1.15 + 2.3 * (i + 1) / n
		e0 = Vector((math.sin(t0) * 0.07, math.cos(t0) * 0.07 - 0.02, 0.012 + 0.008 * (i % 2)))
		e1 = Vector((math.sin(t1) * 0.07, math.cos(t1) * 0.07 - 0.02, 0.012 + 0.008 * ((i + 1) % 2)))
		mid = (hinge + (e0 + e1) / 2) / 2 + Vector((0, 0, 0.022))
		c = a if i % 2 else b
		p.face([hinge, e0, mid], [c, c, c], [0, 0, 0])
		p.face([mid, e0, e1], [c, c, c * 1.1], [0, 0, 0])
		p.face([hinge, mid, e1], [c, c, c], [0, 0, 0])
	p.face([hinge + Vector((-0.03, 0, 0)), hinge + Vector((0.03, 0, 0)), hinge + Vector((0, 0.02, 0.012))], [a, a, b], [0, 0, 0])
	return p.done()


def fish(name, length, prof, colour, fin_col, tail_fork=0.5, dorsal=0.5, stripes=None):
	"""Lofted body along +X (head), profile rings (x, half-height, half-width); colour(x01, up) per corner."""
	p = Part(name)
	sides = 10
	L = length

	def at(x01, h, w, k):
		a = TAU * k / sides
		return Vector((L * (x01 - 0.5), w * math.sin(a), h * math.cos(a)))

	rings = [(x, h * L, w * L) for x, h, w in prof]
	flex = lambda x01: max(0.0, 0.62 - x01) / 0.62
	for i in range(len(rings) - 1):
		x0, h0, w0 = rings[i]
		x1, h1, w1 = rings[i + 1]
		for k in range(sides):
			k1 = k + 1
			pts = [at(x0, h0, w0, k), at(x0, h0, w0, k1), at(x1, h1, w1, k1), at(x1, h1, w1, k)]
			cs = [colour(x0, math.cos(TAU * k / sides)), colour(x0, math.cos(TAU * k1 / sides)), colour(x1, math.cos(TAU * k1 / sides)), colour(x1, math.cos(TAU * k / sides))]
			fs = [flex(x0), flex(x0), flex(x1), flex(x1)]
			p.quad(pts[3], pts[2], pts[1], pts[0], cs[3], cs[2], cs[1], cs[0], fs[3], fs[2], fs[1], fs[0])
	# tail: forked, two sided
	t0 = Vector((L * (prof[0][0] - 0.5), 0, 0))
	tu = t0 + Vector((-0.2 * L, 0, 0.17 * L))
	td = t0 + Vector((-0.2 * L, 0, -0.17 * L))
	tm = t0 + Vector((-0.2 * L * (1 - tail_fork), 0, 0))
	for tri in ([t0, tu, tm], [t0, tm, td]):
		p.face(tri, [fin_col] * 3, [1.0, 1.0, 1.0])
		p.face(list(reversed(tri)), [fin_col * 0.8] * 3, [1.0, 1.0, 1.0])
	# dorsal and anal fins
	top = max(r[1] for r in rings)
	d0 = Vector((L * 0.08, 0, top * 0.95))
	d1 = Vector((-L * 0.2, 0, top * 0.9))
	dt = Vector((-L * 0.02, 0, top + dorsal * 0.12 * L))
	for tri in ([d0, dt, d1],):
		p.face(tri, [fin_col] * 3, [0.3, 0.45, 0.55])
		p.face(list(reversed(tri)), [fin_col * 0.8] * 3, [0.55, 0.45, 0.3])
	a0 = Vector((-L * 0.1, 0, -top * 0.85))
	a1 = Vector((-L * 0.26, 0, -top * 0.6))
	at_ = Vector((-L * 0.2, 0, -top - 0.05 * L))
	p.face([a0, a1, at_], [fin_col] * 3, [0.45, 0.6, 0.55])
	p.face([a1, a0, at_], [fin_col * 0.8] * 3, [0.6, 0.45, 0.55])
	# pectoral fins and eyes
	for s in (-1, 1):
		e = Vector((L * 0.33, s * rings[-3][2] * 0.92, rings[-3][1] * 0.25))
		f0 = Vector((L * 0.22, s * rings[-4][2], -rings[-4][1] * 0.2))
		p.face([f0, f0 + Vector((-0.12 * L, s * 0.06 * L, -0.03 * L)), f0 + Vector((-0.06 * L, s * 0.02 * L, 0.03 * L))][::s], [fin_col] * 3, [0.1, 0.3, 0.3])
		er = 0.05 * L
		for k in range(8):
			a, b = TAU * k / 8, TAU * (k + 1) / 8
			q = [e, e + Vector((math.cos(a) * er, 0, math.sin(a) * er)), e + Vector((math.cos(b) * er, 0, math.sin(b) * er))]
			p.face(q[::s], [lin("101418")] * 3, [0, 0, 0])
		hl = e + Vector((0.012 * L, s * 0.002, 0.014 * L))
		p.face([hl, hl + Vector((0.012 * L, 0, 0)), hl + Vector((0, 0, 0.012 * L))][::s], [Vector((1, 1, 1))] * 3, [0, 0, 0])
	return p.done()


def jack_col(x, up):
	back, belly, line = lin("3f7a86"), lin("dfe6e6"), lin("e0c65a")
	c = belly.lerp(back, max(0, min(1, (up + 0.15) * 1.4)))
	if abs(up) < 0.2 and x > 0.2:
		c = c.lerp(line, 0.5)  # lateral yellow line
	return c


def perch_col(x, up):
	base, band = lin("c9c6ba"), lin("2a2a2e")
	k = int((x - 0.05) * 8.0)
	c = band if k in (1, 3, 5, 7) and x < 0.95 else base
	return c.lerp(lin("e8e4d6"), 0.4) if up < -0.6 else c


def damsel_col(x, up):
	body, belly, spot = lin("4a4638"), lin("6e6a58"), lin("f0f0ea")
	c = belly.lerp(body, max(0, min(1, up + 0.6)))
	if 0.18 < x < 0.26 and up > 0.6:
		c = spot  # 자리돔의 등 흰 점
	return c


def hardcoral():
	"""빛단풍돌산호/거품돌산호 같은 둥근 돌산호 덩이: lumpy mound of small knobs (white: tinted per instance)."""
	p = Part("hardcoral")
	base = lin("f4efe4")
	p.blob(Vector((0, 0, 0.08)), 0.2, base, 0.0, sub=2, squash=(1.0, 0.9, 0.55), jitter=0.2, seed=2)
	for k in range(26):
		a = k * 2.399963
		z = 1 - (k + 0.5) / 26 * 1.2
		r = math.sqrt(max(0, 1 - z * z))
		d = Vector((math.cos(a) * r, math.sin(a) * r, max(z, 0.05)))
		c = Vector((0, 0, 0.08)) + Vector((d.x * 0.2, d.y * 0.18, d.z * 0.11))
		p.blob(c, 0.045, base, 0.0, sub=1, squash=(1, 1, 0.8), jitter=0.15, seed=k)
	return p.done()


def anemone():
	"""담홍말미잘: a short column and a ring of soft tentacles that wave (white tips: tinted per instance)."""
	p = Part("anemone")
	col, tent = lin("e9d8cc"), lin("ffffff")
	p.tube([Vector((0, 0, 0)), Vector((0, 0, 0.06)), Vector((0, 0, 0.1))], lambda u: 0.06 + 0.015 * u, lambda u: col, lambda u: 0.0, sides=8, cap=True)
	for k in range(22):
		a = TAU * k / 22 + random.uniform(-0.1, 0.1)
		ring = 0.045 if k % 2 else 0.065
		root = Vector((math.cos(a) * ring, math.sin(a) * ring, 0.1))
		out = Vector((math.cos(a), math.sin(a), 0))
		L = random.uniform(0.09, 0.14)
		pts = [root + out * L * u * 0.8 + Vector((0, 0, L * (0.9 * u - 0.35 * u * u))) for u in [i / 4 for i in range(5)]]
		p.tube(pts, lambda u: 0.009 * (1 - 0.6 * u), lambda u: col.lerp(tent, u), lambda u: u ** 1.2, sides=4, cap=True)
	return p.done()


def blue_col(x, up):
	"""파랑돔: bright blue body, yellow belly and tail."""
	body, yellow = lin("2f6fd6"), lin("f2c331")
	if x < 0.08 or up < -0.55:
		return yellow
	return body.lerp(lin("5fa0f0"), max(0.0, up) * 0.4)


def butterfly_col(x, up):
	"""나비고기 (Chaetodon auripes): golden yellow, a dark band through the eye, fine dark lines."""
	gold, band, line = lin("f0c238"), lin("2c2a26"), lin("c69420")
	if 0.74 < x < 0.84:
		return band
	if int(up * 9) % 2 == 0 and x < 0.7:
		return gold.lerp(line, 0.5)
	return gold


bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()
objs = [
	seagrass(), kelp(), softcoral(), seafan(),
	rock("rock_a", 3.0, (1.2, 0.9, 0.62)), rock("rock_b", 7.0, (0.85, 0.8, 0.95)),
	urchin(), starfish(), turban(), scallop(),
	fish("fish_jack", 0.26, [(0.0, 0.035, 0.018), (0.1, 0.06, 0.03), (0.3, 0.1, 0.05), (0.55, 0.12, 0.058), (0.75, 0.11, 0.054), (0.9, 0.075, 0.042), (1.0, 0.015, 0.01)], jack_col, lin("7fa2a6"), tail_fork=0.7, dorsal=0.4),
	fish("fish_perch", 0.3, [(0.0, 0.05, 0.02), (0.1, 0.1, 0.035), (0.3, 0.2, 0.06), (0.55, 0.24, 0.068), (0.75, 0.21, 0.062), (0.9, 0.13, 0.05), (1.0, 0.02, 0.012)], perch_col, lin("3a3a3e"), tail_fork=0.15, dorsal=0.8),
	hardcoral(), anemone(),
	fish("fish_blue", 0.09, [(0.0, 0.05, 0.02), (0.1, 0.11, 0.04), (0.3, 0.21, 0.07), (0.55, 0.24, 0.075), (0.75, 0.2, 0.07), (0.9, 0.12, 0.05), (1.0, 0.02, 0.012)], blue_col, lin("f2c331"), tail_fork=0.5, dorsal=0.6),
	fish("fish_butterfly", 0.15, [(0.0, 0.06, 0.02), (0.1, 0.16, 0.03), (0.3, 0.33, 0.045), (0.55, 0.38, 0.05), (0.75, 0.3, 0.045), (0.9, 0.15, 0.035), (1.0, 0.03, 0.01)], butterfly_col, lin("e8b22a"), tail_fork=0.05, dorsal=0.9),
	fish("fish_damsel", 0.11, [(0.0, 0.05, 0.02), (0.1, 0.11, 0.04), (0.3, 0.2, 0.07), (0.55, 0.23, 0.075), (0.75, 0.2, 0.07), (0.9, 0.12, 0.05), (1.0, 0.02, 0.012)], damsel_col, lin("3c3a30"), tail_fork=0.6, dorsal=0.7),
]
for i, o in enumerate(objs):  # lay them out in a row for the .blend preview
	o.location.x = i * 0.8 + (0.6 if i > 3 else 0.0)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(BLEND, "sea_life.blend"))
for o in objs:
	o.location = (0, 0, 0)
bpy.ops.export_scene.gltf(filepath=os.path.join(out, "sea_life.glb"), export_format="GLB", export_apply=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_materials="PLACEHOLDER", export_yup=True)
for o in objs:
	print("SEA LIFE", o.name, len(o.data.polygons), "faces")
