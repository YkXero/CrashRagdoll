# Builds the X-ray skeleton. Run it inside Blender (Text editor). 1 unit = 1 stud, front = +Y.
# build_all(repo) also writes Skeleton.luau and XRayShapes.luau.

import math

import bmesh
import bpy
from mathutils import Matrix, Vector

COLLECTION = "Skeleton"
PREVIEW = "SkeletonPreview"  # ghost body boxes, never exported
BONE_COLOR = (232, 240, 255)
JAG = 0.07  # how far a break piece's splinter pokes out of the cut

# R15 part sizes (x, depth y, height z) measured on a default avatar, and where each part's
# centre sits when the skeleton stands (feet on the ground).
TEMPLATE = {
	"Head": ((1.16, 1.16, 1.18), (0, 0, 5.66)),
	"UpperTorso": ((1.94, 1.0, 1.7), (0, 0, 4.22)),
	"LowerTorso": ((1.99, 1.0, 0.4), (0, 0, 3.17)),
	"LeftUpperArm": ((1.0, 1.0, 1.24), (-1.47, 0, 4.45)),
	"RightUpperArm": ((1.0, 1.0, 1.24), (1.47, 0, 4.45)),
	"LeftLowerArm": ((1.0, 1.0, 1.12), (-1.47, 0, 3.27)),
	"RightLowerArm": ((1.0, 1.0, 1.12), (1.47, 0, 3.27)),
	"LeftHand": ((0.98, 1.03, 0.32), (-1.47, 0, 2.55)),
	"RightHand": ((0.98, 1.03, 0.32), (1.47, 0, 2.55)),
	"LeftUpperLeg": ((0.99, 0.97, 1.36), (-0.5, 0, 2.29)),
	"RightUpperLeg": ((0.99, 0.97, 1.36), (0.5, 0, 2.29)),
	"LeftLowerLeg": ((0.99, 0.97, 1.3), (-0.5, 0, 0.96)),
	"RightLowerLeg": ((0.99, 0.97, 1.3), (0.5, 0, 0.96)),
	"LeftFoot": ((1.01, 1.0, 0.31), (-0.5, 0, 0.155)),
	"RightFoot": ((1.01, 1.0, 0.31), (0.5, 0, 0.155)),
}


def srgb_to_linear(c):
	c = c / 255
	return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


# --- primitives (all add into one bmesh) ---------------------------------------------------------

def ball(bm, center, radius, subdiv=1, rot=None):
	r = radius if isinstance(radius, (tuple, list)) else (radius, radius, radius)
	m = Matrix.Translation(Vector(center)) @ (rot or Matrix.Identity(4)) @ Matrix.Diagonal((r[0], r[1], r[2], 1))
	bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1, matrix=m)


def box(bm, center, size, rot=None):
	m = Matrix.Translation(Vector(center)) @ (rot or Matrix.Identity(4)) @ Matrix.Diagonal((size[0], size[1], size[2], 1))
	bmesh.ops.create_cube(bm, size=1, matrix=m)


def tube(bm, points, radius, sides=5, closed=False, taper=None):
	"""A low-poly tube swept along points. taper: radius scale per point."""
	pts = [Vector(p) for p in points]
	n = len(pts)
	rings = []
	ref = Vector((0, 0, 1))
	for i, p in enumerate(pts):
		if closed:
			t = (pts[(i + 1) % n] - pts[i - 1]).normalized()
		else:
			t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
		if abs(t.dot(ref)) > 0.9:
			ref = Vector((1, 0, 0))
		u = t.cross(ref).normalized()
		v = t.cross(u).normalized()
		r = radius * (taper[i] if taper else 1)
		rings.append([bm.verts.new(p + (u * math.cos(a) + v * math.sin(a)) * r)
			for a in (2 * math.pi * k / sides for k in range(sides))])
	segments = n if closed else n - 1
	for i in range(segments):
		a, b = rings[i], rings[(i + 1) % n]
		for k in range(sides):
			bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
	if not closed:
		bm.faces.new(list(reversed(rings[0])))
		bm.faces.new(rings[-1])


def split(bm, origin, normal, keep_positive):
	"""Cuts the bmesh at a plane and keeps one side, capped with a splintered end."""
	geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
	n = Vector(normal)
	bmesh.ops.bisect_plane(bm, geom=geom, plane_co=Vector(origin), plane_no=n,
		clear_outer=not keep_positive, clear_inner=keep_positive)
	# every open edge, not just geom_cut: edges already on the plane aren't reported as cut
	filled = bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)
	# a broken end pokes out in a splinter
	out = n if not keep_positive else -n
	poked = bmesh.ops.poke(bm, faces=filled["faces"])
	for v in poked["verts"]:
		v.co += out * JAG


def finish(name, bm, part):
	"""Makes the piece's object: origin at its bounds centre, placed where its part stands."""
	bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	mesh = bpy.data.meshes.new(name)
	bm.to_mesh(mesh)
	bm.free()
	for poly in mesh.polygons:
		poly.use_smooth = False
	obj = bpy.data.objects.new(name, mesh)
	obj.data.materials.append(bone_material())
	bpy.data.collections[COLLECTION].objects.link(obj)
	obj["Part"] = part
	obj["Centre"] = Vector()
	recentre(obj)
	return obj


def recentre(obj):
	"""Origin at the mesh's bounds centre (a MeshPart's centre), standing where its part stands."""
	mesh = obj.data
	lo = Vector([min(v.co[i] for v in mesh.vertices) for i in range(3)])
	hi = Vector([max(v.co[i] for v in mesh.vertices) for i in range(3)])
	shift = (lo + hi) / 2
	mesh.transform(Matrix.Translation(-shift))
	centre = Vector(obj["Centre"]) + shift
	obj["Centre"] = centre
	obj.location = Vector(TEMPLATE[obj["Part"]][1]) + centre


def bone_material():
	mat = bpy.data.materials.get("Bone")
	if mat:
		return mat
	mat = bpy.data.materials.new("Bone")
	mat.use_nodes = True
	bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	col = tuple(srgb_to_linear(c) for c in BONE_COLOR) + (1,)
	bsdf.inputs["Base Color"].default_value = col
	bsdf.inputs["Roughness"].default_value = 0.6
	return mat


# --- bones --------------------------------------------------------------------------------------

BONES = []  # filled by the builders: { part, id, label, group, pieces: [(obj, axis, side, pivot)] }
AXES = {"X": (1, 0, 0), "Y": (0, 1, 0), "Z": (0, 0, 1)}


def add_bone(part, bone_id, label, group, bm, cut=None):
	"""One bone of part: one mesh, or with cut = (axis, point) two halves that snap apart there."""
	if cut is None:
		pieces = [(finish(f"{part}_{bone_id}", bm, part), None, 0, None)]
	else:
		axis, point = cut
		other = bm.copy()
		split(bm, point, AXES[axis], False)
		split(other, point, AXES[axis], True)
		pieces = [
			(finish(f"{part}_{bone_id}_A", bm, part), axis, -1, point),
			(finish(f"{part}_{bone_id}_B", other, part), axis, 1, point),
		]
	BONES.append({"part": part, "id": bone_id, "label": label, "group": group, "pieces": pieces})


def long_bone(bm, top, bottom, radius, top_knob, bottom_knob, side_x=0.0):
	"""Shaft from top to bottom (points) with knobbly ends. *_knob: (radius, spread) for the two
	bumps at that end, spread along x (side_x leans the top's ball toward the body)."""
	top, bottom = Vector(top), Vector(bottom)
	tube(bm, [top, top.lerp(bottom, 0.5), bottom], radius, sides=6, taper=[1.25, 0.9, 1.25])
	for end, (r, spread) in ((top, top_knob), (bottom, bottom_knob)):
		if spread == 0:
			ball(bm, end + Vector((side_x, 0, 0)), r)
		else:
			ball(bm, end + Vector((-spread, 0, 0)), r)
			ball(bm, end + Vector((spread, 0, 0)), r)


def build_arm(s):
	side, SIDE = ("Left", "LEFT") if s < 0 else ("Right", "RIGHT")
	part = side + "UpperArm"
	h = TEMPLATE[part][0][2] / 2
	bm = bmesh.new()  # humerus: ball head leaning in, two condyles at the elbow
	long_bone(bm, (0, 0, h - 0.17), (0, 0, -h + 0.1), 0.07, (0.15, 0), (0.08, 0.08), side_x=-s * 0.05)
	add_bone(part, "Humerus", f"{SIDE} HUMERUS", "HUMERUS", bm, ("Z", (0, 0, 0)))

	part = side + "LowerArm"
	h = TEMPLATE[part][0][2] / 2
	bm = bmesh.new()  # radius (thumb side, in front)
	long_bone(bm, (0, 0.08, h - 0.1), (0, 0.08, -h + 0.1), 0.05, (0.075, 0), (0.08, 0))
	add_bone(part, "Radius", f"{SIDE} RADIUS", "FOREARM BONES", bm, ("Z", (0, 0.08, 0)))
	bm = bmesh.new()  # ulna
	long_bone(bm, (0, -0.08, h - 0.08), (0, -0.08, -h + 0.12), 0.045, (0.085, 0), (0.06, 0))
	add_bone(part, "Ulna", f"{SIDE} ULNA", "FOREARM BONES", bm, ("Z", (0, -0.08, 0)))

	part = side + "Hand"  # palm faces the body: fingers spread along y, hang down -z
	bm = bmesh.new()
	ball(bm, (0, 0, 0.12), (0.12, 0.2, 0.07))
	add_bone(part, "Wrist", f"{SIDE} WRIST", "WRIST", bm)
	for i, y in enumerate((-0.15, -0.05, 0.05, 0.15)):
		length = (0.2, 0.26, 0.28, 0.24)[3 - i]
		bm = bmesh.new()
		tube(bm, [(0, y * 0.8, 0.1), (0, y, -0.12)], 0.035, sides=5)  # metacarpal
		ball(bm, (0, y, -0.13), 0.045)
		tube(bm, [(0, y, -0.13), (s * -0.02, y * 1.05, -0.13 - length)], 0.03, sides=5)
		add_bone(part, f"Finger{4 - i}", f"{SIDE} FINGER", "FINGERS", bm)
	bm = bmesh.new()
	tube(bm, [(0, 0.15, 0.1), (s * -0.04, 0.3, -0.02), (s * -0.06, 0.38, -0.14)], 0.035, sides=5)
	add_bone(part, "Thumb", f"{SIDE} THUMB", "FINGERS", bm)


def build_leg(s):
	side, SIDE = ("Left", "LEFT") if s < 0 else ("Right", "RIGHT")
	part = side + "UpperLeg"
	h = TEMPLATE[part][0][2] / 2
	bm = bmesh.new()  # femur: head toward the hip, trochanter bump outside, knee condyles
	long_bone(bm, (0, 0, h - 0.2), (0, 0, -h + 0.12), 0.085, (0.16, 0), (0.1, 0.1), side_x=-s * 0.08)
	ball(bm, (s * 0.14, 0, h - 0.3), 0.09)
	add_bone(part, "Femur", f"{SIDE} FEMUR", "FEMUR", bm, ("Z", (0, 0, 0)))

	part = side + "LowerLeg"
	h = TEMPLATE[part][0][2] / 2
	bm = bmesh.new()
	long_bone(bm, (0, 0, h - 0.12), (0, 0, -h + 0.1), 0.08, (0.09, 0.09), (0.09, 0))
	add_bone(part, "Tibia", f"{SIDE} TIBIA", "SHIN BONES", bm, ("Z", (0, 0, 0)))
	bm = bmesh.new()
	long_bone(bm, (s * 0.17, -0.04, h - 0.18), (s * 0.17, -0.04, -h + 0.1), 0.04, (0.06, 0), (0.065, 0))
	add_bone(part, "Fibula", f"{SIDE} FIBULA", "SHIN BONES", bm, ("Z", (s * 0.17, -0.04, 0)))
	bm = bmesh.new()
	ball(bm, (0, 0.16, h - 0.02), (0.11, 0.05, 0.12))
	add_bone(part, "Kneecap", f"{SIDE} KNEECAP", "KNEECAP", bm)

	part = side + "Foot"
	bm = bmesh.new()
	ball(bm, (0, -0.28, -0.04), (0.12, 0.14, 0.11))
	add_bone(part, "Heel", f"{SIDE} HEEL", "FOOT BONES", bm)
	bm = bmesh.new()
	ball(bm, (0, -0.1, 0.08), (0.12, 0.12, 0.08))
	add_bone(part, "Ankle", f"{SIDE} ANKLE", "FOOT BONES", bm)
	for i, x in enumerate((-0.16, -0.08, 0.0, 0.08, 0.16)):
		bm = bmesh.new()
		tube(bm, [(x * 0.6, -0.05, 0.06), (x, 0.26, -0.06)], 0.033, sides=5)  # metatarsal
		ball(bm, (x, 0.27, -0.06), 0.04)
		tube(bm, [(x, 0.27, -0.06), (x * 1.05, 0.42, -0.1)], 0.03, sides=5)
		toe = i + 1 if s > 0 else 5 - i  # 1 = big toe (inside)
		add_bone(part, f"Toe{toe}", f"{SIDE} TOE", "TOES", bm)


def build_head():
	part = "Head"
	pieces = []
	for keep_right in (False, True):
		bm = bmesh.new()
		ball(bm, (0, -0.08, 0.1), (0.38, 0.44, 0.38), subdiv=2)  # cranium
		ball(bm, (0, 0.17, -0.1), (0.29, 0.24, 0.22))  # face
		for x in (-0.2, 0.2):
			ball(bm, (x, 0.2, -0.08), (0.11, 0.13, 0.08))  # cheekbones
		ball(bm, (0, 0.2, -0.27), (0.2, 0.16, 0.06))  # upper teeth row
		split(bm, (0, 0, 0), (1, 0, 0), keep_right)  # before carving: the cut is clean shells there
		obj = finish(f"Head_Skull_{'B' if keep_right else 'A'}", bm, part)
		cut = bmesh.new()  # eye sockets + nose hole
		for x in (-0.14, 0.14):
			ball(cut, (x, 0.38, -0.01), (0.125, 0.24, 0.13))
		ball(cut, (0, 0.42, -0.16), (0.055, 0.16, 0.075))
		cut_obj = finish(obj.name + "_Cut", cut, part)
		mod = obj.modifiers.new("Sockets", "BOOLEAN")
		mod.operation = "DIFFERENCE"
		mod.solver = "EXACT"
		mod.use_self = True  # the skull is overlapping shells
		mod.use_hole_tolerant = True
		mod.object = cut_obj
		bpy.context.view_layer.objects.active = obj
		bpy.ops.object.modifier_apply(modifier=mod.name)
		cut_mesh = cut_obj.data
		bpy.data.objects.remove(cut_obj)
		bpy.data.meshes.remove(cut_mesh)
		recentre(obj)
		pieces.append((obj, "X", 1 if keep_right else -1, (0, 0, 0)))
	BONES.append({"part": part, "id": "Skull", "label": "SKULL", "group": "SKULL", "pieces": pieces})
	bm = bmesh.new()  # jaw: U-shaped mandible with its teeth
	tube(bm, [(-0.27, -0.06, -0.06), (-0.26, 0.02, -0.3), (-0.17, 0.24, -0.36), (0, 0.33, -0.38),
		(0.17, 0.24, -0.36), (0.26, 0.02, -0.3), (0.27, -0.06, -0.06)], 0.06, sides=5)
	ball(bm, (0, 0.22, -0.31), (0.2, 0.13, 0.05))
	add_bone(part, "Jaw", "JAW", "JAW", bm)


def vertebra(bm, z):
	box(bm, (0, -0.3, z), (0.15, 0.14, 0.1))
	box(bm, (0, -0.42, z - 0.02), (0.05, 0.14, 0.06), rot=Matrix.Rotation(-0.35, 4, "X"))  # spike out the back
	box(bm, (0, -0.33, z + 0.01), (0.28, 0.05, 0.04))


def build_upper_torso():
	part = "UpperTorso"
	for s in (-1, 1):
		side, SIDE = ("L", "LEFT") if s < 0 else ("R", "RIGHT")
		for i, (z0, w, front) in enumerate(((0.5, 0.42, True), (0.34, 0.56, True), (0.17, 0.64, True),
				(0.0, 0.68, True), (-0.17, 0.66, True), (-0.33, 0.6, False))):
			end = 0.47 if front else 0.15  # the last rib floats (doesn't reach the front)
			span = math.pi / 2 + math.pi * end
			pts = []
			for k in range(9):
				t = -math.pi / 2 + span * k / 8
				pts.append((s * (0.07 + w * math.cos(t)), 0.36 * math.sin(t) - 0.02, z0 - 0.16 * (k / 8)))
			bm = bmesh.new()
			tube(bm, pts, 0.042, sides=5)
			side_z = z0 - 0.16 * (math.pi / 2) / span  # where it passes the body's side (t = 0)
			add_bone(part, f"Rib{side}{i + 1}", f"{SIDE} RIB", "RIBS", bm, ("Y", (s * (0.07 + w), -0.02, side_z)))
		bm = bmesh.new()
		tube(bm, [(s * 0.1, 0.32, 0.6), (s * 0.4, 0.3, 0.7), (s * 0.7, 0.1, 0.72), (s * 0.9, -0.12, 0.66)], 0.045, sides=5)
		add_bone(part, f"Collarbone{side}", f"{SIDE} COLLARBONE", "COLLARBONES", bm, ("X", (s * 0.45, 0.28, 0.7)))
		bm = bmesh.new()
		ball(bm, (s * 0.46, -0.4, 0.34), (0.19, 0.045, 0.25), subdiv=2, rot=Matrix.Rotation(-s * 0.35, 4, "Y"))
		tube(bm, [(s * 0.58, -0.42, 0.56), (s * 0.9, -0.2, 0.64)], 0.04, sides=5)  # blade's ridge up to the shoulder
		add_bone(part, f"ShoulderBlade{side}", f"{SIDE} SHOULDER BLADE", "SHOULDER BLADES", bm)
	bm = bmesh.new()
	box(bm, (0, 0.38, 0.47), (0.2, 0.06, 0.14))
	box(bm, (0, 0.38, 0.15), (0.16, 0.05, 0.5))
	tube(bm, [(0, 0.38, -0.1), (0, 0.36, -0.2)], 0.03, sides=4, taper=[1, 0.4])
	add_bone(part, "Sternum", "STERNUM", "STERNUM", bm)
	z, n = -0.82, 1
	while z < 1.05:  # up into the neck
		bm = bmesh.new()
		vertebra(bm, z)
		add_bone(part, f"Vertebra{n}", "VERTEBRA", "VERTEBRAE", bm)
		z += 0.15
		n += 1


def build_lower_torso():
	part = "LowerTorso"
	for s in (-1, 1):
		side, SIDE = ("L", "LEFT") if s < 0 else ("R", "RIGHT")
		bm = bmesh.new()
		rot = Matrix.Rotation(s * 0.45, 4, "Z") @ Matrix.Rotation(-s * 0.3, 4, "Y")
		ball(bm, (s * 0.38, -0.06, 0.08), (0.3, 0.05, 0.17), subdiv=2, rot=rot)  # hip wing
		tube(bm, [(s * 0.38, 0.02, -0.08), (s * 0.3, 0.2, -0.22), (s * 0.06, 0.26, -0.28),
			(s * 0.12, 0.1, -0.42), (s * 0.3, -0.02, -0.4)], 0.05, sides=5, closed=True)  # pubic ring
		ball(bm, (s * 0.44, 0.04, -0.16), 0.09)  # hip socket
		add_bone(part, f"Hip{side}", f"{SIDE} HIP", "HIPS", bm)
	bm = bmesh.new()
	tube(bm, [(0, -0.24, 0.12), (0, -0.25, -0.08), (0, -0.2, -0.3)], 0.13, sides=5, taper=[1.1, 0.8, 0.3])
	add_bone(part, "Sacrum", "SACRUM", "SACRUM", bm)
	for n, z in enumerate((0.3, 0.46)):
		bm = bmesh.new()
		box(bm, (0, -0.28, z), (0.17, 0.15, 0.11))
		box(bm, (0, -0.4, z - 0.02), (0.06, 0.14, 0.07), rot=Matrix.Rotation(-0.35, 4, "X"))
		add_bone(part, f"Lumbar{n + 1}", "VERTEBRA", "VERTEBRAE", bm)


# --- scene, preview, table ----------------------------------------------------------------------

def reset():
	for name in (COLLECTION, PREVIEW):
		coll = bpy.data.collections.get(name)
		if coll:
			for obj in list(coll.objects):
				bpy.data.objects.remove(obj)
		else:
			coll = bpy.data.collections.new(name)
			bpy.context.scene.collection.children.link(coll)
	for mesh in list(bpy.data.meshes):  # old builds' meshes, so names don't get .001 suffixes
		if mesh.users == 0:
			bpy.data.meshes.remove(mesh)


def build_preview():
	"""See-through blue boxes where the body parts stand, like the ghost body in game."""
	mat = bpy.data.materials.get("Ghost") or bpy.data.materials.new("Ghost")
	mat.use_nodes = True
	bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Base Color"].default_value = (0.05, 0.4, 1.0, 1)
	bsdf.inputs["Alpha"].default_value = 0.12
	mat.diffuse_color = (0.05, 0.4, 1.0, 0.12)
	for part, (size, centre) in TEMPLATE.items():
		mesh = bpy.data.meshes.new("Ghost_" + part)
		bm = bmesh.new()
		box(bm, (0, 0, 0), size)
		bm.to_mesh(mesh)
		bm.free()
		obj = bpy.data.objects.new("Ghost_" + part, mesh)
		obj.location = centre
		obj.data.materials.append(mat)
		obj.display_type = "WIRE"
		bpy.data.collections[PREVIEW].objects.link(obj)


def to_roblox(v):
	return (v[0], v[2], -v[1])


PART_ORDER = list(TEMPLATE)
ROBLOX_AXIS = {"X": "X", "Y": "Z", "Z": "Y"}  # Blender axis -> Roblox axis


def fraction(v, part):
	"""A Blender-space vector as fractions of part's size, in Roblox axes."""
	size = [abs(c) for c in to_roblox(TEMPLATE[part][0])]  # sizes don't flip, only positions do
	r = to_roblox(v)
	return "Vector3.new(%s)" % ", ".join("%.3f" % (r[i] / size[i]) for i in range(3))


def shapes_table():
	lines = []
	for part in PART_ORDER:
		lines.append(f"\t{part} = {{")
		for bone in (b for b in BONES if b["part"] == part):
			for obj, axis, side, pivot in bone["pieces"]:
				dims = Vector([abs(c) for c in obj.dimensions])
				size = [abs(c) for c in to_roblox(TEMPLATE[part][0])]
				d = [abs(c) for c in to_roblox(dims)]
				line = '{ Mesh = "%s", Bone = "%s", Size = Vector3.new(%s), Offset = %s' % (
					obj.name, bone["id"], ", ".join("%.3f" % (d[i] / size[i]) for i in range(3)),
					fraction(Vector(obj["Centre"]), part))
				if axis:
					flip = -1 if axis == "Y" else 1  # Blender +Y is Roblox -Z
					line += ', Split = "%s", Side = %d, Pivot = %s' % (ROBLOX_AXIS[axis], side * flip, fraction(Vector(pivot), part))
				lines.append(f"\t\t{line} }},")
		lines.append("\t},")
	return "\n".join(lines)


def skeleton_table():
	lines = []
	for part in PART_ORDER:
		lines.append(f"\t{part} = {{")
		for bone in (b for b in BONES if b["part"] == part):
			lines.append('\t\t{ Id = "%s", Label = "%s", Group = "%s" },' % (bone["id"], bone["label"], bone["group"]))
		lines.append("\t},")
	return "\n".join(lines)


def write_tables(repo):
	"""Writes XRayShapes and Skeleton into the repo (repo = its root folder)."""
	defs = repo + "/src/replicatedstorage/Shared/Definitions/Player"
	with open(defs + "/Results/XRayShapes.luau", "w", newline="\n") as f:
		f.write("""--!strict
-- Generated by art/xray/build_skeleton.py, don't edit by hand.

-- TYPES
export type Shape = {
	Mesh: string,
	Bone: string,
	Size: Vector3,
	Offset: Vector3,
	Split: ("X" | "Y" | "Z")?,
	Side: number?,
	Pivot: Vector3?,
}

local Shapes: { [string]: { Shape } } = {
""" + shapes_table() + """
}

return Shapes
""")
	with open(defs + "/Bones/Skeleton.luau", "w", newline="\n") as f:
		f.write("""--!strict
-- Generated by art/xray/build_skeleton.py, don't edit by hand.

-- TYPES
export type Bone = { Id: string, Label: string, Group: string }

local Skeleton: { [string]: { Bone } } = {
""" + skeleton_table() + """
}

return Skeleton
""")


def build_all(repo=None):
	reset()
	BONES.clear()
	build_head()
	build_upper_torso()
	build_lower_torso()
	for s in (-1, 1):
		build_arm(s)
		build_leg(s)
	build_preview()
	objs = [p[0] for b in BONES for p in b["pieces"]]
	tris = sum(sum(len(p.vertices) - 2 for p in obj.data.polygons) for obj in objs)
	print(f"{len(BONES)} bones, {len(objs)} meshes, {tris} triangles")
	if repo:
		write_tables(repo)
	return BONES


def export(path):
	bpy.ops.object.select_all(action="DESELECT")
	for obj in bpy.data.collections[COLLECTION].objects:
		obj.select_set(True)
	bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLB", export_apply=True)
