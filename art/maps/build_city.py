# Builds the City map. Run it inside Blender (Text editor). 1 unit = 1 stud, north = +Y.

import math
import random

import bmesh
import bpy

SEED = 7
GRID = 4  # blocks per side
BLOCK = 160  # studs, block side (sidewalk included)
ROAD = 44  # studs, curb to curb
SIDEWALK = 10  # studs wide around each block
CURB = 0.5  # sidewalk height above the road
FLOOR = 12  # studs per storey
ALLEY = 18  # drivable gap between two lots
WINDOW = (4.5, 5.5)  # studs wide, tall
WINDOW_SPACING = 7.5  # studs between window centres
BARRIER = (3, 5)  # studs thick, tall
SPECIAL = {(1, 2): "Plaza", (2, 1): "Park"}

HALF = (GRID * BLOCK + (GRID + 1) * ROAD) / 2  # centre to the outer edge of the ring road

COLORS = {  # sRGB 0-255
	"Road": (54, 56, 62),
	"Markings": (232, 232, 222),
	"Sidewalk": (168, 168, 162),
	"Plaza": (196, 190, 176),
	"Windows": (62, 92, 128),
	"Roofs": (78, 78, 84),
	"RoofDetails": (150, 152, 156),
	"Ramp": (232, 128, 40),
	"Barrier": (205, 205, 198),
	"Grass": (112, 168, 82),
	"Park": (98, 160, 74),
	"Mound": (104, 150, 72),
	"Fountain": (150, 170, 190),
	"Trunks": (112, 80, 56),
	"Leaves": (72, 138, 68),
}
PALETTE = {  # building wall colours
	"Cream": (230, 214, 178),
	"Terracotta": (198, 108, 80),
	"Teal": (82, 150, 148),
	"Slate": (92, 110, 150),
	"Brick": (158, 72, 56),
	"White": (226, 226, 220),
	"Mustard": (214, 170, 72),
}


def srgb_to_linear(c):
	c = c / 255
	return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def material(name, rgb):
	mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
	mat.use_nodes = True
	bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Base Color"].default_value = (*[srgb_to_linear(v) for v in rgb], 1)
	bsdf.inputs["Roughness"].default_value = 0.85
	mat.diffuse_color = (*[srgb_to_linear(v) for v in rgb], 1)
	return mat


class Meshes:
	"""Named bmeshes filled with boxes and wedges, turned into objects at the end."""

	def __init__(self):
		self.bms = {}
		self.colors = {}

	def get(self, name, color):
		if name not in self.bms:
			self.bms[name] = bmesh.new()
			self.colors[name] = color
		return self.bms[name]

	def box(self, name, color, cx, cy, z0, sx, sy, sz):
		bm = self.get(name, color)
		x0, x1, y0, y1, z1 = cx - sx / 2, cx + sx / 2, cy - sy / 2, cy + sy / 2, z0 + sz
		v = [bm.verts.new(p) for p in [
			(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
			(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1),
		]]
		for f in [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]:
			bm.faces.new([v[i] for i in f])

	def quad(self, name, color, cx, cy, z, sx, sy):
		bm = self.get(name, color)
		v = [bm.verts.new((cx + dx * sx / 2, cy + dy * sy / 2, z)) for dx, dy in [(-1, -1), (1, -1), (1, 1), (-1, 1)]]
		bm.faces.new(v)

	def wedge(self, name, color, cx, cy, z0, width, length, height, yaw):
		"""A ramp rising along its forward (+Y turned by yaw degrees), centred on (cx, cy)."""
		bm = self.get(name, color)
		c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))

		def at(x, y, z):
			return (cx + x * c - y * s, cy + x * s + y * c, z0 + z)

		w, l = width / 2, length / 2
		v = [bm.verts.new(at(*p)) for p in [
			(-w, -l, 0), (w, -l, 0), (w, l, 0), (-w, l, 0), (-w, l, height), (w, l, height),
		]]
		for f in [(0, 3, 2, 1), (0, 1, 5, 4), (2, 3, 4, 5), (1, 2, 5), (0, 4, 3)]:
			bm.faces.new([v[i] for i in f])

	def frustum(self, name, color, cx, cy, z0, bottom, top, height, sides):
		bm = self.get(name, color)
		ring0, ring1 = [], []
		for k in range(sides):
			a = 2 * math.pi * k / sides
			ring0.append(bm.verts.new((cx + bottom * math.cos(a), cy + bottom * math.sin(a), z0)))
			ring1.append(bm.verts.new((cx + top * math.cos(a), cy + top * math.sin(a), z0 + height)))
		bm.faces.new(list(reversed(ring0)))
		if top > 0.01:
			bm.faces.new(ring1)
		for k in range(sides):
			n = (k + 1) % sides
			if top > 0.01:
				bm.faces.new([ring0[k], ring0[n], ring1[n], ring1[k]])
			else:
				bm.faces.new([ring0[k], ring0[n], ring1[k]])

	def build(self, collection):
		total = 0
		for name, bm in self.bms.items():
			if name != "Markings":  # closed shapes: normals out (Roblox culls back faces); markings face up as built
				bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
			mesh = bpy.data.meshes.new(name)
			bm.to_mesh(mesh)
			bm.free()
			# origin at the centre of its bounds: the MeshPart's position in Studio
			xs = [v.co.x for v in mesh.vertices]
			ys = [v.co.y for v in mesh.vertices]
			zs = [v.co.z for v in mesh.vertices]
			centre = ((min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, (min(zs) + max(zs)) / 2)
			for v in mesh.vertices:
				v.co.x -= centre[0]
				v.co.y -= centre[1]
				v.co.z -= centre[2]
			mesh.materials.append(material(self.colors[name][0], self.colors[name][1]))
			obj = bpy.data.objects.new(name, mesh)
			obj.location = centre
			collection.objects.link(obj)
			tris = sum(len(p.vertices) - 2 for p in mesh.polygons)
			total += tris
			if tris > 20000:
				print(f"WARNING {name}: {tris} triangles (Roblox max 20k)")
		print(f"{len(self.bms)} meshes, {total} triangles")


def block_centre(i, j):
	start = -HALF + ROAD + BLOCK / 2
	return start + i * (BLOCK + ROAD), start + j * (BLOCK + ROAD)


def road_lines():
	"""Centre coordinate of every road (the same on X and Y)."""
	return [-HALF + ROAD / 2 + k * (BLOCK + ROAD) for k in range(GRID + 1)]


def build_roads(m):
	m.box("Road", ("Road", COLORS["Road"]), 0, 0, -2, HALF * 2, HALF * 2, 2)
	lines = road_lines()
	mark = ("Markings", COLORS["Markings"])
	z = 0.04
	for a in lines:
		for k in range(GRID):
			start = lines[k] + ROAD / 2 + 6  # past the crosswalk
			end = lines[k + 1] - ROAD / 2 - 6
			n = int((end - start) // 16)
			for d in range(n + 1):
				p = start + 4 + d * 16
				if p + 4 > end:
					break
				m.quad("Markings", mark, a, p, z, 1, 8)  # north-south road
				m.quad("Markings", mark, p, a, z, 8, 1)  # east-west road
	# crosswalks on every arm of every intersection
	for x in lines:
		for y in lines:
			for k in range(-4, 5):
				off = k * 4.5
				for sign in (-1, 1):
					m.quad("Markings", mark, x + off, y + sign * (ROAD / 2 + 3), z, 2, 6)
					m.quad("Markings", mark, x + sign * (ROAD / 2 + 3), y + off, z, 6, 2)


def build_barrier(m):
	t, h = BARRIER
	col = ("Barrier", COLORS["Barrier"])
	span = HALF * 2 + 2 * t
	m.box("Barrier_N", col, 0, HALF + t / 2, 0, span, t, h)
	m.box("Barrier_S", col, 0, -HALF - t / 2, 0, span, t, h)
	m.box("Barrier_E", col, HALF + t / 2, 0, 0, t, HALF * 2, h)
	m.box("Barrier_W", col, -HALF - t / 2, 0, 0, t, HALF * 2, h)
	m.box("Grass", ("Grass", COLORS["Grass"]), 0, 0, -2.1, HALF * 2 + 800, HALF * 2 + 800, 2)


def build_building(m, rng, i, j, n, cx, cy, sx, sy, floors):
	colour = rng.choice(list(PALETTE))
	z0 = CURB
	height = floors * FLOOR
	m.box(f"Building_{colour}_{n:02d}", (colour, PALETTE[colour]), cx, cy, z0, sx, sy, height)
	win = (f"Windows_{i}_{j}", ("Windows", COLORS["Windows"]))
	out = 0.3
	for f in range(floors):
		if f == 0:  # shopfront: one long pane per side (breakable glass goes here in Studio)
			bz, bh = z0 + 1.5, 8
			m.box(*win, cx, cy - sy / 2, bz, sx - 4, out * 2, bh)
			m.box(*win, cx, cy + sy / 2, bz, sx - 4, out * 2, bh)
			m.box(*win, cx - sx / 2, cy, bz, out * 2, sy - 4, bh)
			m.box(*win, cx + sx / 2, cy, bz, out * 2, sy - 4, bh)
			continue
		bz = z0 + f * FLOOR + 3.5
		for offset in window_bays(sx):
			m.box(*win, cx + offset, cy - sy / 2, bz, WINDOW[0], out * 2, WINDOW[1])
			m.box(*win, cx + offset, cy + sy / 2, bz, WINDOW[0], out * 2, WINDOW[1])
		for offset in window_bays(sy):
			m.box(*win, cx - sx / 2, cy + offset, bz, out * 2, WINDOW[0], WINDOW[1])
			m.box(*win, cx + sx / 2, cy + offset, bz, out * 2, WINDOW[0], WINDOW[1])
	top = z0 + height
	m.box(f"Roofs_{i}_{j}", ("Roofs", COLORS["Roofs"]), cx, cy, top, sx + 1, sy + 1, 1.2)
	detail = (f"RoofDetails_{i}_{j}", ("RoofDetails", COLORS["RoofDetails"]))
	for _ in range(rng.randint(1, 3)):
		w, d = rng.uniform(5, 9), rng.uniform(5, 9)
		px = cx + rng.uniform(-(sx - w) / 2 + 2, (sx - w) / 2 - 2)
		py = cy + rng.uniform(-(sy - d) / 2 + 2, (sy - d) / 2 - 2)
		m.box(*detail, px, py, top + 1.2, w, d, rng.uniform(3, 6))


def window_bays(length):
	"""Offsets of the windows along a wall `length` long, WINDOW_SPACING apart, centred."""
	count = max(int((length - 4) // WINDOW_SPACING), 1)
	start = -(count - 1) * WINDOW_SPACING / 2
	return [start + k * WINDOW_SPACING for k in range(count)]


def split(rng, length):
	"""Splits a block side into 1-2 lots: list of (centre offset, size)."""
	if rng.random() < 0.3:
		return [(0, length)]
	gap = ALLEY if rng.random() < 0.5 else 3
	cut = rng.uniform(0.35, 0.65) * (length - gap)
	a, b = cut, length - gap - cut
	return [(-length / 2 + a / 2, a), (length / 2 - b / 2, b)]


def build_city_block(m, rng, i, j, counter):
	cx, cy = block_centre(i, j)
	m.box(f"Sidewalk_{i}_{j}", ("Sidewalk", COLORS["Sidewalk"]), cx, cy, 0, BLOCK, BLOCK, CURB)
	inner = BLOCK - 2 * SIDEWALK
	tower = rng.random() < 0.35
	for ox, sx in split(rng, inner):
		for oy, sy in split(rng, inner):
			setback = rng.uniform(0, 3)
			floors = rng.randint(2, 8)
			if tower:
				floors, tower = rng.randint(11, 15), False
			counter[0] += 1
			build_building(m, rng, i, j, counter[0], cx + ox, cy + oy, sx - setback * 2, sy - setback * 2, floors)


def build_plaza(m, i, j):
	cx, cy = block_centre(i, j)
	m.box(f"Sidewalk_{i}_{j}", ("Plaza", COLORS["Plaza"]), cx, cy, 0, BLOCK, BLOCK, CURB)
	ramp = ("Ramp", COLORS["Ramp"])
	fountain = ("Fountain", COLORS["Fountain"])
	m.frustum("Fountain", fountain, cx - 30, cy + 30, CURB, 14, 13, 3, 10)
	m.frustum("Fountain", fountain, cx - 30, cy + 30, CURB + 3, 3, 2, 6, 8)
	# kickers hit coming in off the north and south roads, flying into the plaza; the big launch
	# ramp at the east edge is reached across the plaza from the west road (a clear lane south of
	# the fountain) and throws you over the centre avenue into the next block's buildings
	m.wedge("Ramp_1", ramp, cx + 25, cy + 52, CURB, 18, 26, 6, 180)  # rises south
	m.wedge("Ramp_2", ramp, cx + 5, cy - 52, CURB, 18, 26, 6, 0)  # rises north
	m.wedge("Ramp_3", ramp, cx + 44, cy - 15, CURB, 24, 50, 14, -90)  # rises east, big


def build_park(m, rng, i, j):
	cx, cy = block_centre(i, j)
	m.box(f"Sidewalk_{i}_{j}", ("Sidewalk", COLORS["Sidewalk"]), cx, cy, 0, BLOCK, BLOCK, CURB)
	m.box("Park", ("Park", COLORS["Park"]), cx, cy, CURB, BLOCK - 2 * SIDEWALK, BLOCK - 2 * SIDEWALK, 0.2)
	mounds = [(-35, 30, 26, 8), (35, -25, 30, 10), (30, 40, 18, 6)]
	for k, (ox, oy, r, h) in enumerate(mounds, 1):
		m.frustum(f"Mound_{k}", ("Mound", COLORS["Mound"]), cx + ox, cy + oy, CURB + 0.2, r, r * 0.35, h, 9)
	placed = 0
	while placed < 14:
		ox, oy = rng.uniform(-62, 62), rng.uniform(-62, 62)
		if any((ox - mx) ** 2 + (oy - my) ** 2 < (r + 6) ** 2 for mx, my, r, _ in mounds):
			continue
		placed += 1
		h = rng.uniform(5, 8)
		m.box("Trunks", ("Trunks", COLORS["Trunks"]), cx + ox, cy + oy, CURB, 1.6, 1.6, h)
		size = rng.uniform(6, 9)
		m.frustum("Leaves", ("Leaves", COLORS["Leaves"]), cx + ox, cy + oy, CURB + h - 1, size, 0, size * 1.8, 6)


def build_spawn(m, collection):
	lines = road_lines()
	avenue = lines[GRID // 2]  # the centre north-south road
	spawn = bpy.data.objects.new("Spawn", None)
	spawn.empty_display_type = "SINGLE_ARROW"
	spawn.empty_display_size = 12
	spawn.rotation_euler = (-math.pi / 2, 0, 0)  # arrow (+Z) points north (+Y)
	spawn.location = (avenue, lines[0], 0)  # on the south ring road, lined up with the kicker
	collection.objects.link(spawn)
	# a kicker in the avenue ahead of the spawn: full speed by the time you reach it
	ky = (lines[0] + lines[1]) / 2 + 10
	m.wedge("Ramp_0", ("Ramp", COLORS["Ramp"]), avenue, ky, 0, 22, 34, 7, 0)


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


def setup_scene():
	scene = bpy.context.scene
	for name in ("Cube", "Light"):
		obj = bpy.data.objects.get(name)
		if obj:
			bpy.data.objects.remove(obj)
	sun = bpy.data.objects.get("Sun")
	if not sun:
		sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
		scene.collection.objects.link(sun)
	sun.data.energy = 3.5
	sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(35))
	world = scene.world or bpy.data.worlds.new("World")
	scene.world = world
	world.use_nodes = True
	bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
	bg.inputs["Color"].default_value = (0.55, 0.72, 0.95, 1)
	bg.inputs["Strength"].default_value = 0.8
	cam = scene.camera
	if cam:
		cam.data.clip_end = 5000


def build_city():
	rng = random.Random(SEED)
	col = clear("City")
	setup_scene()
	m = Meshes()
	build_roads(m)
	build_barrier(m)
	counter = [0]
	for i in range(GRID):
		for j in range(GRID):
			kind = SPECIAL.get((i, j))
			if kind == "Plaza":
				build_plaza(m, i, j)
			elif kind == "Park":
				build_park(m, rng, i, j)
			else:
				build_city_block(m, rng, i, j, counter)
	build_spawn(m, col)
	m.build(col)
	print(f"City: {counter[0]} buildings, {HALF * 2:.0f} studs across")


def export_city(path):
	bpy.ops.object.select_all(action="DESELECT")
	for obj in bpy.data.collections["City"].objects:
		if obj.type == "MESH":
			obj.select_set(True)
	bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True)
	print(f"exported {path}")
