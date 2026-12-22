# Builds the Highway map. Run it inside Blender (Text editor). 1 unit = 1 stud, north = +Y.
# One mesh per colour, because a MeshPart only takes one.

import contextlib
import json
import math
import random

import bmesh
import bpy

SEED = 5
WIDTH = 400  # studs across the course, wall face to wall face
DEPTH = 60  # studs from a wall's face to its back (tunnels run all the way through)
WALL_H = 30  # wall height above the ground next to it
TUNNEL = 20
LANE = 14
LANES = 4  # each way
SHOULDER = 4
MEDIAN = 4
HIGHWAY = 2 * LANES * LANE + 2 * SHOULDER + MEDIAN  # studs across a highway, square to it
HILL = {"Top": 60, "Flat": 50, "Slope": 260, "Road": 60}  # height, flat top length, slope length, road width
SPAWN_Y = 25
HIGHWAYS = ("Highway", "Sunken")
LOTS = ("Barriers", "Open", "Climb", "OnRamp", "Under")
BANDS = [  # name, kind, length on the centreline (studs, south to north; a highway's is set by its angle)
	("Hill", "Hill", HILL["Flat"] + HILL["Slope"]),
	("Approach", "Apron", 60),  # concrete apron between the hill and the first highway
	("H1", "Highway", HIGHWAY),
	("Lot1", "Barriers", 100),
	("H2", "Sunken", HIGHWAY),
	("Lot2", "Climb", 110),
	("H3", "Highway", HIGHWAY),
	("Lot3", "OnRamp", 150),
	("H4", "Highway", HIGHWAY),
	("Lot4", "Under", 110),
	("H5", "Highway", HIGHWAY),
	("End", "Containers", 80),
]
ANGLES = {}  # degrees a highway turns from square (+ = its east end further north); all square for now
GANTRY_U = [-110, 90, -40, 130, -140]  # each highway's gantry, studs along it from the centreline
TRENCH = 18  # studs the Sunken highway sits below the lots
NOTCHES = {"Centres": (-120, 120), "Width": 56, "Length": 80}  # climb-out ramps in the Climb lot
FLY = {"Top": 32, "Width": 48, "Lead": 10, "Deck": 3.5, "End": 36, "Swing": 60}  # End: studs into the last highway
PILLAR = 14  # studs from the deck's centre to each pillar
KICKER = (24, 30, 8)  # width, length, height
KICK_GAP = 14  # studs between a kicker's top and the next highway
SIGN = 26  # studs, longest gantry sign board
END_GAP = 40  # studs between the walls' outer footprint and the course ends (the N / S walls)
FLOOR = 12  # studs per storey
OUTER = {"Road": 28, "Blocks": 150, "Towers": 240, "Cross": 24, "Sidewalk": 6, "Fields": 600}
LANDMARK = 0.2  # share of the outer ring's buildings that are tall towers
MAX_PART = 2000  # studs, longest ground slab piece

COLORS = {  # sRGB 0-255
	"Asphalt": (58, 60, 66),
	"Patch": (48, 50, 55),
	"Concrete": (176, 174, 168),
	"ConcreteDark": (160, 158, 151),
	"Sidewalk": (186, 184, 178),
	"Grass": (112, 166, 80),
	"GrassLight": (132, 182, 92),
	"Markings": (236, 236, 226),
	"Yellow": (238, 194, 44),
	"Kerb": (206, 56, 46),
	"Wall": (196, 192, 184),
	"Seam": (170, 166, 158),
	"Trim": (150, 146, 140),
	"TunnelEnd": (14, 14, 18),
	"Kicker": (236, 132, 40),
	"Barrier": (214, 210, 202),
	"Lamp": (112, 116, 124),
	"LampHead": (250, 240, 196),
	"Gantry": (138, 142, 150),
	"Sign": (30, 108, 62),
	"SignText": (240, 240, 236),
	"Red": (176, 48, 40),
	"Blue": (40, 88, 158),
	"Orange": (222, 120, 40),
	"Green": (58, 118, 82),
	"Trunk": (112, 80, 56),
	"Leaves": (62, 122, 66),
	"LeavesLight": (108, 162, 74),
	"Bush": (84, 140, 66),
	"Rock": (138, 136, 132),
	"Rebar": (120, 72, 52),
	# buildings
	"OfficeBlue": (92, 128, 170),
	"OfficeTeal": (78, 146, 150),
	"OfficeGrey": (128, 136, 146),
	"Cream": (232, 218, 186),
	"Terracotta": (196, 110, 82),
	"Sand": (214, 192, 150),
	"White": (230, 230, 224),
	"Slate": (96, 112, 146),
	"Brick": (156, 74, 58),
	"Charcoal": (82, 84, 92),
	"Mint": (150, 204, 176),
	"Coral": (232, 130, 112),
	"Lemon": (240, 214, 110),
	"Glass": (60, 96, 132),
	"Window": (54, 70, 96),
	"Shopfront": (40, 46, 56),
	"RoofCap": (92, 94, 100),
	"RoofGear": (168, 170, 174),
	"Door": (70, 74, 82),
	"AwningRed": (204, 60, 52),
	"AwningBlue": (56, 110, 186),
	"AwningGreen": (60, 150, 92),
}
CONTAINER_COLOURS = ["Red", "Blue", "Orange", "Green"]
STYLES = {  # body colours per style
	"Office": ["OfficeBlue", "OfficeTeal", "OfficeGrey"],
	"Apartment": ["Cream", "Terracotta", "Sand", "Slate", "Coral"],
	"Stepped": ["White", "Cream", "Sand", "OfficeGrey"],
	"Warehouse": ["Brick", "Charcoal", "OfficeGrey"],
	"Shops": ["Mint", "Coral", "Lemon", "White", "Terracotta"],
}
SPOTS = {}  # the last build's prop / marker spots, for export_layout


def srgb_to_linear(c):
	c = c / 255
	return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def material(name):
	mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
	mat.use_nodes = True
	bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	linear = (*[srgb_to_linear(v) for v in COLORS[name]], 1)
	bsdf.inputs["Base Color"].default_value = linear
	bsdf.inputs["Roughness"].default_value = 0.85
	mat.diffuse_color = linear
	return mat


class Band:
	"""A strip across the course between two edge lines, south y = y0 + ts * x and north y = y1 + tn * x
	(y0 / y1 on the centreline, x = 0). A highway's edges are parallel, turned by its angle; a lot
	takes its edges from the bands beside it."""

	def __init__(self, name, kind, y0, y1, angle):
		self.name, self.kind, self.y0, self.y1, self.angle = name, kind, y0, y1, angle
		self.ts = self.tn = math.tan(angle)
		self.z = -TRENCH if kind == "Sunken" else 0
		self.gu = 0  # a highway's gantry, along it

	def south(self, x):
		return self.y0 + self.ts * x

	def north(self, x):
		return self.y1 + self.tn * x

	def corners(self, x0, x1):
		return [(x0, self.south(x0)), (x1, self.south(x1)), (x1, self.north(x1)), (x0, self.north(x0))]

	def to_world(self, u, v, z=0):
		"""A highway's own axes -> world: u along it (east), v across it (north) from its centre."""
		c, s = math.cos(self.angle), math.sin(self.angle)
		return (u * c - v * s, (self.y0 + self.y1) / 2 + u * s + v * c, z)

	def local(self):
		return lambda x, y, z: self.to_world(x, y, z)

	def u_at(self, x, v):
		"""u along a highway where its line v across reaches world x."""
		return (x + v * math.sin(self.angle)) / math.cos(self.angle)


def turned(cx, cy, angle):
	"""A frame turned by angle around (cx, cy) (pillars along the deck)."""
	c, s = math.cos(angle), math.sin(angle)
	return lambda x, y, z: (cx + x * c - y * s, cy + x * s + y * c, z)


def bands():
	"""Band name -> Band, south to north."""
	out, y, k = {}, 0, 0
	for name, kind, length in BANDS:
		angle = math.radians(ANGLES.get(name, 0))
		if kind in HIGHWAYS:
			length = HIGHWAY / math.cos(angle)
		band = Band(name, kind, y, y + length, angle)
		if kind in HIGHWAYS:
			band.gu = GANTRY_U[k % len(GANTRY_U)]
			k += 1
		out[name] = band
		y += length
	names = list(out)
	for i, name in enumerate(names):
		band = out[name]
		if band.kind in HIGHWAYS:
			continue
		band.ts = out[names[i - 1]].tn if i > 0 else 0
		after = out[names[i + 1]] if i + 1 < len(names) else None
		band.tn = after.ts if after and after.kind in HIGHWAYS else 0
	return out


def course_end():
	return bands()["End"].y1


def eased(y, y0, y1, z0, z1):
	"""Height on an eased slope from (y0, z0) to (y1, z1): no bump at either end."""
	s = min(max((y - y0) / (y1 - y0), 0), 1)
	return z0 + (z1 - z0) * (1 - math.cos(math.pi * s)) / 2


def hill_height(y):
	"""Ground height on the hill at y (0 past it): flat top, then an eased slope down."""
	if y <= HILL["Flat"]:
		return HILL["Top"]
	return eased(y, HILL["Flat"], HILL["Flat"] + HILL["Slope"], HILL["Top"], 0)


def hill_stations():
	ys = [0, HILL["Flat"]]
	steps = 24
	for k in range(1, steps + 1):
		ys.append(HILL["Flat"] + HILL["Slope"] * k / steps)
	return ys


def hill_surface(y):
	"""Height of the hill MESH at y: linear between stations, so decals and props sit on the faces
	(hill_height is the smooth curve; between stations it floats above or sinks below the mesh)."""
	ys = hill_stations()
	for ya, yb in zip(ys, ys[1:]):
		if ya <= y <= yb:
			t = (y - ya) / (yb - ya)
			return hill_height(ya) + (hill_height(yb) - hill_height(ya)) * t
	return 0


def hill_pieces(y0, y1):
	"""(a, b) pieces of y0..y1 cut at the hill's stations: a decal per piece never cuts a kink."""
	ys = hill_stations() + [math.inf]
	out = []
	for ya, yb in zip(ys, ys[1:]):
		a, b = max(y0, ya), min(y1, yb)
		if a < b:
			out.append((a, b))
	return out


class Meshes:
	"""Named bmeshes, one colour each, turned into objects at the end."""

	OPEN = ("Markings", "Yellow", "SignText")  # flat decals: keep their faces as built

	def __init__(self):
		self.bms = {}
		self.colors = {}
		self.open = set(self.OPEN)
		self.xf = None  # while set, every vertex goes through it (see frame)

	@contextlib.contextmanager
	def frame(self, xf):
		"""Build in a local frame: xf maps local (x, y, z) to world (a highway's own axes)."""
		old, self.xf = self.xf, xf
		try:
			yield
		finally:
			self.xf = old

	def vert(self, bm, p):
		return bm.verts.new(self.xf(*p) if self.xf else p)

	def get(self, name, color):
		if name not in self.bms:
			self.bms[name] = bmesh.new()
			self.colors[name] = color
		return self.bms[name]

	def box(self, name, color, x0, x1, y0, y1, z0, z1):
		bm = self.get(name, color)
		v = [self.vert(bm, p) for p in [
			(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
			(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1),
		]]
		for f in [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]:
			bm.faces.new([v[i] for i in f])

	def prism(self, name, color, points, z0, z1):
		"""A solid from z0 to z1 over a convex footprint [(x, y)]."""
		bm = self.get(name, color)
		low = [self.vert(bm, (x, y, z0)) for x, y in points]
		high = [self.vert(bm, (x, y, z1)) for x, y in points]
		bm.faces.new(list(reversed(low)))
		bm.faces.new(high)
		for k in range(len(points)):
			n = (k + 1) % len(points)
			bm.faces.new([low[k], low[n], high[n], high[k]])

	def loft(self, name, color, rows, bottom):
		"""A solid through cross-sections rows [((x, y, z), (x, y, z))]: each row a top edge, down to bottom."""
		bm = self.get(name, color)
		rings = []
		for (ax, ay, az), (bx, by, bz) in rows:
			rings.append([self.vert(bm, p) for p in [(ax, ay, bottom), (bx, by, bottom), (bx, by, bz), (ax, ay, az)]])
		bm.faces.new(rings[0])
		for a, b in zip(rings, rings[1:]):
			for k in range(4):
				n = (k + 1) % 4
				bm.faces.new([a[k], a[n], b[n], b[k]])
		bm.faces.new(list(reversed(rings[-1])))

	def flat(self, name, color, x0, x1, y0, y1, z):
		"""An upward-facing quad (road lines)."""
		self.quad(name, color, [(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)])

	def quad(self, name, color, points):
		"""One open quad (a decal): points [(x, y, z)], counter-clockwise seen from the front."""
		self.open.add(name)
		bm = self.get(name, color)
		bm.faces.new([self.vert(bm, p) for p in points])

	def facade(self, name, color, centre, normal, width, height):
		"""A quad facing out along normal (a horizontal unit axis), centred on centre."""
		self.open.add(name)
		bm = self.get(name, color)
		nx, ny = normal
		rx, ry = -ny, nx  # right, seen from outside
		cx, cy, cz = centre
		w, h = width / 2, height / 2
		corners = [(-w, -h), (w, -h), (w, h), (-w, h)]
		bm.faces.new([self.vert(bm, (cx + rx * a, cy + ry * a, cz + b)) for a, b in corners])

	def wedge(self, name, color, x0, x1, y0, length, height):
		"""A ramp rising north from y0, bottom on the ground."""
		bm = self.get(name, color)
		y1 = y0 + length
		v = [self.vert(bm, p) for p in [
			(x0, y0, 0), (x1, y0, 0), (x1, y1, 0), (x0, y1, 0), (x0, y1, height), (x1, y1, height),
		]]
		for f in [(0, 3, 2, 1), (0, 1, 5, 4), (2, 3, 4, 5), (1, 2, 5), (0, 4, 3)]:
			bm.faces.new([v[i] for i in f])

	def cylinder(self, name, color, cx, cy, z0, radius, height, sides=8):
		bm = self.get(name, color)
		low, high = [], []
		for k in range(sides):
			a = 2 * math.pi * k / sides
			low.append(self.vert(bm, (cx + radius * math.cos(a), cy + radius * math.sin(a), z0)))
			high.append(self.vert(bm, (cx + radius * math.cos(a), cy + radius * math.sin(a), z0 + height)))
		bm.faces.new(list(reversed(low)))
		bm.faces.new(high)
		for k in range(sides):
			n = (k + 1) % sides
			bm.faces.new([low[k], low[n], high[n], high[k]])

	def cone(self, name, color, cx, cy, z0, radius, height, sides=6, turn=0.0):
		bm = self.get(name, color)
		ring = [self.vert(bm, (cx + radius * math.cos(turn + 2 * math.pi * k / sides), cy + radius * math.sin(turn + 2 * math.pi * k / sides), z0)) for k in range(sides)]
		tip = self.vert(bm, (cx, cy, z0 + height))
		bm.faces.new(list(reversed(ring)))
		for k in range(sides):
			bm.faces.new([ring[k], ring[(k + 1) % sides], tip])

	def blob(self, name, color, cx, cy, z0, radius, height, rng, jitter=0.0):
		"""A low-poly ball (icosahedron) standing on z0, radius wide and height tall; jitter roughens it."""
		bm = self.get(name, color)
		tmp = bmesh.new()
		bmesh.ops.create_icosphere(tmp, subdivisions=1, radius=1)
		verts = {}
		for v in tmp.verts:
			j = 1 + rng.uniform(-jitter, jitter) if jitter else 1
			verts[v] = self.vert(bm, (cx + v.co.x * radius * j, cy + v.co.y * radius * j, z0 + (v.co.z + 1) / 2 * height * j))
		for f in tmp.faces:
			bm.faces.new([verts[v] for v in f.verts])
		tmp.free()

	def add_mesh(self, name, color, mesh, matrix):
		"""Copy a Blender mesh in (text) through matrix, faces kept as built."""
		self.open.add(name)
		bm = self.get(name, color)
		verts = [self.vert(bm, tuple(matrix @ v.co)) for v in mesh.vertices]
		for poly in mesh.polygons:
			bm.faces.new([verts[i] for i in poly.vertices])

	def strip_y(self, name, color, x0, x1, profile, thickness):
		"""A solid from x0 to x1 along y, sitting on profile [(y, z)], thickness tall (a wall cap)."""
		bm = self.get(name, color)
		rings = []
		for y, z in profile:
			rings.append([self.vert(bm, p) for p in [(x0, y, z), (x1, y, z), (x1, y, z + thickness), (x0, y, z + thickness)]])
		bm.faces.new(rings[0])
		for a, b in zip(rings, rings[1:]):
			for k in range(4):
				n = (k + 1) % 4
				bm.faces.new([a[k], a[n], b[n], b[k]])
		bm.faces.new(list(reversed(rings[-1])))

	def extrude_y(self, name, color, x0, x1, profile, bottom):
		"""A solid from x0 to x1 along y, its top following profile [(y, z)], flat bottom."""
		self.loft(name, color, [((x0, y, z), (x1, y, z)) for y, z in profile], bottom)

	def extrude_x(self, name, color, x0, x1, cy, profile):
		"""A solid from x0 to x1 along x, cross-section profile [(y offset, z)] (a jersey barrier)."""
		bm = self.get(name, color)
		a = [self.vert(bm, (x0, cy + y, z)) for y, z in profile]
		b = [self.vert(bm, (x1, cy + y, z)) for y, z in profile]
		bm.faces.new(a)
		bm.faces.new(list(reversed(b)))
		for k in range(len(profile)):
			n = (k + 1) % len(profile)
			bm.faces.new([a[k], a[n], b[n], b[k]])

	def build(self, collection):
		total = 0
		for name, bm in self.bms.items():
			if name not in self.open:  # closed shapes: normals out (Roblox culls back faces)
				bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
			mesh = bpy.data.meshes.new(name)
			bm.to_mesh(mesh)
			bm.free()
			xs = [v.co.x for v in mesh.vertices]
			ys = [v.co.y for v in mesh.vertices]
			zs = [v.co.z for v in mesh.vertices]
			centre = ((min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, (min(zs) + max(zs)) / 2)
			for v in mesh.vertices:
				v.co.x -= centre[0]
				v.co.y -= centre[1]
				v.co.z -= centre[2]
			mesh.materials.append(material(self.colors[name]))
			obj = bpy.data.objects.new(name, mesh)
			obj.location = centre
			collection.objects.link(obj)
			tris = sum(len(p.vertices) - 2 for p in mesh.polygons)
			total += tris
			if tris > 20000:
				print(f"WARNING {name}: {tris} triangles (Roblox max 20k)")
			size = max(max(xs) - min(xs), max(ys) - min(ys), max(zs) - min(zs))
			if size > 2048:
				print(f"WARNING {name}: {size:.0f} studs long (Roblox max 2048)")
		print(f"{len(self.bms)} meshes, {total} triangles")


JERSEY = [(-1.2, 0), (1.2, 0), (1.2, 0.3), (0.55, 1.0), (0.4, 2.6), (-0.4, 2.6), (-0.55, 1.0), (-1.2, 0.3)]


def dashes_x(m, name, x0, x1, y, z, dash=10, gap=12):
	x = x0 + 4
	while x + dash < x1:
		m.flat(name, name, x, x + dash, y - 0.4, y + 0.4, z)
		x += dash + gap


# ---------------------------------------------------------------- the course


def build_hill(m):
	half = WIDTH / 2 + DEPTH
	road = HILL["Road"] / 2
	profile = [(y, hill_height(y)) for y in hill_stations()]
	m.extrude_y("Hill_West", "Grass", -WIDTH / 2, -road, profile, -2)
	m.extrude_y("Hill_Road", "Asphalt", -road, road, profile, -2)
	m.extrude_y("Hill_East", "Grass", road, WIDTH / 2, profile, -2)
	top = [(y, z + WALL_H) for y, z in profile]
	m.extrude_y("Wall_West", "Wall", -half, -WIDTH / 2, top, 0)
	m.extrude_y("Wall_East", "Wall", WIDTH / 2, half, top, 0)


def build_kerbs(m, layout):
	"""Red / white kerbs along both edges of the hill road, ending at its foot (none on the apron)."""
	road = HILL["Road"] / 2
	end = layout["Hill"].y1
	y, k = 2, 0
	while y < end:
		colour = ("Kerb", "Markings")[k % 2]
		for a, b in hill_pieces(y, min(y + 6, end)):
			za, zb = hill_surface(a) + 0.05, hill_surface(b) + 0.05
			for x0, x1 in ((-road, -road + 3), (road - 3, road)):
				m.quad(colour, colour, [(x0, a, za), (x1, a, za), (x1, b, zb), (x0, b, zb)])
		y += 6
		k += 1


def build_start(m):
	"""The hilltop start: a gate with a chequered board over the road just ahead of the spawn, a
	chequered line under it, and a dashed centre line from there down the hill."""
	top, road = HILL["Top"], HILL["Road"] / 2
	gy = SPAWN_Y + 15
	post, px = 1.5, road + 4  # posts on the grass, clear of the road
	for x in (-px, px):
		m.box("StartGate", "Gantry", x - post / 2, x + post / 2, gy - post / 2, gy + post / 2, top, top + 24)
	m.box("StartGate", "Gantry", -px - post / 2, px + post / 2, gy - post / 2, gy + post / 2, top + 24, top + 26.5)
	m.box("StartBoard", "Charcoal", -road, road, gy - 0.5, gy + 0.5, top + 16, top + 24)  # 16 studs clear
	cols, square = int(HILL["Road"] // 4), 4
	for row in range(2):
		for col in range(cols):
			if (row + col) % 2:
				continue
			x = -road + (col + 0.5) * square
			for normal, y in (((0, -1), gy - 0.55), ((0, 1), gy + 0.55)):
				m.facade("Markings", "Markings", (x, y, top + 16 + (row + 0.5) * square), normal, square, square)
			# the line on the road, above the kerbs so they don't flicker together
			m.flat("Markings", "Markings", x - square / 2, x + square / 2, gy - square + row * square, gy + row * square, top + 0.08)
	y = gy + 12
	while y + 10 < hill_stations()[-1]:
		for a, b in hill_pieces(y, y + 10):
			za, zb = hill_surface(a) + 0.05, hill_surface(b) + 0.05
			m.quad("Markings", "Markings", [(-0.4, a, za), (0.4, a, za), (0.4, b, zb), (-0.4, b, zb)])
		y += 22


def build_hill_dressing(m):
	"""Clumps of pines, round trees, bushes and rocks on the hill grass, away from the road, plus a
	few patches of lighter grass. Own seed: moving them never reshuffles the rest of the course."""
	rng = random.Random(SEED * 101)
	road, hill_end = HILL["Road"] / 2, HILL["Flat"] + HILL["Slope"]
	clumps = []
	for side in (-1, 1):
		count = 0
		for _try in range(600):
			if count == 6:
				break
			x = side * rng.uniform(road + 26, WIDTH / 2 - 22)
			y = rng.uniform(12, hill_end - 36)
			if any((x - px) ** 2 + (y - py) ** 2 < 48 ** 2 for px, py, _ in clumps):
				continue
			clumps.append((x, y, side))
			count += 1
	placed = []
	for cx, cy, side in clumps:
		for _ in range(rng.randint(4, 7)):
			kind = rng.choice(["Pine", "Pine", "Round", "Round", "Bush", "Bush", "Rock"])
			gap = {"Pine": 9, "Round": 11, "Bush": 5, "Rock": 5}[kind]
			for _try in range(30):
				x, y = cx + rng.uniform(-16, 16), cy + rng.uniform(-16, 16)
				lo = road + (14 if kind in ("Pine", "Round") else 6)
				if not lo < abs(x) < WIDTH / 2 - 8 or not 6 < y < hill_end - 12:
					continue
				if all((x - px) ** 2 + (y - py) ** 2 > (gap + pg) ** 2 / 4 for px, py, pg in placed):
					placed.append((x, y, gap))
					build_plant(m, rng, kind, x, y)
					break
	for side in (-1, 1):  # lighter grass patches, one quad per hill face
		for _ in range(14):
			a = rng.uniform(road + 4, WIDTH / 2 - 26)
			x0, x1 = sorted((side * a, side * (a + rng.uniform(10, 22))))
			y0 = rng.uniform(4, hill_end - 30)
			for a, b in hill_pieces(y0, y0 + rng.uniform(10, 26)):
				za, zb = hill_surface(a) + 0.04, hill_surface(b) + 0.04
				m.quad("GrassLight", "GrassLight", [(x0, a, za), (x1, a, za), (x1, b, zb), (x0, b, zb)])


def build_plant(m, rng, kind, x, y):
	z0 = min(hill_surface(y - 2), hill_surface(y + 2))  # the uphill side sinks into the slope
	if kind == "Pine":
		h, size = rng.uniform(3, 5), rng.uniform(5.5, 8)
		m.box("Trunks", "Trunk", x - 0.9, x + 0.9, y - 0.9, y + 0.9, z0, z0 + h + size)
		z = z0 + h
		for k, share in enumerate((1, 0.76, 0.52)):
			m.cone("Leaves", "Leaves", x, y, z, size * share, size * 1.25, turn=k * 0.5)
			z += size * 0.62
	elif kind == "Round":
		h, size = rng.uniform(5, 7), rng.uniform(5, 7)
		m.box("Trunks", "Trunk", x - 0.9, x + 0.9, y - 0.9, y + 0.9, z0, z0 + h + 1)
		m.blob("LeavesLight", "LeavesLight", x, y, z0 + h - 1, size, size * rng.uniform(1.5, 1.9), rng)
	elif kind == "Bush":
		size = rng.uniform(2.5, 4)
		m.blob("Bushes", "Bush", x, y, z0 - 0.6, size, size * rng.uniform(1.1, 1.4), rng, jitter=0.12)
	else:
		size = rng.uniform(2, 4)
		m.blob("Rocks", "Rock", x, y, z0 - 0.8, size, size * rng.uniform(0.8, 1.1), rng, jitter=0.25)


def build_coping(m):
	"""A cap on top of every wall, overhanging both faces. The N / S caps own the corners, so the
	side caps stop LIP short of them."""
	half, end = WIDTH / 2 + DEPTH, course_end()
	lip, thick = 1, 1.5
	hill_end = HILL["Flat"] + HILL["Slope"]
	profile = [(lip, HILL["Top"] + WALL_H)] + [(y, hill_height(y) + WALL_H) for y in hill_stations() if y > lip]
	for x0, x1 in ((-half - lip, -WIDTH / 2 + lip), (WIDTH / 2 - lip, half + lip)):
		m.strip_y("Coping", "Trim", x0, x1, profile, thick)
		m.box("Coping", "Trim", x0, x1, hill_end, end - lip, WALL_H, WALL_H + thick)
	south = HILL["Top"] + WALL_H
	m.box("Coping", "Trim", -half - lip, half + lip, -END_GAP - lip, lip, south, south + thick)
	m.box("Coping", "Trim", -half - lip, half + lip, end - lip, end + END_GAP + lip, WALL_H, WALL_H + thick)


def build_railing(m):
	"""Posts and two rails along the inner edge of every wall top, on the coping."""
	end, hill_end = course_end(), HILL["Flat"] + HILL["Slope"]
	base = WALL_H + 1.5  # coping top over flat ground
	for side in (-1, 1):
		x = side * (WIDTH / 2 + 0.6)
		y = 2
		while y < end - 2:
			z = hill_surface(y) + base
			m.box("Railing", "Lamp", x - 0.2, x + 0.2, y - 0.2, y + 0.2, z, z + 4)
			y += 10
		stations = [s for s in hill_stations() if s > 0]
		for h in (2.2, 3.8):
			profile = [(1, HILL["Top"] + base + h)] + [(s, hill_height(s) + base + h) for s in stations]
			m.strip_y("Railing", "Lamp", x - 0.15, x + 0.15, profile, 0.3)
			m.box("Railing", "Lamp", x - 0.15, x + 0.15, hill_end, end - 1, base + h, base + h + 0.3)
	for y, z in ((0.6, HILL["Top"] + base), (end - 0.6, base)):
		x = -WIDTH / 2 + 4
		while x < WIDTH / 2 - 2:
			m.box("Railing", "Lamp", x - 0.2, x + 0.2, y - 0.2, y + 0.2, z, z + 4)
			x += 10
		for h in (2.2, 3.8):
			m.box("Railing", "Lamp", -WIDTH / 2 + 1, WIDTH / 2 - 1, y - 0.15, y + 0.15, z + h, z + h + 0.3)


def wall_strip(m, name, colour, side, rows):
	"""A decal on a side wall's inner face: rows [(y, z low, z high)] south to north."""
	x = side * (WIDTH / 2 - 0.05)
	for (ya, la, ha), (yb, lb, hb) in zip(rows, rows[1:]):
		pts = [(x, ya, la), (x, yb, lb), (x, yb, hb), (x, ya, ha)]
		m.quad(name, colour, pts if side < 0 else list(reversed(pts)))


def build_wall_dressing(m, layout):
	"""A darker strip along the foot of the inner wall faces and a seam higher up, on the hill
	(following the slope) and on every lot's stretch (tunnels and portals left clear)."""
	for side in (-1, 1):
		face = side * WIDTH / 2
		rows = [(y, hill_surface(y), hill_surface(y) + 3) for y in hill_stations()]
		wall_strip(m, "WallBase", "Trim", side, rows)
		wall_strip(m, "Seam", "Seam", side, [(y, lo + 14, lo + 14.6) for y, lo, _ in rows])
		for band in layout.values():
			if band.kind in HIGHWAYS or band.kind == "Hill":
				continue
			s, n = band.south(face), band.north(face)
			wall_strip(m, "WallBase", "Trim", side, [(s, 0, 3), (n, 0, 3)])
			wall_strip(m, "Seam", "Seam", side, [(s, 14, 14.6), (n, 14, 14.6)])
	end = course_end()
	m.quad("WallBase", "Trim", [(-WIDTH / 2, end - 0.05, 0), (WIDTH / 2, end - 0.05, 0), (WIDTH / 2, end - 0.05, 3), (-WIDTH / 2, end - 0.05, 3)])
	m.quad("Seam", "Seam", [(-WIDTH / 2, end - 0.05, 14), (WIDTH / 2, end - 0.05, 14), (WIDTH / 2, end - 0.05, 14.6), (-WIDTH / 2, end - 0.05, 14.6)])


def build_ground(m, layout):
	"""A slab per band. Lots beside the trench reach down to its floor (their face is its wall);
	the Climb lot's notches slope from the trench floor up to the lot."""
	half = WIDTH / 2 + DEPTH
	names = list(layout)
	for i, band in enumerate(layout.values()):
		if band.kind == "Hill":
			continue
		if band.kind in HIGHWAYS:
			m.prism(f"Ground_{band.name}", "Asphalt", band.corners(-half, half), band.z - 2, band.z)
			build_highway_markings(m, band, half)
			continue
		surface = "Concrete"
		beside = [layout[n].kind for n in names[max(i - 1, 0):i + 2]]
		bottom = -TRENCH - 2 if "Sunken" in beside else -2
		if band.kind != "Climb":
			m.prism(f"Ground_{band.name}", surface, band.corners(-half, half), bottom, 0)
			continue
		w = NOTCHES["Width"] / 2
		edges = [-half] + [e for c in NOTCHES["Centres"] for e in (c - w, c + w)] + [half]
		for k, (x0, x1) in enumerate(zip(edges, edges[1:])):
			if k % 2 == 0:
				m.prism(f"Ground_{band.name}", surface, band.corners(x0, x1), bottom, 0)
				continue
			rows = []
			for s in range(17):  # eased from the trench floor up to the lot, then flat
				d = NOTCHES["Length"] * s / 16
				z = eased(d, 0, NOTCHES["Length"], -TRENCH, 0)
				rows.append(((x0, band.south(x0) + d, z), (x1, band.south(x1) + d, z)))
			rows.append(((x0, band.north(x0), 0), (x1, band.north(x1), 0)))
			m.loft(f"Ground_{band.name}_Notch", "Asphalt", rows, bottom)


def lane_line(m, band, name, v, width, z, inner, dashed=False):
	"""A line along a highway at v across it, clipped to world |x| <= inner; dashed or solid."""
	u0, u1 = band.u_at(-inner, v), band.u_at(inner, v)
	with m.frame(band.local()):
		if not dashed:
			m.flat(name, name, u0, u1, v - width, v + width, z)
			return
		u = u0 + 4
		while u + 10 < u1:
			m.flat(name, name, u, u + 10, v - width, v + width, z)
			u += 22


def build_highway_markings(m, band, half):
	z, inner, w = band.z + 0.04, half - 3, HIGHWAY / 2  # up to the dark wall in the tunnels
	for v in (-w + SHOULDER, w - SHOULDER):
		lane_line(m, band, "Markings", v, 0.4, z, inner)
	for k in range(1, LANES):  # dashed lines between the lanes of each half
		lane_line(m, band, "Markings", -w + SHOULDER + LANE * k, 0.4, z, inner, dashed=True)
		lane_line(m, band, "Markings", w - SHOULDER - LANE * k, 0.4, z, inner, dashed=True)
	for off in (-0.9, 0.9):  # double yellow down the middle (no median barrier: nothing blocks the lanes)
		lane_line(m, band, "Yellow", off, 0.3, z, inner)


def build_patches(m, rng, layout, fly):
	"""Darker repair patches on the roads and stains on the lots (decals under the lines)."""
	for band in layout.values():
		if band.kind in HIGHWAYS:
			for _ in range(5):
				u, v = rng.uniform(-170, 150), rng.uniform(-HIGHWAY / 2 + 6, HIGHWAY / 2 - 20)
				with m.frame(band.local()):
					m.flat("Patch", "Patch", u, u + rng.uniform(8, 20), v, v + rng.uniform(5, 12), band.z + 0.03)
		elif band.kind in LOTS:
			keep_out = lot_keep_out(band, fly)
			for _ in range(5):
				x, w = rng.uniform(-180, 160), rng.uniform(8, 18)
				if any(a - 2 < x + w and x < b + 2 for a, b in keep_out):
					continue
				y0 = max(band.south(x), band.south(x + w)) + rng.uniform(4, 20)
				y1 = min(y0 + rng.uniform(6, 14), min(band.north(x), band.north(x + w)) - 4)
				if y1 > y0 + 2:
					m.flat("ConcreteDark", "ConcreteDark", x, x + w, y0, y1, 0.03)


def build_walls(m, layout):
	"""Flat stretches of the side walls (the hill's are in build_hill), tunnels, portals, the N / S walls."""
	half = WIDTH / 2 + DEPTH
	end = course_end()
	for band in layout.values():
		if band.kind == "Hill":
			continue
		for side, x0, x1 in (("West", -half, -WIDTH / 2), ("East", WIDTH / 2, half)):
			if band.kind in HIGHWAYS:
				m.prism(f"Wall_{side}", "Wall", band.corners(x0, x1), band.z + TUNNEL, WALL_H)  # over the tunnel
				dark = (x0, x0 + 2) if side == "West" else (x1 - 2, x1)
				m.prism("TunnelEnd", "TunnelEnd", band.corners(*dark), band.z, band.z + TUNNEL)
				build_portal(m, band, side)
			else:
				m.prism(f"Wall_{side}", "Wall", band.corners(x0, x1), 0, WALL_H)
				build_pilasters(m, band, side)
	m.box("Wall_South", "Wall", -half, half, -END_GAP, 0, 0, HILL["Top"] + WALL_H)
	m.box("Wall_North", "Wall", -half, half, end, end + END_GAP, 0, WALL_H)


def build_portal(m, band, side):
	"""A frame around a tunnel's mouth: posts beside it (on the lots), a beam over it."""
	face = WIDTH / 2 if side == "East" else -WIDTH / 2
	out = -1.5 if side == "East" else 1.5
	x0, x1 = sorted((face, face + out))
	s, n = band.south(face), band.north(face)
	m.box("Portals", "Trim", x0, x1, s - 3, s, 0, WALL_H)
	m.box("Portals", "Trim", x0, x1, n, n + 3, 0, WALL_H)
	m.box("Portals", "Trim", x0, x1, s, n, band.z + TUNNEL, band.z + TUNNEL + 4)


def build_pilasters(m, band, side):
	face = WIDTH / 2 if side == "East" else -WIDTH / 2
	out = -0.8 if side == "East" else 0.8
	x0, x1 = sorted((face, face + out))
	y, n = band.south(face) + 12, band.north(face)
	while y + 2 < n - 6:
		m.box("Pilasters", "Trim", x0, x1, y, y + 2, 0, WALL_H)
		y += 24


def kicker_spots(rng, count, keep_out):
	"""x of each kicker in a lot: spread out, at least 70 studs apart, clear of keep_out x ranges."""
	limit = WIDTH / 2 - KICKER[0] / 2 - 20
	reach = KICKER[0] / 2 + 6
	while True:
		xs = sorted(rng.uniform(-limit, limit) for _ in range(count))
		apart = all(b - a >= 70 for a, b in zip(xs, xs[1:]))
		if apart and not any(a - reach < x < b + reach for x in xs for a, b in keep_out):
			return xs


def lot_keep_out(band, fly):
	"""x ranges a lot's kickers, barriers and patches stay out of: notches, the ramp, the deck."""
	if band.kind == "Climb":
		w = NOTCHES["Width"] / 2
		return [(c - w, c + w) for c in NOTCHES["Centres"]]
	half = FLY["Width"] / 2 + 6
	if band.kind == "OnRamp":
		return [(-half, half)]
	if band.kind == "Under":
		xs = [fly["cx"](band.y0 + (band.y1 - band.y0) * k / 10) for k in range(-3, 14)]
		return [(min(xs) - half, max(xs) + half)]
	return []


def build_lots(m, props, rng, layout, fly):
	"""Each lot: kickers lined up to jump the next highway (into props: Studio puts the steel ramp
	from art/props there), then barrier rows (Barriers, beside the OnRamp's ramp) or open concrete.
	Barrier rows run along the lot's south edge. Returns each lot's kicker run-up lanes (x ranges)."""
	lanes_by_lot = {}
	counter = 0
	width, length, height = KICKER
	for band in layout.values():
		if band.kind not in LOTS:
			continue
		keep_out = lot_keep_out(band, fly)
		lanes = []
		for x in kicker_spots(rng, rng.choice([2, 3]), keep_out):
			counter += 1
			top = min(band.north(x - width / 2), band.north(x + width / 2)) - KICK_GAP
			props.wedge(f"Kicker_{counter}", "Kicker", x - width / 2, x + width / 2, top - length, length, height)
			lanes.append((x - width / 2 - 8, x + width / 2 + 8))
			SPOTS["Kickers"].append({"Name": f"Kicker_{counter}", "Lot": band.name, "X": x, "Y": top - length})
		lanes_by_lot[band.name] = lanes
		if band.kind in ("Barriers", "OnRamp"):
			blocked = lanes + [(a - 4, b + 4) for a, b in keep_out]
			with m.frame(lambda x, y, z, t=band.ts: (x, y + t * x, z)):  # rows follow the south edge
				for row_y in (band.y0 + 12, band.y0 + 26):  # before the kickers' feet
					x = -WIDTH / 2 + 10
					while x < WIDTH / 2 - 10:
						length_x = rng.choice([10, 14, 18])
						x1 = min(x + length_x, WIDTH / 2 - 10)
						if not any(a < x1 and x < b for a, b in blocked):
							m.extrude_x("Barriers", "Barrier", x, x1, row_y, JERSEY)
						x = x1 + rng.choice([6, 10, 16])
	return lanes_by_lot


def build_gantries(m, layout):
	"""A gantry over every highway at its gu, square to the highway: posts on the lots, a board over
	the middle of each half facing its oncoming traffic."""
	for band in layout.values():
		if band.kind not in HIGHWAYS:
			continue
		gx, w = band.gu, HIGHWAY / 2
		south, north = -w - 5, w + 5
		with m.frame(band.local()):
			for py in (south, north):
				m.box("Gantries", "Gantry", gx - 0.75, gx + 0.75, py - 0.75, py + 0.75, 0, 22)
			m.box("Gantries", "Gantry", gx - 0.75, gx + 0.75, south - 0.75, north + 0.75, 22, 24.5)
			south_half, north_half = (-w + SHOULDER) / 2, (w - SHOULDER) / 2
			for (ya, yb), x0, x1, normal in (
				((south_half - SIGN / 2, south_half + SIGN / 2), gx - 1.15, gx - 0.75, (-1, 0)),
				((north_half - SIGN / 2, north_half + SIGN / 2), gx + 0.75, gx + 1.15, (1, 0)),
			):
				m.box("Signs", "Sign", x0, x1, ya, yb, 15.5, 24)
				face = x0 - 0.05 if normal[0] < 0 else x1 + 0.05
				for bz, share in ((21.6, 0.7), (19.6, 0.5), (17.6, 0.6)):
					width = (yb - ya - 4) * share
					# text runs from the board's left edge as seen by the oncoming driver
					start = yb - 2 if normal[0] < 0 else ya + 2
					centre_y = start - width / 2 if normal[0] < 0 else start + width / 2
					m.facade("SignText", "SignText", (face, centre_y, bz + 0.55), normal, width, 1.1)
		x, y, _ = band.to_world(gx, 0)
		SPOTS["Gantries"].append({"Highway": band.name, "X": x, "Y": y, "Yaw": band.angle})


def under_flyover(fly, x, y):
	"""Whether (x, y) is under the ramp or the deck (with a margin)."""
	half = FLY["Width"] / 2 + 6
	return fly["r0"] - 4 <= y <= fly["broken"] + 10 and abs(x - fly["cx"](y)) < half


def build_lamps(m, layout, lanes_by_lot, fly):
	"""Lamps along both edges of every highway, on the lots, arms over the road; never in a kicker's
	run-up, under the flyover or by the gantry."""
	names = list(layout)
	w = HIGHWAY / 2
	for i, band in enumerate(layout.values()):
		if band.kind not in HIGHWAYS:
			continue
		for edge, toward, neighbour in ((-w - 3, 1, layout[names[i - 1]]), (w + 3, -1, layout[names[i + 1]])):
			lanes = lanes_by_lot.get(neighbour.name, []) + lot_keep_out(neighbour, fly)
			for u in range(-170, 171, 68):
				x, y, _ = band.to_world(u, edge)
				if abs(u - band.gu) < 8 or any(a < x < b for a, b in lanes) or under_flyover(fly, x, y) or abs(x) > 185:
					continue
				with m.frame(band.local()):
					m.box("Lamps", "Lamp", u - 0.4, u + 0.4, edge - 0.4, edge + 0.4, 0, 16)
					arm0, arm1 = sorted((edge + 0.4 * toward, edge + 6 * toward))
					m.box("Lamps", "Lamp", u - 0.3, u + 0.3, arm0, arm1, 15.2, 15.8)
					h0, h1 = sorted((edge + 4 * toward, edge + 6.5 * toward))
					m.box("LampHeads", "LampHead", u - 0.8, u + 0.8, h0, h1, 14.4, 15.2)
				ax, ay = -math.sin(band.angle) * toward, math.cos(band.angle) * toward
				SPOTS["Lamps"].append({"X": x, "Y": y, "ArmX": ax, "ArmY": ay})


def build_containers(m, rng, layout):
	end = layout["End"]
	length, width, height = 20, 8, 8.6
	for row, row_y in enumerate((end.y1 - 34, end.y1 - 18)):
		x = -WIDTH / 2 + 8 + row * 10
		while x + length < WIDTH / 2 - 8:
			for level in range(rng.choice([1, 2, 2, 3])):
				colour = rng.choice(CONTAINER_COLOURS)
				m.box(f"Containers_{colour}", colour, x, x + length, row_y, row_y + width, level * height, (level + 1) * height)
				SPOTS["Containers"].append({"X": x + length / 2, "Y": row_y + width / 2, "Z": level * height, "Colour": colour})
			x += length + rng.choice([4, 6, 10])


def flyover_path(layout):
	"""The flyover's path: ramp r0 -> r1 straight up the OnRamp lot's middle, then the deck's centre
	swings east (cx, eased) until `whole`, then the jagged end to `broken`."""
	ramp = next(b for b in layout.values() if b.kind == "OnRamp")
	highways = [b for b in layout.values() if b.kind in HIGHWAYS]
	crossed = next(b for b in highways if b.y0 > ramp.y0)
	last = highways[-1]
	half = FLY["Width"] / 2
	r0 = ramp.y0 + FLY["Lead"]
	r1 = min(crossed.south(-half - 6), crossed.south(half + 6)) - 4
	broken = last.y0 + FLY["End"]
	whole = broken - 8

	def cx(y):
		return eased(y, r1, whole, 0, FLY["Swing"])

	return {"r0": r0, "r1": r1, "whole": whole, "broken": broken, "cx": cx, "crossed": crossed, "last": last}


def deck_frame(fly, y):
	"""Deck centre (x, y) and its right normal at y along the curve."""
	d = 0.5
	cx = fly["cx"]
	tx, ty = cx(y + d) - cx(y - d), 2 * d
	length = math.hypot(tx, ty)
	return (cx(y), y), (ty / length, -tx / length)


def deck_point(frame, o, z):
	"""The point o studs right of the deck's centre at a deck_frame, at height z."""
	(px, py), (nx, ny) = frame
	return (px + nx * o, py + ny * o, z)


def build_flyover(m, rng, layout, fly):
	"""The high route: an eased ramp up the middle of the OnRamp lot, then a deck curving east on
	pillars over the next highway and lot (pillars only in the median and the lots, never in a lane).
	Edge walls with gaps to drop off through; the deck ends broken FLY End studs into the last
	highway, rebar out of its jagged end, and the pillar it never reached stands in that median."""
	top, half, thick = FLY["Top"], FLY["Width"] / 2, FLY["Deck"]
	r0, r1, whole, broken = fly["r0"], fly["r1"], fly["whole"], fly["broken"]
	ramp = [(r0 + (r1 - r0) * k / 24, 0.0) for k in range(25)]
	ramp = [(y, eased(y, r0, r1, 0, top)) for y, _ in ramp]
	m.loft("Flyover", "Asphalt", [((-half, y, z), (half, y, z)) for y, z in ramp], 0)
	stations = [r1 + (whole - r1) * k / 48 for k in range(49)]
	frames = [deck_frame(fly, y) for y in stations]

	m.loft("Flyover", "Asphalt", [(deck_point(f, -half, top), deck_point(f, half, top)) for f in frames], top - thick)
	swing = FLY["Swing"]
	for k in range(4):  # the jagged end: four strips of different lengths, rebar out of each
		x0, x1 = swing - half + 2 * half * k / 4, swing - half + 2 * half * (k + 1) / 4
		end = whole + rng.uniform(1, 8)
		m.box("Flyover", "Asphalt", x0, x1, whole, end, top - thick + rng.uniform(0, 1.2), top)
		for _bar in range(3):
			bx = rng.uniform(x0 + 1, x1 - 1)
			bz = top - rng.uniform(0.8, thick - 0.6)
			reach = rng.uniform(3, 7)
			m.box("Rebar", "Rebar", bx - 0.2, bx + 0.2, end, end + reach, bz - 0.2 - reach * 0.15, bz + 0.2)
	# concrete skins on the sides (the solid is asphalt so the road reads as road)
	for side in (-1, 1):
		x = side * (half + 0.05)
		for (ya, za), (yb, zb) in zip(ramp, ramp[1:]):
			if zb > 0.05:
				pts = [(x, ya, 0), (x, yb, 0), (x, yb, zb), (x, ya, za)]
				m.quad("Flyover_Sides", "Wall", pts if side > 0 else list(reversed(pts)))
		for fa, fb in zip(frames, frames[1:]):
			o = side * (half + 0.05)
			pts = [deck_point(fa, o, top - thick), deck_point(fb, o, top - thick), deck_point(fb, o, top), deck_point(fa, o, top)]
			m.quad("Flyover_Sides", "Wall", pts if side > 0 else list(reversed(pts)))
	# lines: the edges and a dashed centre, a quad per station so they follow the slope and the curve
	for o in (-half + 2, half - 2):
		for (ya, za), (yb, zb) in zip(ramp, ramp[1:]):
			m.quad("Markings", "Markings", [(o - 0.4, ya, za + 0.05), (o + 0.4, ya, za + 0.05), (o + 0.4, yb, zb + 0.05), (o - 0.4, yb, zb + 0.05)])
		for fa, fb in zip(frames, frames[1:]):
			m.quad("Markings", "Markings", [deck_point(fa, o - 0.4, top + 0.05), deck_point(fa, o + 0.4, top + 0.05), deck_point(fb, o + 0.4, top + 0.05), deck_point(fb, o - 0.4, top + 0.05)])
	for k, (fa, fb) in enumerate(zip(frames, frames[1:])):
		if k % 4 < 2:
			m.quad("Markings", "Markings", [deck_point(fa, -0.4, top + 0.05), deck_point(fa, 0.4, top + 0.05), deck_point(fb, 0.4, top + 0.05), deck_point(fb, -0.4, top + 0.05)])
	# edge walls in pieces with gaps (4 stations on, 3 off), staggered per side
	for side, offset in ((-1, 0), (1, 3)):
		inner, outer = side * (half - 1.2), side * half
		k = offset
		while k + 1 < len(frames):
			run = frames[k:min(k + 5, len(frames))]
			if len(run) > 1:
				m.loft("Parapets", "Wall", [(deck_point(f, inner, top + 2.6), deck_point(f, outer, top + 2.6)) for f in run], top)
			k += 7
	# pillars: the crossed highway's median, both ends of the lot under the deck
	crossed, last = fly["crossed"], fly["last"]
	y = (crossed.y0 + crossed.y1) / 2
	for _ in range(20):  # where the deck's centre meets the crossed highway's median
		y = (crossed.y0 + crossed.y1) / 2 + crossed.ts * fly["cx"](y)
	um = fly["cx"](y) / math.cos(crossed.angle)
	with m.frame(crossed.local()):
		for u in (um - PILLAR, um + PILLAR):
			m.box("Pillars", "Wall", u - 2.5, u + 2.5, -1.5, 1.5, 0, top - thick)
	under = next(b for b in layout.values() if b.kind == "Under")
	for py in (under.y0 + 10, under.y1 - 10):
		(px, pyy), (nx, ny) = deck_frame(fly, py)
		with m.frame(turned(px, pyy, math.atan2(ny, nx))):
			for o in (-PILLAR, PILLAR):
				m.box("Pillars", "Wall", o - 2.5, o + 2.5, -1.5, 1.5, 0, top - thick)
	# the pillar it never reached, rebar sticking out of its top
	mid = (last.y0 + last.y1) / 2
	stub = top - thick - 7
	for px in (swing - PILLAR, swing + PILLAR):
		m.box("Pillars", "Wall", px - 2.5, px + 2.5, mid - 1.5, mid + 1.5, 0, stub)
		for dx in (-1.4, 0, 1.4):
			m.box("Rebar", "Rebar", px + dx - 0.2, px + dx + 0.2, mid - 0.2, mid + 0.2, stub, stub + rng.uniform(2, 4))


def plan_hazards(layout, fly):
	"""Boost pads in front of the middle-most kicker of each lot; rams by the walls of the OnRamp
	and Under lots, punching across, ahead of the kickers' feet."""
	by_lot = {}
	for k in SPOTS["Kickers"]:
		by_lot.setdefault(k["Lot"], []).append(k)
	for lot, kickers in by_lot.items():
		k = min(kickers, key=lambda s: abs(s["X"]))
		SPOTS["BoostPads"].append({"X": k["X"], "Y": k["Y"] - 16})
	for band in layout.values():
		if band.kind not in ("OnRamp", "Under"):
			continue
		for side in (-1, 1):
			x = side * 178
			y = band.north(x) - KICK_GAP - KICKER[1] - 16
			SPOTS["Rams"].append({"X": x, "Y": y, "Punch": -side})


def build_markers(collection, layout):
	spawn = bpy.data.objects.new("Spawn", None)
	spawn.empty_display_type = "SINGLE_ARROW"
	spawn.empty_display_size = 12
	spawn.rotation_euler = (-math.pi / 2, 0, 0)  # arrow (+Z) points north (+Y)
	spawn.location = (0, SPAWN_Y, HILL["Top"])
	collection.objects.link(spawn)
	inside = WIDTH / 2 + DEPTH - 12  # traffic starts / ends this far out (world x), in the tunnel's dark
	w = HIGHWAY / 2
	for band in layout.values():
		if band.kind not in HIGHWAYS:
			continue
		lanes = [(f"E{k + 1}", -w + SHOULDER + LANE * (k + 0.5), 1) for k in range(LANES)]  # east = south half (right-hand traffic)
		lanes += [(f"W{k + 1}", w - SHOULDER - LANE * (k + 0.5), -1) for k in range(LANES)]
		for lane, v, sign in lanes:
			for end, x in (("Start", -sign * inside), ("End", sign * inside)):
				name = f"Traffic_{band.name}_{lane}_{end}"
				p = band.to_world(band.u_at(x, v), v, band.z)
				marker = bpy.data.objects.new(name, None)
				marker.empty_display_type = "SINGLE_ARROW"
				marker.empty_display_size = 8
				marker.rotation_euler = (0, sign * math.pi / 2, band.angle)  # arrow along the traffic
				marker.location = p
				collection.objects.link(marker)
				dx, dy = math.cos(band.angle) * sign, math.sin(band.angle) * sign
				SPOTS["Traffic"].append({"Name": name, "X": p[0], "Y": p[1], "Z": p[2], "DirX": dx, "DirY": dy})


# ---------------------------------------------------------------- the city outside


class Ring:
	"""One side of a ring around the course's footprint, in local coordinates: a along the side,
	o outward from the footprint's edge. to_world turns a local rectangle into world bounds."""

	def __init__(self, side, half, south, north):
		self.side, self.half, self.south, self.north = side, half, south, north

	def point(self, a, o):
		if self.side == "East":
			return self.half + o, a
		if self.side == "West":
			return -self.half - o, a
		if self.side == "North":
			return a, self.north + o
		return a, self.south - o

	def rect(self, a0, a1, o0, o1):
		(xa, ya), (xb, yb) = self.point(a0, o0), self.point(a1, o1)
		return min(xa, xb), max(xa, xb), min(ya, yb), max(ya, yb)


def rings():
	half = WIDTH / 2 + DEPTH
	south, north = -END_GAP, course_end() + END_GAP
	return [Ring(side, half, south, north) for side in ("East", "West", "North", "South")], half, south, north


def slabs(m, name, colour, ring, a0, a1, o0, o1):
	"""A ground slab along a ring side, cut into equal pieces no longer than MAX_PART."""
	count = math.ceil((a1 - a0) / MAX_PART)
	step = (a1 - a0) / count
	for k in range(count):
		piece = f"{name}_{k + 1}" if count > 1 else name
		m.box(piece, colour, *ring.rect(a0 + k * step, a0 + (k + 1) * step, o0, o1), -2, 0)


def side_span(ring, o_inner, o_outer):
	"""The `a` range of this ring between o_inner and o_outer: east / west run past the ends to
	cover the corners; north / south stop where the sides begin, so nothing overlaps."""
	if ring.side in ("East", "West"):
		return ring.south - o_outer, ring.north + o_outer
	return -ring.half - o_inner, ring.half + o_inner


def build_city_ring(m, rng):
	all_rings, half, south, north = rings()
	road, blocks, towers, cross, walk = OUTER["Road"], OUTER["Blocks"], OUTER["Towers"], OUTER["Cross"], OUTER["Sidewalk"]
	counter = [0]
	for ring in all_rings:
		# the road around the course
		a0, a1 = side_span(ring, 0, road)
		m.box(f"Outer_Road_{ring.side}", "Asphalt", *ring.rect(a0, a1, 0, road), -2, 0)
		mid = road / 2
		a = a0 + 6
		while a + 10 < a1 - 6:
			m.flat("Markings", "Markings", *ring.rect(a, a + 10, mid - 0.4, mid + 0.4), 0.04)
			a += 22
		# city blocks split by cross streets
		a0, a1 = side_span(ring, road, road + blocks)
		a = a0
		while a < a1:
			length = min(rng.uniform(100, 150), a1 - a)
			if a1 - (a + length) < 60:
				length = a1 - a  # don't leave a sliver
			m.box(f"Outer_Blocks_{ring.side}", "Sidewalk", *ring.rect(a, a + length, road, road + blocks), -2, 0)
			build_block(m, rng, ring, a + walk, a + length - walk, road + walk, road + blocks - walk, counter)
			a += length
			if a < a1 - 1:
				street = min(cross, a1 - a)
				m.box(f"Outer_Streets_{ring.side}", "Asphalt", *ring.rect(a, a + street, road, road + blocks), -2, 0)
				a += street
		# a ring of mid-rise buildings with a few landmark towers
		o0, o1 = road + blocks, road + blocks + towers
		a0, a1 = side_span(ring, o0, o1)
		slabs(m, f"Outer_Towers_{ring.side}", "Sidewalk", ring, a0, a1, o0, o1)
		a = a0 + 10
		while a < a1 - 40:
			length = rng.uniform(40, 70)
			if a + length > a1 - 10:
				break
			depth = rng.uniform(40, 80)
			o = o0 + rng.uniform(10, towers - depth - 10)
			counter[0] += 1
			if rng.random() < LANDMARK:
				style = rng.choice(["Office", "Office", "Stepped"])
				floors = rng.randint(16, 26)
			else:
				style = rng.choice(["Apartment", "Apartment", "Office", "Stepped"])
				floors = rng.randint(6, 12)
			building(m, rng, counter[0], ring.rect(a, a + length, o, o + depth), style, floors)
			a += length + rng.uniform(10, 24)
		# the edge: one more road, then fields, so the map doesn't end in a cliff
		o0 = road + blocks + towers
		o1 = o0 + road
		slabs(m, f"Outer_Edge_{ring.side}", "Asphalt", ring, *side_span(ring, o0, o1), o0, o1)
		o2 = o1 + OUTER["Fields"]
		slabs(m, f"Outer_Fields_{ring.side}", "Grass", ring, *side_span(ring, o1, o2), o1, o2)


def build_block(m, rng, ring, a0, a1, o0, o1, counter):
	"""Lots in a city block: 1-3 along it, 1-2 deep, with gaps; a style and height for each."""
	along = split_lots(rng, a0, a1, rng.choice([1, 2, 2, 3]))
	deep = split_lots(rng, o0, o1, rng.choice([1, 2]))
	for la, lb in along:
		for lo, lp in deep:
			counter[0] += 1
			near = lo - o0 < 10  # the lot facing the course road
			style = rng.choice(["Shops", "Apartment", "Warehouse"] if near else ["Apartment", "Office", "Stepped", "Warehouse"])
			floors = {
				"Shops": rng.randint(2, 3),
				"Apartment": rng.randint(4, 10),
				"Warehouse": rng.randint(2, 3),
				"Office": rng.randint(6, 12),
				"Stepped": rng.randint(6, 10),
			}[style]
			building(m, rng, counter[0], ring.rect(la, lb, lo, lp), style, floors)


def split_lots(rng, start, end, count):
	gap = 8
	size = (end - start - gap * (count - 1)) / count
	lots = []
	for k in range(count):
		a = start + k * (size + gap)
		lots.append((a, a + size))
	return lots


# ---------------------------------------------------------------- buildings


def building(m, rng, index, bounds, style, floors):
	x0, x1, y0, y1 = bounds
	inset = 2  # room around the footprint for roof caps and awnings, inside the lot
	x0, x1, y0, y1 = x0 + inset, x1 - inset, y0 + inset, y1 - inset
	if x1 - x0 < 16 or y1 - y0 < 16:
		return
	colour = rng.choice(STYLES[style])
	body = f"Bld_{index:03d}"
	# detail meshes grouped by 400-stud map cell: under 20k triangles and Roblox's 2048-stud size cap
	chunk = f"{int((x0 + x1) // 800 + 20)}_{int((y0 + y1) // 800 + 20)}"
	height = floors * FLOOR

	def detail(name):
		return f"{name}_{chunk}"

	if style == "Office":
		m.box(body, colour, x0, x1, y0, y1, 0, height)
		ribbons(m, detail("Glass"), "Glass", x0, x1, y0, y1, 1, floors)
		storefront(m, detail("Shopfront"), x0, x1, y0, y1)
		# crown: a setback top storey or two, then a cap; the tallest get a mast
		sx, sy = (x1 - x0) * 0.18, (y1 - y0) * 0.18
		crown = rng.choice([1, 2])
		m.box(body, colour, x0 + sx, x1 - sx, y0 + sy, y1 - sy, height, height + crown * FLOOR)
		ribbons(m, detail("Glass"), "Glass", x0 + sx, x1 - sx, y0 + sy, y1 - sy, 0, crown, base=height)
		top = height + crown * FLOOR
		m.box(detail("RoofCap"), "RoofCap", x0 + sx - 0.6, x1 - sx + 0.6, y0 + sy - 0.6, y1 - sy + 0.6, top, top + 1.5)
		if floors >= 22:
			cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
			m.box(detail("RoofGear"), "RoofGear", cx - 1, cx + 1, cy - 1, cy + 1, top + 1.5, top + 30)
	elif style == "Stepped":
		tiers = [(0, 0.55), (0.12, 0.3), (0.24, 0.15)]  # inset share, share of the height
		base = 0
		for k, (share_in, share_h) in enumerate(tiers):
			tf = max(int(round(floors * share_h)), 1)
			ix, iy = (x1 - x0) * share_in, (y1 - y0) * share_in
			tx0, tx1, ty0, ty1 = x0 + ix, x1 - ix, y0 + iy, y1 - iy
			m.box(body, colour, tx0, tx1, ty0, ty1, base, base + tf * FLOOR)
			windows(m, detail("Window"), "Window", tx0, tx1, ty0, ty1, 1 if k == 0 else 0, tf, base=base)
			base += tf * FLOOR
		ix, iy = (x1 - x0) * tiers[-1][0], (y1 - y0) * tiers[-1][0]
		m.box(detail("RoofCap"), "RoofCap", x0 + ix - 0.6, x1 - ix + 0.6, y0 + iy - 0.6, y1 - iy + 0.6, base, base + 1.5)
		storefront(m, detail("Shopfront"), x0, x1, y0, y1)
	elif style == "Apartment":
		m.box(body, colour, x0, x1, y0, y1, 0, height)
		windows(m, detail("Window"), "Window", x0, x1, y0, y1, 1, floors)
		storefront(m, detail("Shopfront"), x0, x1, y0, y1)
		roof(m, rng, detail, x0, x1, y0, y1, height, tank=rng.random() < 0.6)
	elif style == "Warehouse":
		m.box(body, colour, x0, x1, y0, y1, 0, height)
		ribbons(m, detail("Window"), "Window", x0, x1, y0, y1, floors - 1, floors, band=3)
		doors(m, detail("Door"), x0, x1, y0, y1)
		roof(m, rng, detail, x0, x1, y0, y1, height, tank=False)
	else:  # Shops
		m.box(body, colour, x0, x1, y0, y1, 0, height)
		windows(m, detail("Window"), "Window", x0, x1, y0, y1, 1, floors)
		storefront(m, detail("Shopfront"), x0, x1, y0, y1)
		awnings(m, detail, rng, x0, x1, y0, y1)
		roof(m, rng, detail, x0, x1, y0, y1, height, tank=False)


def faces_of(x0, x1, y0, y1):
	"""Each facade: (outward normal, centre x, centre y, length)."""
	return [
		((0, -1), (x0 + x1) / 2, y0, x1 - x0),
		((0, 1), (x0 + x1) / 2, y1, x1 - x0),
		((-1, 0), x0, (y0 + y1) / 2, y1 - y0),
		((1, 0), x1, (y0 + y1) / 2, y1 - y0),
	]


def windows(m, name, colour, x0, x1, y0, y1, first, floors, base=0, spacing=7.5, size=(3.6, 5)):
	"""A grid of window quads on every facade, floors first..floors-1."""
	for (nx, ny), cx, cy, length in faces_of(x0, x1, y0, y1):
		count = max(int((length - 4) // spacing), 1)
		start = -(count - 1) * spacing / 2
		for f in range(first, floors):
			z = base + f * FLOOR + 3.5 + size[1] / 2
			for k in range(count):
				off = start + k * spacing
				px, py = cx + nx * 0.12 + (-ny) * off, cy + ny * 0.12 + nx * off
				m.facade(name, colour, (px, py, z), (nx, ny), size[0], size[1])


def ribbons(m, name, colour, x0, x1, y0, y1, first, floors, base=0, band=6.5):
	"""A band of glass around every storey, first..floors-1 (curtain-wall offices)."""
	for (nx, ny), cx, cy, length in faces_of(x0, x1, y0, y1):
		for f in range(first, floors):
			z = base + f * FLOOR + 2.5 + band / 2
			m.facade(name, colour, (cx + nx * 0.12, cy + ny * 0.12, z), (nx, ny), length - 2, band)


def storefront(m, name, x0, x1, y0, y1):
	for (nx, ny), cx, cy, length in faces_of(x0, x1, y0, y1):
		m.facade(name, "Shopfront", (cx + nx * 0.12, cy + ny * 0.12, 5.5), (nx, ny), length - 4, 8)


def doors(m, name, x0, x1, y0, y1):
	"""Roll-up loading doors along the long facades."""
	for (nx, ny), cx, cy, length in faces_of(x0, x1, y0, y1):
		if length < max(x1 - x0, y1 - y0) - 0.1:
			continue
		count = max(int(length // 22), 1)
		start = -(count - 1) * 22 / 2
		for k in range(count):
			off = start + k * 22
			m.facade(name, "Door", (cx + nx * 0.12 + (-ny) * off, cy + ny * 0.12 + nx * off, 6), (nx, ny), 12, 12)


def awnings(m, detail, rng, x0, x1, y0, y1):
	colour = rng.choice(["AwningRed", "AwningBlue", "AwningGreen"])
	name = detail(colour)
	z0, z1 = 10, 10.8
	m.box(name, colour, x0 + 2, x1 - 2, y0 - 2, y0, z0, z1)  # south
	m.box(name, colour, x0 + 2, x1 - 2, y1, y1 + 2, z0, z1)  # north
	m.box(name, colour, x0 - 2, x0, y0 + 2, y1 - 2, z0, z1)  # west
	m.box(name, colour, x1, x1 + 2, y0 + 2, y1 - 2, z0, z1)  # east


def roof(m, rng, detail, x0, x1, y0, y1, height, tank):
	m.box(detail("RoofCap"), "RoofCap", x0 - 0.6, x1 + 0.6, y0 - 0.6, y1 + 0.6, height, height + 1.2)
	top = height + 1.2
	spots = []
	for _ in range(rng.randint(1, 3)):
		for _try in range(20):
			w, d = rng.uniform(5, 9), rng.uniform(5, 9)
			px = rng.uniform(x0 + 3 + w / 2, x1 - 3 - w / 2)
			py = rng.uniform(y0 + 3 + d / 2, y1 - 3 - d / 2)
			if all(abs(px - sx) > (w + sw) / 2 + 2 or abs(py - sy) > (d + sd) / 2 + 2 for sx, sy, sw, sd in spots):
				spots.append((px, py, w, d))
				m.box(detail("RoofGear"), "RoofGear", px - w / 2, px + w / 2, py - d / 2, py + d / 2, top, top + rng.uniform(3, 6))
				break
	if tank:
		for _try in range(20):
			px = rng.uniform(x0 + 8, x1 - 8)
			py = rng.uniform(y0 + 8, y1 - 8)
			if all(abs(px - sx) > sw / 2 + 7 or abs(py - sy) > sd / 2 + 7 for sx, sy, sw, sd in spots):
				for lx, ly in ((-3, -3), (3, -3), (3, 3), (-3, 3)):
					m.box(detail("Door"), "Door", px + lx - 0.4, px + lx + 0.4, py + ly - 0.4, py + ly + 0.4, top, top + 6)
				m.cylinder(detail("Brick"), "Brick", px, py, top + 6, 4.5, 8)
				m.cylinder(detail("RoofCap"), "RoofCap", px, py, top + 14, 5, 1)
				break


# ---------------------------------------------------------------- build


def clear(name):
	col = bpy.data.collections.get(name)
	if col:
		for obj in list(col.objects):
			mesh = obj.data if obj.type == "MESH" else None
			bpy.data.objects.remove(obj)
			if mesh and mesh.users == 0:
				bpy.data.meshes.remove(mesh)
		bpy.data.collections.remove(col)
	col = bpy.data.collections.new(name)
	bpy.context.scene.collection.children.link(col)
	return col


def build_highway():
	rng = random.Random(SEED)
	col = clear("Highway")
	m = Meshes()
	props = Meshes()  # breakable props: built in Studio from these, never exported
	layout = bands()
	fly = flyover_path(layout)
	SPOTS.clear()
	SPOTS.update({k: [] for k in ("Kickers", "Lamps", "Gantries", "Containers", "Traffic", "BoostPads", "Rams")})
	build_hill(m)
	build_kerbs(m, layout)
	build_start(m)
	build_hill_dressing(m)
	build_ground(m, layout)
	build_walls(m, layout)
	build_coping(m)
	build_railing(m)
	build_wall_dressing(m, layout)
	lanes = build_lots(m, props, rng, layout, fly)
	build_gantries(props, layout)
	build_lamps(props, layout, lanes, fly)
	build_containers(props, rng, layout)
	build_flyover(m, random.Random(SEED * 13), layout, fly)
	build_patches(m, random.Random(SEED * 17), layout, fly)
	plan_hazards(layout, fly)
	build_city_ring(m, random.Random(SEED * 7))  # own seed: course edits never reshuffle the city
	build_markers(col, layout)
	m.build(col)
	props.build(clear("Highway_Props"))
	print(f"Highway: {WIDTH} studs wide, {course_end():.1f} long")


def export_highway(path, names=None):
	"""names: only these meshes (a small re-upload that replaces just them in Studio)."""
	for obj in bpy.data.objects:  # select_all skips hidden collections: a stray selection there got exported
		obj.select_set(False)
	for obj in bpy.data.collections["Highway"].objects:
		if obj.type == "MESH" and (names is None or obj.name in names):
			obj.select_set(True)
	bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True)
	print(f"exported {path}")


def export_layout(path):
	"""The last build's spots in Blender axes (x east, y north, z up), for placing the Studio-side
	pieces: kickers, lamps, gantries, containers, traffic lanes, boost pads, rams, the course end."""
	data = dict(SPOTS, CourseEnd=course_end())
	with open(path, "w", encoding="utf-8") as f:
		json.dump(data, f, indent=1)
	print(f"exported {path}: " + ", ".join(f"{k} {len(v)}" for k, v in SPOTS.items()))
