# Builds the cars. Run it inside Blender (Text editor). 1 unit = 1 stud, front = +Y.
# To add one: add a spec to SPECS, run, export.

import math

import bmesh
import bpy

SOLVER = "EXACT"
FLOOR = 1.3  # cabin floor height (the body's underside is at 1.0)
TUB_REAR = -2.6  # y where the full-width footwell ends (the rear wheel arches start behind it)
WELL = 1.85  # half width of the low rear floor, inside the rear wheel arches
RIDER_HEIGHT = 1.5  # HumanoidRootPart above the cushion top, seated (hip joint + half a thigh)
CUSHION = 0.35  # cushion top above the floor: low, legs stretched forward (RagdollConfig.SeatedPose), so the roof can be low
PANEL = 0.3  # hood / trunk thickness
PILLAR = 0.4  # thickness of the cabin's pillars and roof edges
SKIRT = 0.35  # how far the cabin reaches down into the body
GRID = 0.5  # studs between the cuts that densify meshes that dent
HEAD_Z, TAIL_Z = 2.45, 2.75  # headlight / tail light centre heights (the hood and trunk stop above them)

COLORS = {  # sRGB 0-255
	"Trim": (30, 30, 34),
	"Seats": (125, 98, 78),  # brown leather
	"Interior": (58, 58, 64),  # floor, dash, door panels
	"Lights": (240, 240, 228),
	"TailLights": (190, 24, 24),
	"Tire": (28, 28, 30),
	"Rim": (125, 125, 132),
}

SPECS = {
	"Sedan": {
		"Paint": (40, 92, 205),
		"Offset": 0.0,  # preview position on X
		"HalfWidth": 3.15,
		# lower body side profile (y, z), around the outline
		"Lower": [(-6.9, 1.0), (6.9, 1.0), (7.1, 1.9), (6.9, 3.25), (2.6, 3.65), (-4.1, 3.65), (-6.7, 3.5), (-7.05, 2.6), (-7.1, 1.8)],
		"Belt": 3.65,
		# cabin: windshield base, roof front, roof rear, rear window base (y, z)
		"Cabin": [(2.6, 3.65), (0.8, 5.9), (-2.8, 5.9), (-4.1, 3.65)],
		"CabinHalfWidth": (2.95, 2.5),  # at the belt, at the roof
		"BPillar": -0.75,  # y of the B pillar (None = one long side window)
		"Wheels": {"Y": 4.3, "X": 2.75, "Radius": 1.3, "Width": 0.9},
		"Spoiler": False,
		"Interior": {"SeatX": 0.95, "SeatY": -0.7, "RearSeatY": -2.75},  # driver seat x / y, rear seats y
	},
	"Coupe": {
		"Paint": (205, 34, 30),
		"Offset": 9.0,
		"HalfWidth": 3.2,
		"Lower": [(-6.9, 1.0), (6.9, 1.0), (7.25, 1.75), (7.05, 2.85), (1.6, 3.4), (-3.4, 3.5), (-6.75, 3.5), (-7.05, 2.6), (-7.15, 1.75)],
		"Belt": 3.45,
		"Cabin": [(1.6, 3.4), (-0.5, 5.8), (-2.5, 5.8), (-5.3, 3.5)],
		"CabinHalfWidth": (2.95, 2.45),
		"BPillar": None,
		"Wheels": {"Y": 4.3, "X": 2.8, "Radius": 1.35, "Width": 1.0},
		"Spoiler": True,
		"Interior": {"SeatX": 0.95, "SeatY": -1.5, "RearSeatY": None},
	},
}


def srgb_to_linear(c):
	c = c / 255
	return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def get_material(name, rgb):
	mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
	mat.use_nodes = True
	bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	color = tuple(srgb_to_linear(v) for v in rgb) + (1.0,)
	bsdf.inputs["Base Color"].default_value = color
	bsdf.inputs["Roughness"].default_value = 0.6
	mat.diffuse_color = color
	return mat


def new_object(name, bm, collection):
	mesh = bpy.data.meshes.new(name)
	bm.to_mesh(mesh)
	bm.free()
	obj = bpy.data.objects.new(name, mesh)
	collection.objects.link(obj)
	return obj


def profile_solid(name, points, half_bottom, half_top, collection):
	"""Side profile (y, z) extruded across X; the half width goes from half_bottom at the
	lowest point to half_top at the highest (tapered cabin)."""
	zs = [p[1] for p in points]
	zmin, zmax = min(zs), max(zs)
	bm = bmesh.new()
	left, right = [], []
	for y, z in points:
		t = 0 if zmax == zmin else (z - zmin) / (zmax - zmin)
		hw = half_bottom + (half_top - half_bottom) * t
		left.append(bm.verts.new((-hw, y, z)))
		right.append(bm.verts.new((hw, y, z)))
	n = len(points)
	bm.faces.new(left)
	bm.faces.new(list(reversed(right)))
	for i in range(n):
		j = (i + 1) % n
		bm.faces.new((left[i], left[j], right[j], right[i]))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	return new_object(name, bm, collection)


def box(name, center, size, collection):
	bm = bmesh.new()
	bmesh.ops.create_cube(bm, size=1.0)
	for v in bm.verts:
		v.co.x = v.co.x * size[0] + center[0]
		v.co.y = v.co.y * size[1] + center[1]
		v.co.z = v.co.z * size[2] + center[2]
	return new_object(name, bm, collection)


def cylinder_x(name, center, radius, depth, segments, collection):
	bm = bmesh.new()
	bmesh.ops.create_cone(bm, cap_ends=True, segments=segments, radius1=radius, radius2=radius, depth=depth)
	for v in bm.verts:  # axis Z -> X
		x, y, z = v.co.z, v.co.y, -v.co.x
		v.co = (x + center[0], y + center[1], z + center[2])
	# one flat edge at the bottom reads cleaner than a point on low segment counts
	return new_object(name, bm, collection)


def apply_modifier(obj, mod):
	with bpy.context.temp_override(object=obj, active_object=obj, selected_objects=[obj]):
		bpy.ops.object.modifier_apply(modifier=mod.name)


def bevel(obj, width, angle=40):
	mod = obj.modifiers.new("Bevel", "BEVEL")
	mod.width = width
	mod.segments = 1
	mod.limit_method = "ANGLE"
	mod.angle_limit = math.radians(angle)
	apply_modifier(obj, mod)


def cut(obj, cutter):
	mod = obj.modifiers.new("Cut", "BOOLEAN")
	mod.operation = "DIFFERENCE"
	mod.solver = SOLVER
	mod.object = cutter
	apply_modifier(obj, mod)
	bpy.data.objects.remove(cutter, do_unlink=True)


def intersect(obj, region):
	mod = obj.modifiers.new("Keep", "BOOLEAN")
	mod.operation = "INTERSECT"
	mod.solver = SOLVER
	mod.object = region
	apply_modifier(obj, mod)
	bpy.data.objects.remove(region, do_unlink=True)


def duplicate(obj, name):
	new = obj.copy()
	new.data = obj.data.copy()
	new.name = name
	obj.users_collection[0].objects.link(new)
	return new


def split_off(body, name, region, skin=None):
	"""Carves a panel out of body: the part inside region, and with skin, only the top skin studs
	of it (region minus body lowered by skin).
	The body is cut with the region, never with the panel: the panel's faces lie exactly on the
	body's, and the exact solver then keeps both, which flicker in game."""
	if skin:
		lowered = duplicate(body, "Lowered")
		lowered.location.z -= skin
		cut(region, lowered)
	panel = duplicate(body, name)
	intersect(panel, duplicate(region, "Region"))
	cut(body, region)
	panel.data.name = name
	return panel


def densify(obj, grid=GRID):
	"""Cuts the mesh with planes every grid studs along X, Y and Z, then triangulates: vertices end
	up evenly spread at most a cell apart, so it can dent anywhere. The cuts lie in the faces, so the
	shape is unchanged. (Splitting long edges instead turns the thin faces booleans leave into fans
	of slivers: 8x the triangles.)"""
	bm = bmesh.new()
	bm.from_mesh(obj.data)
	for axis in range(3):
		normal = [0, 0, 0]
		normal[axis] = 1
		coords = [v.co[axis] for v in bm.verts]
		# planes off the round numbers the model is built on, so none lies on a face
		k = math.floor(min(coords) / grid)
		while (k + 0.5) * grid + 0.013 < max(coords):
			at = (k + 0.5) * grid + 0.013
			bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5, plane_co=[at * n for n in normal], plane_no=normal)
			k += 1
	# a cut just beside an existing edge leaves slivers whose normals come out wrong (dark scratches)
	bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.03)
	bmesh.ops.dissolve_degenerate(bm, edges=bm.edges[:], dist=0.03)
	bmesh.ops.triangulate(bm, faces=bm.faces[:])
	bm.to_mesh(obj.data)
	bm.free()


def join(objects, name):
	target = objects[0]
	with bpy.context.temp_override(active_object=target, selected_editable_objects=objects, selected_objects=objects):
		bpy.ops.object.join()
	target.name = name
	target.data.name = name
	return target


def finish(obj, material, root):
	obj.data.materials.clear()
	obj.data.materials.append(material)
	for poly in obj.data.polygons:
		poly.use_smooth = False
	obj.parent = root


def seat_back(x, y, z, height, collection, lean=14):
	"""Seat back standing on (x, y, z), leaning back (top toward -Y), with its headrest on top."""
	tilt = math.radians(lean)
	up = (0, -math.sin(tilt), math.cos(tilt))
	back = box("SeatBack", (0, 0, 0), (1.7, 0.3, height), collection)
	back.rotation_euler.x = tilt  # +X rotation tips the top backwards
	back.location = (x, y + up[1] * height / 2, z + up[2] * height / 2)
	reach = height + 0.25
	head = box("Headrest", (0, 0, 0), (0.8, 0.25, 0.45), collection)
	head.rotation_euler.x = tilt
	head.location = (x, y + up[1] * reach, z + up[2] * reach)
	return [back, head]


def edge_y(a, b, z):
	"""y on the line a -> b (points (y, z)) at height z."""
	t = (z - a[1]) / (b[1] - a[1])
	return a[0] + (b[0] - a[0]) * t


def build_car(name, spec):
	old = bpy.data.collections.get(name)
	if old:
		for obj in list(old.objects):
			bpy.data.objects.remove(obj, do_unlink=True)
		bpy.data.collections.remove(old)
	col = bpy.data.collections.new(name)
	bpy.context.scene.collection.children.link(col)
	root = bpy.data.objects.new(name, None)
	col.objects.link(root)

	hw = spec["HalfWidth"]
	belt = spec["Belt"]
	wheels = spec["Wheels"]
	wy, wx, wr = wheels["Y"], wheels["X"], wheels["Radius"]

	# lower body: chamfered slab with wheel arches cut into its sides
	lower = profile_solid("Lower", spec["Lower"], hw, hw - 0.15, col)
	bevel(lower, 0.22)
	for sy in (wy, -wy):
		for sx in (1, -1):
			arch = cylinder_x("Arch", (sx * (hw - 0.45), sy, wr), wr + 0.3, 1.6, 12, col)
			cut(lower, arch)

	# cabin: tapered block hollowed into a roof on pillars (no glass, the rider shows)
	ws, rf, rr, rb = spec["Cabin"]
	hb, ht = spec["CabinHalfWidth"]
	# the cabin reaches SKIRT below its base, into the body: sat right on it, its bevelled bottom
	# edge over the body's bevelled top edge left a shadow line, and the roof looked like it floated
	outline = [(rb[0], rb[1] - SKIRT), (ws[0], ws[1] - SKIRT), ws, rf, rr, rb]
	cabin = profile_solid("Cabin", outline, hb, ht, col)
	bevel(cabin, 0.12)
	z1, z2 = belt + 0.2, rf[1] - 0.35
	front = lambda z: edge_y(ws, rf, z) - 0.5  # noqa: E731
	rear = lambda z: edge_y(rb, rr, z) + 0.5  # noqa: E731
	if spec["BPillar"] is None:
		windows = [[(rear(z1), z1), (front(z1), z1), (front(z2), z2), (rear(z2), z2)]]
	else:
		b = spec["BPillar"]
		windows = [
			[(b + 0.25, z1), (front(z1), z1), (front(z2), z2), (b + 0.25, z2)],
			[(rear(z1), z1), (b - 0.25, z1), (b - 0.25, z2), (rear(z2), z2)],
		]
	for points in windows:
		cut(cabin, profile_solid("Window", points, hb + 1, hb + 1, col))
	# hollowed to the same PILLAR thickness all the way up (the sides taper in): a straight cut left
	# the base 0.9 thick, a shelf hanging over the open cabin. Also removes the cabin's floor.
	zmin = min(p[1] for p in outline)
	outer = lambda z: hb + (ht - hb) * (z - zmin) / (rf[1] - zmin)  # noqa: E731
	z0 = belt - 1
	through = [(-15, z0), (15, z0), (15, z2), (-15, z2)]
	cut(cabin, profile_solid("Through", through, outer(z0) - PILLAR, outer(z2) - PILLAR, col))

	# cabin tub: the lower body hollowed between the dash and the seats, walls left on the sides;
	# behind the front seats the sides step up over the rear arches; between them (WELL) the floor
	# stays low, so the sedan's rear seats sit as low as the front ones
	wall = hw - 0.35
	inside = spec["Interior"]
	tub_front = ws[0] - 0.2
	cut(lower, box("Tub", (0, (tub_front + TUB_REAR) / 2, (FLOOR + belt + 2) / 2), (wall * 2, tub_front - TUB_REAR, belt + 2 - FLOOR), col))
	rear_floor = None
	if inside["RearSeatY"] is not None:
		rear_floor = belt - 0.75
		tub_back = rb[0] + 0.25
		rear_mid, rear_len = (TUB_REAR + tub_back) / 2, TUB_REAR - tub_back + 0.01
		cut(lower, box("TubRear", (0, rear_mid, (rear_floor + belt + 2) / 2), (wall * 2, rear_len, belt + 2 - rear_floor), col))
		cut(lower, box("RearWell", (0, rear_mid, (FLOOR + rear_floor) / 2), (WELL * 2, rear_len, rear_floor - FLOOR + 0.01), col))

	# panels that come off: hood and trunk lids (leaving the fender edges), and the doors (the tub's
	# side walls above the sill, front door from the tub's front to the B pillar or the rear arch)
	front_y = max(p[0] for p in spec["Lower"])
	rear_y = min(p[0] for p in spec["Lower"])
	lid = hw - 0.4
	top = belt + 2
	hood_z = HEAD_Z + 0.3
	hood = split_off(lower, "Hood", box("HoodRegion", (0, (ws[0] + front_y + 1) / 2, (hood_z + top) / 2), (lid * 2, front_y + 1 - ws[0], top - hood_z), col), PANEL)
	trunk_z = TAIL_Z + 0.25
	trunk = split_off(lower, "Trunk", box("TrunkRegion", (0, (rb[0] + rear_y - 1) / 2, (trunk_z + top) / 2), (lid * 2, rb[0] - rear_y + 1, top - trunk_z), col), PANEL)
	arch_front = -wy + wr + 0.4
	b = spec["BPillar"]
	spans = {"F": (b if b is not None else arch_front, tub_front)}
	if b is not None:
		spans["R"] = (arch_front, b)
	doors = {}
	door_x = (wall - 0.02, hw + 0.5)
	door_z = (FLOOR + 0.05, top)
	for end, (y0, y1) in spans.items():
		for s, letter in ((-1, "L"), (1, "R")):
			region = box("DoorRegion", (s * sum(door_x) / 2, (y0 + y1) / 2, sum(door_z) / 2), (door_x[1] - door_x[0], y1 - y0, door_z[1] - door_z[0]), col)
			doors[end + letter] = split_off(lower, f"Door_{end}{letter}", region)
	for s, letter in ((1, "R"), (-1, "L")):
		mirror = box("Mirror", (s * (hb + 0.25), ws[0] - 0.5, belt + 0.15), (0.55, 0.35, 0.32), col)  # resting on the door top
		doors["F" + letter] = join([doors["F" + letter], mirror], f"Door_F{letter}")
	body = join([lower, cabin], "Body")

	# trim: grille, spoiler (bumpers are their own meshes)
	bumpers = [
		box("Bumper_F", (0, front_y + 0.12, 1.35), (hw * 2 - 0.4, 0.5, 0.6), col),
		box("Bumper_R", (0, rear_y + 0.08, 1.35), (hw * 2 - 0.4, 0.5, 0.6), col),
	]
	trim = [
		box("Grille", (0, front_y - 0.05, HEAD_Z), (2.2, 0.35, 0.55), col),
	]
	if spec["Spoiler"]:
		trim.append(box("Wing", (0, rear_y + 0.75, belt + 1.0), (hw * 2 - 0.3, 0.9, 0.14), col))
		for s in (1, -1):
			trim.append(box("Strut", (s * 2.0, rear_y + 0.85, belt + 0.5), (0.22, 0.45, 1.0), col))
	# interior: floor and dash (dark), steering wheel (trim), seats sized to the avatar. No lining on
	# the doors: it would stay floating when they come off. Panels sit 0.02 off the tub's faces:
	# flush with them, the paint flickers through
	sx, sy = inside["SeatX"], inside["SeatY"]
	interior = [
		box("Floor", (0, (tub_front + TUB_REAR) / 2, FLOOR + 0.05), (wall * 2, tub_front - TUB_REAR, 0.1), col),
	]
	if rear_floor is None:  # coupe: a dark shelf over the body behind the seats
		interior.append(box("Shelf", (0, (TUB_REAR + rb[0]) / 2, belt + 0.03), (wall * 2, TUB_REAR - rb[0], 0.1), col))
	else:
		rear_len = TUB_REAR - tub_back
		interior.append(box("RearFloor", (0, rear_mid, FLOOR + 0.05), (WELL * 2, rear_len, 0.1), col))
		interior.append(box("RearWall", (0, tub_back + 0.06, (FLOOR + belt) / 2), (wall * 2, 0.08, belt - FLOOR), col))
		for s in (1, -1):
			ledge = (WELL + wall) / 2
			interior.append(box("ArchLedge", (s * ledge, rear_mid, rear_floor + 0.05), (wall - WELL, rear_len, 0.1), col))
			interior.append(box("ArchStep", (s * ledge, TUB_REAR + 0.06, (FLOOR + rear_floor) / 2), (wall - WELL, 0.08, rear_floor - FLOOR), col))
			interior.append(box("ArchSide", (s * (WELL - 0.06), rear_mid, (FLOOR + rear_floor) / 2), (0.08, rear_len, rear_floor - FLOOR), col))
			interior.append(box("RearDoorPanel", (s * (wall - 0.06), rear_mid, (rear_floor + belt) / 2), (0.08, rear_len, belt - rear_floor), col))
	# the dash stays under the windshield (or it shows on the hood) and leaves leg room under it
	# The dash hangs off the tub's front wall with its top under the belt: above it, it showed over
	# the hood and went through the windshield pillars. The wheel sits behind it, fully below its top,
	# far enough back that the tilted rim (0.25 deep) and the column don't go into it.
	wheel_y = sy + 1.5
	dash_top = belt - 0.05
	dash_rear = wheel_y + 0.55
	interior.append(box("Dash", (0, (tub_front + dash_rear) / 2, dash_top - 0.25), (wall * 2, tub_front - dash_rear, 0.5), col))
	steer_z = dash_top - 0.5
	steer = cylinder_x("Steer", (0, 0, 0), 0.5, 0.12, 8, col)
	steer.rotation_mode = "ZXY"  # axis X -> Y (facing the driver), then tilted up
	steer.rotation_euler = (math.radians(-30), 0, math.radians(90))
	steer.location = (-sx, wheel_y, steer_z)
	trim += [steer, box("Column", (-sx, (wheel_y + dash_rear + 0.1) / 2, steer_z), (0.14, dash_rear + 0.1 - wheel_y, 0.14), col)]

	cushion_top = FLOOR + CUSHION
	seats = []
	for x in (sx, -sx):
		seats.append(box("Cushion", (x, sy + 0.05, cushion_top - 0.2), (1.7, 1.3, 0.4), col))
		seats += seat_back(x, sy - 0.55, cushion_top - 0.3, 1.9, col)
	if rear_floor is not None:
		# same seats as the front, leaning less so the headrests stay inside the rear window's slope
		ry = inside["RearSeatY"]
		for x in (sx, -sx):
			seats.append(box("RearCushion", (x, ry + 0.05, cushion_top - 0.2), (1.7, 1.3, 0.4), col))
			seats += seat_back(x, ry - 0.55, cushion_top - 0.3, 1.9, col, lean=8)
	for obj in trim + seats + interior:  # bake rotations before joining
		with bpy.context.temp_override(selected_editable_objects=[obj], active_object=obj, object=obj):
			bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
	trim = join(trim, "Trim")
	seats = join(seats, "Seats")
	interior = join(interior, "Interior")

	lights = join([box("Head", (s * (hw - 1.0), front_y - 0.05, HEAD_Z), (1.1, 0.35, 0.5), col) for s in (1, -1)], "Lights")
	tails = join([box("Tail", (s * (hw - 0.95), rear_y + 0.05, TAIL_Z), (1.2, 0.35, 0.45), col) for s in (1, -1)], "TailLights")

	paint = get_material(f"{name}Paint", spec["Paint"])
	trim_material = get_material("Trim", COLORS["Trim"])
	for obj in [body, hood, trunk] + list(doors.values()):
		densify(obj)
		finish(obj, paint, root)
	for obj in bumpers:
		obj.data.name = obj.name
		densify(obj)
		finish(obj, trim_material, root)
	finish(trim, trim_material, root)
	finish(seats, get_material("Seats", COLORS["Seats"]), root)
	finish(interior, get_material("Interior", COLORS["Interior"]), root)
	finish(lights, get_material("Lights", COLORS["Lights"]), root)
	finish(tails, get_material("TailLights", COLORS["TailLights"]), root)

	for wid, (side, end) in {"FL": (-1, 1), "FR": (1, 1), "RL": (-1, -1), "RR": (1, -1)}.items():
		center = (side * wx, end * wy, wr)
		tire = cylinder_x(f"Tire_{wid}", (0, 0, 0), wr, wheels["Width"], 12, col)
		bevel(tire, 0.12, 60)
		rim = cylinder_x(f"Rim_{wid}", (0, 0, 0), wr * 0.55, wheels["Width"] + 0.06, 8, col)
		for part, material in ((tire, "Tire"), (rim, "Rim")):
			part.location = center  # origin at the wheel centre: it spins about it
			finish(part, get_material(material, COLORS[material]), root)

	root.location.x = spec["Offset"]
	for obj in root.children:
		print(f"  {obj.name}: {len(obj.data.polygons)} tris")
	print(f"{name}: rider root at ({-sx}, {sy}, {cushion_top + RIDER_HEIGHT:.2f}), roof underside {z2:.2f}, wheels at x {wx} y {wy} r {wr}")
	return root


def export_car(name, path):
	"""GLB of one car at the origin, its parts under their clean names (Body, Hood, Door_FL...):
	Blender names are unique, so the second car's are Body.001 etc. Other cars' parts holding a
	clean name are moved aside for the export, then everything is renamed back."""
	root = bpy.data.objects[name]
	parts = list(root.children)
	original = {obj: obj.name for obj in parts}
	aside = []
	for obj in parts:
		clean = obj.name.split(".")[0]
		holder = bpy.data.objects.get(clean)
		if holder is not None and holder is not obj:
			aside.append((holder, holder.name))
			holder.name = clean + "_Aside"
		obj.name = clean
	offset = root.location.x
	root.location.x = 0
	try:
		bpy.ops.object.select_all(action="DESELECT")
		for obj in [root] + parts:
			obj.select_set(True)
		bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLB", export_apply=True, export_yup=True)
	finally:
		root.location.x = offset
		for obj, old in original.items():
			obj.name = old
		for obj, old in aside:
			obj.name = old


def build_all():
	for name, spec in SPECS.items():
		build_car(name, spec)
