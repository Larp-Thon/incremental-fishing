# Genera los props del juego en Blender: medusas, fusil con la mano del buzo, lanza, estación, módulos y peana de trofeo.
# Uso (desde la raíz del proyecto):
#   blender --background --factory-startup --python tools/blender/make_props.py -- . [carpeta de renders sueltos]
# Salida: art/props/props.glb (un objeto por prop), art/props/palette.png (paleta compartida) y art/props/preview.png.
#
# Se modela en coordenadas de Godot (+Y arriba, -Z delante, metros) y al final se gira a las de Blender.
# Low-poly facetado: cada cara toma un color de la paleta con uno de 4 tonos al azar (sombreado "pintado").
# Paleta 256x256 en celdas de 8 px. Alfa = 0.5 + 0.5 * brillo, igual que la textura de los peces.
import bpy, bmesh, math, os, sys, random
import numpy as np
from mathutils import Vector, Matrix, Euler

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import make_fish as MF

OUT = os.path.join(MF.ROOT, "art", "props")
SHOTS = os.path.abspath(sys.argv[sys.argv.index("--") + 2]) if "--" in sys.argv and len(sys.argv) > sys.argv.index("--") + 2 else None
CELL, SIZE = 8, 256
GROUPS = SIZE // CELL // 4  # colores por fila (4 tonos cada uno)
TONES = (0.88, 0.95, 1.0, 1.06)

COLORS = {  # nombre: (color, brillo)
	"debug": ("#ff00ff", 0),
	# estación
	"wood": ("#a87a4f", 0), "wood_dark": ("#7a5434", 0), "wood_light": ("#c39463", 0),
	"orange": ("#e8702a", 0), "orange_dark": ("#b4511d", 0), "white": ("#e9e4d6", 0), "white_dark": ("#b9b4a8", 0),
	"roof": ("#b8432f", 0), "steel": ("#bfc5ca", 0), "steel_dark": ("#59616b", 0), "black": ("#1f2228", 0),
	"window": ("#ffd68a", 1), "screen": ("#53e4ff", 1), "amber": ("#ffbe3a", 1), "beacon": ("#ff7a2a", 1), "red_light": ("#ff3b2a", 1),
	"chain": ("#e8702a", 0.6), "rope": ("#d8c49a", 0), "tire": ("#2a2b30", 0), "buoy_red": ("#d8402e", 0),
	"crate_blue": ("#3474a3", 0), "ice": ("#cfeef5", 0), "fish_silver": ("#9fb4c0", 0), "algae": ("#4e7a3a", 0), "barnacle": ("#d6d0bf", 0),
	"glass": ("#7fd4e6", 0.25), "pane": ("#a8dcef", 0.55), "water": ("#3fa6c8", 0.35), "sand": ("#e2cf9a", 0), "plant": ("#5fb04a", 0), "lab": ("#4a5468", 0),
	"liquid": ("#5ff0d0", 1), "trap": ("#e0a830", 0), "net": ("#7d6a4a", 0), "brass": ("#d4a94a", 0),
	"paper": ("#efe6cc", 0), "ink": ("#3a3f4c", 0), "cork": ("#b08a5a", 0), "blanket": ("#3b6ea5", 0), "rug": ("#8a3b3b", 0),
	"map_sea": ("#2c6f8e", 0.15), "map_land": ("#e2cf9a", 0.3),
	# buzo y fusil
	"suit": ("#1e2840", 0), "suit_light": ("#2d3b5a", 0), "glove": ("#161b28", 0), "cuff": ("#e8702a", 0),
	"gun": ("#2a2f38", 0), "grip": ("#e06a26", 0), "band": ("#c9452b", 0), "reel": ("#dfe2e0", 0), "line": ("#f2d24a", 0),
	"computer": ("#30343c", 0), "lcd": ("#7fffd0", 1), "spear": ("#d4d9dd", 0), "spear_tip": ("#eef2f4", 0),
	# medusas
	"jelly_bell": ("#c26be6", 0.15), "jelly_in": ("#f0a8ff", 0.3), "jelly_rim": ("#ff8cf2", 1), "jelly_arm": ("#e483e0", 0.3),
	"jelly_tent": ("#f5c2ff", 0.5), "jelly_core": ("#ffb0f5", 1),
	"glow_bell": ("#5ef2e8", 0.5), "glow_core": ("#c8fff9", 1), "glow_tent": ("#8ff7ff", 0.8),
	# vehículos y sonar
	"sub_yellow": ("#f0c42a", 0), "sub_yellow_dark": ("#b98f18", 0), "headlight": ("#d8f8ff", 1), "sonar_bg": ("#0b3a44", 0.5),
	# decorado del fondo (world.gd puede teñir cada pieza con "tint")
	"coral_pink": ("#ff7399", 0), "coral_orange": ("#ff9a40", 0), "coral_purple": ("#b366e6", 0), "coral_yellow": ("#f2d84d", 0),
	"clam": ("#ebdcc2", 0), "clam_in": ("#f7c9c0", 0), "oyster": ("#737680", 0), "oyster_in": ("#c9c3d6", 0.1),
	"urchin": ("#3a1d4d", 0), "urchin_spine": ("#6a3a90", 0), "kelp": ("#2e7d38", 0), "kelp_light": ("#58a848", 0), "kelp_float": ("#a8a040", 0),
	"rock": ("#5d6168", 0), "rock_dark": ("#464a52", 0), "rock_moss": ("#4f6b48", 0),
	"worm_tube": ("#d6d0bc", 0), "worm_red": ("#ff4d59", 1), "worm_cyan": ("#4dffe6", 1),
	"anemone": ("#cc4099", 0.3), "anemone_tip": ("#ff80cc", 0.8),
	"vent": ("#1f1c1f", 0), "vent_crust": ("#3d2e24", 0), "vent_glow": ("#ff7319", 1), "sulfur": ("#e6c933", 0.3),
	"crystal": ("#d9ccff", 0.45), "crystal_core": ("#ffffff", 1),
	# sitios, notas y materiales recogibles
	"hull": ("#6e5038", 0), "hull_wet": ("#4a3527", 0), "hull_rot": ("#5c4a3a", 0), "rust": ("#8a4a2a", 0), "sail": ("#b9b097", 0),
	"silt": ("#5a5c62", 0), "cave_glow": ("#5cffe0", 1), "stalactite": ("#3a3e47", 0),
	"heart": ("#ff5aa8", 1), "heart_vein": ("#ffd0ea", 1), "heart_root": ("#6a1f48", 0.35),
	"pearl": ("#fffaf0", 0.8), "spine": ("#c27aff", 0.8), "black_pearl": ("#4a55c8", 0.8), "mat_crystal": ("#4dffe6", 1),
	"mat_sulfur": ("#ffe633", 0.9), "abyss": ("#9a5cff", 1), "abyss_dark": ("#2a1650", 0.4),
	# ruinas (zona 7): piedra tallada y glifos que brillan con el rosa del Latido
	"ruin_stone": ("#9a927e", 0), "ruin_dark": ("#6b6456", 0), "ruin_moss": ("#4d6248", 0), "glyph": ("#ff7ac8", 1),
}
NAMES = list(COLORS)
assert len(NAMES) <= (SIZE // CELL) ** 2 // 4, "la paleta no cabe"


def cell_uv(name, tone):
	row, group = divmod(NAMES.index(name), GROUPS)
	return ((group * 4 + tone + 0.5) * CELL / SIZE, (row + 0.5) * CELL / SIZE)


def palette():
	px = np.zeros((SIZE, SIZE, 4))
	px[...] = (1, 0, 1, 0.5)
	for i, name in enumerate(NAMES):
		col, glow = COLORS[name]
		row, group = divmod(i, GROUPS)
		for t, k in enumerate(TONES):
			c = group * 4 + t
			px[row * CELL:(row + 1) * CELL, c * CELL:(c + 1) * CELL] = (*np.clip(MF.hexc(col) * k, 0, 1), 0.5 + 0.5 * glow)
	img = bpy.data.images.new("palette", SIZE, SIZE, alpha=True)
	img.pixels = px.astype(np.float32).ravel()
	img.filepath_raw = os.path.join(OUT, "palette.png")
	img.file_format = "PNG"
	img.save()
	return img


def basis_to(d):  # rotación que lleva +Z a la dirección d
	return Vector((0, 0, 1)).rotation_difference(Vector(d)).to_matrix().to_4x4()


def rot(r):
	return Euler([math.radians(a) for a in r]).to_matrix().to_4x4()


# ---------------------------------------------------------------- malla

class Prop:
	def __init__(self, name, seed=1):
		self.name = name
		self.bm = bmesh.new()
		self.cols = {}  # BMFace -> nombre de color
		self.rng = random.Random(seed)

	def _paint(self, verts, color):
		for f in {f for v in verts for f in v.link_faces}:
			self.cols[f] = color

	def box(self, center, size, color, r=(0, 0, 0), basis=None):
		M = Matrix.Translation(center) @ (basis if basis is not None else rot(r)) @ Matrix.Diagonal((*size, 1))
		self._paint(bmesh.ops.create_cube(self.bm, size=1.0, matrix=M)["verts"], color)

	# Cilindro o cono de a (radio r1) a b (radio r2).
	def cyl(self, a, b, r1, r2=None, color="steel", sides=8, caps=True):
		a, b = Vector(a), Vector(b)
		M = Matrix.Translation((a + b) / 2) @ basis_to(b - a)
		res = bmesh.ops.create_cone(self.bm, cap_ends=caps, cap_tris=False, segments=sides, radius1=r1,
			radius2=r1 if r2 is None else r2, depth=(b - a).length, matrix=M)
		self._paint(res["verts"], color)

	def ball(self, center, radius, color, scale=(1, 1, 1), subdiv=1, r=(0, 0, 0), basis=None):
		M = Matrix.Translation(center) @ (basis if basis is not None else rot(r)) @ Matrix.Diagonal((*scale, 1))
		self._paint(bmesh.ops.create_icosphere(self.bm, subdivisions=subdiv, radius=radius, matrix=M)["verts"], color)

	# Bloque irregular (rocas, cerebro, costras): icosfera con los vértices desplazados, escalada a size.
	# color: nombre o lista (una al azar por cara); top: color de las caras que miran hacia arriba.
	def lump(self, center, size, color, jitter=0.25, subdiv=1, top=None, r=(0, 0, 0), basis=None):
		res = bmesh.ops.create_icosphere(self.bm, subdivisions=subdiv, radius=0.5)
		for v in res["verts"]:
			v.co *= 1 + self.rng.uniform(-jitter, jitter)
		M = Matrix.Translation(center) @ (basis if basis is not None else rot(r)) @ Matrix.Diagonal((*size, 1))
		bmesh.ops.transform(self.bm, matrix=M, verts=res["verts"])
		for f in {f for v in res["verts"] for f in v.link_faces}:
			f.normal_update()
			if top and f.normal.y > 0.55:
				self.cols[f] = top
			else:
				self.cols[f] = self.rng.choice(color) if isinstance(color, list) else color

	# Sólido de revolución alrededor de Y local: perfil [(radio, y)]. color: nombre, lista por tramo o función (tramo, lado).
	def lathe(self, profile, color, sides=10, M=Matrix(), wob=None):
		rings = []
		for i, (rad, y) in enumerate(profile):
			if rad < 1e-6:
				rings.append([self.bm.verts.new(M @ Vector((0, y, 0)))] * sides)
				continue
			ring = []
			for k in range(sides):
				a = 2 * math.pi * k / sides
				rr = rad * (wob(i, k) if wob else 1.0)
				ring.append(self.bm.verts.new(M @ Vector((rr * math.cos(a), y, rr * math.sin(a)))))
			rings.append(ring)
		for i in range(len(rings) - 1):
			for k in range(sides):
				q = list(dict.fromkeys([rings[i][k], rings[i][(k + 1) % sides], rings[i + 1][(k + 1) % sides], rings[i + 1][k]]))
				if len(q) >= 3:
					c = color(i, k) if callable(color) else color[i] if isinstance(color, (list, tuple)) else color
					self.cols[self.bm.faces.new(q)] = c

	# Tubo por una polilínea (tentáculos, gomas, dedos, cadena). color: nombre o función del tramo.
	def tube(self, pts, radii, color, sides=4, closed=False):
		pts = [Vector(p) for p in pts]
		n = len(pts)
		if not isinstance(radii, (list, tuple)):
			radii = [radii] * n
		rings, side = [], None
		for i, p in enumerate(pts):
			d = (pts[(i + 1) % n] - pts[i - 1]) if closed else (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)])
			d.normalize()
			side = d.orthogonal().normalized() if side is None else (side - d * side.dot(d)).normalized()  # sin giros bruscos
			up = d.cross(side)
			if radii[i] < 1e-6:
				rings.append([self.bm.verts.new(p)] * sides)
			else:
				rings.append([self.bm.verts.new(p + (side * math.cos(2 * math.pi * k / sides) + up * math.sin(2 * math.pi * k / sides)) * radii[i]) for k in range(sides)])
		for i in range(n if closed else n - 1):
			a, b = rings[i], rings[(i + 1) % n]
			for k in range(sides):
				q = list(dict.fromkeys([a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]]))
				if len(q) >= 3:
					self.cols[self.bm.faces.new(q)] = color(i) if callable(color) else color

	def ring(self, center, radius, thick, color, axis=(0, 1, 0), segs=12, sides=6):  # toro: salvavidas, defensas, cabos
		M = Matrix.Translation(center) @ basis_to(axis)
		pts = [M @ Vector((radius * math.cos(a), radius * math.sin(a), 0)) for a in (2 * math.pi * i / segs for i in range(segs))]
		self.tube(pts, thick, color, sides, closed=True)

	# Prisma: polígono [(z, y)] extruido a lo largo de X (tejados).
	def prism(self, poly, x0, x1, color):
		a = [self.bm.verts.new((x0, y, z)) for z, y in poly]
		b = [self.bm.verts.new((x1, y, z)) for z, y in poly]
		self.cols[self.bm.faces.new(a)] = color
		self.cols[self.bm.faces.new(list(reversed(b)))] = color
		for i in range(len(poly)):
			j = (i + 1) % len(poly)
			self.cols[self.bm.faces.new([a[i], a[j], b[j], b[i]])] = color

	# Tabla de a a b: "width" a lo largo de "across" (se ortogonaliza) y "thick" en la normal.
	def plank(self, a, b, width, thick, color, across=(0, 1, 0)):
		a, b = Vector(a), Vector(b)
		x = (b - a).normalized()
		y = Vector(across) - x * x.dot(Vector(across))
		y.normalize()
		B = Matrix((x, y, x.cross(y))).transposed().to_4x4()
		self.box((a + b) / 2, ((b - a).length, width, thick), color, basis=B)

	def frame(self, center, size, t, color):  # las 12 aristas de una caja
		c, s = Vector(center), Vector(size)
		for ax in range(3):
			for u in (-1, 1):
				for v in (-1, 1):
					o = [0, 0, 0]
					o[(ax + 1) % 3], o[(ax + 2) % 3] = u * s[(ax + 1) % 3] / 2, v * s[(ax + 2) % 3] / 2
					sz = [t, t, t]
					sz[ax] = s[ax] + t
					self.box(c + Vector(o), sz, color)

	def build(self):
		bm = self.bm
		bmesh.ops.transform(bm, matrix=Matrix.Rotation(math.radians(90), 4, "X"), verts=bm.verts)  # Godot -> Blender
		uv = bm.loops.layers.uv.new("UV")
		for f in bm.faces:
			u = cell_uv(self.cols.get(f, "debug"), self.rng.randrange(4))
			for loop in f.loops:
				loop[uv].uv = u
		mesh = bpy.data.meshes.new(self.name)
		bm.to_mesh(mesh)
		bm.free()
		obj = bpy.data.objects.new(self.name, mesh)
		bpy.context.scene.collection.objects.link(obj)
		print("prop", self.name, len(mesh.vertices), "vértices", len(mesh.polygons), "caras")
		return obj


# ---------------------------------------------------------------- medusas (campana de radio 1: el juego las escala)

def jelly_sting():
	p = Prop("jelly_sting", 3)
	prof = [(0, 0.78), (0.42, 0.72), (0.75, 0.52), (0.95, 0.22), (1.02, -0.02), (0.9, -0.07), (0.62, 0.13), (0.3, 0.25), (0, 0.3)]
	cols = ["jelly_bell"] * 3 + ["jelly_rim"] * 2 + ["jelly_in"] * 3
	p.lathe(prof, cols, 14, wob=lambda i, k: 1 + 0.08 * (-1) ** k if i in (4, 5) else 1.0)  # borde festoneado
	for k in range(4):  # gónadas en herradura, se ven a través de la campana
		a = k * math.pi / 2 + math.pi / 4
		p.ball((0.32 * math.cos(a), 0.45, 0.32 * math.sin(a)), 0.15, "jelly_core", (1, 0.35, 1))
	for k in range(4):  # brazos orales: cintas onduladas que cuelgan del centro
		a = k * math.pi / 2
		ca, sa = math.cos(a), math.sin(a)
		pts = [((0.1 + 0.1 * t) * ca + 0.08 * math.sin(t * 9) * -sa, 0.2 - 1.7 * t, (0.1 + 0.1 * t) * sa + 0.08 * math.sin(t * 9) * ca) for t in np.linspace(0, 1, 9)]
		p.tube(pts, [0.13 * (1 - t) + 0.03 for t in np.linspace(0, 1, 9)], "jelly_arm", 3)
	for k in range(12):  # tentáculos finos desde el borde
		a = 2 * math.pi * (k + 0.5) / 12
		ca, sa = math.cos(a), math.sin(a)
		pts = [((0.92 + 0.12 * t) * ca + 0.1 * math.sin(t * 7 + k) * -sa, -0.03 - 2.3 * t, (0.92 + 0.12 * t) * sa + 0.1 * math.sin(t * 7 + k) * ca) for t in np.linspace(0, 1, 8)]
		p.tube(pts, [0.035 * (1 - t) + 0.006 for t in np.linspace(0, 1, 8)], "jelly_tent", 3)
	return p.build()


def jelly_glow():
	p = Prop("jelly_glow", 4)
	prof = [(0, 0.95), (0.5, 0.86), (0.85, 0.55), (1.0, 0.12), (0.96, -0.1), (0.8, -0.08), (0.5, 0.2), (0, 0.35)]
	p.lathe(prof, ["glow_bell"] * 3 + ["glow_core"] * 2 + ["glow_bell"] * 2, 10, wob=lambda i, k: 1 + 0.06 * (-1) ** k if i in (3, 4) else 1.0)
	for k in range(8):  # canales radiales luminosos por fuera de la campana
		a = 2 * math.pi * k / 8
		pts = [(r * 1.03 * math.cos(a), y, r * 1.03 * math.sin(a)) for r, y in prof[:4]]
		p.tube(pts, 0.022, "glow_core", 3)
	p.ball((0, 0.45, 0), 0.25, "glow_core", (1, 0.8, 1))
	for k in range(8):
		a = 2 * math.pi * (k + 0.5) / 8
		pts = [(0.9 * math.cos(a) + 0.08 * math.sin(t * 6 + k), -0.08 - 1.3 * t, 0.9 * math.sin(a)) for t in np.linspace(0, 1, 6)]
		p.tube(pts, [0.05 * (1 - t) + 0.01 for t in np.linspace(0, 1, 6)], "glow_tent", 3)
	return p.build()


# ---------------------------------------------------------------- lanza y fusil (coordenadas del fusil en harpoon.gd)

def spear():  # origen en la cola, punta hacia -Z
	p = Prop("spear", 6)
	p.cyl((0, 0, 0), (0, 0, -1.0), 0.012, color="spear", sides=6)
	p.box((0, 0, 0.012), (0.03, 0.014, 0.024), "steel_dark")  # cola
	for z in (-0.06, -0.14):  # muescas donde engancha la horquilla
		p.box((0, 0.012, z), (0.014, 0.01, 0.012), "steel_dark")
	p.cyl((0, 0, -0.96), (0, 0, -1.0), 0.016, 0.02, "steel_dark", 6)
	p.cyl((0, 0, -1.0), (0, 0, -1.2), 0.026, 0.0, "spear_tip", 4)
	for s in (1, -1):  # aletas abatibles
		p.cyl((0, 0, -1.1), (0.045 * s, 0.005, -1.02), 0.008, 0.0, "spear_tip", 3)
	return p.build()


def gun_barrel(p, o=Vector()):  # cañón, guía, cabezal y gomas; o = centro del cañón
	p.cyl(o + Vector((0, 0, 0.22)), o + Vector((0, 0, -0.24)), 0.022, color="gun", sides=8)
	p.box(o + Vector((0, 0.024, -0.01)), (0.016, 0.012, 0.47), "steel_dark")  # guía de la lanza
	p.box(o + Vector((0, 0, -0.26)), (0.075, 0.06, 0.05), "black")  # cabezal
	p.cyl(o + Vector((0, 0, 0.22)), o + Vector((0, 0, 0.26)), 0.025, 0.02, "black", 8)  # tope trasero
	for dz, dy in ((0.0, 0.0), (0.03, -0.014)):  # dos gomas tensadas hasta la horquilla
		half = [(0.036, -0.004 + dy, -0.255), (0.046, 0.01 + dy, -0.12), (0.033, 0.04 + dy, 0.04 + dz)]
		p.tube([o + Vector(v) for v in half + [(0, 0.056 + dy, 0.075 + dz)] + [(-x, y, z) for x, y, z in reversed(half)]], 0.008, "band", 5)
		p.cyl(o + Vector((-0.014, 0.056 + dy, 0.075 + dz)), o + Vector((0.014, 0.056 + dy, 0.075 + dz)), 0.005, color="steel", sides=4)


def speargun():  # origen en el centro del cañón; la boca está en z = -0.25 y la lanza descansa sobre la guía
	p = Prop("speargun", 2)
	gun_barrel(p)
	# mecanismo, empuñadura inclinada, gatillo y guardamonte
	p.box((0, -0.035, 0.135), (0.04, 0.05, 0.17), "gun")
	p.box((0, -0.12, 0.185), (0.04, 0.15, 0.058), "grip", (-15, 0, 0))
	p.box((0, -0.075, 0.112), (0.008, 0.035, 0.01), "steel", (20, 0, 0))
	p.tube([(0, -0.062, 0.085), (0, -0.1, 0.09), (0, -0.108, 0.13), (0, -0.098, 0.155)], 0.005, "gun", 4)
	# carrete bajo el cañón, con el sedal amarillo enrollado
	p.box((0, -0.03, -0.04), (0.02, 0.03, 0.03), "gun")
	p.cyl((-0.026, -0.065, -0.04), (0.026, -0.065, -0.04), 0.034, color="reel", sides=10)
	p.cyl((-0.018, -0.065, -0.04), (0.018, -0.065, -0.04), 0.037, color="line", sides=10, caps=False)
	return p.build()


def hand_gun():
	# Mano derecha del buzo con guante agarrando la empuñadura, en coordenadas del fusil; el antebrazo lo pone arms.gd.
	p = Prop("hand_gun", 2)
	C = Vector((0, -0.12, 0.185))
	down = Vector((0, -math.cos(math.radians(15)), math.sin(math.radians(15))))
	fwd = Vector((0, -math.sin(math.radians(15)), -math.cos(math.radians(15))))
	X = Vector((1, 0, 0))

	def g(s, f, x):  # punto de la empuñadura: s hacia abajo, f hacia delante, x hacia la derecha
		return C + down * s + fwd * f + X * x

	p.ball(g(0.005, -0.045, 0.012), 0.05, "glove", (0.8, 1.15, 0.7))  # palma y dorso
	wrap = [(0.03, -0.012), (0.033, 0.02), (0.016, 0.043), (-0.012, 0.043), (-0.028, 0.02), (-0.027, -0.002)]
	for s in (-0.008, 0.02, 0.048):  # corazón, anular y meñique rodean la empuñadura
		p.tube([g(s, f, x) for x, f in wrap], [0.0125, 0.0125, 0.012, 0.011, 0.01, 0.009], "glove", 5)
	p.tube([g(-0.035, -0.012, 0.03), g(-0.035, 0.025, 0.032), Vector((0.012, -0.078, 0.122)), Vector((-0.004, -0.082, 0.11))],
		[0.0125, 0.012, 0.011, 0.009], "glove", 5)  # índice en el gatillo
	p.tube([g(-0.03, -0.035, -0.02), g(-0.052, -0.008, -0.03), g(-0.062, 0.02, -0.028)], [0.014, 0.012, 0.01], "glove", 5)  # pulgar
	print("hand_gun WRIST", tuple(round(v, 4) for v in g(0.05, -0.045, 0.012)))  # harpoon.gd WRIST
	return p.build()


# ---------------------------------------------------------------- estación (las medidas siguen station.gd: colisiones, mapa de andar y poses)
# Cubierta x -6..6, z -8.3..6, superficie a 0.45. Caseta x -4..4, z -8..-2.5, techo por dentro a 3.0, puerta en la pared de proa
# (x -0.55..0.55). Dentro: terminal, estanterías, litera, tablón, mesa del mapa y farol; acuario, laboratorio y almacén son
# módulos aparte (un tramo por nivel) que station.gd coloca contra las paredes.

DECK = 0.45


def wall_window(p, c, size, axis):  # ventana que atraviesa una pared fina: cristal claro por los dos lados y marco
	w, h = size
	if axis == "x":  # pared perpendicular a X
		p.box(c, (0.19, h + 0.12, w + 0.12), "white_dark")
		p.box(c, (0.21, h, w), "pane")
	else:
		p.box(c, (w + 0.12, h + 0.12, 0.19), "white_dark")
		p.box(c, (w, h, 0.21), "pane")


def station():
	p = Prop("station", 5)
	rng = random.Random(7)
	# Flotadores de 15 m con morro, aplastados, con bandas blancas, percebes y algas bajo el agua.
	prof = [(0, -7.5), (0.3, -7.35), (0.55, -6.9), (0.7, -6.3), (0.7, -5.0), (0.7, 5.0), (0.7, 6.3), (0.55, 6.9), (0.3, 7.35), (0, 7.5)]
	cols = ["orange_dark", "orange", "orange", "white", "orange", "white", "orange", "orange", "orange_dark"]
	for x in (-5.4, 5.4):
		p.lathe(prof, cols, 10, Matrix.Translation((x, 0, -1.15)) @ Matrix.Rotation(math.radians(90), 4, "X") @ Matrix.Diagonal((1, 1, 0.8, 1)))
		for i in range(34):
			a = rng.uniform(math.pi * 1.15, math.pi * 1.85)
			pos = Vector((x + 0.69 * math.cos(a), 0.55 * math.sin(a), rng.uniform(-7.0, 5.6)))
			if i % 3:
				p.ball(pos, rng.uniform(0.04, 0.08), "barnacle", (1, 0.6, 1))
			else:
				p.tube([pos, pos + Vector((rng.uniform(-0.1, 0.1), -0.3, 0.05)), pos + Vector((rng.uniform(-0.15, 0.15), -0.6, 0.1))], [0.04, 0.03, 0.0], "algae", 3)
	for z in (-7.2, -3.6, 0.0, 3.6):  # travesaños
		p.box((0, 0.05, z), (10.8, 0.22, 0.3), "steel_dark")
	# Cubierta de tablones.
	p.box((0, 0.24, -1.15), (11.8, 0.16, 14.1), "wood_dark")
	w = 12 / 14
	for i in range(14):
		p.box((-6 + w * (i + 0.5), 0.38, -1.15), (w - 0.05, 0.14, 14.3), rng.choice(["wood", "wood", "wood_light", "wood_dark"]))
	for z in (6.0, -8.3):
		p.box((0, 0.42, z), (12.1, 0.12, 0.14), "white_dark")
	# Barandillas: costados enteros, proa con huecos para la escalerilla (x ±0.7) y la lancha (x 2.4..3.6), popa a los lados de la caseta.
	def rail(a, b, posts):
		a, b = Vector(a), Vector(b)
		for t in np.linspace(0, 1, posts):
			q = a.lerp(b, t)
			p.cyl((q.x, DECK, q.z), (q.x, 1.25, q.z), 0.035, color="steel", sides=6)
		for y, r in ((1.25, 0.03), (0.85, 0.02)):
			p.cyl((a.x, y, a.z), (b.x, y, b.z), r, color="steel", sides=6)
	for x in (-5.9, 5.9):
		rail((x, 0, -8.2), (x, 0, 5.9), 11)
	rail((-5.9, 0, 5.9), (-0.7, 0, 5.9), 5)
	rail((0.7, 0, 5.9), (2.4, 0, 5.9), 2)
	rail((3.6, 0, 5.9), (5.9, 0, 5.9), 3)
	rail((-5.9, 0, -8.2), (-4.0, 0, -8.2), 2)
	rail((4.0, 0, -8.2), (5.9, 0, -8.2), 2)
	# Caseta: paredes finas para que se vea por dentro y por fuera.
	H = 2.55  # alto de las paredes sobre la cubierta
	yc = DECK + H / 2
	p.box((0, yc, -7.925), (8.0, H, 0.15), "white")  # popa
	p.box((-3.925, yc, -5.25), (0.15, H, 5.5), "white")  # izquierda
	p.box((3.925, yc, -5.25), (0.15, H, 5.5), "white")  # derecha
	p.box((-2.275, yc, -2.575), (3.45, H, 0.15), "white")  # proa, a los lados de la puerta
	p.box((2.275, yc, -2.575), (3.45, H, 0.15), "white")
	p.box((0, DECK + 2.1 + (H - 2.1) / 2, -2.575), (1.1, H - 2.1, 0.15), "white")  # dintel
	for x in (-0.6, 0.6):  # marco de la puerta
		p.box((x, DECK + 1.08, -2.575), (0.1, 2.16, 0.2), "wood_dark")
	p.box((0, DECK + 2.14, -2.575), (1.3, 0.1, 0.2), "wood_dark")
	for x in (-4, 4):  # esquinas y zócalo de acero por fuera
		for z in (-8.0, -2.5):
			p.box((x, yc, z), (0.16, H, 0.16), "white_dark")
	for x, z, sx, sz in ((0, -8.01, 8.04, 0.02), (0, -2.49, 8.04, 0.02), (-4.01, -5.25, 0.02, 5.54), (4.01, -5.25, 0.02, 5.54)):
		p.box((x, DECK + 0.15, z), (sx, 0.3, sz), "steel_dark")
	p.box((0, DECK + H - 0.05, -5.25), (7.7, 0.1, 5.2), "wood_light")  # techo por dentro
	for z in (-7.2, -5.9, -4.6, -3.3):
		p.box((0, DECK + H - 0.16, z), (7.7, 0.12, 0.14), "wood_dark")  # vigas
	wall_window(p, (-1.3, DECK + 2.0, -7.925), (0.9, 0.5), "z")
	wall_window(p, (1.3, DECK + 2.0, -7.925), (0.9, 0.5), "z")
	wall_window(p, (-2.4, DECK + 1.75, -2.575), (1.0, 0.6), "z")
	wall_window(p, (2.4, DECK + 1.85, -2.575), (1.0, 0.5), "z")
	wall_window(p, (-3.925, DECK + 1.75, -3.7), (0.8, 0.6), "x")
	for z in (-6.6, -4.4):  # ojos de buey a estribor, sobre el laboratorio
		c = Vector((3.925, DECK + 2.05, z))
		p.cyl(c - Vector((0.11, 0, 0)), c + Vector((0.11, 0, 0)), 0.26, color="brass", sides=10)
		p.cyl(c - Vector((0.12, 0, 0)), c + Vector((0.12, 0, 0)), 0.2, color="pane", sides=10)
	p.prism([(-8.35, DECK + H), (-2.15, DECK + H), (-2.15, DECK + H + 0.14), (-5.25, DECK + H + 1.0), (-8.35, DECK + H + 0.14)], -4.3, 4.3, "roof")
	p.cyl((-2.6, 3.4, -6.9), (-2.6, 4.3, -6.9), 0.14, color="steel_dark", sides=8)  # chimenea
	p.cyl((-2.6, 4.3, -6.9), (-2.6, 4.4, -6.9), 0.2, 0.16, "black", 8)
	p.ring((-3.3, DECK + 1.2, -2.47), 0.3, 0.075, lambda i: "buoy_red" if (i // 3) % 2 == 0 else "white", (0, 0, 1))  # salvavidas
	p.box((0, DECK + 2.45, -2.35), (0.5, 0.18, 0.3), "steel_dark")  # foco sobre la puerta
	p.box((0, DECK + 2.4, -2.2), (0.42, 0.12, 0.02), "headlight")
	# Mástil sobre el tejado con radar, verga con luces, banderín y baliza enjaulada; antena.
	mx, mz, my = 2.6, -5.25, DECK + H + 1.0
	p.cyl((mx, my - 0.2, mz), (mx, my + 6.0, mz), 0.09, 0.06, "steel", 8)
	p.cyl((mx - 0.8, my + 4.4, mz), (mx + 0.8, my + 4.4, mz), 0.04, color="steel", sides=6)
	for x in (mx - 0.8, mx + 0.8):
		p.ball((x, my + 4.4, mz), 0.07, "window")
	p.box((mx, my + 4.95, mz), (0.8, 0.08, 0.14), "white_dark")
	p.box((mx + 0.38, my + 5.45, mz), (0.6, 0.32, 0.02), "orange")
	p.ball((mx, my + 6.15, mz), 0.22, "beacon")
	for k in range(4):
		a = k * math.pi / 2 + math.pi / 4
		p.cyl((mx + 0.26 * math.cos(a), my + 5.95, mz + 0.26 * math.sin(a)), (mx + 0.26 * math.cos(a), my + 6.4, mz + 0.26 * math.sin(a)), 0.012, color="steel_dark", sides=4)
	p.cyl((mx, my + 6.4, mz), (mx, my + 6.46, mz), 0.29, color="steel_dark", sides=8)
	p.cyl((-1.8, my - 0.2, mz), (-1.8, my + 2.6, mz), 0.035, 0.015, "steel_dark", 6)
	p.ball((-1.8, my + 2.65, mz), 0.06, "red_light")

	# ---- Interior
	p.box((0, DECK + 0.006, -5.2), (2.8, 0.012, 2.0), "rug")  # alfombra bajo la mesa del mapa
	# Terminal contra la pared de proa, a la izquierda: mueble, teclado, monitor que mira hacia dentro (-Z) y taburete.
	p.box((-2.4, DECK + 0.38, -2.975), (1.5, 0.76, 0.6), "steel_dark")
	p.box((-2.4, DECK + 0.79, -2.975), (1.6, 0.06, 0.65), "black")
	p.box((-2.4, DECK + 0.55, -3.28), (1.4, 0.06, 0.02), "orange")
	p.box((-2.4, DECK + 0.83, -3.12), (0.72, 0.03, 0.22), "steel_dark")
	for i in range(6):
		for j in range(2):
			p.box((-2.65 + 0.1 * i, DECK + 0.855, -3.18 + 0.1 * j), (0.08, 0.02, 0.07), "screen" if (i, j) in ((5, 1), (0, 0)) else rng.choice(["steel", "steel", "orange"]))
	p.box((-2.4, DECK + 1.25, -2.78), (1.15, 0.75, 0.12), "steel_dark", (8, 0, 0))
	p.box((-2.4, DECK + 1.255, -2.85), (0.98, 0.58, 0.02), "screen", (8, 0, 0))
	p.ball((-1.9, DECK + 1.58, -2.86), 0.03, "red_light")
	p.cyl((-2.4, DECK, -3.8), (-2.4, DECK + 0.55, -3.8), 0.04, color="steel", sides=6)
	p.cyl((-2.4, DECK + 0.55, -3.8), (-2.4, DECK + 0.62, -3.8), 0.22, color="orange", sides=10)
	p.cyl((-2.4, DECK, -3.8), (-2.4, DECK + 0.03, -3.8), 0.2, color="steel_dark", sides=8)
	# Estanterías del almacén a la derecha de la puerta: 2 baldas de 5 huecos (las cajas son el módulo "warehouse").
	for x in (1.62, 3.83):
		p.box((x, DECK + 0.82, -2.9), (0.04, 1.64, 0.5), "wood_dark")
	for y in (0.06, 0.83, 1.6):
		p.box((2.725, DECK + y, -2.9), (2.21, 0.04, 0.5), "wood")
	p.box((2.725, DECK + 0.82, -2.66), (2.21, 1.64, 0.02), "wood_dark")
	# Litera contra la pared izquierda, al fondo, con colchón, manta y almohada; estante encima.
	p.box((-3.4, DECK + 0.22, -6.8), (0.9, 0.44, 2.1), "wood")
	p.box((-3.4, DECK + 0.5, -6.8), (0.84, 0.12, 2.04), "white")
	p.box((-3.38, DECK + 0.58, -6.45), (0.88, 0.06, 1.42), "blanket")
	p.box((-3.4, DECK + 0.6, -7.55), (0.6, 0.12, 0.35), "white_dark")
	p.box((-3.4, DECK + 0.6, -5.78), (0.94, 0.5, 0.06), "wood_dark")  # pie de la litera
	p.box((-3.78, DECK + 1.45, -6.8), (0.2, 0.04, 1.6), "wood_dark")
	for z, c in ((-7.3, "crate_blue"), (-7.0, "orange"), (-6.4, "brass")):
		p.box((-3.76, DECK + 1.55, z), (0.14, 0.16, 0.1), c)
	# Tablón de corcho en la pared izquierda (las hojas son note_paper).
	p.box((-3.83, DECK + 1.25, -4.95), (0.04, 0.82, 1.14), "wood_dark")
	p.box((-3.81, DECK + 1.25, -4.95), (0.04, 0.72, 1.04), "cork")
	# Mesa del mapa en el centro con la carta de los anillos (los puntos de las boyas los pone station.gd).
	p.box((0, DECK + 0.82, -5.2), (1.6, 0.06, 1.0), "wood")
	for x in (-0.7, 0.7):
		for z in (-5.62, -4.78):
			p.box((x, DECK + 0.4, z), (0.08, 0.8, 0.08), "wood_dark")
	p.cyl((0, DECK + 0.85, -5.2), (0, DECK + 0.856, -5.2), 0.46, color="map_sea", sides=24)
	for r in (0.055, 0.117, 0.18, 0.243, 0.305, 0.383, 0.455):  # bordes de los anillos (110, 235... 900 m a escala)
		p.ring((0, DECK + 0.858, -5.2), r, 0.004, "map_land", (0, 1, 0), 24, 3)
	p.box((0, DECK + 0.865, -5.2), (0.03, 0.012, 0.03), "orange")
	p.cyl((0.6, DECK + 0.85, -5.5), (0.6, DECK + 0.95, -5.5), 0.05, color="brass", sides=6)  # compás
	# Farol del techo.
	p.cyl((0, DECK + H - 0.1, -5.2), (0, DECK + 2.2, -5.2), 0.01, color="chain", sides=3)
	p.cyl((0, DECK + 2.2, -5.2), (0, DECK + 2.25, -5.2), 0.16, 0.08, "brass", 8)
	p.ball((0, DECK + 2.05, -5.2), 0.12, "window")
	p.cyl((0, DECK + 1.9, -5.2), (0, DECK + 1.93, -5.2), 0.12, color="brass", sides=8)
	# Perchero junto a la puerta con un gorro.
	p.cyl((0.9, DECK, -3.0), (0.9, DECK + 1.7, -3.0), 0.03, color="wood_dark", sides=6)
	p.ball((0.9, DECK + 1.72, -3.0), 0.12, "orange", (1, 0.6, 1))

	# ---- Cubierta y muelle de proa
	# Soporte del vehículo (el scooter o el minisubmarino comprado va encima).
	for z in (0.9, 2.1):
		p.box((-3.5, DECK + 0.2, z), (0.9, 0.4, 0.12), "steel_dark")
		p.box((-3.5, DECK + 0.42, z), (0.6, 0.06, 0.16), "tire")
	p.box((-3.5, DECK + 0.03, 1.5), (1.4, 0.06, 1.6), "steel_dark")
	# Postes de entrega con franjas ámbar, viga con luces y gancho.
	for x in (-1.4, 1.4):
		p.box((x, 1.85, 5.75), (0.2, 2.8, 0.2), "black")
		for i in range(5):
			p.box((x, 0.75 + 0.55 * i, 5.75), (0.22, 0.25, 0.22), "amber")
	p.box((0, 3.3, 5.75), (3.3, 0.26, 0.26), "black")
	for i in range(5):
		p.ball((-1.0 + 0.5 * i, 3.15, 5.75), 0.06, "amber")
	p.cyl((0, 3.17, 5.75), (0, 2.5, 5.75), 0.015, color="rope", sides=4)
	p.box((0, 2.45, 5.75), (0.1, 0.14, 0.07), "orange")
	p.tube([(0, 2.38, 5.75), (0, 2.24, 5.75), (0.06, 2.17, 5.75), (0.11, 2.23, 5.75)], 0.02, "steel", 4)
	# Escalerilla al agua.
	for x in (-0.35, 0.35):
		p.tube([(x, 1.15, 5.85), (x, 1.22, 6.02), (x, 0.45, 6.12), (x, -1.9, 6.32)], 0.03, "steel", 6)
	for i in range(7):
		y = 0.25 - 0.33 * i
		z = 6.12 + (0.45 - y) * 0.2 / 2.35
		p.cyl((-0.35, y, z), (0.35, y, z), 0.022, color="steel", sides=5)
	# Cajón de entrega: caja azul abierta con hielo y peces.
	cx, cz = -3.0, 4.2
	p.box((cx, 0.5, cz), (2.2, 0.1, 1.0), "crate_blue")
	for s in (-1, 1):
		p.box((cx, 0.8, cz + s * 0.47), (2.2, 0.7, 0.06), "crate_blue")
		p.box((cx + s * 1.07, 0.8, cz), (0.06, 0.7, 1.0), "crate_blue")
	p.box((cx, 0.95, cz + 0.505), (2.0, 0.08, 0.02), "white")
	p.box((cx, 0.98, cz), (2.08, 0.08, 0.88), "ice")
	for i in range(5):
		p.ball((cx - 0.75 + 0.37 * i, 1.05, cz + rng.uniform(-0.2, 0.2)), 0.2, "fish_silver", (1.3, 0.3, 0.45), 1, (0, rng.uniform(-40, 40), 0))
	# Bolardo y cabo de la lancha; barriles; rollos de cabo.
	p.cyl((2.2, DECK, 5.6), (2.2, DECK + 0.35, 5.6), 0.09, color="black", sides=8)
	p.cyl((2.2, DECK + 0.35, 5.6), (2.2, DECK + 0.4, 5.6), 0.13, color="black", sides=8)
	p.tube([(2.2, DECK + 0.3, 5.6), (2.3, DECK + 0.2, 6.1), (2.2, 0.35, 6.9), (2.1, 0.45, 7.0)], 0.02, "rope", 4)
	for z, col in ((3.5, "crate_blue"), (4.15, "orange")):
		p.lathe([(0, DECK), (0.27, DECK), (0.31, DECK + 0.15), (0.31, DECK + 0.55), (0.27, DECK + 0.7), (0, DECK + 0.7)], [col, "steel_dark", col, "steel_dark", col], 10, Matrix.Translation((4.1, 0, z)))
	for k, rr in enumerate((0.32, 0.24)):
		p.ring((4.9, 0.5 + 0.08 * k, -7.4), rr, 0.06, "rope", (0, 1, 0), 12, 5)
	# Defensas en los costados.
	for x in (-6.15, 6.15):
		for z in (-6.0, -2.0, 2.0):
			p.ring((x, 0.15, z), 0.22, 0.09, "tire", (1, 0, 0), 10, 5)
			p.cyl((x * 0.96, 0.38, z), (x * 0.96, 0.85, z), 0.015, color="rope", sides=4)
	# Cadena luminosa hasta el fondo (19 m), eslabones alternos.
	link = [(0, 0.17), (0.07, 0.12), (0.07, -0.12), (0, -0.17), (-0.07, -0.12), (-0.07, 0.12)]
	for i in range(73):
		y = -0.1 - 0.26 * i
		M = Matrix.Translation((0, y, 0)) @ Matrix.Rotation(math.pi / 2 * (i % 2), 4, "Y")
		p.tube([M @ Vector((a, b, 0)) for a, b in link], 0.022, "chain", 3, closed=True)
	return p.build()


def station_door():  # hoja de la puerta: origen en la bisagra (abajo), se extiende hacia +X; station.gd la gira
	p = Prop("station_door", 13)
	p.box((0.55, 1.05, 0), (1.08, 2.08, 0.06), "wood_dark")
	for y in (0.45, 1.05, 1.7):
		p.box((0.55, y, 0), (0.98, 0.08, 0.075), "wood")
	for s in (-1, 1):
		c = Vector((0.55, 1.45, 0.035 * s))
		p.cyl(c, c + Vector((0, 0, 0.02 * s)), 0.17, color="brass", sides=10)
		p.cyl(c, c + Vector((0, 0, 0.025 * s)), 0.13, color="pane", sides=10)
		p.ball((0.95, 1.0, 0.05 * s), 0.04, "brass")
	return p.build()


def lancha():  # bote de 3 m con fueraborda; origen en la línea de flotación, proa hacia -Z
	p = Prop("lancha", 14)
	p.box((0, -0.1, 0.15), (1.1, 0.1, 2.5), "white")
	for s in (-1, 1):
		p.box((0.58 * s, 0.17, 0.15), (0.08, 0.55, 2.5), "white")
		p.box((0.625 * s, 0.3, 0.15), (0.01, 0.08, 2.5), "orange")
		p.box((0.58 * s, 0.46, 0.15), (0.12, 0.04, 2.5), "wood_dark")
	p.box((0, 0.17, 1.38), (1.24, 0.55, 0.08), "white")
	p.prism([(-1.1, -0.15), (-1.1, 0.48), (-1.75, 0.52)], -0.62, 0.62, "white")
	p.box((0, -0.03, 0.15), (1.0, 0.04, 2.4), "wood")
	for z in (-0.45, 0.65):
		p.box((0, 0.25, z), (1.1, 0.05, 0.26), "wood")
	p.box((0, 0.55, 1.55), (0.3, 0.36, 0.34), "black")  # fueraborda
	p.box((0, 0.75, 1.55), (0.32, 0.06, 0.36), "orange")
	p.cyl((0, 0.4, 1.6), (0, -0.4, 1.6), 0.04, color="black", sides=6)
	p.box((0, -0.42, 1.66), (0.04, 0.18, 0.14), "steel_dark")
	p.tube([(0, 0.6, 1.4), (0, 0.62, 1.05)], 0.02, "steel", 4)  # caña
	p.ring((0, 0.45, -1.6), 0.06, 0.015, "steel", (1, 0, 0), 8, 3)
	return p.build()


def note_paper():  # hoja del diario clavada al corcho: mira a +X, origen en la superficie
	p = Prop("note_paper", 15)
	p.box((0.003, 0, 0), (0.006, 0.26, 0.19), "paper")
	for k in range(5):
		p.box((0.0065, 0.07 - 0.035 * k, -0.01), (0.002, 0.008, 0.13 if k % 2 else 0.15), "ink")
	p.ball((0.012, 0.1, 0), 0.012, "red_light")
	return p.build()


# Módulos de la estación, un tramo por nivel; origen en el suelo de la caseta.

def aquarium():  # tramo de tanque de 1.5 m contra la pared de popa; el frente abierto mira a +Z (los peces van dentro)
	p = Prop("aquarium", 8)
	p.box((0, 0.35, 0), (1.5, 0.7, 0.55), "wood_dark")
	p.box((0, 0.36, 0.276), (1.36, 0.56, 0.01), "wood")
	p.box((0, 1.15, -0.25), (1.46, 0.86, 0.04), "water")  # fondo
	for x in (-0.73, 0.73):
		p.box((x, 1.15, 0), (0.04, 0.86, 0.5), "water")
	p.box((0, 0.75, 0), (1.46, 0.08, 0.5), "sand")
	p.frame((0, 1.15, 0), (1.5, 0.9, 0.54), 0.03, "steel_dark")
	p.box((0, 1.62, 0), (1.5, 0.05, 0.54), "steel_dark")
	rng = random.Random(8)
	for i in range(5):
		x = rng.uniform(-0.6, 0.6)
		p.cyl((x, 0.79, -0.15), (x + rng.uniform(-0.05, 0.05), 0.79 + rng.uniform(0.2, 0.5), -0.17), 0.035, 0.0, "plant", 4)
	p.lump((0.35, 0.85, -0.1), (0.25, 0.15, 0.18), "rock")
	p.ball((-0.3, 0.8, 0.05), 0.07, "clam", (1, 0.5, 1))
	return p.build()


def lab():  # tramo de banco de 1.2 m a lo largo de Z contra la pared de estribor; el frente mira a -X
	p = Prop("lab", 9)
	p.box((0, 0.42, 0), (0.7, 0.84, 1.2), "lab")
	p.box((0, 0.87, 0), (0.74, 0.05, 1.24), "white_dark")
	for z in (-0.3, 0.3):
		for y in (0.25, 0.6):
			p.box((-0.355, y, z), (0.02, 0.26, 0.5), "steel_dark")
			p.box((-0.37, y, z), (0.02, 0.03, 0.12), "brass")
	p.cyl((0.1, 0.9, -0.3), (0.1, 0.96, -0.3), 0.14, color="steel_dark", sides=8)  # cultivo luminoso
	p.cyl((0.1, 0.96, -0.3), (0.1, 1.38, -0.3), 0.1, color="liquid", sides=8)
	p.cyl((0.1, 1.38, -0.3), (0.1, 1.42, -0.3), 0.14, color="steel_dark", sides=8)
	p.box((0.05, 0.95, 0.25), (0.18, 0.06, 0.22), "black")  # microscopio
	p.cyl((0.05, 0.98, 0.25), (0.05, 1.25, 0.25), 0.03, color="black", sides=6)
	p.cyl((0.05, 1.25, 0.25), (-0.05, 1.32, 0.25), 0.025, color="steel", sides=6)
	for z, c in ((0.0, "glass"), (0.1, "liquid"), (-0.08, "glass")):
		p.cyl((-0.15, 0.895, z), (-0.15, 1.05, z), 0.04, 0.0 if c == "glass" else 0.03, c, 6)
	return p.build()


def radio():  # radio de la caseta (0,35 m): origen en la base, el frente con el dial mira a -Z; station.gd pone el piloto encendido
	p = Prop("radio", 17)
	p.box((0, 0.1, 0), (0.35, 0.2, 0.14), "steel_dark")
	p.frame((0, 0.1, 0), (0.35, 0.2, 0.14), 0.012, "black")
	p.box((-0.07, 0.1, -0.071), (0.16, 0.14, 0.004), "black")  # altavoz con rejilla
	for i in range(5):
		p.box((-0.07, 0.05 + 0.025 * i, -0.075), (0.14, 0.008, 0.004), "steel")
	D = Vector((0.085, 0.125, -0.07))  # dial iluminado con su aguja
	p.cyl(D, D + Vector((0, 0, -0.008)), 0.048, color="black", sides=16)
	p.cyl(D + Vector((0, 0, -0.008)), D + Vector((0, 0, -0.01)), 0.04, color="window", sides=16)
	p.box(D + Vector((0.008, 0.01, -0.012)), (0.004, 0.06, 0.003), "red_light", (0, 0, 0.4))
	for x in (0.045, 0.115):  # perillas
		p.cyl((x, 0.04, -0.07), (x, 0.04, -0.09), 0.016, color="black", sides=8)
	p.box((0.14, 0.04, -0.072), (0.02, 0.02, 0.006), "buoy_red")  # piloto apagado
	p.tube([(-0.12, 0.2, 0), (-0.1, 0.25, 0), (0.1, 0.25, 0), (0.12, 0.2, 0)], 0.012, "black", 4)  # asa
	p.cyl((0.15, 0.2, 0.05), (0.21, 0.52, 0.05), 0.005, color="steel", sides=4)  # antena
	p.ball((0.21, 0.525, 0.05), 0.012, "black")
	return p.build()


def contract_board():  # tablón de encargos de 0,9 x 0,7 m: origen en el centro de la cara de atrás, el corcho mira a -X
	p = Prop("contract_board", 18)
	p.box((-0.02, 0, 0), (0.04, 0.7, 0.9), "wood_dark")
	p.box((-0.03, -0.03, 0), (0.04, 0.58, 0.82), "cork")
	p.box((-0.045, 0.29, 0), (0.02, 0.07, 0.5), "orange")  # cartel de cabecera
	for z in (-0.18, -0.06, 0.06, 0.18):
		p.box((-0.056, 0.29, z), (0.004, 0.03, 0.07), "white")
	return p.build()


def warehouse():  # una caja del almacén para un hueco de las estanterías (origen en la balda)
	p = Prop("warehouse", 11)
	p.box((0, 0.17, 0), (0.38, 0.34, 0.36), "wood")
	p.frame((0, 0.17, 0), (0.38, 0.34, 0.36), 0.025, "wood_dark")
	p.box((0, 0.2, 0.185), (0.18, 0.08, 0.01), "white_dark")
	p.ball((0.02, 0.42, -0.02), 0.13, "rope", (1.1, 0.5, 0.8))  # saco encima
	return p.build()


def trophy():  # placa de trofeo en la pared: mira a -X, origen en la pared; el pez va delante
	p = Prop("trophy", 12)
	p.box((-0.03, 0, 0), (0.06, 0.42, 0.56), "wood_dark")
	p.box((-0.065, 0, 0), (0.02, 0.36, 0.5), "wood")
	p.box((-0.08, -0.15, 0), (0.01, 0.06, 0.2), "brass")
	p.cyl((-0.06, 0.0, 0), (-0.12, 0.0, 0), 0.02, color="brass", sides=6)
	return p.build()


def traps():  # nasa colgada por fuera de la borda: origen abajo, el cabo y la boya arriba
	p = Prop("traps", 10)
	for y in (0.05, 0.4, 0.75):
		p.ring((0, y, 0), 0.22, 0.02, "trap", (0, 1, 0), 10, 4)
	for k in range(8):
		a = 2 * math.pi * k / 8
		p.cyl((0.22 * math.cos(a), 0.05, 0.22 * math.sin(a)), (0.22 * math.cos(a), 0.75, 0.22 * math.sin(a)), 0.012, color="net", sides=3)
	p.lathe([(0.22, 0.75), (0.09, 0.6)], "net", 8)  # boca en embudo
	p.lathe([(0, 0.02), (0.22, 0.02)], "net", 8)
	p.tube([(0, 0.75, 0), (-0.05, 1.2, 0), (-0.35, 1.45, 0)], 0.012, "rope", 3)
	p.ball((0.2, 0.9, 0.1), 0.09, "orange")
	return p.build()


# ---------------------------------------------------------------- vehículos y sonar (coordenadas de vehicle.gd y sonar.gd)

def sleeve(p, wrist, elbow, computer=False):  # muñeca del guante, puño naranja y manga del traje hasta el codo
	d = (elbow - wrist).normalized()
	p.cyl(wrist - d * 0.02, wrist + d * 0.06, 0.036, 0.04, "glove", 8)
	p.cyl(wrist + d * 0.06, wrist + d * 0.09, 0.046, color="cuff", sides=8)
	p.cyl(wrist + d * 0.09, elbow, 0.044, 0.06, "suit", 8)
	p.cyl(wrist + d * 0.3, wrist + d * 0.34, 0.052, color="suit_light", sides=8)
	if computer:  # ordenador de buceo sobre la muñeca
		B = basis_to(d)
		up = (B @ Vector((0, 1, 0, 0))).to_3d()
		top = wrist + d * 0.16 + up * 0.048
		p.box(top, (0.055, 0.018, 0.06), "computer", basis=B)
		p.box(top + up * 0.01, (0.04, 0.004, 0.04), "lcd", basis=B)


# Mano enguantada cerrada sobre un mango cilíndrico. c: centro del agarre, A: eje del mango (el índice queda hacia -A),
# P: lado de la palma, F: hacia dónde rodean los dedos, r: radio del mango.
# Sin elbow no lleva manga: el antebrazo lo pone arms.gd. Devuelve la muñeca.
def grip_hand(p, c, A, P, F, r, elbow=None, computer=False):
	A = A.normalized()
	P = (P - A * P.dot(A)).normalized()
	Q = (F - A * F.dot(A) - P * F.dot(P)).normalized()
	B = Matrix((A, P, Q)).transposed().to_4x4()
	p.ball(c + P * (r + 0.026) - Q * 0.012, 0.05, "glove", (1.0, 0.55, 0.95), basis=B)  # palma y dorso
	for s, k in ((-0.031, 1.0), (-0.01, 1.0), (0.011, 0.95), (0.03, 0.85)):  # índice → meñique
		ang = np.linspace(math.radians(25), math.radians(255), 6)
		p.tube([c + A * s + (P * math.cos(a) + Q * math.sin(a)) * (r + 0.011 * k) for a in ang],
			[0.012 * k * (1 - 0.25 * t) for t in np.linspace(0, 1, 6)], "glove", 5)
	ang = np.linspace(math.radians(-15), math.radians(-120), 4)  # pulgar, por el otro lado
	p.tube([c - A * 0.045 + (P * math.cos(a) + Q * math.sin(a)) * (r + 0.012) for a in ang], [0.014, 0.013, 0.011, 0.009], "glove", 5)
	wrist = c + P * (r + 0.03) - Q * 0.055
	if elbow is not None:
		sleeve(p, wrist, elbow, computer)
	return wrist


ARM_UPPER, ARM_FORE = 0.34, 0.36  # arms.gd UPPER y FORE


def arm_upper():  # brazo del traje: origen en el hombro, hasta el codo por -Z
	p = Prop("arm_upper", 17)
	p.cyl((0, 0, 0), (0, 0, -ARM_UPPER), 0.07, 0.06, "suit", 8)
	p.ball((0, 0, -ARM_UPPER), 0.06, "suit")
	p.cyl((0, 0, -0.2), (0, 0, -0.24), 0.068, color="suit_light", sides=8)
	return p.build()


def arm_fore(computer):  # antebrazo: origen en el codo, muñeca en z = -ARM_FORE; el ordenador queda arriba (+Y)
	p = Prop("arm_fore_watch" if computer else "arm_fore", 18)
	sleeve(p, Vector((0, 0, -ARM_FORE)), Vector((0, 0, 0)), computer)
	return p.build()


def glove_open():  # mano izquierda abierta para nadar: origen en la muñeca, dedos hacia -Z, palma hacia -Y, pulgar hacia +X
	p = Prop("glove_open", 19)
	p.ball((0, 0, -0.055), 0.05, "glove", (0.95, 0.4, 1.1))  # palma y dorso
	for i, x in enumerate((-0.03, -0.01, 0.01, 0.03)):  # meñique → índice, juntos y algo curvados hacia la palma
		k = (0.85, 0.95, 1.0, 0.95)[i]
		p.tube([(x * 1.05, 0.0, -0.095), (x * 1.08, -0.004, -0.095 - 0.045 * k), (x * 1.1, -0.016, -0.095 - 0.08 * k)],
			[0.012, 0.011, 0.009], "glove", 5)
	p.tube([(0.035, -0.006, -0.035), (0.058, -0.012, -0.065), (0.068, -0.02, -0.095)], [0.014, 0.012, 0.01], "glove", 5)  # pulgar
	return p.build()


HULL = [(0, -0.6), (0.07, -0.58), (0.11, -0.5), (0.14, -0.38), (0.145, -0.1), (0.145, 0.25), (0.135, 0.42), (0.1, 0.54), (0.05, 0.6), (0, 0.62)]
FORWARD = Matrix.Rotation(math.radians(-90), 4, "X")  # el eje del torno (Y) pasa a mirar hacia -Z


def hull(name, body, dark, sub):  # origen en el centro del casco; morro hacia -Z, hélice en z = 0.6
	p = Prop(name, 13)
	p.lathe(HULL, ["black", "black", dark, body, body, body, "black", "black", "black"], 12, FORWARD)
	for f in (-0.3, 0.1):  # bandas blancas
		p.cyl((0, 0, -f + 0.02), (0, 0, -f - 0.02), 0.149, color="white", sides=12, caps=False)
	p.cyl((0, 0, -0.6), (0, 0, -0.64), 0.06, color="steel", sides=10)  # faro con aro
	p.ball((0, 0, -0.63), 0.045, "headlight", (1, 1, 0.6))
	p.ring((0, 0, 0.6), 0.17, 0.018, "black", (0, 0, 1), 16, 5)  # carenado de la hélice y sus brazos
	p.cyl((0, 0, 0.6), (0, 0, 0.64), 0.17, color="steel_dark", sides=16, caps=False)
	for k in range(4):
		a = k * math.pi / 2 + math.pi / 4
		p.cyl((0.08 * math.cos(a), 0.08 * math.sin(a), 0.53), (0.165 * math.cos(a), 0.165 * math.sin(a), 0.6), 0.01, color="steel_dark", sides=4)
	for s in (-1, 1):  # estabilizadores con punta de color
		p.box((0.2 * s, 0, 0.32), (0.16, 0.016, 0.13), "steel_dark", (0, -12 * s, 0))
		p.box((0.29 * s, 0, 0.34), (0.03, 0.02, 0.11), body)
	p.box((0, 0.19, 0.33), (0.016, 0.1, 0.13), "steel_dark", (14, 0, 0))
	p.box((0, -0.18, 0.33), (0.016, 0.08, 0.12), "steel_dark", (-14, 0, 0))
	p.box((0, 0.148, 0.25), (0.17, 0.02, 0.085), "black")  # marco del indicador de batería (vehicle.gd pinta la barra)
	for s in (-1, 1):  # asas laterales y tornillos del morro
		p.tube([(0.13 * s, 0.03, -0.25), (0.19 * s, 0.03, -0.2), (0.19 * s, 0.03, 0.0), (0.13 * s, 0.03, 0.05)], 0.012, "black", 4)
		p.ball((0.1 * s, 0.07, -0.42), 0.012, "steel")
	if sub:  # minisubmarino: lastres laterales, cúpula de cristal, dos faros más y rejilla
		for s in (-1, 1):
			p.lathe([(0, -0.3), (0.05, -0.27), (0.06, -0.15), (0.06, 0.15), (0.045, 0.25), (0, 0.28)], dark, 8,
				Matrix.Translation((0.2 * s, -0.08, -0.05)) @ FORWARD)
			p.ball((0.2 * s, -0.08, -0.34), 0.03, "headlight")
		p.lathe([(0.1, 0.0), (0.095, 0.04), (0.07, 0.08), (0.0, 0.1)], "glass", 10, Matrix.Translation((0, 0.13, -0.15)))
		for z in (0.0, 0.06, 0.12):
			p.box((0, 0.147, z), (0.2, 0.012, 0.02), "black")
	return p.build()


def scooter():
	return hull("scooter", "orange", "orange_dark", False)


def minisub():
	return hull("minisub", "sub_yellow", "sub_yellow_dark", True)


def scooter_blades():  # buje y tres palas; gira sobre Z
	p = Prop("scooter_blades", 14)
	p.cyl((0, 0, -0.04), (0, 0, 0.05), 0.04, 0.012, "black", 8)
	for k in range(3):
		a = k * 2 * math.pi / 3
		p.box((0.085 * math.cos(a), 0.085 * math.sin(a), 0), (0.13, 0.05, 0.01), "steel", basis=Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(0.4, 4, "X"))
	return p.build()


def scooter_bars():  # manillar, manos del buzo y fusil montado; origen en la cámara
	p = Prop("scooter_bars", 15)
	bar = [(-0.31, -0.27, -0.55), (-0.18, -0.27, -0.56), (-0.08, -0.215, -0.6), (0.08, -0.215, -0.6), (0.18, -0.27, -0.56), (0.31, -0.27, -0.55)]
	p.tube(bar, 0.014, "steel_dark", 6)
	p.cyl((0, -0.215, -0.6), (0, -0.2, -0.7), 0.02, color="black", sides=6)  # pie del manillar
	for s in (-1, 1):
		c = Vector((0.245 * s, -0.27, -0.553))
		p.cyl(c - Vector((0.06 * s, 0, 0)), c + Vector((0.06 * s, 0, 0)), 0.022, color="grip", sides=8)
		p.cyl(c + Vector((0.06 * s, 0, 0)), c + Vector((0.07 * s, 0, 0)), 0.028, color="black", sides=8)
		grip_hand(p, c, Vector((s, 0, 0)), Vector((0, 0.75, 0.66)), Vector((0, 0, -1)), 0.022,
			Vector((0.4 * s, -0.58, -0.08)), computer=s < 0)
	M = Vector((0, -0.17, -0.95))  # vehicle.gd MOUNT: la lanza sale de aquí
	gun_barrel(p, M)
	for z in (-0.12, 0.12):  # soportes al lomo del casco
		p.box(M + Vector((0, -0.03, z)), (0.03, 0.035, 0.04), "black")
	return p.build()


def sonar():  # origen en el centro de la carcasa (sonar.gd la coloca); la pantalla mira a la cámara (+Z)
	p = Prop("sonar", 16)
	p.box((0, 0, 0), (0.2, 0.13, 0.05), "computer")
	p.frame((0, 0, 0), (0.2, 0.13, 0.05), 0.012, "black")
	S = Vector((-0.03, 0.002, 0.026))  # pantalla redonda con anillos, cruz y ecos
	p.cyl(S - Vector((0, 0, 0.002)), S + Vector((0, 0, 0.004)), 0.054, color="black", sides=16)
	p.cyl(S, S + Vector((0, 0, 0.006)), 0.048, color="sonar_bg", sides=16)
	for rr in (0.016, 0.032):
		p.ring(S + Vector((0, 0, 0.007)), rr, 0.0018, "screen", (0, 0, 1), 16, 3)
	p.box(S + Vector((0, 0, 0.007)), (0.092, 0.002, 0.002), "screen")
	p.box(S + Vector((0, 0, 0.007)), (0.002, 0.092, 0.002), "screen")
	for x, y in ((0.02, 0.018), (-0.026, -0.01), (0.008, -0.03)):
		p.ball(S + Vector((x, y, 0.008)), 0.004, "amber")
	for i in range(3):  # botones y piloto
		p.box((0.065, 0.032 - 0.028 * i, 0.027), (0.026, 0.016, 0.008), "orange" if i else "red_light")
	p.box((0.065, -0.05, 0.027), (0.04, 0.012, 0.004), "lcd")
	p.cyl((0, -0.005, -0.025), (0, -0.005, -0.075), 0.045, 0.05, "steel_dark", 12)  # transductor hacia delante
	p.cyl((0, -0.005, -0.075), (0, -0.005, -0.082), 0.05, color="black", sides=12)
	p.cyl((0.085, 0.065, 0), (0.085, 0.215, 0), 0.006, color="steel", sides=4)  # antena con baliza
	p.ball((0.085, 0.225, 0), 0.016, "amber")
	top, bottom = Vector((0, -0.06, 0.0)), Vector((0, -0.2, 0.035))  # mango tipo pistola
	p.cyl(top, bottom, 0.022, color="grip", sides=8)
	p.cyl(bottom, bottom + (bottom - top).normalized() * 0.012, 0.026, color="black", sides=8)
	return p.build()


def camera():  # cámara submarina en carcasa estanca; mismo mango que el sonar (camera.gd usa hand_sonar y su WRIST)
	p = Prop("camera", 19)
	p.box((0, 0, 0), (0.2, 0.12, 0.09), "sub_yellow")
	p.frame((0, 0, 0), (0.2, 0.12, 0.09), 0.01, "sub_yellow_dark")
	p.box((0, 0, 0.046), (0.15, 0.085, 0.004), "lcd")  # pantalla trasera, hacia la cámara
	p.cyl((0, 0.005, -0.045), (0, 0.005, -0.1), 0.05, 0.046, "black", 14)  # puerto del objetivo hacia delante
	p.cyl((0, 0.005, -0.1), (0, 0.005, -0.106), 0.042, color="sonar_bg", sides=14)
	p.ring((0, 0.005, -0.104), 0.046, 0.004, "steel", (0, 0, 1), 14, 3)
	p.cyl((0.1, 0.03, 0), (0.17, 0.12, 0), 0.008, color="steel", sides=4)  # brazo del flash
	p.box((0.17, 0.14, -0.01), (0.05, 0.04, 0.035), "black")
	p.box((0.17, 0.14, -0.029), (0.04, 0.03, 0.004), "headlight")
	p.box((-0.07, 0.068, 0), (0.03, 0.016, 0.03), "red_light")  # disparador
	top, bottom = Vector((0, -0.06, 0.0)), Vector((0, -0.2, 0.035))  # mango tipo pistola, como el del sonar
	p.cyl(top, bottom, 0.022, color="grip", sides=8)
	p.cyl(bottom, bottom + (bottom - top).normalized() * 0.012, 0.026, color="black", sides=8)
	return p.build()


def hand_sonar():  # mano derecha en el mango del sonar, en coordenadas del sonar; el antebrazo lo pone arms.gd
	p = Prop("hand_sonar", 16)
	top, bottom = Vector((0, -0.06, 0.0)), Vector((0, -0.2, 0.035))
	wrist = grip_hand(p, (top + bottom) / 2, bottom - top, Vector((0.55, 0, 0.83)), Vector((0, 0, -1)), 0.022)
	print("hand_sonar WRIST", tuple(round(v, 4) for v in wrist))  # sonar.gd WRIST
	return p.build()


# ---------------------------------------------------------------- decorado del fondo (origen en el suelo)
# Los unitarios (rocas, fumarola, cristales) caben en una caja de 1 x 1 x 1 sobre el suelo y world.gd los escala
# a su tamaño, como hacía con las primitivas. El resto tiene su tamaño natural.

def branch(p, a, d, length, radius, depth, color, flat=False):  # rama de coral que se bifurca
	rng = p.rng
	b = a + d * length
	p.tube([a, (a + b) / 2 + Vector((rng.uniform(-1, 1), 0, rng.uniform(-1, 1))) * length * 0.1, b], [radius, radius * 0.85, radius * 0.7], color, 4)
	if depth == 0:
		p.ball(b, radius * 0.9, color)
		return
	for s in (-1, 1):
		axis = Vector((0, 0, 1)) if flat else d.cross(Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1)))).normalized()
		nd = (Matrix.Rotation(math.radians(s * rng.uniform(22, 40)), 3, axis) @ d + Vector((0, 0.25, 0))).normalized()
		branch(p, b, nd, length * 0.8, radius * 0.75, depth - 1, color, flat)


def coral_a():  # cuerno de ciervo
	p = Prop("coral_a", 30)
	for k in range(3):
		a = k * 2.1
		branch(p, Vector((0.12 * math.cos(a), 0, 0.12 * math.sin(a))), Vector((0.35 * math.cos(a), 1, 0.35 * math.sin(a))).normalized(), 0.55, 0.07, 2, "coral_pink")
	return p.build()


def coral_b():  # abanico
	p = Prop("coral_b", 31)
	branch(p, Vector(), Vector((0, 1, 0)), 0.4, 0.05, 4, "coral_orange", flat=True)
	p.lump((0, 0.05, 0), (0.25, 0.12, 0.2), "coral_orange")
	return p.build()


def coral_c():  # cerebro
	p = Prop("coral_c", 32)
	p.lump((0, 0.3, 0), (1.2, 0.75, 1.05), ["coral_purple", "coral_purple", "coral_pink"], 0.08, 2)
	return p.build()


def coral_d():  # tubos
	p = Prop("coral_d", 33)
	for x, z, h, r in ((0, 0, 1.3, 0.14), (0.25, 0.1, 0.9, 0.12), (-0.2, 0.2, 0.7, 0.11), (0.05, -0.27, 1.0, 0.12), (-0.25, -0.15, 0.5, 0.1)):
		p.lathe([(r * 1.2, 0), (r, 0.2), (r, h), (r * 0.75, h), (r * 0.75, h - 0.25)], ["coral_yellow", "coral_yellow", "coral_orange", "coral_orange"], 8, Matrix.Translation((x, 0, z)))
	return p.build()


def shell_model(name, out, inn):  # concha abierta de 1 m; el material va dentro, en (0, 0.2, 0.05)
	p = Prop(name, 20)
	S = Matrix.Diagonal((1, 1, 0.8, 1))
	ribs = lambda i, k: 1 + 0.07 * (-1) ** k
	dish, inner = [(0, 0.0), (0.25, 0.02), (0.42, 0.08), (0.5, 0.17)], [(0, 0.03), (0.23, 0.05), (0.39, 0.1), (0.47, 0.17)]
	p.lathe(dish, out, 12, S, ribs)
	p.lathe(inner, inn, 12, S)
	hinge = Vector((0, 0.17, -0.4))
	top = Matrix.Translation(hinge) @ Matrix.Rotation(math.radians(-50), 4, "X") @ Matrix.Translation(-hinge) @ Matrix.Translation((0, 0.34, 0)) @ Matrix.Diagonal((1, -1, 1, 1)) @ S
	p.lathe(dish, out, 12, top, ribs)
	p.lathe(inner, inn, 12, top)
	return p.build()


def urchin():
	p = Prop("urchin", 22)
	p.ball((0, 0.4, 0), 0.4, "urchin", (1, 0.85, 1))
	for i in range(30):  # espiral de Fibonacci por la mitad de arriba
		y = 1 - 1.3 * (i + 0.5) / 30
		d = Vector((math.sqrt(1 - y * y) * math.cos(i * 2.4), y, math.sqrt(1 - y * y) * math.sin(i * 2.4)))
		p.cyl(Vector((0, 0.4, 0)) + d * 0.3, Vector((0, 0.4, 0)) + d * 1.0, 0.035, 0.0, "urchin_spine", 3)
	return p.build()


def kelp():  # 10 m: world.gd la escala; prop.gdshader la mece con "sway"
	p = Prop("kelp", 24)
	stem = lambda t: Vector((0.25 * math.sin(t * 2.2), 10 * t, 0.15 * math.sin(t * 3.1)))
	p.tube([stem(t) for t in np.linspace(0, 1, 9)], [0.06, 0.05, 0.05, 0.045, 0.04, 0.035, 0.03, 0.025, 0.015], "kelp", 4)
	p.lump((0, 0.1, 0), (0.5, 0.25, 0.5), "kelp", 0.3)
	for i in range(14):
		c = stem(0.08 + i * 0.065)
		d = Vector((math.cos(i * 2.4), 0, math.sin(i * 2.4)))
		p.ball(c + d * 0.07, 0.07, "kelp_float")
		p.box(c + d * 0.45 + Vector((0, 0.45, 0)), (0.24, 0.02, 1.3), "kelp_light" if i % 2 else "kelp", basis=basis_to(d + Vector((0, 1.1, 0))))
	return p.build()


def rock(name, seed, moss):  # unitaria
	p = Prop(name, seed)
	p.lump((0, 0.5, 0), (1, 1, 1), ["rock", "rock", "rock_dark"], 0.12, 2, "rock_moss" if moss else None)
	if seed % 2:
		p.lump((0.3, 0.2, 0.25), (0.45, 0.4, 0.45), ["rock_dark"], 0.25)
	return p.build()


def worms(name, tip):
	p = Prop(name, 26)
	for x, z, h in ((0, 0, 3.0), (0.35, 0.2, 2.0), (-0.3, 0.3, 1.4), (0.1, -0.4, 2.5)):
		p.cyl((x, 0, z), (x, h, z), 0.12, 0.1, "worm_tube", 6)
		for y in np.arange(0.4, h, 0.6):
			p.ring((x, y, z), 0.115, 0.02, "worm_tube", (0, 1, 0), 8, 3)
		p.ball((x, h + 0.08, z), 0.14, tip)
		for k in range(8):
			a = k * math.pi / 4
			p.cyl((x, h, z), (x + 0.25 * math.cos(a), h + 0.35, z + 0.25 * math.sin(a)), 0.025, 0.01, tip, 3)
	return p.build()


def anemone():
	p = Prop("anemone", 27)
	p.lathe([(0.5, 0), (0.55, 0.1), (0.42, 0.45), (0.5, 0.62), (0.3, 0.68), (0, 0.66)], "anemone", 12)
	for ring_r, n, h in ((0.45, 16, 1.0), (0.25, 8, 0.7)):
		for k in range(n):
			a = 2 * math.pi * (k + 0.5 * (n == 8)) / n
			out = Vector((math.cos(a), 0, math.sin(a)))
			base = Vector((0, 0.64, 0)) + out * ring_r
			p.tube([base, base + out * 0.25 + Vector((0, 0.5 * h, 0)), base + out * 0.5 + Vector((0, 0.9 * h, 0))], [0.06, 0.045, 0.02],
				lambda i: "anemone_tip" if i else "anemone", 4)
	return p.build()


def vent():  # unitaria; la boca se cierra con magma, así que world.gd ya no pone nada encima
	p = Prop("vent", 28)
	rng = p.rng
	prof = [(0.5, 0), (0.42, 0.15), (0.36, 0.35), (0.3, 0.55), (0.24, 0.75), (0.2, 0.92), (0.22, 0.97), (0.15, 1.0), (0.1, 0.94), (0, 0.93)]
	cols = [rng.choice(["vent", "vent", "vent_crust"]) for _ in prof[:-4]] + ["vent_crust", "vent_glow", "vent_glow"]
	p.lathe(prof, cols, 9, wob=lambda i, k: 1 + rng.uniform(-0.15, 0.15))
	# Magma que rebosa: una burbuja aplanada (world.gd estira el modelo en alto) y gotas por el borde.
	p.lump((0, 0.955, 0), (0.22, 0.05, 0.22), "vent_glow", 0.3)
	for k in range(4):
		a = k * 1.6 + 0.4
		p.lump((0.19 * math.cos(a), 0.93, 0.19 * math.sin(a)), (0.07, 0.05, 0.07), "vent_glow", 0.3)
	for k in range(3):  # grietas incandescentes
		a = k * 2.1
		p.tube([(0.45 * math.cos(a), 0.08, 0.45 * math.sin(a)), (0.36 * math.cos(a + 0.2), 0.35, 0.36 * math.sin(a + 0.2)), (0.29 * math.cos(a), 0.6, 0.29 * math.sin(a))], 0.025, "vent_glow", 3)
	for k in range(5):
		a = rng.uniform(0, 2 * math.pi)
		p.lump((0.45 * math.cos(a), 0.1, 0.45 * math.sin(a)), (0.3, 0.2, 0.3), "vent_crust")
	return p.build()


def sulfur():  # depósito de azufre (material de la zona 5, que va encima a 1.2 m)
	p = Prop("sulfur", 29)
	p.lump((0, 0.2, 0), (1.6, 0.6, 1.6), ["vent_crust", "vent"], 0.2)
	for k in range(9):
		a = k * 2.4
		r = 0.25 + 0.04 * k
		c = Vector((r * math.cos(a), 0.3, r * math.sin(a)))
		p.cyl(c, c + Vector((0.2 * math.cos(a), 0.4 + 0.05 * (k % 3), 0.2 * math.sin(a))), 0.09, 0.0, "sulfur", 4)
	return p.build()


def crystal():  # unitaria: aguja central y cristales menores alrededor
	p = Prop("crystal", 35)
	p.cyl((0, 0, 0), (0, 0.82, 0), 0.17, color="crystal", sides=6)
	p.cyl((0, 0.82, 0), (0, 1.0, 0), 0.17, 0.0, "crystal_core", 6)
	for k in range(5):
		a = k * 1.3
		d = Vector((0.5 * math.cos(a), 1, 0.5 * math.sin(a))).normalized()
		b = Vector((0.2 * math.cos(a), 0, 0.2 * math.sin(a)))
		h = 0.3 + 0.07 * k
		p.cyl(b, b + d * h, 0.08, color="crystal", sides=6)
		p.cyl(b + d * h, b + d * (h + 0.1), 0.08, 0.0, "crystal_core", 6)
	p.lump((0, 0.03, 0), (0.7, 0.15, 0.7), "rock_dark", 0.2)
	return p.build()


# ---------------------------------------------------------------- sitios (las medidas siguen las colisiones de world.build_sites)

def wreck():  # pecio del Nereida; origen en el suelo, proa hacia +X, costado de estribor (+Z) partido entre x = -3.5 y 4
	p = Prop("wreck", 50)
	rng = p.rng
	woods = ["hull", "hull", "hull_wet", "hull_rot"]

	def zs(s, y):  # el costado se abre hacia fuera al subir (inclinación 0.18 de las colisiones)
		return s * (3.2 + (y - 3.05) * 0.18)

	def gap(x):  # hueco del costado de estribor
		return -3.5 < x < 4.0

	p.lump((0, 0.3, 0), (24, 1.4, 7.5), ["silt", "rock_dark"], 0.1, 2)  # sedimento que entierra la quilla
	p.box((0, 0.9, 0), (22, 0.6, 5.6), "hull_wet")  # fondo interior (encima de la quilla)
	for s in (-1, 1):
		across = (0, 1, 0.18 * s)
		for j in range(8):
			y = 1.05 + j * 0.57
			x = -11.0
			while x < 11.0:
				x1 = min(x + rng.uniform(2.5, 5.0), 11.0)
				if s > 0 and j >= 2 and x1 > -3.5 and x < 4.0:  # tablas partidas: solo asoma un trozo dentado junto al hueco
					if x < -3.5:
						p.plank((x, y, zs(s, y)), (-3.5 + rng.uniform(0, 0.8), y + rng.uniform(-0.15, 0.15), zs(s, y)), 0.52, 0.16, rng.choice(woods), across)
					if x1 > 4.0:
						p.plank((4.0 - rng.uniform(0, 0.8), y + rng.uniform(-0.15, 0.15), zs(s, y)), (x1, y, zs(s, y)), 0.52, 0.16, rng.choice(woods), across)
				elif rng.random() > 0.05:
					p.plank((x, y, zs(s, y)), (x1 - 0.04, y, zs(s, y)), 0.52, 0.16, "algae" if j == 0 and rng.random() < 0.5 else rng.choice(woods), across)
				x = x1
			# proa: cada hilada se curva hasta la roda
			pts = [(11.0, y, zs(s, y)), (13.6, y + 0.1 + j * 0.02, zs(s, y) * 0.78), (15.8, y + 0.3 + j * 0.05, zs(s, y) * 0.38), (16.9, y + 0.45 + j * 0.07, s * 0.08)]
			for a, b in zip(pts, pts[1:]):
				p.plank(a, b, 0.55, 0.16, rng.choice(woods))
		xs = list(np.linspace(-11.2, 11.0, 12))
		for run in ([x for x in xs if x < -3.5], [x for x in xs if x > 4.0]) if s > 0 else (xs,):  # regala
			p.tube([(x, 5.45, zs(s, 5.45)) for x in run], 0.12, "hull_wet", 4)
		for x in (-9.0, -6.0, -3.0, 0.0, 3.0, 6.0, 9.0):  # cuadernas: se ven por el hueco de estribor
			top = rng.uniform(2.6, 4.4) if s > 0 and gap(x) else 5.3
			p.tube([(x, 1.0, s * 1.2), (x, 1.5, s * 2.6), (x, 3.0, zs(s, 3.0) - s * 0.2), (x, top, zs(s, top) - s * 0.2)], 0.14, "hull_wet", 4)
	p.cyl((16.6, 0.2, 0), (17.6, 6.6, 0), 0.22, 0.18, "hull_wet", 6)  # roda
	p.tube([(17.6, 6.4, 0), (19.8, 7.3, 0)], [0.12, 0.08], "hull_wet", 4)  # bauprés
	for k in range(13):  # espejo de popa
		z = -3.3 + k * 0.55
		p.plank((-11.3, 0.9, z), (-11.3, 5.4 + 0.25 * math.cos(z * 0.5), z), 0.52, 0.18, rng.choice(woods), (0, 0, 1))
	p.box((-11.9, 2.6, 0), (0.5, 3.2, 0.25), "hull_wet", r=(0, 0, 8))  # timón
	for k in range(12):  # cubierta de popa (x de -11 a -1), algunas tablas arrancadas
		z = -3.0 + k * 0.55
		if rng.random() < 0.15:
			continue
		p.plank((-11.0, 5.0, z), (-1.0 - rng.uniform(0, 1.2), 5.0, z), 0.5, 0.18, rng.choice(woods), (0, 0, 1))
	p.box((-8, 6.8, 0), (5, 3, 4), "hull_rot")  # camarote
	p.prism([(-2.3, 8.25), (0, 8.9), (2.3, 8.25)], -10.7, -5.3, "hull_wet")  # tejado
	for x in (-9.3, -8.0, -6.7):  # ojos de buey del lado del farol
		p.ring((x, 7.0, 2.03), 0.32, 0.07, "brass", (0, 0, 1), 10, 4)
		p.cyl((x, 7.0, 1.98), (x, 7.0, 2.05), 0.28, color="window", sides=8)
	p.box((-10.53, 6.5, 0), (0.08, 2.0, 1.1), "black")  # puerta abierta
	p.tube([(-5.4, 7.6, 2.05), (-5.3, 7.6, 2.4), (-5.2, 7.2, 2.4)], 0.03, "rust", 4)  # brazo del farol
	p.cyl((-5.2, 6.0, 2.2), (-5.2, 6.55, 2.2), 0.17, color="amber", sides=6)
	p.cyl((-5.2, 6.55, 2.2), (-5.2, 6.8, 2.2), 0.2, 0.06, "brass", 6)
	p.cyl((-5.2, 5.92, 2.2), (-5.2, 6.0, 2.2), 0.2, color="brass", sides=6)
	# mástil caído con su verga y jirones de vela; jarcia floja hasta la regala
	a, b = Vector((5.53, 1.51, 0)), Vector((0.47, 13.49, 0))
	p.cyl(a, b, 0.3, 0.2, "hull_wet", 8)
	y0 = a.lerp(b, 0.75)
	p.cyl(y0 + Vector((0, 0, -4.2)), y0 + Vector((0, 0, 4.2)), 0.13, color="hull_wet", sides=6)
	for k in range(6):
		top = y0 + Vector((0, -0.15, -3.5 + k * 1.3 + rng.uniform(-0.2, 0.2)))
		p.plank(top, top + Vector((rng.uniform(-0.4, 0.4), -rng.uniform(1.2, 3.4), 0)), 1.1, 0.04, "sail" if k % 3 else "algae", (0, 0, 1))
	for s in (-1, 1):
		end = Vector((1.0, 5.45, zs(s, 5.45)))
		p.tube([b.lerp(a, 0.06), b.lerp(a, 0.06).lerp(end, 0.5) + Vector((0, -1.0, 0)), end], 0.03, "rope", 3)
	p.ring(b.lerp(a, 0.12), 0.7, 0.08, "hull_wet", (0.92, 0.39, 0), 10, 4)  # cofa
	# carga desparramada, ancla y cadena por la arena
	for c in [(1.0, 1.2, 1.2), (2.6, 1.2, -0.8), (-1.8, 1.2, 0.6), (6.2, 1.2, 1.6)]:  # barriles
		p.cyl(c, (c[0], 2.2, c[2]), 0.42, color="hull", sides=8)
		for y in (1.45, 1.95):
			p.ring((c[0], y, c[2]), 0.43, 0.04, "rust", (0, 1, 0), 10, 3)
	p.box((8.5, 0.4, 5.6), (1.0, 0.8, 1.0), "hull_rot", r=(0, 30, 12))  # cajón caído fuera
	p.cyl((19.5, 0.0, 3.0), (19.5, 2.4, 3.6), 0.12, color="rust", sides=6)  # caña del ancla, medio enterrada
	p.tube([(18.6, 0.3, 2.6), (19.5, 0.05, 3.0), (20.4, 0.3, 3.4)], 0.1, "rust", 4)
	p.tube([(19.5, 2.4, 3.6), (18.4, 0.3, 3.2), (17.0, 0.2, 2.0), (16.2, 2.2, 0.9)], 0.05, "chain", 4)
	for k in range(80):  # percebes y algas por el casco
		s = rng.choice((-1, 1))
		x, y = rng.uniform(-10.5, 10.5), rng.uniform(1.0, 3.2)
		if s > 0 and gap(x) and y > 2.1:
			continue
		if k % 4:
			p.lump((x, y, zs(s, y) + s * 0.1), (0.25, 0.18, 0.25), "barnacle", 0.3, 0)
		elif not (s > 0 and gap(x)):
			base = Vector((x, 5.5, zs(s, 5.5)))
			p.tube([base, base + Vector((0.1, 0.8, s * 0.2)), base + Vector((-0.1, 1.6, s * 0.1))], [0.08, 0.05, 0.0], "algae", 3)
	return p.build()


SLABS = [(-7.5, -6.0, 0.06, -0.04), (7.5, -6.0, -0.05, 0.07), (-7.5, 6.0, 0.08, 0.03), (7.5, 6.0, -0.03, -0.08)]  # x, z, giro x, giro z (igual en world.gd)


def cave():  # cueva de cristal; origen en el suelo, boca hacia +Z
	p = Prop("cave", 51)
	rng = p.rng

	def fill(center, size, cell, basis=Matrix()):  # rellena una caja con bloques irregulares solapados
		n = [max(1, round(size[i] / cell)) for i in range(3)]
		for i in range(n[0]):
			for j in range(n[1]):
				for k in range(n[2]):
					off = Vector([((q + 0.5) / n[a] - 0.5) * size[a] for a, q in enumerate((i, j, k))])
					sz = [size[a] / n[a] * rng.uniform(1.35, 1.6) for a in range(3)]
					p.lump(Vector(center) + (basis @ off.to_4d()).to_3d(), sz, ["rock", "rock_dark", "rock_dark", "stalactite"], 0.16, 2, "rock_moss" if rng.random() < 0.35 else None,
						basis=basis @ rot((rng.uniform(-15, 15), rng.uniform(0, 360), rng.uniform(-15, 15))))

	for x in (-17.0, 17.0):
		fill((x, 6.0, 0), (4, 18, 28), 5.0)
	fill((0, 6.0, -13.5), (38, 18, 4), 5.0)
	for x, z, rx, rz in SLABS:
		B = Matrix.Rotation(rx, 4, "X") @ Matrix.Rotation(rz, 4, "Z")  # orden YXZ de Godot con y = 0
		c = Vector((x, 12.5, z))
		fill(c, (17, 5, 14), 5.5, B)
		for k in range(9):  # estalactitas y cristales que cuelgan del techo
			top = c + (B @ Vector((rng.uniform(-7.5, 7.5), -2.5, rng.uniform(-6, 6), 1))).to_3d()
			if k % 3:
				p.cyl(top + Vector((0, 0.4, 0)), top - Vector((0, rng.uniform(1.2, 3.2), 0)), rng.uniform(0.3, 0.6), 0.0, "stalactite", 5)
			else:
				d = Vector((rng.uniform(-0.4, 0.4), -1, rng.uniform(-0.4, 0.4))).normalized()
				p.cyl(top + Vector((0, 0.3, 0)), top + d * rng.uniform(1.0, 2.2), 0.2, 0.0, "cave_glow", 6)
	for k in range(30):  # vetas luminosas por dentro de las paredes
		side = rng.choice(("l", "r", "b"))
		if side == "b":
			at, n = Vector((rng.uniform(-13, 13), rng.uniform(1, 9), -11.4)), Vector((0, 0, 1))
		else:
			sx = -1 if side == "l" else 1
			at, n = Vector((sx * 14.9, rng.uniform(1, 9), rng.uniform(-11, 12))), Vector((-sx, 0, 0))
		p.cyl(at - n * 0.4, at + n * rng.uniform(0.5, 1.3) + Vector((0, rng.uniform(-0.3, 0.6), 0)), rng.uniform(0.1, 0.22), 0.0, "cave_glow", 5)
	return p.build()


def heart():  # el Latido: núcleo carnoso con venas y raíces que se hunden en la roca; centro a 5 m (world.gd lo hace latir)
	p = Prop("heart", 52)
	rng = p.rng
	c = Vector((0, 5.0, 0))
	p.lump(c, (5.6, 6.0, 5.6), ["heart"] * 4 + ["heart_root"] * 2 + ["heart_vein"], 0.12, 2)  # caras de vena sueltas
	for k in range(10):  # raíces hacia el suelo
		a = 2 * math.pi * (k + rng.uniform(-0.2, 0.2)) / 10
		d = Vector((math.cos(a), 0, math.sin(a)))
		pts = [c + d * 2.2 + Vector((0, -1.6, 0)), c + d * 3.6 + Vector((0, -3.4, 0)), d * 5.2 + Vector((0, 0.5, 0)), d * 6.8 + Vector((0, -0.3, 0))]
		p.tube(pts, [0.6, 0.45, 0.3, 0.1], "heart_root", 5)
	for k in range(7):  # cuna de roca
		a = 2 * math.pi * k / 7
		p.lump((math.cos(a) * 2.6, 0.8, math.sin(a) * 2.6), (2.6, 1.8, 2.6), ["rock_dark", "rock"], 0.25)
	return p.build()


def note():  # cápsula estanca del Nereida clavada en el fondo; origen en el suelo
	p = Prop("note", 53)
	B = rot((12, 0, -8))
	axis = (B @ Vector((0, 1, 0, 0))).to_3d()

	def at(y):
		return axis * y

	p.lump((0, 0.05, 0), (0.7, 0.2, 0.7), "silt", 0.2)
	p.cyl(at(0.0), at(0.75), 0.13, color="steel_dark", sides=8)
	p.cyl(at(0.2), at(0.6), 0.135, color="amber", sides=8)  # ventana con el diario dentro
	for y in (0.2, 0.6):
		p.ring(at(y), 0.14, 0.025, "brass", axis, 10, 4)
	p.cyl(at(0.75), at(0.86), 0.15, 0.1, "brass", 8)
	p.ring(at(0.92), 0.06, 0.015, "brass", (B @ Vector((1, 0, 0, 0))).to_3d(), 8, 3)  # argolla
	return p.build()


def materials():  # material recogible de cada zona (mat_0..mat_6, índice de world.MATERIALS); unos 0.45 m, centrados en el origen
	out = []
	p = Prop("mat_0", 60)  # perla
	p.ball((0, 0, 0), 0.2, "pearl", subdiv=2)
	out.append(p.build())
	p = Prop("mat_1", 61)  # espinas de erizo
	for d, l in (((0.3, 1, 0.1), 0.5), ((-0.4, 0.8, -0.2), 0.38), ((0.1, 0.7, -0.5), 0.3)):
		d = Vector(d).normalized()
		p.cyl(-d * 0.12, d * l, 0.05, 0.0, "spine", 5)
	p.ball((0, -0.05, 0), 0.1, "urchin")
	out.append(p.build())
	p = Prop("mat_2", 62)  # perla negra
	p.ball((0, 0, 0), 0.2, "black_pearl", subdiv=2)
	out.append(p.build())
	p = Prop("mat_3", 63)  # cristal
	o = Vector((0, -0.15, 0))
	for d, l in (((0, 1, 0), 0.42), ((0.6, 0.7, 0.2), 0.3), ((-0.5, 0.75, -0.3), 0.26)):
		d = Vector(d).normalized()
		p.cyl(o, o + d * l, 0.07, color="mat_crystal", sides=6)
		p.cyl(o + d * l, o + d * (l + 0.1), 0.07, 0.0, "crystal_core", 6)
	out.append(p.build())
	p = Prop("mat_4", 64)  # pepita de azufre
	p.lump((0, 0, 0), (0.38, 0.3, 0.34), "mat_sulfur", 0.3, 1)
	for k in range(5):
		a = k * 1.3
		p.cyl((0.1 * math.cos(a), 0.05, 0.1 * math.sin(a)), (0.2 * math.cos(a), 0.22, 0.2 * math.sin(a)), 0.06, 0.0, "mat_sulfur", 4)
	out.append(p.build())
	p = Prop("mat_5", 65)  # fragmento abisal: astilla oscura con el núcleo encendido
	p.cyl((0, -0.25, 0), (0, 0.0, 0), 0.0, 0.15, "abyss_dark", 5)
	p.cyl((0, 0.0, 0), (0, 0.3, 0), 0.15, 0.0, "abyss", 5)
	p.ball((0, 0.0, 0), 0.08, "crystal_core")
	out.append(p.build())
	out.append(relic())
	return out


# ---------------------------------------------------------------- ruinas (zona 7, más allá del Latido)

def ruin_column(name, seed, broken):  # unitaria (1 m): world.gd la estira en alto; plinto, fuste estriado con banda de glifos y capitel
	p = Prop(name, seed)
	rng = p.rng
	p.box((0, 0.03, 0), (1.0, 0.06, 1.0), "ruin_dark")
	p.cyl((0, 0.06, 0), (0, 0.1, 0), 0.46, 0.4, "ruin_stone", 12)
	top = rng.uniform(0.5, 0.75) if broken else 0.9
	p.lathe([(0, 0.1), (0.36, 0.1), (0.34, top), (0, top)], "ruin_stone", 16, wob=lambda i, k: 1.0 - 0.09 * (k % 2))  # estrías
	band = 0.42 if broken else 0.55
	p.cyl((0, band, 0), (0, band + 0.035, 0), 0.355, color="glyph", sides=16)
	if broken:  # rotura irregular y tambores caídos al pie
		for k in range(5):
			a = k * 1.3
			p.lump((0.2 * math.cos(a), top, 0.2 * math.sin(a)), (0.3, rng.uniform(0.04, 0.12), 0.3), ["ruin_stone", "ruin_dark"], 0.3)
		for k in range(2):
			a = rng.uniform(0, 2 * math.pi)
			c = Vector((0.9 * math.cos(a), 0.08, 0.9 * math.sin(a)))
			d = Vector((-math.sin(a), 0, math.cos(a))) * 0.3
			p.cyl(c - d, c + d, 0.34, color="ruin_stone", sides=10)
	else:
		p.cyl((0, top, 0), (0, top + 0.04, 0), 0.36, 0.48, "ruin_stone", 12)
		p.box((0, 0.97, 0), (1.05, 0.06, 1.05), "ruin_stone")
	for k in range(4):  # musgo en la base
		a = k * 1.7 + 0.3
		p.lump((0.45 * math.cos(a), 0.05, 0.45 * math.sin(a)), (0.3, 0.06, 0.3), "ruin_moss", 0.3)
	return p.build()


def ruin_block(seed=82):  # unitaria: sillar tallado con glifos en una cara y una esquina rota
	p = Prop("ruin_block", seed)
	p.box((0, 0.5, 0), (1.0, 1.0, 1.0), "ruin_stone")
	p.box((0, 0.94, 0), (1.04, 0.12, 1.04), "ruin_dark")  # moldura
	for k in range(6):  # glifos de la cara +Z
		x, y = -0.3 + (k % 3) * 0.3, 0.3 + (k // 3) * 0.32
		p.box((x, y, 0.5), (0.12 if k % 2 else 0.06, 0.16, 0.03), "glyph")
	p.lump((0.42, 0.9, -0.42), (0.35, 0.3, 0.35), "ruin_dark", 0.3)
	p.lump((0, 1.0, 0), (0.7, 0.06, 0.7), "ruin_moss", 0.4)
	return p.build()


def ruin_arch():  # arco de 8 m a tamaño real (no se escala ni choca): dos pilares, dovelas y clave con glifo
	p = Prop("ruin_arch", 83)
	rng = p.rng
	for sx in (-1, 1):
		p.box((sx * 3.4, 0.25, 0), (1.8, 0.5, 1.8), "ruin_dark")
		for j in range(5):  # sillares del pilar, un poco desplazados
			p.box((sx * 3.4 + rng.uniform(-0.05, 0.05), 0.5 + 1.1 * j + 0.55, rng.uniform(-0.05, 0.05)), (1.3, 1.05, 1.3), rng.choice(["ruin_stone", "ruin_stone", "ruin_dark"]))
		p.box((sx * 3.4, 6.15, 0), (1.6, 0.3, 1.6), "ruin_stone")  # imposta
	n = 9
	for k in range(n):  # dovelas sobre un semicírculo de radio 3,4
		a = math.pi * (k + 0.5) / n
		c = Vector((3.4 * math.cos(a), 6.3 + 3.4 * math.sin(a), 0))
		p.box(c, (1.15, 1.1, 1.2), "glyph" if k == n // 2 else rng.choice(["ruin_stone", "ruin_dark"]), r=(0, 0, math.degrees(a) - 90))
	for k in range(6):  # algas colgando y musgo
		x = rng.uniform(-3.5, 3.5)
		top = 6.3 + math.sqrt(max(0.0, 3.4 * 3.4 - x * x)) - 0.4
		p.tube([(x, top, 0.5), (x + 0.1, top - 0.8, 0.6), (x - 0.1, top - 1.6, 0.55)], [0.07, 0.05, 0.0], "ruin_moss", 3)
	for sx in (-1, 1):
		p.lump((sx * 3.4, 0.5, 0.9), (1.0, 0.4, 0.6), "ruin_moss", 0.3)
	return p.build()


def ruin_head():  # cabeza de estatua de 3 m medio enterrada y ladeada; los ojos brillan con los glifos
	p = Prop("ruin_head", 84)
	B = rot((8, 25, 16))

	def at(x, y, z):
		return (B @ Vector((x, y, z, 1))).to_3d() + Vector((0, 0.6, 0))

	p.box(at(0, 1.2, 0), (2.0, 2.4, 2.0), "ruin_stone", basis=B)  # cara y cráneo
	p.box(at(0, 2.55, 0), (2.3, 0.5, 2.3), "ruin_dark", basis=B)  # tocado
	p.box(at(0, 2.95, 0), (1.5, 0.4, 1.5), "ruin_stone", basis=B)
	p.box(at(0, 1.75, 1.02), (1.8, 0.22, 0.2), "ruin_dark", basis=B)  # cejas
	for sx in (-1, 1):
		p.box(at(sx * 0.45, 1.45, 1.0), (0.42, 0.2, 0.08), "glyph", basis=B)  # ojos
		p.box(at(sx * 1.08, 1.2, 0), (0.18, 0.9, 0.6), "ruin_dark", basis=B)  # orejas
	p.box(at(0, 1.05, 1.12), (0.36, 0.7, 0.3), "ruin_stone", basis=B)  # nariz
	p.box(at(0, 0.5, 1.02), (0.8, 0.12, 0.08), "ruin_dark", basis=B)  # boca
	p.lump((0, 0.25, 0), (3.0, 0.7, 2.8), ["silt", "ruin_moss"], 0.25)  # arena que la entierra
	return p.build()


def ruin_altar():  # pedestal escalonado; el material de la zona va encima, a 1,4 m (carry de la tabla)
	p = Prop("ruin_altar", 85)
	p.box((0, 0.125, 0), (1.7, 0.25, 1.7), "ruin_dark")
	p.box((0, 0.65, 0), (1.1, 0.8, 1.1), "ruin_stone")
	p.box((0, 1.12, 0), (1.4, 0.16, 1.4), "ruin_stone")
	for k in range(4):  # un glifo por cara
		a = k * math.pi / 2
		p.box((0.56 * math.sin(a), 0.7, 0.56 * math.cos(a)), (0.3, 0.36, 0.03), "glyph", r=(0, math.degrees(a), 0))
	p.lump((0.6, 0.3, 0.5), (0.5, 0.25, 0.4), "ruin_moss", 0.3)
	return p.build()


def ruin_tile():  # losas del suelo de la ciudad, medio hundidas en la arena
	p = Prop("ruin_tile", 86)
	rng = p.rng
	for i in range(-1, 2):
		for j in range(-1, 2):
			if rng.random() < 0.2:
				continue
			p.box((i * 1.3 + rng.uniform(-0.08, 0.08), rng.uniform(-0.04, 0.03), j * 1.3 + rng.uniform(-0.08, 0.08)), (1.2, 0.16, 1.2),
				rng.choice(["ruin_stone", "ruin_stone", "ruin_dark", "ruin_moss"]), r=(rng.uniform(-3, 3), rng.uniform(-4, 4), rng.uniform(-3, 3)))
	return p.build()


def relic():  # mat_6, Reliquia: tablilla de piedra con glifos encendidos por las dos caras
	p = Prop("mat_6", 66)
	p.box((0, -0.04, 0), (0.3, 0.3, 0.06), "ruin_stone")
	p.cyl((0, 0.11, -0.03), (0, 0.11, 0.03), 0.15, color="ruin_stone", sides=10)
	for s in (-1, 1):
		for k in range(5):
			x, y = -0.08 + (k % 3) * 0.08, 0.1 - (k // 3) * 0.12
			p.box((x, y, s * 0.032), (0.05 if k % 2 else 0.03, 0.07, 0.01), "glyph")
	return p.build()


def torch():  # linterna de buceo; solo se usa para el icono de la barra de herramientas
	p = Prop("torch", 70)
	p.cyl((0, 0, 0.25), (0, 0, -0.1), 0.07, color="gun", sides=8)
	p.cyl((0, 0, -0.1), (0, 0, -0.2), 0.07, 0.1, "orange", 8)
	p.cyl((0, 0, -0.2), (0, 0, -0.24), 0.1, color="steel_dark", sides=8)
	p.cyl((0, 0, -0.24), (0, 0, -0.245), 0.085, color="headlight", sides=8)
	for z in (0.05, 0.12, 0.19):
		p.ring((0, 0, z), 0.072, 0.012, "grip", (0, 0, 1), 8, 3)
	p.box((0, 0.075, 0.0), (0.03, 0.02, 0.05), "orange")  # interruptor
	return p.build()


# ---------------------------------------------------------------- hitos: uno por zona, grandes y visibles de lejos (origen en el suelo)

def lighthouse():  # faro hundido de 17 m, ladeado sobre sus rocas; la linterna sigue encendida (zona 1)
	p = Prop("lighthouse", 90)
	rng = p.rng
	p.lathe([(2.4, 0), (2.3, 3), (2.1, 6), (1.9, 9), (1.75, 12), (1.65, 13.5), (0, 13.5)], ["white", "roof", "white", "roof", "white", "white_dark"], 10)
	p.cyl((0, 13.5, 0), (0, 13.8, 0), 2.3, color="steel_dark", sides=10)  # galería
	p.ring((0, 14.3, 0), 2.2, 0.06, "steel", (0, 1, 0), 12, 3)
	for k in range(8):
		a = k * math.pi / 4
		p.cyl((2.2 * math.cos(a), 13.8, 2.2 * math.sin(a)), (2.2 * math.cos(a), 14.3, 2.2 * math.sin(a)), 0.05, color="steel", sides=3)
	p.cyl((0, 13.8, 0), (0, 15.6, 0), 1.3, color="window", sides=8)  # linterna
	for k in range(8):
		a = k * math.pi / 4 + math.pi / 8
		p.box((1.32 * math.cos(a), 14.7, 1.32 * math.sin(a)), (0.12, 1.8, 0.12), "steel_dark")
	p.cyl((0, 15.6, 0), (0, 17.0, 0), 1.5, 0.15, "roof", 8)  # cúpula
	for y in (1.2, 5.0, 9.0, 12.0):  # puerta y ventanas
		p.box((0, y, 2.4 - 0.06 * y), (0.6, 0.9 if y > 2 else 1.8, 0.2), "steel_dark")
	for k in range(12):  # algas y percebes
		a = rng.uniform(0, 2 * math.pi)
		y = rng.uniform(0.5, 10)
		r = 2.4 - 0.055 * y
		p.lump((r * math.cos(a), y, r * math.sin(a)), (0.6, 0.35, 0.6), ["algae", "barnacle"], 0.3)
	bmesh.ops.transform(p.bm, matrix=rot((0, 0, 9)), verts=p.bm.verts)  # ladeado: se hundió con el fondo
	for k in range(7):
		a = 2 * math.pi * k / 7
		p.lump((3.0 * math.cos(a), 0.6, 3.0 * math.sin(a)), (3.0, 1.8, 3.0), ["rock", "rock_dark"], 0.25, 1, "rock_moss")
	return p.build()


def kelp_tower():  # cinco tallos de alga gigante trenzados que suben 36 m, casi hasta la superficie (zona 2)
	p = Prop("kelp_tower", 91)
	H = 36.0
	ts = np.linspace(0, 1, 17)
	for s in range(5):
		ph = s * 2 * math.pi / 5
		stem = lambda t: Vector((1.4 * math.cos(ph + t * 5.0), H * t, 1.4 * math.sin(ph + t * 5.0)))
		p.tube([stem(t) for t in ts], [0.35 - 0.22 * t for t in ts], "kelp" if s % 2 else "kelp_light", 5)
		for i in range(16):
			t = 0.06 + i * 0.055
			d = Vector((math.cos(ph + t * 5.0 + 0.6), 0, math.sin(ph + t * 5.0 + 0.6)))
			p.ball(stem(t) + d * 0.3, 0.25, "kelp_float")
			p.box(stem(t) + d * 1.4 + Vector((0, 1.0, 0)), (0.7, 0.05, 3.0), "kelp_light" if i % 2 else "kelp", basis=basis_to(d + Vector((0, 1.1, 0))))
	p.lump((0, 0.8, 0), (4.5, 1.8, 4.5), ["kelp", "rock_dark"], 0.3)  # rizoide
	return p.build()


def rock_arch():  # arco natural de roca de 23 m de alto y 30 de ancho; se nada por debajo (zona 3)
	p = Prop("rock_arch", 92)
	rng = p.rng
	for sx in (-1, 1):
		for j in range(5):
			p.lump((sx * (12 + rng.uniform(-0.5, 0.5)), 2 + j * 3.4, rng.uniform(-0.6, 0.6)), (6 - j * 0.4, 4.2, 5.5 - j * 0.3), ["rock", "rock", "rock_dark"], 0.2, 1, "rock_moss")
	n = 11
	for k in range(n):
		a = math.pi * (k + 0.5) / n
		p.lump((12 * math.cos(a), 16 + 5.5 * math.sin(a), 0), (5, 4.5, 5), ["rock", "rock_dark"], 0.2, 1, "rock_moss")
	for k in range(10):  # algas que cuelgan de la bóveda
		x = rng.uniform(-9, 9)
		top = 16 + 5.5 * math.sqrt(max(0.0, 1 - (x / 12) ** 2)) - 2.0
		p.tube([(x, top, 1.5), (x + 0.3, top - 2.5, 1.8), (x - 0.2, top - 5, 1.6)], [0.18, 0.12, 0.0], "algae", 3)
	return p.build()


def worm_tower():  # colonia gigante de gusanos tubícolas sobre un montículo, unos 24 m (zona 4)
	p = Prop("worm_tower", 93)
	rng = p.rng
	p.lump((0, 2.5, 0), (9, 5, 9), ["rock_dark", "worm_tube"], 0.25, 2)
	for k in range(26):
		a = rng.uniform(0, 2 * math.pi)
		r = rng.uniform(0, 3.5)
		x, z = r * math.cos(a), r * math.sin(a)
		top = 4 + rng.uniform(6, 20) * (1 - r / 6)
		tip = "worm_red" if k % 2 else "worm_cyan"
		p.cyl((x, 2, z), (x, top, z), 0.45, 0.38, "worm_tube", 6)
		for y in np.arange(5, top, 2.0):
			p.ring((x, y, z), 0.44, 0.06, "worm_tube", (0, 1, 0), 8, 3)
		p.ball((x, top + 0.3, z), 0.6, tip)
		for j in range(6):
			b = j * math.pi / 3
			p.cyl((x, top, z), (x + math.cos(b), top + 1.3, z + math.sin(b)), 0.1, 0.03, tip, 3)
	return p.build()


def smoker():  # chimenea negra de 34 m con grietas de magma y penacho de humo (zona 5)
	p = Prop("smoker", 94)
	rng = p.rng
	prof = [(6, 0), (5, 4), (3.8, 10), (3, 16), (2.4, 22), (1.9, 27), (1.5, 31), (1.7, 33), (1.1, 34), (0.7, 33.6), (0, 33.5)]
	cols = [rng.choice(["vent", "vent", "vent_crust"]) for _ in range(7)] + ["vent_crust", "vent_glow", "vent_glow"]
	p.lathe(prof, cols, 10, wob=lambda i, k: 1 + rng.uniform(-0.12, 0.12))
	radius = lambda y: np.interp(y, [q[1] for q in prof[:8]], [q[0] for q in prof[:8]])
	for k in range(5):  # grietas incandescentes
		a = k * 1.3
		pts = [(radius(y) * math.cos(a + 0.03 * y), y, radius(y) * math.sin(a + 0.03 * y)) for y in (1, 8, 15, 22)]
		p.tube(pts, 0.2, "vent_glow", 3)
	for k in range(16):  # costras
		a = rng.uniform(0, 2 * math.pi)
		y = rng.uniform(2, 30)
		p.lump((radius(y) * math.cos(a), y, radius(y) * math.sin(a)), (1.4, 1.0, 1.4), "vent_crust", 0.3)
	for k in range(6):  # penacho
		p.lump((0.3 * k, 34.4 + 0.55 * k, 0.15 * k), (1.4 + 0.5 * k, 0.9, 1.4 + 0.5 * k), ["black", "vent"], 0.35)
	return p.build()


def colossus():  # coloso de piedra de 30 m con un brazo roto en el suelo y los ojos encendidos (zona 7)
	p = Prop("colossus", 95)
	p.box((0, 1.5, 0), (12, 3, 10), "ruin_dark")  # pedestal
	for k in range(4):
		p.box((-4.5 + 3 * k, 1.5, 5.02), (1.2, 1.6, 0.08), "glyph")
	for sx in (-1, 1):
		p.box((sx * 1.9, 8, 0), (2.6, 10, 3), "ruin_stone")  # piernas
		p.box((sx * 1.9, 3.6, 0.9), (3, 1.2, 4.8), "ruin_dark")  # pies
	p.box((0, 14, 0), (6.2, 2.4, 3.6), "ruin_dark")  # cadera
	p.box((0, 19, 0), (7, 8, 4), "ruin_stone")  # torso
	p.box((0, 20, 2.05), (3.5, 0.6, 0.1), "glyph")
	p.box((0, 23.4, 0), (9, 1.2, 4.4), "ruin_dark")  # hombros
	p.box((-4.6, 18.5, 0), (2.2, 9, 2.4), "ruin_stone")  # brazo izquierdo
	p.box((4.6, 21.5, 0.8), (2.2, 4.5, 2.4), "ruin_stone", r=(-40, 0, 0))  # brazo derecho, roto en el codo
	p.box((0, 24.5, 0), (2, 1.2, 2), "ruin_stone")  # cuello
	p.box((0, 26.8, 0.1), (3.6, 3.6, 3.4), "ruin_stone")  # cabeza
	for sx in (-1, 1):
		p.box((sx * 0.8, 27.2, 1.82), (0.7, 0.3, 0.08), "glyph")  # ojos
	p.box((0, 29.1, 0), (4.4, 0.8, 4), "ruin_dark")  # tocado
	p.box((8.5, 1.1, 4), (2.2, 2.2, 5), "ruin_stone", r=(0, 30, 80))  # antebrazo caído
	for k in range(6):
		a = k * 1.1
		p.lump((6.5 * math.cos(a), 3.2, 5.5 * math.sin(a)), (1.6, 0.6, 1.4), "ruin_moss", 0.3)
	return p.build()


LANDMARKS = [lighthouse, kelp_tower, rock_arch, worm_tower, smoker, colossus]


def buoy():  # boya de avanzada (una por zona): flotador, plataforma, poste de entrega con franjas ámbar y mástil con baliza; y = 0 en la línea de flotación
	p = Prop("buoy", 96)
	rng = p.rng
	p.lathe([(0, -1.0), (1.1, -1.0), (1.55, -0.7), (1.7, -0.2), (1.7, 0.15), (1.5, 0.3), (0, 0.3)], ["orange_dark", "orange_dark", "orange", "white", "orange", "orange_dark"], 12)
	for i in range(18):  # percebes y algas bajo la línea de flotación
		a = rng.uniform(0, 2 * math.pi)
		pos = Vector((1.62 * math.cos(a), rng.uniform(-0.75, -0.3), 1.62 * math.sin(a)))
		if i % 3:
			p.ball(pos, rng.uniform(0.04, 0.08), "barnacle", (1, 0.6, 1))
		else:
			p.tube([pos, pos + Vector((0, -0.3, 0.05)), pos + Vector((0.05, -0.6, 0.1))], [0.04, 0.03, 0.0], "algae", 3)
	p.cyl((0, 0.3, 0), (0, 0.42, 0), 1.45, color="wood_dark", sides=12)  # plataforma
	p.ring((0, 0.5, 0), 1.6, 0.07, lambda i: "buoy_red" if (i // 2) % 2 == 0 else "white", (0, 1, 0), 16, 6)  # defensa
	for k in range(6):  # barandilla
		a = k * math.pi / 3 + math.pi / 6
		p.cyl((1.3 * math.cos(a), 0.42, 1.3 * math.sin(a)), (1.3 * math.cos(a), 1.1, 1.3 * math.sin(a)), 0.03, color="steel", sides=6)
	p.ring((0, 1.1, 0), 1.3, 0.025, "steel", (0, 1, 0), 18, 4)
	p.box((0, 1.4, 0.85), (0.18, 2.0, 0.18), "black")  # poste de entrega
	for i in range(3):
		p.box((0, 0.8 + 0.55 * i, 0.85), (0.2, 0.25, 0.2), "amber")
	p.box((0, 2.45, 0.6), (0.2, 0.12, 0.7), "black")
	p.cyl((0, 0.42, -0.3), (0, 3.6, -0.3), 0.07, color="steel", sides=6)  # mástil
	for y in (1.6, 2.6):
		p.cyl((0, y, -0.3), (0, y + 0.08, -0.3), 0.14, color="steel_dark", sides=6)
	p.cyl((0, 3.6, -0.3), (0, 3.65, -0.3), 0.2, color="steel_dark", sides=8)
	p.cyl((0, 3.65, -0.3), (0, 4.05, -0.3), 0.16, color="glass", sides=8)  # baliza (buoys.gd enciende la luz dentro)
	p.cyl((0, 4.05, -0.3), (0, 4.2, -0.3), 0.2, 0.06, "black", 8)
	return p.build()


# ---------------------------------------------------------------- casco del buzo (primera persona; origen en el ojo)
# Abertura del visor con FOV 75 y 16:9: la misma superelipse que el casco pintado de antes. helmet.gd lleva los mismos
# números (VISOR_CENTER, VISOR_HALF) y escala el casco con el FOV y el aspecto de la ventana.
VISOR_C = Vector((0, 0.0115, -0.15))
VISOR_H = (0.1985, 0.0990)
LOOP = 96  # muestras de la superelipse


def visor(d, a, z=0.0):  # punto a "d" veces el borde del visor; a en el espacio del casco pintado (y hacia abajo)
	c, s = math.cos(a), math.sin(a)
	n = (abs(c) ** 5 + abs(s) ** 5) ** 0.2
	return VISOR_C + Vector((c / n * d * VISOR_H[0], -s / n * d * VISOR_H[1], z))


def bands(p, loops, colors):  # anillos de quads entre lazos cerrados del mismo número de puntos
	vs = [[p.bm.verts.new(v) for v in loop] for loop in loops]
	for k, color in enumerate(colors):
		a, b = vs[k], vs[k + 1]
		faces = [p.bm.faces.new((a[i], a[i - 1], b[i - 1], b[i])) for i in range(len(a))]
		for f in faces:
			p.cols[f] = color


def helmet_body():  # carcasa oscura alrededor del visor: cubre la pantalla de sobra aunque el casco se balancee
	p = Prop("helmet_body", 97)
	angles = [2 * math.pi * i / LOOP for i in range(LOOP)]

	def edge(a, t, z):  # de la abertura (t = 0) al rectángulo de 0,64 x 0,44 m (t = 1)
		e = visor(1.0, a)
		c, s = math.cos(a), -math.sin(a)
		far = VISOR_C + Vector((c, s, 0)) * min(0.32 / max(abs(c), 1e-6), 0.22 / max(abs(s), 1e-6))
		return e.lerp(far, t) + Vector((0, 0, z))

	bands(p, [[edge(a, t, z) for a in angles] for t, z in ((0, 0), (0.25, 0.004), (0.6, 0.014), (1, 0.03))], ["black", "black", "black"])
	return p.build()


def helmet(tier):  # aro del visor de cada tramo del traje: más grueso y con más tornillos; helmet.gd lo tiñe
	p = Prop("helmet_%d" % tier, 98 + tier)
	inner = 0.95 - 0.006 * tier
	angles = [2 * math.pi * i / LOOP for i in range(LOOP)]
	ring = [(inner, 0), (inner + 0.01, 0.006), (0.99, 0.006), (1.0, 0)]  # bisel: sube hacia la cámara y vuelve a bajar
	bands(p, [[visor(d, a, z) for a in angles] for d, z in ring], ["steel", "steel", "steel"])
	if tier >= 2:  # filo interior claro
		bands(p, [[visor(d, a, 0.0068) for a in angles] for d in (inner + 0.011, inner + 0.017)], ["white"])
	bolts = 4 + 2 * tier
	for k in range(bolts):  # uno en cada esquina, como en el casco pintado
		a = k * 2 * math.pi / bolts + math.pi / 4
		c = visor((inner + 1) / 2, a, 0.007)
		p.ball(c, 0.0021 + 0.00018 * tier, "crystal_core" if tier >= 5 else "steel_dark", (1, 1, 0.6))
	return p.build()


DECOR = [coral_a, coral_b, coral_c, coral_d, lambda: shell_model("clam", "clam", "clam_in"), lambda: shell_model("oyster", "oyster", "oyster_in"),
	urchin, kelp, lambda: rock("rock_a", 40, True), lambda: rock("rock_b", 41, False), lambda: rock("rock_c", 43, True),
	lambda: worms("worms_red", "worm_red"), lambda: worms("worms_cyan", "worm_cyan"), anemone, vent, sulfur, crystal,
	lambda: ruin_column("ruin_column", 80, False), lambda: ruin_column("ruin_stump", 81, True), ruin_block, ruin_arch, ruin_head, ruin_altar, ruin_tile]


# ---------------------------------------------------------------- vista previa y exportación

VIEWS = {  # dirección hacia la cámara en coordenadas de Godot
	"speargun": (-0.45, 0.35, 0.85), "spear": (0.6, 0.5, 0.4), "station": (1.0, 0.75, 1.3),
	"scooter_bars": (0.0, 0.6, 1.0), "sonar": (-0.3, 0.3, 1.0), "scooter_blades": (0.2, 0.2, 1.0),
	"wreck": (0.7, 0.6, 1.0), "torch": (0.8, 0.5, 0.6), "scooter": (0.9, 0.4, 0.5), "minisub": (0.9, 0.4, 0.5), "cave": (0.4, 0.5, 1.0),
	**{n: (0.0, 0.0, 1.0) for n in ["helmet_body"] + ["helmet_%d" % t for t in range(7)]},  # desde el ojo
}


# Iconos: vista y qué vértices encuadrar (en coordenadas de Blender: y = -z de Godot); el brazo del buzo queda fuera.
ICONS = {"speargun": ((1.0, 0.25, 0.15), lambda c: c.y > -0.3), "sonar": ((-0.25, 0.2, 1.0), lambda c: c.z > -0.1),
	"camera": ((-0.6, 0.3, -0.8), lambda c: c.z > -0.1)}


def shot(obj, cam, path, size, icon=False):
	view, keep = ICONS.get(obj.name, (None, None)) if icon else (None, None)
	g = Vector(view or VIEWS.get(obj.name, (0.9, 0.55, 1.0))).normalized()
	d = Vector((g.x, -g.z, g.y))  # Godot -> Blender
	bb = [v.co for v in obj.data.vertices if (obj.name != "station" or v.co.z > -2.5) and (keep is None or keep(v.co))]  # sin la cadena de 19 m
	q = (-d).to_track_quat("-Z", "Y")
	center = (Vector([min(p[i] for p in bb) for i in range(3)]) + Vector([max(p[i] for p in bb) for i in range(3)])) / 2
	cam.location = center + d * 60
	cam.rotation_euler = q.to_euler()
	right, up = q @ Vector((1, 0, 0)), q @ Vector((0, 1, 0))
	w = max(p.dot(right) for p in bb) - min(p.dot(right) for p in bb)
	h = max(p.dot(up) for p in bb) - min(p.dot(up) for p in bb)
	cam.data.ortho_scale = max(w, h * size[0] / size[1]) * 1.08
	cam.data.clip_end = 200
	sc = bpy.context.scene
	sc.render.resolution_x, sc.render.resolution_y = size
	sc.render.filepath = path
	obj.hide_render = False
	bpy.ops.render.render(write_still=True)
	obj.hide_render = True


def main():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	os.makedirs(OUT, exist_ok=True)
	cam = MF.setup_render()
	img = palette()
	mat = MF.material_for(img)
	objs = [f() for f in (jelly_sting, jelly_glow, spear, speargun, station, station_door, lancha, note_paper, aquarium, lab, traps, warehouse, trophy, radio, contract_board, scooter, minisub, scooter_blades, scooter_bars, sonar, camera, hand_gun, hand_sonar, arm_upper, lambda: arm_fore(False), lambda: arm_fore(True), glove_open, *DECOR, wreck, cave, heart, note, torch, *LANDMARKS, buoy, helmet_body, *[lambda t=t: helmet(t) for t in range(7)])] + materials()
	for o in objs:
		o.data.materials.append(mat)
		o.hide_render = True
	# hoja de contacto
	cols, cw, ch = 5, 360, 270
	rows = (len(objs) + cols - 1) // cols
	sheet = np.zeros((rows * ch, cols * cw, 4), np.float32)
	sheet[..., :3] = (0.16, 0.24, 0.3)
	sheet[..., 3] = 1
	tmp = os.path.join(OUT, "_tmp.png")
	for i, o in enumerate(objs):
		shot(o, cam, tmp, (cw, ch))
		im = bpy.data.images.load(tmp, check_existing=False)
		px = np.array(im.pixels[:], np.float32).reshape(ch, cw, 4)
		bpy.data.images.remove(im)
		r, c = rows - 1 - i // cols, i % cols
		cell = sheet[r * ch:(r + 1) * ch, c * cw:(c + 1) * cw]
		cell[..., :3] = cell[..., :3] * (1 - px[..., 3:4]) + px[..., :3] * px[..., 3:4]
		if SHOTS:
			os.makedirs(SHOTS, exist_ok=True)
			shot(o, cam, os.path.join(SHOTS, o.name + ".png"), (1200, 900))
	os.remove(tmp)
	icons = os.path.join(OUT, "icons")  # iconos de la barra de herramientas y de los materiales
	os.makedirs(icons, exist_ok=True)
	for o in objs:
		if o.name in ("speargun", "sonar", "camera", "traps", "torch", "scooter", "minisub") or o.name.startswith("mat_"):
			shot(o, cam, os.path.join(icons, o.name + ".png"), (96, 96), True)
	im = bpy.data.images.new("sheet", cols * cw, rows * ch, alpha=False)
	im.pixels = sheet.ravel()
	im.filepath_raw = os.path.join(OUT, "preview.png")
	im.file_format = "PNG"
	im.save()
	bpy.ops.object.select_all(action="DESELECT")
	for o in objs:
		o.data.materials.clear()
		o.select_set(True)
	bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "props.glb"), export_format="GLB", export_materials="NONE",
		use_selection=True, export_yup=True, export_apply=False)


main()
