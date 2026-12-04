# Genera los peces del juego en Blender: malla low-poly, textura pintada e icono por especie.
# Uso (desde la raíz del proyecto):
#   blender --background --factory-startup --python tools/blender/make_fish.py -- .
# Salida: art/fauna/fauna.glb (tortuga, manta, ballena, cazador nocturno), art/fish/fish.glb (un objeto "fNN" por índice de main.SPECIES), art/fish/tex/fNN.png,
# art/fish/icons/fNN.png y art/fish/preview.png (hoja de contacto para revisar).
#
# Convención (Blender): la cabeza mira a +Y, arriba es +Z, ancho en X. En Godot queda la cabeza en -Z.
# Color de vértice R = cuánto se dobla al nadar (0 cabeza rígida, 1 cola), G = aleteo de las pectorales.
# Textura 256x256: cuerpo proyectado de lado en v 0.25-1, aletas en v 0-0.2, parches de color sólido a la derecha.
# Alfa de la textura = 0.5 + 0.5 * máscara de brillo (sin alfa 0 para que el importador no toque el color).
import bpy, bmesh, math, os, sys, random
import numpy as np
from mathutils import Vector, Matrix

ROOT = os.path.abspath(sys.argv[sys.argv.index("--") + 1]) if "--" in sys.argv else os.getcwd()
OUT = os.path.join(ROOT, "art", "fish")
TEX = 256
BODY_V0 = 0.25  # la franja del cuerpo empieza aquí en v
FIN_V1 = 0.2
PATCH = {"white": (0, 0), "black": (1, 0), "glow": (0, 1), "accent": (1, 1), "back": (0, 2), "belly": (1, 2)}


def patch_uv(name):
	c, r = PATCH[name]
	return (0.78 + 0.055 + c * 0.11, 0.04 + r * 0.08)


def hexc(h):
	h = h.lstrip("#")
	return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])


def smooth(a, b, x):
	t = np.clip((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- malla

class Fish:
	def __init__(self, sp):
		self.sp = sp
		self.verts, self.flap, self.faces, self.uvs = [], [], [], []
		self.rings = []  # (t, top, bottom, hw) del cuerpo
		self.L = 1.0
		self.y0 = 0.7
		self.top = sp.get("top", False)  # tortuga y manta: textura proyectada desde arriba, vientre de color sólido
		self.eye_pos = None

	def v(self, p, flap=0.0):
		self.verts.append(Vector(p))
		self.flap.append(flap)
		return len(self.verts) - 1

	def face(self, idx, uv):
		self.faces.append(list(idx))
		self.uvs.append(list(uv))

	# Perfil interpolado del cuerpo en t (0 hocico, 1 pedúnculo).
	def prof(self, t):
		r = self.rings
		t = min(max(t, 0.0), 1.0)
		for a, b in zip(r, r[1:]):
			if a[0] <= t <= b[0]:
				k = (t - a[0]) / max(b[0] - a[0], 1e-6)
				return tuple(a[i] + (b[i] - a[i]) * k for i in (1, 2, 3))
		return r[-1][1:]

	def y(self, t):
		return self.y0 - t * self.L

	# Punto de la piel: t a lo largo, ang 0 = lomo, pi/2 = costado (+X), pi = vientre.
	def surf(self, t, ang, out=1.0):
		top, bot, hw = self.prof(t)
		c = math.cos(ang)
		return Vector((hw * math.sin(ang) * out, self.y(t), (top if c >= 0 else bot) * c * out))

	def body(self, rings, L, sides=8, y0=None):
		self.rings, self.L = rings, L
		if y0 is not None:
			self.y0 = y0
		self.zmax = max(r[3] if self.top else r[1] for r in rings)
		self.zmin = -self.zmax if self.top else -max(r[2] for r in rings)
		loops = []
		for t, top, bot, hw in rings:
			if top + bot + hw < 1e-5:
				loops.append([self.v((0, self.y(t), 0))] * sides)
				continue
			loops.append([self.v(self.surf(t, 2 * math.pi * k / sides)) for k in range(sides)])
		for i in range(len(loops) - 1):
			a, b = loops[i], loops[i + 1]
			for k in range(sides):
				k2 = (k + 1) % sides
				q = [a[k], a[k2], b[k2], b[k]]
				q = [x for n, x in enumerate(q) if x not in q[:n]]  # el hocico en punta deja triángulos
				if len(q) >= 3:
					below = self.top and sum(self.verts[x].z for x in q) / len(q) < -1e-4
					self.face(q, [patch_uv("belly") if below else self.body_uv(self.verts[x]) for x in q])
		# tapas planas si el primer o el último anillo no son un punto
		for loop, rev in ((loops[0], True), (loops[-1], False)):
			if len(set(loop)) > 1:
				q = list(reversed(loop)) if rev else loop
				self.face(q, [self.body_uv(self.verts[x]) for x in q])

	def body_uv(self, p):
		u = (self.y0 - p.y) / self.L
		v = ((p.x if self.top else p.z) - self.zmin) / (self.zmax - self.zmin)
		return (min(max(u, 0.0), 1.0), BODY_V0 + min(max(v, 0.0), 1.0) * (1.0 - BODY_V0))

	# Aleta plana: base (lista de puntos sobre el cuerpo) y borde (lista de puntos exteriores).
	# Se triangula en abanico desde el centro de la base. slot 0 = aletas, 1 = cola.
	def fin(self, base, edge, slot=0, flap_tip=0.0):
		pts = [(p, 0.0) for p in base] + [(p, 1.0) for p in edge]
		center = sum((Vector(p) for p in base), Vector()) / len(base)
		ids = [self.v(p, flap_tip * s) for p, s in pts]
		c = self.v(center)
		ylen = max(abs(Vector(p).y - center.y) for p, _ in pts) + 1e-4
		def uv(p, s):
			u = 0.5 + 0.5 * (center.y - Vector(p).y) / ylen
			return ((slot * 0.38) + 0.02 + 0.33 * min(max(u, 0.0), 1.0), 0.01 + 0.18 * s)
		ring = pts + [pts[0]]
		idr = ids + [ids[0]]
		cuv = (slot * 0.38 + 0.185, 0.01)
		for i in range(len(pts)):
			if idr[i] != idr[i + 1]:
				self.face([c, idr[i], idr[i + 1]], [cuv, uv(*ring[i]), uv(*ring[i + 1])])

	def mirror_fin(self, base, edge, slot=0, flap_tip=0.0):
		for sx in (1, -1):
			self.fin([(p[0] * sx, p[1], p[2]) for p in base], [(p[0] * sx, p[1], p[2]) for p in edge], slot, flap_tip)

	def blob(self, center, radius, patch, scale=(1, 1, 1), subdiv=1):
		bm = bmesh.new()
		bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
		m = {}
		for vert in bm.verts:
			p = vert.co
			m[vert.index] = self.v((center[0] + p.x * radius * scale[0], center[1] + p.y * radius * scale[1], center[2] + p.z * radius * scale[2]))
		uv = patch_uv(patch)
		for f in bm.faces:
			self.face([m[v.index] for v in f.verts], [uv] * len(f.verts))
		bm.free()

	def eyes(self, t, s, r, pupil=0.62, iris="white", look=0.0):
		top, bot, hw = self.prof(t)
		z = top * s if s >= 0 else bot * s
		zz = abs(z) / max(top if s >= 0 else bot, 1e-5)
		x = hw * math.sqrt(max(0.0, 1.0 - zz * zz)) * 0.86
		y = self.y(t)
		self.eye_pos = Vector((x + r * 0.5, y, z))
		for sx in (1, -1):
			self.blob((sx * x, y, z), r, iris, (0.75, 1, 1), 2)
			self.blob((sx * (x + r * 0.5), y + r * (0.12 + look), z), r * pupil, "black", (0.5, 1, 1), 2)

	# Cono de 3 caras (dientes, espinas, púas).
	def cone(self, base, direction, radius, patch, tip_patch=None):
		d = Vector(direction)
		n = d.normalized()
		a = n.orthogonal().normalized()
		b = n.cross(a)
		base = Vector(base)
		ring = [self.v(base + (a * math.cos(k * 2.094) + b * math.sin(k * 2.094)) * radius) for k in range(3)]
		tip = self.v(base + d)
		uv, tuv = patch_uv(patch), patch_uv(tip_patch or patch)
		for k in range(3):
			self.face([ring[k], ring[(k + 1) % 3], tip], [uv, uv, tuv])

	# Tubo por una polilínea (antenas, señuelo, brazos de calamar). uv: parche o "fin1" (franja de cola).
	def tube(self, pts, radii, sides=4, patch="back", end_patch=None):
		rings = []
		for i, p in enumerate(pts):
			p = Vector(p)
			d = (Vector(pts[min(i + 1, len(pts) - 1)]) - Vector(pts[max(i - 1, 0)])).normalized()
			a = d.orthogonal().normalized()
			b = d.cross(a)
			if radii[i] < 1e-5:
				rings.append([self.v(p)] * sides)
			else:
				rings.append([self.v(p + (a * math.cos(k * 2 * math.pi / sides) + b * math.sin(k * 2 * math.pi / sides)) * radii[i]) for k in range(sides)])
		for i in range(len(rings) - 1):
			for k in range(sides):
				k2 = (k + 1) % sides
				q = [rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]]
				q = [x for n, x in enumerate(q) if x not in q[:n]]
				if len(q) < 3:
					continue
				if patch == "fin1":
					s = i / (len(rings) - 1)
					s2 = (i + 1) / (len(rings) - 1)
					uv = [(0.4 + 0.3 * (k / sides), 0.01 + 0.18 * s), (0.4 + 0.3 * (k2 / sides), 0.01 + 0.18 * s), (0.4 + 0.3 * (k2 / sides), 0.01 + 0.18 * s2), (0.4 + 0.3 * (k / sides), 0.01 + 0.18 * s2)]
					self.face(q, [uv[[rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]].index(x)] for x in q])
				else:
					self.face(q, [patch_uv(end_patch if (end_patch and i == len(rings) - 2) else patch)] * len(q))
		return rings

	def build(self, name):
		warp, flap_fn = self.sp.get("warp"), self.sp.get("flap_fn")
		for i, p in enumerate(self.verts):
			if flap_fn:
				self.flap[i] = max(self.flap[i], flap_fn(p))
			if warp:
				self.verts[i] = warp(p)
		mesh = bpy.data.meshes.new(name)
		mesh.from_pydata([tuple(p) for p in self.verts], [], self.faces)
		uvl = mesh.uv_layers.new(name="UV")
		li = 0
		for poly, uvs in zip(mesh.polygons, self.uvs):
			for k in range(poly.loop_total):
				uvl.data[poly.loop_start + k].uv = uvs[k]
		# Centrar en Y (el radio de impacto del juego se mide desde el centro).
		ys = [p.y for p in self.verts]
		cy = (max(ys) + min(ys)) * 0.5
		mesh.transform(Matrix.Translation((0, -cy, 0)))
		head, tail = max(ys) - cy, min(ys) - cy
		rigid = self.sp.get("rigid", 0.25)
		col = mesh.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
		for i, vert in enumerate(mesh.vertices):
			k = (head - vert.co.y) / (head - tail)
			flex = max(0.0, (k - rigid) / (1.0 - rigid)) ** 1.3
			col.data[i].color = (flex, self.flap[i], 0.0, 1.0)
		mesh.color_attributes.active_color = col
		mesh.validate()
		obj = bpy.data.objects.new(name, mesh)
		bpy.context.scene.collection.objects.link(obj)
		if self.sp.get("eye_marker"):  # punto vacío en el ojo derecho: el juego le pone encima el brillo sin niebla
			e = bpy.data.objects.new(name + "_eye", None)
			e.location = self.eye_pos - Vector((0, cy, 0))
			bpy.context.scene.collection.objects.link(e)
			obj["marker"] = e.name
		return obj


# ---------------------------------------------------------------- formas

EEL = [0, 0.025, 0.06, 0.13, 0.22, 0.32, 0.42, 0.52, 0.62, 0.72, 0.82, 0.9, 0.96, 1.0]
T_SAMPLES = [0.0, 0.035, 0.1, 0.2, 0.32, 0.46, 0.6, 0.74, 0.87, 1.0]


def profile(H, W, peak=0.35, nose=0.0, snout=1.0, ped=0.14, back=1.0, belly=1.0, samples=None, wpeak=None):
	rings = []
	for t in samples or T_SAMPLES:
		def shape(pk, t=t):
			if t <= pk:
				base = math.sin(math.pi * 0.5 * t / pk) ** snout
				return nose + (1 - nose) * base
			x = (t - pk) / (1 - pk)
			return ped + (1 - ped) * (1 - x * x * (3 - 2 * x)) ** 0.8
		s = shape(peak)
		sw = shape(wpeak or peak)
		rings.append((t, H * 0.5 * s * back, H * 0.5 * s * belly, W * sw))
	return rings


def tail(f, kind, TL, TH, slot=1):
	t = 1.0
	top, bot, _ = f.prof(t)
	y = f.y(t)
	base = [(0, y + 0.02, top * 0.9), (0, y - 0.01, 0), (0, y + 0.02, -bot * 0.9)]
	if kind == "fork":
		edge = [(0, y - TL, TH), (0, y - TL * 0.45, 0), (0, y - TL, -TH)]
	elif kind == "lunate":
		edge = [(0, y - TL * 0.9, TH * 1.1), (0, y - TL * 0.55, TH * 0.3), (0, y - TL * 0.45, 0), (0, y - TL * 0.55, -TH * 0.3), (0, y - TL * 0.9, -TH * 1.1)]
	elif kind == "round":
		edge = [(0, y - TL * math.cos(a) * 0.9 - 0.01, TH * math.sin(a)) for a in np.linspace(1.3, -1.3, 7)]
	elif kind == "trunc":
		edge = [(0, y - TL, TH), (0, y - TL * 0.92, TH * 0.35), (0, y - TL * 0.92, -TH * 0.35), (0, y - TL, -TH)]
	elif kind == "hetero":  # tiburón: lóbulo de arriba más largo
		edge = [(0, y - TL, TH * 1.25), (0, y - TL * 0.35, TH * 0.1), (0, y - TL * 0.5, -TH * 0.55)]
	elif kind == "diphy":  # celacanto: cola en tres lóbulos
		edge = [(0, y - TL * 0.55, TH), (0, y - TL * 0.5, TH * 0.25), (0, y - TL, 0.03), (0, y - TL, -0.03), (0, y - TL * 0.5, -TH * 0.25), (0, y - TL * 0.55, -TH)]
	elif kind == "spade":
		edge = [(0, y - TL * 0.35, TH), (0, y - TL, 0), (0, y - TL * 0.35, -TH)]
	else:
		return
	f.fin(base, edge, slot)


def dorsal(f, t0, t1, h, spikes=0, tip=0.3, side=1, slot=0, back_h=0.35):
	top_at = lambda t: (f.prof(t)[0] if side > 0 else -f.prof(t)[1]) * 0.85
	n = 4
	base = [(0, f.y(t0 + (t1 - t0) * i / n), top_at(t0 + (t1 - t0) * i / n)) for i in range(n + 1)]
	if spikes:
		edge = []
		for i in range(spikes * 2 + 1):
			t = t1 - (t1 - t0) * i / (spikes * 2)
			hh = h * (1.0 if i % 2 == 1 else 0.55) * (back_h + (1 - back_h) * (i / (spikes * 2)) ** 0.5)
			edge.append((0, f.y(t), top_at(t) + side * hh))
	else:
		tt = t0 + (t1 - t0) * tip
		edge = [(0, f.y(t1), top_at(t1) + side * h * back_h), (0, f.y(tt), top_at(tt) + side * h)]
	f.fin(base, edge, slot)


def pectoral(f, t, length, ang=0.5, s=-0.35, width=0.08, slot=0):
	top, bot, hw = f.prof(t)
	z = bot * s if s < 0 else top * s
	y = f.y(t)
	base = [(hw * 0.8, y + width * 0.5, z), (hw * 0.8, y - width * 0.5, z)]
	edge = [(hw * 0.8 + length * math.sin(ang), y - length * math.cos(ang), z - length * 0.25)]
	f.mirror_fin(base, edge, slot, flap_tip=1.0)


def mouth_teeth(f, t_end, s, n, size, fang=1.0):
	for i in range(n):
		t = t_end * (i + 0.5) / n
		top, bot, hw = f.prof(t)
		for sx in (1, -1):
			for up in (1, -1):
				p = f.surf(t, math.pi * 0.5 + (0.25 if up > 0 else 0.45) * (1 if s < 0 else -1), 0.92)
				p.x *= sx
				big = fang if i == 0 else 1.0
				f.cone(p, (0, 0.002, -up * size * big), size * 0.35 * big, "white")


def fish_body(f, d):
	f.body(profile(**d["prof"]), d["L"], d.get("sides", 8), y0=d.get("y0", 0.7))


# ---------------------------------------------------------------- especies (mismo orden que main.SPECIES)

def make(sp):
	f = Fish(sp)
	k = sp["kind"]
	if k == "fish":
		fish_body(f, sp)
		for fn in sp.get("fins", []):
			fn(f)
		e = sp["eye"]
		f.eyes(*e)
	elif k == "squid":
		squid(f, sp)
	elif k == "turtle":
		turtle(f, sp)
	elif k == "manta":
		manta(f, sp)
	elif k == "gull":
		gull(f, sp)
	return f


def turtle(f, sp):
	f.body([(0, 0.05, 0.02, 0.16), (0.1, 0.12, 0.05, 0.32), (0.3, 0.19, 0.07, 0.4), (0.55, 0.2, 0.07, 0.41), (0.8, 0.14, 0.06, 0.32), (1.0, 0.03, 0.02, 0.1)], 0.95, 10, y0=0.42)
	f.tube([(0, 0.4, 0.0), (0, 0.5, 0.02), (0, 0.58, 0.03)], [0.08, 0.07, 0.06], 6, "accent")
	f.blob((0, 0.64, 0.04), 0.1, "accent", (0.75, 1.1, 0.65), 1)
	for sx in (1, -1):
		f.blob((sx * 0.065, 0.68, 0.06), 0.022, "black", (1, 1, 1), 1)
		f.fin([(sx * 0.3, 0.3, 0.0), (sx * 0.36, 0.16, 0.0)], [(sx * 0.62, 0.12, -0.02), (sx * 0.86, -0.06, -0.04), (sx * 0.7, 0.02, -0.03)], 0, 1.0)
		f.fin([(sx * 0.24, -0.38, 0.0), (sx * 0.16, -0.46, 0.0)], [(sx * 0.42, -0.5, -0.02), (sx * 0.32, -0.6, -0.02)], 0, 0.5)
	f.cone((0, -0.52, 0.0), (0, -0.09, -0.01), 0.03, "accent")


def manta(f, sp):
	f.body([(0, 0.035, 0.025, 0.17), (0.1, 0.06, 0.04, 0.3), (0.28, 0.08, 0.05, 0.6), (0.4, 0.075, 0.045, 0.9), (0.52, 0.065, 0.04, 0.55), (0.75, 0.045, 0.03, 0.24), (1.0, 0.02, 0.02, 0.06)], 0.85, 8, y0=0.5)
	for sx in (1, -1):
		f.fin([(sx * 0.12, 0.5, 0.0), (sx * 0.17, 0.48, 0.0)], [(sx * 0.19, 0.64, -0.05), (sx * 0.15, 0.63, -0.02)], 0)
		f.blob((sx * 0.17, 0.47, 0.01), 0.022, "black", (1, 1, 1), 1)
	f.tube([(0, -0.35, 0.0), (0, -0.6, 0.0), (0, -0.9, 0.0)], [0.018, 0.01, 0.0], 3, "back")


def gull(f, sp):  # gaviota en vuelo: cuerpo corto, cabeza blanca, pico amarillo y alas planas que baten (flap_fn)
	f.body([(0, 0.04, 0.03, 0.04), (0.12, 0.08, 0.07, 0.08), (0.35, 0.1, 0.09, 0.1), (0.6, 0.08, 0.07, 0.08), (0.85, 0.04, 0.03, 0.05), (1.0, 0.015, 0.01, 0.03)], 0.8, 8, y0=0.45)
	f.blob((0, 0.47, 0.05), 0.075, "belly", (0.9, 1.1, 0.9), 1)
	f.cone((0, 0.54, 0.04), (0, 0.11, -0.02), 0.02, "accent")
	for sx in (1, -1):
		f.blob((sx * 0.05, 0.5, 0.075), 0.012, "black", (1, 1, 1), 1)
		f.fin([(sx * 0.07, 0.22, 0.04), (sx * 0.07, -0.02, 0.04)], [(sx * 0.46, 0.17, 0.06), (sx * 0.48, 0.0, 0.06)], 0)  # ala gris
		f.fin([(sx * 0.46, 0.17, 0.06), (sx * 0.48, 0.0, 0.06)], [(sx * 0.86, 0.06, 0.07), (sx * 0.8, -0.02, 0.07)], 1)  # punta negra
	f.fin([(-0.03, -0.3, 0.02), (0.03, -0.3, 0.02)], [(0.08, -0.46, 0.02), (-0.08, -0.46, 0.02)], 0)  # cola


def squid(f, sp):
	R, Lm, La = sp["R"], sp["Lm"], sp["La"]
	rings = [(0, 0, 0, 0), (0.08, R * 0.35, R * 0.35, R * 0.35), (0.25, R * 0.75, R * 0.75, R * 0.75), (0.5, R, R, R), (0.75, R * 0.95, R * 0.95, R * 0.95), (0.86, R * 0.7, R * 0.7, R * 0.7), (0.94, R * 0.78, R * 0.78, R * 0.8), (1.0, R * 0.55, R * 0.55, R * 0.55)]
	f.body(rings, Lm, 8, y0=Lm * 0.5 + 0.05)
	# aletas laterales cerca de la punta
	fy0, fy1 = f.y(0.05), f.y(sp.get("fin_t", 0.35))
	fw = sp.get("fin_w", R * 1.4)
	f.mirror_fin([(R * 0.2, fy0, 0), (R * 0.7, fy1, 0)], [(fw, (fy0 + fy1) * 0.5 - 0.02, 0)], 0, flap_tip=1.0)
	f.eyes(0.93, 0.25, sp.get("eye_r", R * 0.32), 0.7)
	y_base = f.y(1.0) + 0.02
	arms = []
	n = 8
	for i in range(n):
		a = 2 * math.pi * (i + 0.5) / n
		dx, dz = math.cos(a), math.sin(a)
		pts, radii = [], []
		segs = 5
		for s in range(segs + 1):
			k = s / segs
			spread = R * 0.45 + k * R * sp.get("spread", 0.6)
			pts.append((dx * spread, y_base - k * La, dz * spread - k * k * La * 0.12))
			radii.append(R * 0.16 * (1 - k) + 0.002)
		arms.append(f.tube(pts, radii, 3, "fin1"))
	for sx in (1, -1):  # tentáculos largos
		pts = [(sx * R * 0.2, y_base - k / 6 * La * sp.get("tent", 1.6), -R * 0.2 - (k / 6) ** 2 * 0.05) for k in range(7)]
		f.tube(pts, [R * 0.08 * (1 - k / 7) + 0.002 for k in range(7)], 3, "fin1")
	if sp.get("cloak"):  # membrana entre brazos (calamar vampiro)
		for i in range(n):
			a, b = arms[i], arms[(i + 1) % n]
			for s in range(int(len(a) * 0.75)):
				q = [a[s][0], b[s][0], b[s + 1][0], a[s + 1][0]]
				sv = 0.01 + 0.18 * s / len(a)
				sv2 = 0.01 + 0.18 * (s + 1) / len(a)
				f.face(q, [(0.42, sv), (0.68, sv), (0.68, sv2), (0.42, sv2)])
	if sp.get("glow_tips"):
		for ring in arms:
			p = f.verts[ring[-1][0]]
			f.blob(p, R * 0.07, "glow")


def F(**kw):
	kw.setdefault("kind", "fish")
	return kw


def P(**kw):
	return kw


SPECIES = [
	# 0 Anchoa
	F(L=1.08, prof=P(H=0.2, W=0.075, peak=0.38, snout=1.25, ped=0.16), eye=(0.08, 0.22, 0.034),
		colors=dict(back="#3c6e78", belly="#e8f0f0", fin="#a9c7c8", tail="#86aeb2", accent="#c8dfe0", glow="#ffffff"),
		pat=[("band", 0.42, 0.56, "#c3dcdc", 0.03), ("gill", 0.16, "#2f5960")],
		fins=[lambda f: tail(f, "fork", 0.3, 0.13), lambda f: dorsal(f, 0.42, 0.56, 0.08), lambda f: dorsal(f, 0.6, 0.72, 0.05, side=-1), lambda f: pectoral(f, 0.2, 0.1)]),
	# 1 Sardina
	F(L=1.08, prof=P(H=0.25, W=0.085, peak=0.38, snout=1.1, ped=0.15, belly=1.1), eye=(0.08, 0.2, 0.036),
		colors=dict(back="#2c5d8f", belly="#eef3f7", fin="#b5c6d6", tail="#7d98b5", accent="#c4d3e3", glow="#ffffff"),
		pat=[("band", 0.5, 0.58, "#7fa6cc", 0.04), ("row", 0.62, 6, 0.24, 0.62, 0.026, "#1d3654", False), ("gill", 0.17, "#24486d")],
		fins=[lambda f: tail(f, "fork", 0.32, 0.15), lambda f: dorsal(f, 0.4, 0.56, 0.09), lambda f: pectoral(f, 0.2, 0.11)]),
	# 2 Jurel
	F(L=1.06, prof=P(H=0.28, W=0.1, peak=0.36, snout=1.0, ped=0.12, nose=0.05), eye=(0.09, 0.22, 0.042),
		colors=dict(back="#3d6d58", belly="#e3e9dc", fin="#9fb3a2", tail="#d8c25a", accent="#c9cf8a", glow="#ffffff"),
		pat=[("lateral", 0.5, 0.015, "#26402f", True), ("gill", 0.18, "#2b4a3a"), ("spots", "#2a4536", 1, 0.035, (0.62, 0.7), (0.17, 0.2), 3)],
		fins=[lambda f: tail(f, "fork", 0.32, 0.17), lambda f: dorsal(f, 0.28, 0.4, 0.1, spikes=4), lambda f: dorsal(f, 0.45, 0.85, 0.07, tip=0.1),
			lambda f: dorsal(f, 0.55, 0.85, 0.06, side=-1, tip=0.1), lambda f: pectoral(f, 0.22, 0.16, 0.7)]),
	# 3 Dorada
	F(L=1.06, prof=P(H=0.5, W=0.12, peak=0.36, snout=0.8, ped=0.1, nose=0.12, back=1.05, belly=0.95), eye=(0.12, 0.28, 0.05),
		colors=dict(back="#a98a3c", belly="#f4ead0", fin="#c9b37a", tail="#9b8550", accent="#f2c230", glow="#ffffff"),
		pat=[("bars", 1, "#f2c230", 0.035, 0.09, 0.15, 0.0, (0.55, 1.0)), ("spots", "#3b2c1c", 1, 0.045, (0.55, 0.62), (0.2, 0.22), 1),
			("lines", 6, "#8c7232", 0.012, (0.3, 0.9)), ("gill", 0.21, "#7a6630")],
		fins=[lambda f: tail(f, "fork", 0.3, 0.24), lambda f: dorsal(f, 0.3, 0.86, 0.13, spikes=6, back_h=0.6), lambda f: dorsal(f, 0.62, 0.86, 0.1, side=-1, tip=0.2),
			lambda f: pectoral(f, 0.24, 0.2, 0.75, -0.1)]),
	# 4 Pez loro
	F(L=1.06, prof=P(H=0.44, W=0.15, peak=0.38, snout=0.75, ped=0.16, nose=0.22), eye=(0.12, 0.25, 0.045),
		colors=dict(back="#169a84", belly="#86dcc8", fin="#e88bb8", tail="#d96aa6", accent="#e88bb8", glow="#ffffff"),
		pat=[("scales", "#0f7563", 0.06), ("snout", 0.07, "#eef6f0"), ("blotch", "#e88bb8", 0.11, 0.62, 7), ("stripe_eye", "#f2a5c8")],
		fins=[lambda f: tail(f, "lunate", 0.26, 0.2), lambda f: dorsal(f, 0.3, 0.88, 0.09, tip=0.1, back_h=0.9), lambda f: dorsal(f, 0.6, 0.88, 0.08, side=-1, tip=0.1, back_h=0.9),
			lambda f: pectoral(f, 0.26, 0.15, 0.8, 0.0)]),
	# 5 Pez globo
	F(L=0.92, y0=0.6, prof=P(H=0.58, W=0.27, peak=0.42, snout=0.55, ped=0.2, nose=0.3, belly=1.1, samples=[0, 0.05, 0.14, 0.27, 0.42, 0.58, 0.74, 0.88, 1.0]), sides=10,
		eye=(0.14, 0.38, 0.065, 0.6), rigid=0.55,
		colors=dict(back="#c4864a", belly="#f6ecd8", fin="#e6b27a", tail="#d39a5c", accent="#f3dfb8", glow="#ffffff"),
		pat=[("spots", "#5c3a20", 26, 0.03, (0.5, 1.0), (0.1, 0.95), 5), ("mouth", 0.03, 0.42, "#6b3a2a")],
		fins=[lambda f: tail(f, "round", 0.18, 0.14), lambda f: dorsal(f, 0.75, 0.88, 0.1), lambda f: dorsal(f, 0.75, 0.88, 0.1, side=-1), lambda f: pectoral(f, 0.3, 0.12, 1.1, 0.0, 0.1),
			lambda f: puffer_spikes(f, 0.05)]),
	# 6 Barracuda
	F(L=1.14, prof=P(H=0.16, W=0.065, peak=0.45, snout=1.5, ped=0.24, belly=0.9), eye=(0.12, 0.3, 0.03),
		colors=dict(back="#3d4e66", belly="#e6ebf0", fin="#8c9bb0", tail="#55667f", accent="#b8c4d2", glow="#ffffff"),
		pat=[("bars", 10, "#28323f", 0.33, 0.25, 0.85, 0.35, (0.5, 1.0)), ("mouth", 0.14, 0.45, "#1c2230"), ("spots", "#1b2028", 9, 0.016, (0.1, 0.3), (0.6, 0.9), 2)],
		fins=[lambda f: tail(f, "fork", 0.24, 0.12), lambda f: dorsal(f, 0.36, 0.44, 0.07, spikes=3), lambda f: dorsal(f, 0.7, 0.78, 0.06, tip=0.2), lambda f: dorsal(f, 0.7, 0.8, 0.05, side=-1),
			lambda f: pectoral(f, 0.25, 0.08)]),
	# 7 Pez linterna
	F(L=1.06, prof=P(H=0.3, W=0.1, peak=0.3, snout=0.7, ped=0.14, nose=0.22), eye=(0.09, 0.15, 0.075, 0.72),
		colors=dict(back="#1a2550", belly="#4365c4", fin="#5b6fa8", tail="#3c4e86", accent="#8fb0ff", glow="#a8e6ff"),
		pat=[("row", 0.12, 9, 0.18, 0.92, 0.024, "#a8e6ff", True), ("row", 0.3, 6, 0.3, 0.8, 0.018, "#a8e6ff", True), ("dot", 0.03, 0.42, 0.03, "#c8f2ff", True)],
		fins=[lambda f: tail(f, "fork", 0.3, 0.17), lambda f: dorsal(f, 0.4, 0.58, 0.1), lambda f: dorsal(f, 0.6, 0.78, 0.07, side=-1), lambda f: pectoral(f, 0.2, 0.12)]),
	# 8 Morena
	F(L=1.86, y0=0.95, prof=P(H=0.26, W=0.1, peak=0.13, snout=0.75, ped=0.0, nose=0.3, samples=EEL), sides=8,
		eye=(0.05, 0.5, 0.034), rigid=0.08,
		colors=dict(back="#4a6a28", belly="#86a254", fin="#5f7d33", tail="#5f7d33", accent="#c9cf6a", glow="#ffffff"),
		pat=[("mottle", "#c9cf6a", 0.06, 0.62, 11), ("mouth", 0.12, 0.42, "#1e2610")],
		fins=[lambda f: dorsal(f, 0.12, 1.0, 0.09, tip=0.4, back_h=0.9), lambda f: dorsal(f, 0.45, 1.0, 0.06, side=-1, tip=0.5, back_h=0.9),
			lambda f: mouth_teeth(f, 0.1, -1, 3, 0.03, 1.4)]),
	# 9 Rape abisal
	F(L=1.08, y0=0.62, prof=P(H=0.58, W=0.36, peak=0.18, snout=0.5, ped=0.14, nose=0.62, back=0.85, belly=1.05, wpeak=0.15), sides=10,
		eye=(0.2, 0.62, 0.032, 0.7), rigid=0.4,
		colors=dict(back="#3a1f4b", belly="#7b4f8d", fin="#4f2c63", tail="#4f2c63", accent="#2a1238", glow="#f1b8ff"),
		pat=[("mottle", "#25113a", 0.09, 0.55, 9), ("mouth", 0.24, 0.5, "#0e0612"), ("spots", "#c79ae0", 14, 0.012, (0.2, 0.9), (0.2, 0.95), 4, True)],
		fins=[lambda f: tail(f, "round", 0.22, 0.14), lambda f: pectoral(f, 0.42, 0.18, 1.1, -0.3, 0.12), lambda f: dorsal(f, 0.7, 0.86, 0.1),
			lambda f: mouth_teeth(f, 0.22, -1, 6, 0.04, 1.3), lambda f: lure(f)]),
	# 10 Calamar vampiro
	dict(kind="squid", R=0.15, Lm=0.55, La=0.45, cloak=True, glow_tips=True, rigid=0.45, eye_r=0.06, spread=0.9, tent=1.1, fin_t=0.3, fin_w=0.26,
		colors=dict(back="#8a1b2a", belly="#c73c4e", fin="#a3283a", tail="#5a0f1c", accent="#e6606f", glow="#9fe8ff"),
		pat=[("mottle", "#5f1020", 0.06, 0.6, 3)]),
	# 11 Pez dragón
	F(L=1.18, prof=P(H=0.15, W=0.065, peak=0.3, snout=0.9, ped=0.28, nose=0.25), eye=(0.07, 0.3, 0.034),
		colors=dict(back="#0f2a22", belly="#1e5c46", fin="#173d32", tail="#173d32", accent="#38a27a", glow="#7dffc5"),
		pat=[("row", 0.12, 14, 0.12, 0.95, 0.014, "#7dffc5", True), ("row", 0.32, 10, 0.18, 0.9, 0.011, "#7dffc5", True), ("mouth", 0.12, 0.45, "#050f0b")],
		fins=[lambda f: tail(f, "fork", 0.2, 0.1), lambda f: dorsal(f, 0.84, 0.97, 0.08), lambda f: dorsal(f, 0.82, 0.97, 0.08, side=-1), lambda f: pectoral(f, 0.22, 0.12),
			lambda f: mouth_teeth(f, 0.1, -1, 2, 0.03, 1.5), lambda f: barbel(f)]),
	# 12 Celacanto
	F(L=1.08, prof=P(H=0.38, W=0.15, peak=0.36, snout=0.75, ped=0.3, nose=0.25), eye=(0.1, 0.25, 0.045),
		colors=dict(back="#9c6b20", belly="#e2bf68", fin="#8a5c1c", tail="#7c5218", accent="#f6ecc8", glow="#fff2c0"),
		pat=[("spots", "#f6ecc8", 22, 0.022, (0.2, 0.95), (0.15, 0.95), 7), ("scales", "#7f561a", 0.05), ("gill", 0.22, "#6e4a14")],
		fins=[lambda f: tail(f, "diphy", 0.32, 0.18), lambda f: dorsal(f, 0.35, 0.46, 0.12, spikes=3), lambda f: lobe(f, 0.66, 1), lambda f: lobe(f, 0.68, -1),
			lambda f: lobe(f, 0.3, 0, 0.0), lambda f: lobe(f, 0.5, 0, -0.7)]),
	# 13 Pez burbuja
	F(L=0.82, y0=0.55, prof=P(H=0.52, W=0.28, peak=0.4, snout=0.6, ped=0.22, nose=0.3, samples=[0, 0.05, 0.14, 0.27, 0.4, 0.56, 0.72, 0.87, 1.0]), sides=10,
		eye=(0.16, 0.35, 0.07, 0.62), rigid=0.5,
		colors=dict(back="#3fc3d4", belly="#dffbff", fin="#9eeaf2", tail="#7fdbe8", accent="#ffffff", glow="#e8ffff"),
		pat=[("rings", "#e8ffff", 9, 0.035, 5, True), ("mouth", 0.03, 0.4, "#1e6b75")],
		fins=[lambda f: tail(f, "round", 0.22, 0.16), lambda f: dorsal(f, 0.6, 0.85, 0.12, tip=0.4), lambda f: pectoral(f, 0.3, 0.13, 1.1, 0.0, 0.1)]),
	# 14 Pez rayo
	F(L=1.1, prof=P(H=0.3, W=0.1, peak=0.36, snout=1.1, ped=0.12), eye=(0.09, 0.25, 0.04),
		colors=dict(back="#d9be12", belly="#fff3a0", fin="#f2dc4a", tail="#e8c21a", accent="#2b2608", glow="#fffbe0"),
		pat=[("zigzag", "#fffbe0", 0.5, 0.18, 5, 0.035, True), ("zigzag_edge", "#3a330a", 0.5, 0.18, 5, 0.06)],
		fins=[lambda f: tail(f, "lunate", 0.34, 0.2), lambda f: dorsal(f, 0.3, 0.6, 0.16, spikes=3, back_h=0.4), lambda f: dorsal(f, 0.6, 0.78, 0.09, side=-1),
			lambda f: pectoral(f, 0.22, 0.16, 0.9)]),
	# 15 Pez mandarín
	F(L=1.04, prof=P(H=0.3, W=0.15, peak=0.3, snout=0.7, ped=0.2, nose=0.32, belly=0.85), eye=(0.1, 0.45, 0.055, 0.6),
		colors=dict(back="#e8641a", belly="#f39a3c", fin="#2a6fd6", tail="#e8641a", accent="#2a6fd6", glow="#ffd27f"),
		pat=[("wavy", "#2a6fd6", 26.0, 0.32), ("wavy", "#28b0a8", 26.0, 0.12, 1.3)],
		fins=[lambda f: tail(f, "round", 0.3, 0.2), lambda f: dorsal(f, 0.25, 0.42, 0.22, spikes=3, back_h=0.7), lambda f: dorsal(f, 0.48, 0.92, 0.12, tip=0.6, back_h=0.9),
			lambda f: dorsal(f, 0.5, 0.92, 0.1, side=-1, tip=0.6, back_h=0.9), lambda f: pectoral(f, 0.28, 0.18, 1.0, -0.1, 0.12)]),
	# 16 Pez luna
	F(L=0.86, y0=0.5, prof=P(H=0.82, W=0.12, peak=0.45, snout=0.55, ped=0.82, nose=0.32, samples=[0, 0.06, 0.18, 0.32, 0.45, 0.6, 0.75, 0.9, 1.0]), sides=10,
		eye=(0.17, 0.2, 0.05), rigid=0.7,
		colors=dict(back="#97a6bf", belly="#eef3fa", fin="#b9c4d6", tail="#a8b5ca", accent="#dde5f2", glow="#f0f6ff"),
		pat=[("mottle", "#c7d1e2", 0.12, 0.58, 4), ("mouth", 0.03, 0.42, "#5e6b80")],
		fins=[lambda f: dorsal(f, 0.62, 0.9, 0.5, tip=0.55, back_h=0.2), lambda f: dorsal(f, 0.62, 0.9, 0.5, side=-1, tip=0.55, back_h=0.2),
			lambda f: tail(f, "trunc", 0.12, 0.42), lambda f: pectoral(f, 0.3, 0.1, 1.2, 0.05, 0.08)]),
	# 17 Calamar luciérnaga
	dict(kind="squid", R=0.12, Lm=0.75, La=0.4, glow_tips=True, rigid=0.5, eye_r=0.05, spread=0.4, tent=1.3,
		colors=dict(back="#26468a", belly="#6c93d8", fin="#3f62a8", tail="#2a4f94", accent="#9fd8ff", glow="#9fd8ff"),
		pat=[("spots", "#9fd8ff", 30, 0.016, (0.0, 1.0), (0.05, 0.9), 8, True)]),
	# 18 Pez víbora
	F(L=1.18, prof=P(H=0.2, W=0.075, peak=0.22, snout=0.7, ped=0.2, nose=0.4), eye=(0.07, 0.3, 0.045, 0.7),
		colors=dict(back="#2e5214", belly="#86c43c", fin="#3d6b1f", tail="#3d6b1f", accent="#d8ff9a", glow="#d8ff9a"),
		pat=[("row", 0.14, 13, 0.1, 0.92, 0.016, "#d8ff9a", True), ("row", 0.35, 9, 0.15, 0.8, 0.013, "#d8ff9a", True), ("mouth", 0.17, 0.48, "#0b1404"),
			("scales", "#24410f", 0.045)],
		fins=[lambda f: tail(f, "fork", 0.22, 0.12), lambda f: spine(f, 0.18, 0.35), lambda f: dorsal(f, 0.75, 0.9, 0.06, side=-1), lambda f: pectoral(f, 0.2, 0.1),
			lambda f: mouth_teeth(f, 0.15, -1, 3, 0.05, 1.6)]),
	# 19 Mero gigante
	F(L=1.06, prof=P(H=0.44, W=0.22, peak=0.36, snout=0.7, ped=0.22, nose=0.3, belly=1.05), eye=(0.12, 0.42, 0.04), rigid=0.35,
		colors=dict(back="#6b5536", belly="#c2a97f", fin="#5a4630", tail="#4e3c27", accent="#2f2416", glow="#ffffff"),
		pat=[("blotch", "#3e3020", 0.09, 0.52, 13), ("spots", "#d8c39b", 26, 0.011, (0.15, 0.95), (0.05, 0.95), 6), ("mouth", 0.2, 0.36, "#21180e")],
		fins=[lambda f: tail(f, "round", 0.3, 0.2), lambda f: dorsal(f, 0.3, 0.85, 0.12, spikes=7, back_h=0.8), lambda f: dorsal(f, 0.65, 0.86, 0.1, side=-1, tip=0.3),
			lambda f: pectoral(f, 0.28, 0.2, 0.9, -0.1, 0.12), lambda f: pectoral(f, 0.32, 0.14, 0.4, -0.85, 0.06)]),
	# 20 Pez vela
	F(L=0.98, y0=0.52, prof=P(H=0.24, W=0.085, peak=0.38, snout=1.0, ped=0.12, nose=0.1), eye=(0.07, 0.25, 0.034), rigid=0.3,
		colors=dict(back="#1b3684", belly="#dbe4f2", fin="#2a4fc4", tail="#1d3a8a", accent="#1b3684", glow="#ffffff"),
		pat=[("bars", 12, "#7fb3ff", 0.18, 0.15, 0.85, 0.0, (0.35, 0.8)), ("band", 0.36, 0.46, "#9fb7dc", 0.04)],
		fins=[lambda f: tail(f, "lunate", 0.32, 0.22), lambda f: dorsal(f, 0.12, 0.72, 0.42, spikes=7, tip=0.2, back_h=0.3), lambda f: pectoral(f, 0.18, 0.16, 0.6),
			lambda f: bill(f, 0.32)]),
	# 21 Tiburón del pecio
	F(L=1.06, prof=P(H=0.26, W=0.15, peak=0.36, snout=1.05, ped=0.16, nose=0.08, belly=0.9), sides=8, eye=(0.12, 0.25, 0.026, 0.8), rigid=0.3,
		colors=dict(back="#69737f", belly="#eef0f2", fin="#5b6470", tail="#555e69", accent="#30363d", glow="#ffffff"),
		pat=[("shade", 0.42), ("slits", 0.24, 5, "#3a4049"), ("mouth", 0.13, 0.25, "#2a2f36")],
		fins=[lambda f: tail(f, "hetero", 0.34, 0.2), lambda f: dorsal(f, 0.36, 0.55, 0.22, tip=0.15, back_h=0.15), lambda f: dorsal(f, 0.82, 0.88, 0.05),
			lambda f: dorsal(f, 0.82, 0.88, 0.04, side=-1), lambda f: pectoral(f, 0.3, 0.26, 1.05, -0.4, 0.12), lambda f: mouth_teeth(f, 0.13, -1, 4, 0.02)]),
	# 22 Morena ancestral
	F(L=1.9, y0=0.95, prof=P(H=0.28, W=0.11, peak=0.13, snout=0.75, ped=0.0, nose=0.32, samples=EEL), sides=8,
		eye=(0.05, 0.5, 0.036, 0.7, "glow"), rigid=0.08,
		colors=dict(back="#1d6a3b", belly="#4fc27a", fin="#2a8a50", tail="#2a8a50", accent="#9effc0", glow="#9effc0"),
		pat=[("mottle", "#9effc0", 0.05, 0.66, 12, True), ("mouth", 0.12, 0.42, "#06200e")],
		fins=[lambda f: dorsal(f, 0.1, 1.0, 0.1, tip=0.4, back_h=0.9), lambda f: dorsal(f, 0.45, 1.0, 0.07, side=-1, tip=0.5, back_h=0.9),
			lambda f: mouth_teeth(f, 0.1, -1, 4, 0.032, 1.5)]),
	# 23 Calamar gigante
	dict(kind="squid", R=0.13, Lm=0.62, La=0.42, rigid=0.42, eye_r=0.07, spread=0.5, tent=2.0, fin_t=0.22, fin_w=0.22,
		colors=dict(back="#9a1d2c", belly="#e2606c", fin="#b1303e", tail="#c4434f", accent="#f39aa2", glow="#ffffff"),
		pat=[("spots", "#6e1220", 40, 0.014, (0.0, 1.0), (0.0, 0.95), 9)]),
	# 24 Leviatán
	F(L=2.3, y0=1.15, prof=P(H=0.36, W=0.17, peak=0.12, snout=0.6, ped=0.12, nose=0.4, samples=EEL), sides=8,
		eye=(0.05, 0.5, 0.04, 0.75, "glow"), rigid=0.1,
		colors=dict(back="#2a1958", belly="#6a4ccc", fin="#3c2680", tail="#3c2680", accent="#c9a8ff", glow="#d4b8ff"),
		pat=[("lateral", 0.5, 0.025, "#d4b8ff", False, True), ("row", 0.18, 16, 0.12, 0.95, 0.016, "#d4b8ff", True), ("mouth", 0.14, 0.45, "#0b0620"), ("scales", "#1e1043", 0.07)],
		fins=[lambda f: dorsal(f, 0.1, 0.95, 0.2, spikes=11, back_h=0.45), lambda f: tail(f, "spade", 0.26, 0.2), lambda f: pectoral(f, 0.18, 0.28, 0.9, -0.3, 0.14),
			lambda f: mouth_teeth(f, 0.1, -1, 5, 0.05, 1.5), lambda f: horns(f)]),
	# 25 Pez hacha (ruinas): alto, finísimo y plateado, con fotóforos en el vientre y ojos grandes
	F(L=0.82, y0=0.5, prof=P(H=0.62, W=0.07, peak=0.32, snout=0.6, ped=0.12, nose=0.25, back=0.55, belly=1.45), eye=(0.11, 0.45, 0.075, 0.75), rigid=0.4,
		colors=dict(back="#4a5566", belly="#e8eef5", fin="#b8c4d2", tail="#9aa8b8", accent="#dfe8f2", glow="#9ff0ff"),
		pat=[("shade", 0.6), ("band", 0.55, 0.65, "#cfd9e6", 0.04), ("lines", 5, "#aab6c4", 0.01, (0.25, 0.85)),
			("row", 0.06, 10, 0.12, 0.8, 0.02, "#9ff0ff", True), ("row", 0.18, 7, 0.2, 0.7, 0.016, "#9ff0ff", True)],
		fins=[lambda f: tail(f, "fork", 0.24, 0.13), lambda f: dorsal(f, 0.45, 0.6, 0.1, tip=0.2), lambda f: dorsal(f, 0.55, 0.85, 0.05, side=-1, tip=0.2),
			lambda f: pectoral(f, 0.25, 0.12, 0.9)]),
	# 26 Pez ogro (ruinas): cabezón, oscuro y con colmillos que no le dejan cerrar la boca
	F(L=1.0, y0=0.6, prof=P(H=0.5, W=0.26, peak=0.22, snout=0.5, ped=0.16, nose=0.55, wpeak=0.18), sides=10, eye=(0.14, 0.6, 0.03, 0.6), rigid=0.4,
		colors=dict(back="#2b1c18", belly="#5a3a30", fin="#3a2620", tail="#3a2620", accent="#1a100c", glow="#ffb080"),
		pat=[("mottle", "#1a0f0c", 0.08, 0.55, 21), ("scales", "#22150f", 0.05), ("mouth", 0.22, 0.48, "#080404")],
		fins=[lambda f: tail(f, "fork", 0.24, 0.14), lambda f: dorsal(f, 0.42, 0.72, 0.08, tip=0.3), lambda f: dorsal(f, 0.62, 0.8, 0.06, side=-1),
			lambda f: pectoral(f, 0.3, 0.13, 1.0, -0.2), lambda f: mouth_teeth(f, 0.2, -1, 3, 0.09, 1.6)]),
	# 27 Pez remo (legendaria de las ruinas): cinta larga plateada con la aleta dorsal roja de punta a punta y cresta
	F(L=2.4, y0=1.15, prof=P(H=0.2, W=0.05, peak=0.08, snout=0.7, ped=0.0, nose=0.35, samples=EEL), sides=6, eye=(0.04, 0.5, 0.032, 0.7), rigid=0.08,
		colors=dict(back="#8b97a8", belly="#e8edf3", fin="#e0283c", tail="#e0283c", accent="#e0283c", glow="#ffffff"),
		pat=[("shade", 0.5), ("bars", 18, "#5c6878", 0.12, 0.1, 0.95, 0.4, (0.35, 0.95)), ("spots", "#3d4656", 40, 0.016, (0.3, 0.95), (0.08, 0.95), 31),
			("mouth", 0.04, 0.45, "#2a2f38")],
		fins=[lambda f: dorsal(f, 0.06, 1.0, 0.09, tip=0.5, back_h=0.9), lambda f: dorsal(f, 0.0, 0.07, 0.4, spikes=5, back_h=0.6), lambda f: pectoral(f, 0.1, 0.06, 0.6),
			lambda f: oar_rays(f)]),
]


def puffer_spikes(f, size):
	for t in np.linspace(0.18, 0.82, 6):
		for k in range(10):
			a = 2 * math.pi * (k + (t * 10 % 1) * 0.5) / 10
			p = f.surf(t, a, 0.97)
			n = Vector((p.x, 0, p.z)).normalized()
			f.cone(p, n * size, size * 0.3, "accent")


def lure(f):
	top = f.prof(0.12)[0]
	y = f.y(0.12)
	pts = [(0, y, top * 0.95), (0, y + 0.05, top + 0.12), (0, y + 0.15, top + 0.16), (0, y + 0.22, top + 0.08)]
	f.tube(pts, [0.022, 0.018, 0.014, 0.01], 4, "back")
	f.blob(pts[-1], 0.045, "glow")


def barbel(f):
	bot = f.prof(0.06)[1]
	y = f.y(0.06)
	pts = [(0, y, -bot * 0.9), (0, y - 0.04, -bot - 0.12), (0, y + 0.02, -bot - 0.24), (0, y + 0.06, -bot - 0.3)]
	f.tube(pts, [0.008, 0.006, 0.005, 0.004], 3, "back")
	f.blob(pts[-1], 0.025, "glow")


def spine(f, t, h):  # primera espina dorsal larga del pez víbora, con luz
	top = f.prof(t)[0]
	y = f.y(t)
	pts = [(0, y, top * 0.9), (0, y - 0.05, top + h * 0.6), (0, y - 0.02, top + h)]
	f.tube(pts, [0.01, 0.007, 0.004], 3, "back")
	f.blob(pts[-1], 0.02, "glow")


def bill(f, length):
	top, bot, hw = f.prof(0.02)
	y = f.y(0.0)
	f.tube([(0, y, 0.0), (0, y + length * 0.5, 0.0), (0, y + length, 0.0)], [0.022, 0.012, 0.0], 4, "back")


def lobe(f, t, side, s=0.0):  # aletas lobuladas del celacanto: un muñón y una aleta redonda
	top, bot, hw = f.prof(t)
	y = f.y(t)
	if side == 0:
		for sx in (1, -1):
			z = bot * s if s < 0 else top * s
			b = Vector((sx * hw * 0.85, y, z))
			tip = b + Vector((sx * 0.07, -0.08, -0.03))
			f.tube([b, tip], [0.025, 0.018], 4, "back")
			f.fin([tip + Vector((0, 0.025, 0)), tip + Vector((0, -0.02, 0))], [tip + Vector((sx * 0.04 * math.sin(a), -0.04 - 0.08 * math.cos(a) ** 2, 0.05 * math.cos(a))) for a in np.linspace(-1.2, 1.2, 5)], 0, 1.0)
		return
	z = (top if side > 0 else -bot) * 0.9
	b = Vector((0, y, z))
	tip = b + Vector((0, -0.07, side * 0.06))
	f.tube([b, tip], [0.025, 0.018], 4, "back")
	f.fin([tip + Vector((0, 0.025, 0)), tip + Vector((0, -0.02, 0))], [tip + Vector((0, -0.04 - 0.07 * math.cos(a), side * 0.08 * math.sin(a + 1.6) ** 2 + side * 0.01)) for a in np.linspace(-1.2, 1.2, 5)], 0)


def horns(f):
	top = f.prof(0.1)[0]
	y = f.y(0.1)
	hw = f.prof(0.1)[2]
	for sx in (1, -1):
		f.cone((sx * hw * 0.5, y, top * 0.8), (sx * 0.08, -0.26, 0.14), 0.045, "accent")


def oar_rays(f):  # radios pélvicos del pez remo: dos varillas largas con una paleta roja en la punta
	bot = f.prof(0.08)[1]
	y = f.y(0.08)
	for sx in (1, -1):
		pts = [(sx * 0.01, y, -bot * 0.9), (sx * 0.03, y - 0.12, -bot - 0.1), (sx * 0.05, y - 0.3, -bot - 0.16)]
		f.tube(pts, [0.006, 0.005, 0.004], 3, "accent")
		f.blob(pts[-1], 0.02, "accent", (1, 1.8, 0.6), 1)


# ---------------------------------------------------------------- textura

def value_noise(shape, cells, seed):
	rng = np.random.default_rng(seed)
	g = rng.random((cells + 1, cells * 2 + 1))
	h, w = shape
	ys = np.linspace(0, cells, h)
	xs = np.linspace(0, cells * 2, w)
	y0 = np.floor(ys).astype(int).clip(0, cells - 1)
	x0 = np.floor(xs).astype(int).clip(0, cells * 2 - 1)
	fy = (ys - y0)[:, None]
	fx = (xs - x0)[None, :]
	fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
	a = g[y0][:, x0]
	b = g[y0][:, x0 + 1]
	c = g[y0 + 1][:, x0]
	d = g[y0 + 1][:, x0 + 1]
	return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def paint(f, sp):
	C = {k: hexc(v) for k, v in sp["colors"].items()}
	H = W = TEX
	v = (np.arange(H) + 0.5) / H
	u = (np.arange(W) + 0.5) / W
	U, V = np.meshgrid(u, v)
	img = np.zeros((H, W, 3))
	glow = np.zeros((H, W))
	# --- cuerpo: coordenadas métricas para que las manchas salgan redondas
	vb = (V - BODY_V0) / (1 - BODY_V0)
	Z = f.zmin + vb * (f.zmax - f.zmin)
	X = U * f.L
	tops = np.array([f.prof(t)[2] if f.top else f.prof(t)[0] for t in u])
	bots = np.array([-f.prof(t)[2] if f.top else -f.prof(t)[1] for t in u])
	S = np.clip((Z - bots[None, :]) / np.maximum(tops - bots, 1e-4)[None, :], 0, 1)  # 0 vientre, 1 lomo
	line = 0.45
	for p in sp["pat"]:
		if p[0] == "shade":
			line = p[1]
	k = 1.0 if f.top else smooth(line - 0.07, line + 0.07, S)[..., None]
	img[:] = C["belly"] * (1 - k) + C["back"] * k
	# brillo del lomo y sombra del vientre para que no quede plano
	img *= (0.9 + 0.12 * S)[..., None]

	def put(mask, col, is_glow=False):
		m = np.clip(mask, 0, 1)[..., None]
		img[:] = img * (1 - m) + hexc(col) * m
		if is_glow:
			glow[:] = np.maximum(glow, m[..., 0])

	for p in sp["pat"]:
		kind = p[0]
		if kind == "band":
			_, s0, s1, col, soft = p
			put(smooth(s0 - soft, s0, S) * (1 - smooth(s1, s1 + soft, S)), col)
		elif kind == "lateral":
			s0, w, col = p[1], p[2], p[3]
			curve = p[4] if len(p) > 4 else False
			gl = p[5] if len(p) > 5 else False
			sc = s0 + (0.12 * np.sin(np.clip(U, 0, 0.5) * math.pi) if curve else 0) - (0.1 * smooth(0.3, 0.6, U) if curve else 0)
			put(1 - smooth(w * 0.5, w, np.abs(S - sc)), col, gl)
		elif kind == "gill":
			_, gu, col = p
			gx = gu * f.L - 0.04 * ((S - 0.5) * 2) ** 2
			put((1 - smooth(0.004, 0.008, np.abs(X - gx))) * (S > 0.15) * (S < 0.85), col)
		elif kind == "row":
			_, s0, n, u0, u1, r, col, gl = p
			for i in range(n):
				cu = u0 + (u1 - u0) * i / max(n - 1, 1)
				cz = bots[int(cu * (W - 1))] + s0 * (tops[int(cu * (W - 1))] - bots[int(cu * (W - 1))])
				d = np.hypot(X - cu * f.L, Z - cz)
				put(1 - smooth(r * 0.7, r, d), col, gl)
		elif kind == "dot":
			_, cu, s0, r, col, gl = p
			cz = bots[int(cu * (W - 1))] + s0 * (tops[int(cu * (W - 1))] - bots[int(cu * (W - 1))])
			put(1 - smooth(r * 0.7, r, np.hypot(X - cu * f.L, Z - cz)), col, gl)
		elif kind == "spots":
			col, n, r, srange, urange, seed = p[1:7]
			gl = p[7] if len(p) > 7 else False
			rs = random.Random(seed)
			for i in range(n):
				cu = rs.uniform(*urange)
				ss = rs.uniform(*srange)
				iu = int(min(cu, 0.999) * W)
				cz = bots[iu] + ss * (tops[iu] - bots[iu])
				rr = r * rs.uniform(0.7, 1.25)
				put(1 - smooth(rr * 0.75, rr, np.hypot(X - cu * f.L, Z - cz)), col, gl)
		elif kind == "bars":
			_, n, col, width, u0, u1, slant, srange = p
			ph = (U - u0 + slant * (1 - S) * 0.1) * n / max(u1 - u0, 1e-3)
			bar = (np.abs((ph % 1.0) - 0.5) < width * 0.5 + 0.0) if n > 1 else (np.abs(U - (u0 + u1) * 0.5) < width * 0.5)
			put(bar * (U > u0) * (U < u1) * smooth(srange[0] - 0.05, srange[0], S) * (1 - smooth(srange[1], srange[1] + 0.05, S)) * 0.85, col)
		elif kind == "lines":
			_, n, col, w, urange = p
			put((np.abs(((S * n) % 1.0) - 0.5) < w * n * 0.5) * (U > urange[0]) * (U < urange[1]) * (S > 0.1) * (S < 0.9) * 0.5, col)
		elif kind == "scales":
			_, col, size = p
			row = np.floor(Z / (size * 0.7))
			xx = X / size + 0.5 * (row % 2)
			lx = (xx % 1.0) - 0.5
			lz = (Z / (size * 0.7)) % 1.0
			d = np.hypot(lx, lz * 0.9)
			put((np.abs(d - 0.5) < 0.07) * (U > 0.18) * 0.55, col)
		elif kind == "snout":
			_, ue, col = p
			put(1 - smooth(ue * 0.8, ue, U), col)
		elif kind == "mouth":
			_, ue, s0, col = p
			put((1 - smooth(0.004, 0.009, np.abs(S - s0))) * (1 - smooth(ue * 0.85, ue, U)), col)
		elif kind == "mottle":
			col, scale, thr, seed = p[1:5]
			gl = p[5] if len(p) > 5 else False
			n = value_noise((H, W), max(2, int(1 / scale)), seed)
			n2 = value_noise((H, W), max(3, int(2 / scale)), seed + 1)
			nn = n * 0.65 + n2 * 0.35
			put(smooth(thr, thr + 0.04, nn) * (U > 0.04), col, gl)
		elif kind == "blotch":
			col, scale, thr, seed = p[1:5]
			n = value_noise((H, W), max(2, int(1 / scale)), seed)
			put(smooth(thr, thr + 0.05, n) * (S > 0.2) * 0.8, col)
		elif kind == "stripe_eye":
			col = p[1]
			put((np.abs(S - 0.62 - (U - 0.1) * 0.5) < 0.04) * (U < 0.2) * (U > 0.04), col)
		elif kind == "rings":
			col, n, r, seed, gl = p[1:6]
			rs = random.Random(seed)
			for i in range(n):
				cu = rs.uniform(0.15, 0.9)
				ss = rs.uniform(0.25, 0.95)
				iu = int(cu * W)
				cz = bots[iu] + ss * (tops[iu] - bots[iu])
				d = np.hypot(X - cu * f.L, Z - cz)
				rr = r * rs.uniform(0.7, 1.3)
				put((np.abs(d - rr) < rr * 0.28) + 0.35 * (d < rr), col, gl)
		elif kind in ("zigzag", "zigzag_edge"):
			col, s0, amp, n, w = p[1:6]
			gl = p[6] if len(p) > 6 else False
			tri = np.abs(((U * n) % 1.0) - 0.5) * 4 - 1
			put((np.abs(S - s0 - amp * tri) < w) * (U > 0.15) * (U < 0.95), col, gl)
		elif kind == "wavy":
			col, fr, w = p[1:4]
			off = p[4] if len(p) > 4 else 0.0
			wv = np.sin(X * fr + np.sin(Z * fr * 0.9 + off) * 1.6 + off * 3)
			put((np.abs(wv) < w) * (U > 0.05), col)
		elif kind == "scutes":  # placas del caparazón: celdas de Voronoi con borde oscuro
			_, line_col, light_col = p
			seeds = [(f.L * a, 0.0) for a in (0.12, 0.3, 0.5, 0.7, 0.88)] + [(f.L * a, sd * 0.2) for a in (0.2, 0.42, 0.62, 0.82) for sd in (1, -1)]
			d = np.sort(np.stack([np.hypot(X - sx, Z - sz) for sx, sz in seeds]), axis=0)
			rim = np.abs(Z) > tops[None, :] * 0.78
			put((1 - d[0] / 0.16) * 0.45 * ~rim, light_col)
			put(((d[1] - d[0]) < 0.014) | (rim & (np.abs(((X / 0.07) % 1.0) - 0.5) < 0.08)) | (np.abs(np.abs(Z) - tops[None, :] * 0.78) < 0.006), line_col)
		elif kind == "manta":  # marcas blancas de los hombros
			_, col = p
			a = np.abs(Z)
			x0 = 0.12 * f.L
			put((X > x0) & (a > 0.07) & (a < 0.07 + (X - x0) * 1.4) & (X < 0.42 * f.L - (a - 0.07) * 0.35) & (value_noise((H, W), 12, 4) > 0.25), col)
		elif kind == "grooves":  # pliegues de la garganta de la ballena
			_, col = p
			put((np.abs(((S * 28) % 1.0) - 0.5) < 0.14) * (S < 0.32) * (U > 0.05) * (U < 0.5), col)
		elif kind == "slits":
			_, gu, n, col = p
			for i in range(n):
				gx = (gu + i * 0.025) * f.L
				put((np.abs(X - gx - (S - 0.5) * 0.02) < 0.004) * (S > 0.35) * (S < 0.62), col)
	# variación pintada a mano: manchas suaves de luz
	n = value_noise((H, W), 6, 3)
	img *= (0.94 + 0.1 * n)[..., None]
	# --- aletas: base del color del cuerpo hacia el borde, con radios
	fin = V < 0.2
	sv = np.clip((V - 0.01) / 0.18, 0, 1)
	for slot, (u0, u1, key) in enumerate(((0.0, 0.38, "fin"), (0.38, 0.76, "tail"))):
		m = fin & (U >= u0) & (U < u1)
		base = C[key]
		col = base[None, None, :] * (0.85 + 0.25 * sv[..., None])
		rays = (np.abs(((U - u0) * 40 % 1.0) - 0.5) < 0.12) * (sv > 0.15)
		col = col * (1 - 0.18 * rays[..., None])
		edge = smooth(0.8, 0.98, sv)[..., None]
		col = col * (1 - edge * 0.25) + C["back"] * edge * 0.25
		if sp.get("fin_scales"):  # aletas de tortuga: escamas claras en vez de radios
			col = base[None, None, :] * (0.9 + 0.2 * sv[..., None])
			sc = (value_noise((H, W), 40, 9 + slot) > 0.62)[..., None]
			col = col * (1 - 0.35 * sc) + hexc(sp["fin_scales"]) * 0.35 * sc
		img[m] = col[m]
		if sp.get("glow_fins"):
			glow[m] = np.maximum(glow[m], edge[..., 0][m])
	# --- parches de color sólido
	for name, (c, r) in PATCH.items():
		x0, x1 = 0.78 + c * 0.11, 0.78 + (c + 1) * 0.11
		y0, y1 = r * 0.08, (r + 1) * 0.08
		m = (U >= x0) & (U < x1) & (V >= y0) & (V < y1)
		col = {"white": np.array([0.97, 0.96, 0.92]), "black": np.array([0.04, 0.04, 0.06]), "glow": C["glow"], "accent": C["accent"], "back": C["back"] * 0.9, "belly": C["belly"]}[name]
		img[m] = col
		if name == "glow":
			glow[m] = 1.0
	rgba = np.concatenate([np.clip(img, 0, 1), (0.5 + 0.5 * glow)[..., None]], axis=2)
	return rgba


# ---------------------------------------------------------------- render de iconos y vista previa

# Fauna que no se pesca y el cazador nocturno (art/fauna/fauna.glb).
FAUNA = {
	"turtle": dict(kind="turtle", top=True, fin_scales="#c9d29a",
		colors=dict(back="#55642f", belly="#d8cf9c", fin="#7d8c5a", tail="#7d8c5a", accent="#7d8c5a", glow="#ffffff"),
		pat=[("scutes", "#2c3318", "#a08a45")]),
	"manta": dict(kind="manta", top=True, flap_fn=lambda p: min(1.0, (abs(p.x) / 0.9) ** 1.4),
		warp=lambda p: Vector((p.x, p.y - 0.28 * (abs(p.x) / 0.9) ** 2, p.z - 0.06 * (abs(p.x) / 0.9) ** 2)),
		colors=dict(back="#1b2333", belly="#e4e8ec", fin="#1b2333", tail="#1b2333", accent="#e4e8ec", glow="#ffffff"),
		pat=[("manta", "#d6dbe1")]),
	"whale": F(L=1.12, y0=0.66, prof=P(H=0.3, W=0.18, peak=0.3, snout=0.7, ped=0.12, nose=0.38, back=0.85, belly=1.1), sides=10, eye=(0.22, -0.25, 0.022, 0.8),
		flap_fn=lambda p: max(0.0, min(1.0, (-0.1 - p.y) / 0.5)) ** 1.5,
		colors=dict(back="#2a3a52", belly="#c6d0d8", fin="#2f4058", tail="#2a3a52", accent="#9aa6b0", glow="#ffffff"),
		pat=[("shade", 0.38), ("grooves", "#8f9ba6"), ("mouth", 0.3, 0.42, "#18222f"), ("spots", "#d9dde0", 14, 0.012, (0.6, 1.0), (0.0, 0.2), 11), ("mottle", "#33465f", 0.08, 0.66, 5)],
		fins=[lambda f: dorsal(f, 0.66, 0.76, 0.05, tip=0.7), lambda f: pectoral(f, 0.3, 0.42, 1.25, -0.55, 0.1), lambda f: flukes(f)]),
	"dolphin": F(L=1.1, y0=0.62, prof=P(H=0.24, W=0.15, peak=0.36, snout=0.9, ped=0.1, nose=0.08), sides=10, eye=(0.16, 0.0, 0.02, 0.7),
		flap_fn=lambda p: max(0.0, min(1.0, (-0.15 - p.y) / 0.45)) ** 1.5,
		colors=dict(back="#5b6f82", belly="#dfe5ea", fin="#56697b", tail="#5b6f82", accent="#aab6c1", glow="#ffffff"),
		pat=[("shade", 0.42)],
		fins=[lambda f: bill(f, 0.09), lambda f: dorsal(f, 0.42, 0.58, 0.16, tip=0.8), lambda f: pectoral(f, 0.3, 0.22, 1.1, -0.5, 0.07), lambda f: flukes(f)]),
	"gull": dict(kind="gull", top=True, flap_fn=lambda p: min(1.0, (abs(p.x) / 0.86) ** 1.3),
		colors=dict(back="#9aa3ad", belly="#f2f2ee", fin="#a3acb6", tail="#1a1a1e", accent="#f2c230", glow="#ffffff"),
		pat=[]),
	"hunter": F(L=1.08, y0=0.7, prof=P(H=0.32, W=0.2, peak=0.3, snout=0.8, ped=0.12, nose=0.36, back=1.1), sides=10, eye=(0.12, 0.42, 0.035, 0.5, "glow"), eye_marker=True,
		colors=dict(back="#0b0c11", belly="#2b2230", fin="#121218", tail="#121218", accent="#3a3440", glow="#ff2a1a"),
		pat=[("scales", "#1a1722", 0.06), ("bars", 5, "#4a0c12", 0.12, 0.3, 0.85, 0.5, (0.45, 0.9)), ("mouth", 0.26, 0.4, "#000000")],
		fins=[lambda f: tail(f, "hetero", 0.34, 0.24), lambda f: dorsal(f, 0.22, 0.75, 0.2, spikes=7, back_h=0.4), lambda f: dorsal(f, 0.6, 0.8, 0.08, side=-1, tip=0.3),
			lambda f: pectoral(f, 0.3, 0.3, 1.0, -0.4, 0.14), lambda f: mouth_teeth(f, 0.24, -1, 6, 0.06, 1.5)]),
}


def flukes(f):
	y = f.y(1.0)
	f.fin([(-0.03, y + 0.02, 0), (0.03, y + 0.02, 0)], [(0.3, y - 0.14, 0), (0.12, y - 0.1, 0), (0, y - 0.06, 0), (-0.12, y - 0.1, 0), (-0.3, y - 0.14, 0)], 1)


def setup_render():
	sc = bpy.context.scene
	sc.render.engine = "BLENDER_EEVEE"
	sc.render.film_transparent = True
	sc.view_settings.view_transform = "Standard"
	world = bpy.data.worlds.new("W")
	world.use_nodes = True
	world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.62, 0.7, 1)
	world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
	sc.world = world
	sun = bpy.data.lights.new("sun", "SUN")
	sun.energy = 3.2
	so = bpy.data.objects.new("sun", sun)
	so.rotation_euler = (math.radians(40), math.radians(-25), math.radians(20))
	sc.collection.objects.link(so)
	cam = bpy.data.cameras.new("cam")
	cam.type = "ORTHO"
	co = bpy.data.objects.new("cam", cam)
	sc.collection.objects.link(co)
	sc.camera = co
	return co


def material_for(img):
	mat = bpy.data.materials.new(img.name)
	mat.use_nodes = True
	nt = mat.node_tree
	bsdf = nt.nodes["Principled BSDF"]
	tex = nt.nodes.new("ShaderNodeTexImage")
	tex.image = img
	nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
	bsdf.inputs["Roughness"].default_value = 0.75
	# brillo: (alfa - 0.5) * 2
	m1 = nt.nodes.new("ShaderNodeMath")
	m1.operation = "MULTIPLY_ADD"
	m1.inputs[1].default_value = 2.0
	m1.inputs[2].default_value = -1.0
	nt.links.new(tex.outputs["Alpha"], m1.inputs[0])
	nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
	nt.links.new(m1.outputs[0], bsdf.inputs["Emission Strength"])
	return mat


def render_icon(obj, cam, path, size, d=(1.0, -0.22, -0.18)):
	bb = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
	lo = Vector((min(p.x for p in bb), min(p.y for p in bb), min(p.z for p in bb)))
	hi = Vector((max(p.x for p in bb), max(p.y for p in bb), max(p.z for p in bb)))
	center = (lo + hi) * 0.5
	d = Vector(d).normalized()  # por defecto de lado, un poco desde delante y desde arriba
	cam.location = center - d * 6
	cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
	cam.data.ortho_scale = max(hi.y - lo.y, (hi.z - lo.z) * size[0] / size[1]) * 1.12
	sc = bpy.context.scene
	sc.render.resolution_x, sc.render.resolution_y = size
	sc.render.filepath = path
	bpy.ops.render.render(write_still=True)


def main():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	cam = setup_render()
	export_set([("f%02d" % i, sp) for i, sp in enumerate(SPECIES)], OUT, "fish.glb", cam, True)
	export_set(list(FAUNA.items()), os.path.join(ROOT, "art", "fauna"), "fauna.glb", cam, False)


def export_set(items, out, glb, cam, icons):
	for d in ("tex", "icons") if icons else ("tex",):
		os.makedirs(os.path.join(out, d), exist_ok=True)
	objs = []
	for name, sp in items:
		f = make(sp)
		obj = f.build(name)
		rgba = paint(f, sp)
		img = bpy.data.images.new(name, TEX, TEX, alpha=True)
		img.pixels = rgba.astype(np.float32).ravel()
		img.filepath_raw = os.path.join(out, "tex", name + ".png")
		img.file_format = "PNG"
		img.save()
		obj.data.materials.append(material_for(img))
		objs.append(obj)
		print("pez", name, len(f.verts), "vértices", len(f.faces), "caras")
	# iconos: un pez a la vez
	for o in objs:
		o.hide_render = True
	for o in objs if icons else []:
		o.hide_render = False
		render_icon(o, cam, os.path.join(out, "icons", o.name + ".png"), (128, 64))
		o.hide_render = True
	contact_sheet(objs, cam, out, not icons)
	bpy.ops.object.select_all(action="DESELECT")
	for o in objs:
		o.hide_render = False
		o.data.materials.clear()
		o.select_set(True)
		if "marker" in o:
			bpy.data.objects[o["marker"]].select_set(True)
	bpy.ops.export_scene.gltf(filepath=os.path.join(out, glb), export_format="GLB", export_materials="NONE", use_selection=True,
		export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_yup=True, export_apply=False)
	bpy.ops.object.delete()


def contact_sheet(objs, cam, out, top=False):
	# vista previa grande: 5 columnas de 320x160
	cols, cw, ch = min(5, len(objs)), 320, 160
	rows = (len(objs) + cols - 1) // cols
	sheet = np.zeros((rows * ch, cols * cw, 4), np.float32)
	sheet[..., :3] = (0.16, 0.24, 0.3)
	sheet[..., 3] = 1
	tmp = os.path.join(out, "_tmp.png")
	for i, o in enumerate(objs):
		o.hide_render = False
		render_icon(o, cam, tmp, (cw, ch), (0.8, -0.3, -0.7) if top else (1.0, -0.22, -0.18))
		o.hide_render = True
		im = bpy.data.images.load(tmp, check_existing=False)
		px = np.array(im.pixels[:], np.float32).reshape(ch, cw, 4)
		bpy.data.images.remove(im)
		r, c = rows - 1 - i // cols, i % cols
		cell = sheet[r * ch:(r + 1) * ch, c * cw:(c + 1) * cw]
		a = px[..., 3:4]
		cell[..., :3] = cell[..., :3] * (1 - a) + px[..., :3] * a
	os.remove(tmp)
	img = bpy.data.images.new("sheet", cols * cw, rows * ch, alpha=False)
	img.pixels = sheet.ravel()
	img.filepath_raw = os.path.join(out, "preview.png")
	img.file_format = "PNG"
	img.save()


if __name__ == "__main__":  # make_props.py lo importa para reutilizar el render
	main()
