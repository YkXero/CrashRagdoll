# Builds the map props. Run it inside Blender (Text editor). 1 unit = 1 stud, up = +Z.

import math

import bmesh
import bpy

LENGTH, WIDTH, HEIGHT = 20, 8, 8.6
POST = 0.4  # corner post / rail thickness
RIB = (0.45, 0.15, 0.9)  # corrugation rib width, depth, pitch
PREVIEW = [(196, 70, 56), (52, 98, 168), (226, 128, 44), (62, 128, 86)]  # sample tints for the preview row


def srgb_to_linear(c):
	c = c / 255
	return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def material(name, rgb):
	mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
	mat.use_nodes = True
	bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	linear = (*[srgb_to_linear(v) for v in rgb], 1)
	bsdf.inputs["Base Color"].default_value = linear
	bsdf.inputs["Roughness"].default_value = 0.8
	mat.diffuse_color = linear
	return mat


def box(bm, x0, x1, y0, y1, z0, z1):
	v = [bm.verts.new(p) for p in [
		(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
		(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1),
	]]
	for f in [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]:
		bm.faces.new([v[i] for i in f])


def cylinder(bm, cx, cy, z0, z1, radius, sides=6):
	low = [bm.verts.new((cx + radius * math.cos(2 * math.pi * k / sides), cy + radius * math.sin(2 * math.pi * k / sides), z0)) for k in range(sides)]
	high = [bm.verts.new((v.co.x, v.co.y, z1)) for v in low]
	bm.faces.new(list(reversed(low)))
	bm.faces.new(high)
	for k in range(sides):
		n = (k + 1) % sides
		bm.faces.new([low[k], low[n], high[n], high[k]])


def ribs(length, pitch):
	"""Centres of the ribs along a wall `length` long, `pitch` apart, centred."""
	count = int((length - pitch) // pitch)
	start = -(count - 1) * pitch / 2
	return [start + k * pitch for k in range(count)]


def container_body():
	bm = bmesh.new()
	hx, hy = LENGTH / 2 - POST, WIDTH / 2 - POST  # inside the frame
	z0, z1 = POST, HEIGHT - POST
	w, d, pitch = RIB
	box(bm, -hx, hx, -hy + d, hy - d, z0, z1)  # core
	for x in ribs(2 * hx, pitch):  # long sides
		box(bm, x - w / 2, x + w / 2, hy - d, hy, z0 + 0.2, z1 - 0.2)
		box(bm, x - w / 2, x + w / 2, -hy, -hy + d, z0 + 0.2, z1 - 0.2)
	for y in ribs(2 * (hy - d), pitch):  # back end
		box(bm, -hx - d, -hx, y - w / 2, y + w / 2, z0 + 0.2, z1 - 0.2)
	for x in ribs(2 * hx, pitch * 2):  # roof
		box(bm, x - w / 2, x + w / 2, -hy + d + 0.2, hy - d - 0.2, z1, z1 + 0.08)
	gap = 0.06  # between the door leaves
	for y0, y1 in ((-hy + d, -gap), (gap, hy - d)):
		box(bm, hx, hx + d, y0, y1, z0 + 0.1, z1 - 0.1)
	return bm


def container_frame():
	bm = bmesh.new()
	hx, hy = LENGTH / 2, WIDTH / 2
	p = POST
	for sx in (-1, 1):  # corner posts
		for sy in (-1, 1):
			x0, x1 = sorted((sx * hx, sx * (hx - p)))
			y0, y1 = sorted((sy * hy, sy * (hy - p)))
			box(bm, x0, x1, y0, y1, 0, HEIGHT)
	for z0, z1 in ((0, p), (HEIGHT - p, HEIGHT)):  # rails between the posts
		for sy in (-1, 1):
			y0, y1 = sorted((sy * hy, sy * (hy - p)))
			box(bm, -hx + p, hx - p, y0, y1, z0, z1)
		for sx in (-1, 1):
			x0, x1 = sorted((sx * hx, sx * (hx - p)))
			box(bm, x0, x1, -hy + p, hy - p, z0, z1)
	d = RIB[1]
	bar_x = hx - p + d + 0.12  # locking bars stand just off the door leaves
	for y in (-2.7, -1.0, 1.0, 2.7):
		cylinder(bm, bar_x, y, p + 0.25, HEIGHT - p - 0.25, 0.1)
		box(bm, bar_x - 0.08, bar_x + 0.12, y - 0.1, y + (0.7 if y < 0 else -0.7), 3.6, 3.85)  # handle
		for z in (p + 0.5, HEIGHT - p - 0.5):  # cam keepers
			box(bm, bar_x - 0.12, bar_x + 0.12, y - 0.18, y + 0.18, z - 0.15, z + 0.15)
	return bm


def to_object(name, bm, colour, collection, closed=True):
	"""closed=False for decals (single quads built facing out): recalculating their normals flips
	some of them, and Roblox draws one side only, so those vanish."""
	if closed:
		bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	mesh = bpy.data.meshes.new(name)
	bm.to_mesh(mesh)
	bm.free()
	mesh.materials.append(material(name, colour))
	obj = bpy.data.objects.new(name, mesh)
	collection.objects.link(obj)
	print(f"{name}: {sum(len(p.vertices) - 2 for p in mesh.polygons)} triangles")
	return obj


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


def build_container():
	"""ContainerBody + ContainerFrame at the origin (exported), and a tinted preview row beside them."""
	col = clear("Props")
	body = to_object("ContainerBody", container_body(), PREVIEW[0], col)
	frame = to_object("ContainerFrame", container_frame(), tuple(int(c * 0.62) for c in PREVIEW[0]), col)
	preview = clear("PropsPreview")  # never exported: shows the tints and a stack
	for k, colour in enumerate(PREVIEW[1:], 1):
		for part, shade in ((body, 1), (frame, 0.62)):
			copy = part.copy()
			copy.data = part.data.copy()
			copy.data.materials.clear()
			copy.data.materials.append(material(f"{part.name}_{k}", tuple(int(c * shade) for c in colour)))
			copy.location = (0, -(WIDTH + 2) * k, 0) if k < 3 else (0, 0, HEIGHT)
			preview.objects.link(copy)
	return body, frame


# ---------------------------------------------------------------- ramps
# Three kickers, all rising toward +Y from y = 0 (ground) to the lip at y = length, centred on x.
# Driving surfaces are smooth; Studio gives each an invisible collision shape matching its deck.
#   RampSteel_*     steel construction kicker: orange deck plate on a grey frame, hazard stripes
#   RampCurve_*     poured concrete curve (circular arc, ~30° at the lip), orange edges, yellow lip
#   RampPallet_*    plywood sheet laid on stacks of pallets: smaller, scrappier

STEEL = (24, 30, 8)  # width, length, height
CURVE = (24, 30, 8)
PALLET = (16, 24, 6)
RAMP_COLOURS = {
	"Deck": (236, 132, 40),
	"Frame": (112, 116, 124),
	"Hazard": (240, 200, 40),
	"HazardDark": (40, 40, 44),
	"Concrete": (176, 174, 168),
	"Edge": (236, 132, 40),
	"Lip": (240, 200, 40),
	"Plywood": (214, 176, 120),
	"Pallet": (150, 104, 62),
	"PalletDark": (118, 80, 48),
}


def prism(bm, x0, x1, profile):
	"""A solid from x0 to x1 across, cross-section `profile` [(y, z)] (any winding)."""
	a = [bm.verts.new((x0, y, z)) for y, z in profile]
	b = [bm.verts.new((x1, y, z)) for y, z in profile]
	bm.faces.new(a)
	bm.faces.new(list(reversed(b)))
	for k in range(len(profile)):
		n = (k + 1) % len(profile)
		bm.faces.new([a[k], a[n], b[n], b[k]])


def beam(bm, p0, p1, size):
	"""A square beam `size` thick from point p0 to p1."""
	from mathutils import Vector
	p0, p1 = Vector(p0), Vector(p1)
	axis = (p1 - p0).normalized()
	side = axis.cross(Vector((0, 0, 1)))
	if side.length < 1e-3:
		side = axis.cross(Vector((1, 0, 0)))
	side.normalize()
	up = side.cross(axis).normalized()
	h = size / 2
	ring = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
	a = [bm.verts.new(p0 + side * sx * h + up * sz * h) for sx, sz in ring]
	b = [bm.verts.new(p1 + side * sx * h + up * sz * h) for sx, sz in ring]
	bm.faces.new(list(reversed(a)))
	bm.faces.new(b)
	for k in range(4):
		n = (k + 1) % 4
		bm.faces.new([a[k], a[n], b[n], b[k]])


def slope_quad(bm, x0, x1, xs0, xs1, y0, y1, surface, lift=0.03):
	"""A quad lying on a ramp's top surface z = surface(y): x0..x1 at y0, skewed to xs0..xs1 at y1."""
	bm.faces.new([bm.verts.new(p) for p in [
		(x0, y0, surface(y0) + lift), (x1, y0, surface(y0) + lift),
		(xs1, y1, surface(y1) + lift), (xs0, y1, surface(y1) + lift),
	]])


def hazard_band(light, dark, x0, x1, y0, y1, surface, stripe=1.6):
	"""Diagonal yellow / black stripes across x0..x1 between y0 and y1 on the surface."""
	skew = y1 - y0
	x, k = x0 - skew, 0
	while x < x1:
		a, b = max(x, x0), min(x + stripe, x1)
		sa, sb = max(x + skew, x0), min(x + stripe + skew, x1)
		if b > a and sb > sa:
			slope_quad(light if k % 2 == 0 else dark, a, b, sa, sb, y0, y1, surface)
		x += stripe
		k += 1


def ramp_steel():
	w, l, h = STEEL
	plate = 0.4
	top = lambda y: h * y / l  # noqa: E731
	parts = {name: bmesh.new() for name in ("Deck", "Frame", "Hazard", "HazardDark")}
	prism(parts["Deck"], -w / 2, w / 2, [(0, 0), (l, h), (l, h - plate), (plate * l / h, 0)])
	# anti-slip ribs across the deck
	y = 3.0
	while y < l - 1:
		prism(parts["Deck"], -w / 2 + 0.6, w / 2 - 0.6, [(y, top(y)), (y + 0.35, top(y + 0.35)), (y + 0.35, top(y + 0.35) + 0.12), (y, top(y) + 0.12)])
		y += 2.2
	frame = parts["Frame"]
	rail = 0.7
	for x in (-w / 2 + rail / 2, 0, w / 2 - rail / 2):  # stringers under the plate
		y_start = plate * l / h + 1.2
		prism(frame, x - rail / 2, x + rail / 2, [(y_start, top(y_start) - plate), (l, h - plate), (l, h - plate - 0.7), (y_start + 2.6, top(y_start + 2.6) - plate - 0.7)])
	posts = (10, 20, l - 0.4)
	for x in (-w / 2 + rail / 2, w / 2 - rail / 2):
		box(frame, x - rail / 2, x + rail / 2, 2, l, 0, 0.5)  # base rail
		for y in posts:
			z = top(y) - plate - 0.05
			box(frame, x - 0.3, x + 0.3, y - 0.3, y + 0.3, 0.5, z)
		for ya, yb in zip(posts, posts[1:]):  # cross braces on the sides
			beam(frame, (x, ya, 0.6), (x, yb, top(yb) - plate - 0.4), 0.3)
	for y in posts[1:]:  # ties across between the posts
		z = top(y) - plate - 0.9
		box(frame, -w / 2 + rail, w / 2 - rail, y - 0.25, y + 0.25, z - 0.4, z)
	# hazard stripes where you drive on, and a striped board on the back
	hazard_band(parts["Hazard"], parts["HazardDark"], -w / 2, w / 2, 0.4, 2.4, top)
	for k, x in enumerate(range(int(-w / 2), int(w / 2), 2)):
		target = parts["Hazard"] if k % 2 == 0 else parts["HazardDark"]
		target.faces.new([target.verts.new(p) for p in [(x, l + 0.03, h - 3.2), (x, l + 0.03, h - 1.2), (x + 2, l + 0.03, h - 1.2), (x + 2, l + 0.03, h - 3.2)]])  # faces +Y (out the back)
	box(frame, -w / 2 + rail, w / 2 - rail, l - 0.4, l, h - 3.4, h - 1.0)  # the board behind the stripes
	return parts


def ramp_curve():
	w, l, h = CURVE
	radius = (l * l + h * h) / (2 * h)  # circle tangent to the ground, through the lip
	top = lambda y: radius - math.sqrt(radius * radius - y * y)  # noqa: E731
	steps = 16
	ys = [l * k / steps for k in range(steps + 1)]
	parts = {name: bmesh.new() for name in ("Concrete", "Edge", "Lip")}
	profile = [(y, top(y)) for y in ys] + [(l, 0)]
	prism(parts["Concrete"], -w / 2, w / 2, profile)
	for x0, x1 in ((-w / 2, -w / 2 + 1.0), (w / 2 - 1.0, w / 2)):  # painted edges, following the curve
		strip = [(y, top(y) + 0.06) for y in ys] + [(y, top(y)) for y in reversed(ys)]
		prism(parts["Edge"], x0, x1, strip)
	lip_ys = [l - 1.6 + 1.6 * k / 4 for k in range(5)]
	lip = [(y, top(y) + 0.07) for y in lip_ys] + [(y, top(y)) for y in reversed(lip_ys)]
	prism(parts["Lip"], -w / 2 + 1.0, w / 2 - 1.0, lip)
	return parts


def pallet(bm_boards, bm_blocks, x, y, z):
	"""One pallet (4.3 x 3.6 x 0.5) with its corner at (x, y), bottom at z."""
	pw, pd = 4.3, 3.6
	for k in range(5):  # top boards
		bx = x + k * (pw - 0.7) / 4
		box(bm_boards, bx, bx + 0.7, y, y + pd, z + 0.38, z + 0.5)
	for k in range(3):  # runners
		by = y + k * (pd - 0.5) / 2
		box(bm_blocks, x, x + pw, by, by + 0.5, z, z + 0.38)


def ramp_pallet():
	w, l, h = PALLET
	sheet = 0.3
	top = lambda y: h * y / l  # noqa: E731
	parts = {name: bmesh.new() for name in ("Plywood", "Pallet", "PalletDark")}
	prism(parts["Plywood"], -w / 2, w / 2, [(0, 0), (l, h), (l, h - sheet), (sheet * l / h, 0)])
	for row_y in (l - 3.8, l - 11.0):  # two rows of stacks under the sheet
		count = int((top(row_y) - sheet) // 0.5)
		for x in (-w / 2 + 0.6, -2.15, w / 2 - 4.9):
			for k in range(count):
				pallet(parts["Pallet"], parts["PalletDark"], x, row_y, k * 0.5)
	return parts


def build_ramps(spacing=40):
	"""RampSteel_* / RampCurve_* / RampPallet_* side by side along x (exported), each ramp's own
	origin on the ground at the middle of its foot (y = 0)."""
	col = clear("Ramps")
	ramps = {}
	for k, (name, builder) in enumerate((("RampSteel", ramp_steel), ("RampCurve", ramp_curve), ("RampPallet", ramp_pallet))):
		ramps[name] = []
		for part, bm in builder().items():
			obj = to_object(f"{name}_{part}", bm, RAMP_COLOURS[part], col, closed=part not in ("Hazard", "HazardDark"))
			obj.location = (k * spacing, 0, 0)
			ramps[name].append(obj)
	return ramps


def export_ramps(path):
	for obj in bpy.data.objects:  # select_all skips hidden collections: a stray selection there got exported
		obj.select_set(False)
	for obj in bpy.data.collections["Ramps"].objects:
		obj.select_set(True)
	bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True)
	print(f"exported {path}")


def export_container(path):
	for obj in bpy.data.objects:  # select_all skips hidden collections: a stray selection there got exported
		obj.select_set(False)
	for obj in bpy.data.collections["Props"].objects:
		obj.select_set(True)
	bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True)
	print(f"exported {path}")


# ---------------------------------------------------------------- hazards and boost pads
# Lot set pieces (Studio contract: Shared/Game/Hazard/HazardModel, BoostConfig). Each prop's origin
# is on the ground; the meshes are visuals only (Studio gives them simple invisible hitboxes).
# Mover meshes (*_Mover*) are built at rest, around the axis the code moves them on.
#   BoostPad_Rim / _Panel / _Glow    16 x 28 pad, arrows toward +Y; Glow = Neon in Studio
#   Spinner_Base / _BaseStripe*      octagon plinth with a hazard ring (static)
#   Spinner_Mover*                   column, beacon, 4 arms out to SPIN_R with bumpers: turns about Z
#   Ram_Footing / _Housing / _Stripe* / _Beacon   the machine, front face at x 0 facing +X (static)
#   Ram_Mover*                       pusher plate + rod: slides +X (up to RAM_REACH)
#   Crane_*                          tower crane, tower at the origin, jib along +X, trolley at the tip
#   Crane_Mover*                     cable, hook and wrecking ball hanging from (JIB_TIP, 0, TOWER_H):
#                                    swings along X about that point
# Each prop is a few hundred to ~3k triangles.

HAZARD_COLOURS = {
	"PadRim": (120, 124, 132),
	"PadPanel": (34, 36, 44),
	"PadGlow": (60, 220, 255),
	"Concrete": (176, 174, 168),
	"Hazard": (240, 200, 40),
	"HazardDark": (40, 40, 44),
	"Steel": (112, 116, 124),
	"Yellow": (240, 196, 40),
	"Bumper": (236, 132, 40),
	"Beacon": (222, 52, 40),
	"Rod": (202, 206, 212),
	"CraneSteel": (240, 186, 36),
	"CraneDark": (56, 58, 64),
	"CraneWeight": (150, 148, 142),
	"CraneCab": (228, 228, 222),
	"CraneGlass": (54, 70, 96),
	"Ball": (44, 44, 48),
	"Cable": (24, 24, 26),
}
PAD = (16, 28)  # width, length
SPIN_R = 23  # arm reach, bumpers included
RAM_REACH = 18
TOWER_H, TOWER_W, JIB_TIP = 70, 5, 79  # crane: the ball's pivot is at (JIB_TIP, 0, TOWER_H)
BALL_R, BALL_Z = 9, 10  # wrecking ball radius, centre height at rest


def quad(bm, pts):
	"""One face from points in order (counter-clockwise seen from the side it faces)."""
	bm.faces.new([bm.verts.new(p) for p in pts])


def frustum(bm, hx, hy, inset, z0, z1):
	"""A box (half sizes hx, hy) whose top is inset on every side: a bevelled slab."""
	v = [bm.verts.new(p) for p in [
		(-hx, -hy, z0), (hx, -hy, z0), (hx, hy, z0), (-hx, hy, z0),
		(-hx + inset, -hy + inset, z1), (hx - inset, -hy + inset, z1), (hx - inset, hy - inset, z1), (-hx + inset, hy - inset, z1),
	]]
	for f in [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]:
		bm.faces.new([v[i] for i in f])


def turn(bm, since, angle):
	"""Turns the verts made after index `since` by `angle` about Z through the origin."""
	from mathutils import Matrix
	bm.verts.ensure_lookup_table()
	bmesh.ops.rotate(bm, verts=bm.verts[since:], cent=(0, 0, 0), matrix=Matrix.Rotation(angle, 3, "Z"))


def boost_pad():
	w, l = PAD
	rim, panel, glow = bmesh.new(), bmesh.new(), bmesh.new()
	frustum(rim, w / 2, l / 2, 0.25, 0, 0.22)
	box(panel, -w / 2 + 1, w / 2 - 1, -l / 2 + 1, l / 2 - 1, 0.22, 0.26)
	z = 0.28
	for tip in (11.5, 5, -1.5, -8):  # chevrons pointing +Y
		quad(glow, [(-5.5, tip - 4.9, z), (0, tip - 1.4, z), (0, tip, z), (-5.5, tip - 3.5, z)])
		quad(glow, [(5.5, tip - 4.9, z), (5.5, tip - 3.5, z), (0, tip, z), (0, tip - 1.4, z)])
	for x0 in (-w / 2 + 1.6, w / 2 - 2.2):  # light strips down the sides
		quad(glow, [(x0, -l / 2 + 1.6, z), (x0 + 0.6, -l / 2 + 1.6, z), (x0 + 0.6, l / 2 - 1.6, z), (x0, l / 2 - 1.6, z)])
	return {"BoostPad_Rim": (rim, "PadRim"), "BoostPad_Panel": (panel, "PadPanel"), "BoostPad_Glow": (glow, "PadGlow")}


def side_stripes(bm, x0, x1, half_width, z0, z1, width=1.2, gap=1.2):
	"""Diagonal dark stripes on both long sides (y = ±half_width) of a beam along X."""
	y = half_width + 0.03
	skew = (z1 - z0) * 0.6
	x = x0
	while x + width + skew <= x1:
		quad(bm, [(x, y, z0), (x + skew, y, z1), (x + skew + width, y, z1), (x + width, y, z0)])  # faces +Y
		quad(bm, [(x, -y, z0), (x + width, -y, z0), (x + skew + width, -y, z1), (x + skew, -y, z1)])  # faces -Y
		x += width + gap


def spinner():
	out = {}
	base, ring_light, ring_dark = bmesh.new(), bmesh.new(), bmesh.new()
	cylinder(base, 0, 0, 0, 0.8, 7.4, sides=8)
	segs, r0, r1, z = 16, 5.8, 7.0, 0.83
	for k in range(segs):
		a0, a1 = 2 * math.pi * k / segs, 2 * math.pi * (k + 1) / segs
		quad(ring_light if k % 2 == 0 else ring_dark, [
			(r0 * math.cos(a0), r0 * math.sin(a0), z), (r1 * math.cos(a0), r1 * math.sin(a0), z),
			(r1 * math.cos(a1), r1 * math.sin(a1), z), (r0 * math.cos(a1), r0 * math.sin(a1), z),
		])
	out["Spinner_Base"] = (base, "Concrete")
	out["Spinner_BaseStripe"] = (ring_light, "Hazard")
	out["Spinner_BaseStripeDark"] = (ring_dark, "HazardDark")

	column, beacon, arms, bumpers, stripes = (bmesh.new() for _ in range(5))
	cylinder(column, 0, 0, 0.8, 1.5, 5, sides=8)  # turntable
	cylinder(column, 0, 0, 1.5, 7.6, 2.2, sides=8)
	cylinder(beacon, 0, 0, 7.6, 8.8, 1.2, sides=8)
	for k in range(4):
		marks = [len(bm.verts) for bm in (arms, bumpers, stripes, column)]
		box(arms, 2, SPIN_R - 3, -1, 1, 2.2, 4.8)
		beam(column, (1.6, 0, 7.2), (12, 0, 4.8), 0.5)  # stay from the column top
		box(bumpers, SPIN_R - 3, SPIN_R, -1.7, 1.7, 1.8, 5.2)
		side_stripes(stripes, 4, SPIN_R - 4, 1, 2.4, 4.6)
		for bm, since in zip((arms, bumpers, stripes, column), marks):
			turn(bm, since, k * math.pi / 2)
	out["Spinner_MoverColumn"] = (column, "Steel")
	out["Spinner_MoverBeacon"] = (beacon, "Beacon")
	out["Spinner_MoverArms"] = (arms, "Yellow")
	out["Spinner_MoverBumpers"] = (bumpers, "Bumper")
	out["Spinner_MoverStripes"] = (stripes, "HazardDark")
	return out


def ram():
	out = {}
	footing, housing, light, dark, beacon = (bmesh.new() for _ in range(5))
	box(footing, -17, 1, -7, 7, 0, 0.6)
	box(housing, -16, 0, -5.5, 5.5, 0.6, 7.4)
	for x in (-13, -8, -3):  # ribs over the top and down the sides
		box(housing, x - 0.4, x + 0.4, -5.9, 5.9, 0.6, 7.8)
	box(housing, -2, 0.2, -5.9, 5.9, 0.6, 2)  # front kick plate
	for k in range(10):  # stripes across the front face, above the rod (face +X)
		y = -5 + k
		quad(light if k % 2 == 0 else dark, [(0.03, y, 5.6), (0.03, y + 1, 5.6), (0.03, y + 1, 7.2), (0.03, y, 7.2)])
	cylinder(beacon, -8, 0, 7.8, 9, 0.7, sides=8)
	out["Ram_Footing"] = (footing, "Concrete")
	out["Ram_Housing"] = (housing, "Steel")
	out["Ram_Stripe"] = (light, "Hazard")
	out["Ram_StripeDark"] = (dark, "HazardDark")
	out["Ram_Beacon"] = (beacon, "Beacon")

	rod, plate, pad = bmesh.new(), bmesh.new(), bmesh.new()
	beam(rod, (-RAM_REACH, 0, 3.8), (4, 0, 3.8), 2)  # long enough to stay in the housing at full reach
	box(plate, 4, 6, -5, 5, 0.8, 6.8)
	for y in (-5, 4):  # side cheeks
		box(plate, 2.5, 4, y, y + 1, 1.5, 6.1)
	box(pad, 6, 6.6, -4.6, 4.6, 1.2, 6.4)
	out["Ram_MoverRod"] = (rod, "Rod")
	out["Ram_MoverPlate"] = (plate, "Bumper")
	out["Ram_MoverPad"] = (pad, "HazardDark")
	return out


def lattice_face(bm, a, b, c, d, step, brace):
	"""Horizontal + zig-zag diagonal bracing on the truss face a-b (bottom) .. d-c (top), every `step`."""
	from mathutils import Vector
	a, b, c, d = Vector(a), Vector(b), Vector(c), Vector(d)
	count = max(1, round((d - a).length / step))
	for k in range(count):
		t0, t1 = k / count, (k + 1) / count
		p0, q0, p1, q1 = a.lerp(d, t0), b.lerp(c, t0), a.lerp(d, t1), b.lerp(c, t1)
		beam(bm, p1, q1, brace)
		if k % 2 == 0:
			beam(bm, p0, q1, brace)
		else:
			beam(bm, q0, p1, brace)


def crane():
	out = {}
	steel, dark, weight, cab, glass = (bmesh.new() for _ in range(5))
	h, w = TOWER_H, TOWER_W / 2
	box(weight, -4.5, 4.5, -4.5, 4.5, 0, 1.5)  # footing
	corners = [(-w, -w), (w, -w), (w, w), (-w, w)]
	for x, y in corners:  # tower posts
		beam(steel, (x, y, 1.5), (x, y, h), 0.6)
	for k in range(4):
		(x0, y0), (x1, y1) = corners[k], corners[(k + 1) % 4]
		lattice_face(steel, (x0, y0, 1.5), (x1, y1, 1.5), (x1, y1, h), (x0, y0, h), 6.8, 0.3)
	box(dark, -3.2, 3.2, -3.2, 3.2, h, h + 1.5)  # slewing ring
	# jib: triangular truss along +X (two bottom chords, one top chord)
	z0, z1, tip = h + 1.5, h + 5, JIB_TIP + 2
	beam(steel, (0, -1.5, z0), (tip, -1.5, z0), 0.5)
	beam(steel, (0, 1.5, z0), (tip, 1.5, z0), 0.5)
	beam(steel, (0, 0, z1), (tip - 2, 0, z1), 0.5)
	lattice_face(steel, (0, -1.5, z0), (0, 0, z1), (tip - 2, 0, z1), (tip, -1.5, z0), 5, 0.25)
	lattice_face(steel, (0, 1.5, z0), (0, 0, z1), (tip - 2, 0, z1), (tip, 1.5, z0), 5, 0.25)
	# counter-jib and its weights
	back = -22
	beam(steel, (0, -1.5, z0), (back, -1.5, z0), 0.5)
	beam(steel, (0, 1.5, z0), (back, 1.5, z0), 0.5)
	for x in range(back, 0, 4):
		beam(steel, (x, -1.5, z0), (x, 1.5, z0), 0.3)
	box(weight, back, back + 6, -2.6, 2.6, z0 - 5, z0)
	# tower head (A-frame) and the tie bars to both ends
	peak = (0, 0, h + 13)
	for x, y in corners:
		beam(steel, (x * 0.8, y * 0.8, z0), peak, 0.45)
	beam(dark, peak, (tip - 2, 0, z1), 0.22)
	beam(dark, peak, (back + 1, 0, z0 + 0.3), 0.22)
	# operator cab under the jib root, windows facing +X and -Y
	box(cab, 2.6, 6.2, -3.4, -0.2, h - 3.6, h + 1.4)
	quad(glass, [(6.23, -3.0, h - 1.6), (6.23, -0.6, h - 1.6), (6.23, -0.6, h + 1.0), (6.23, -3.0, h + 1.0)])
	quad(glass, [(3.0, -3.43, h - 1.6), (5.8, -3.43, h - 1.6), (5.8, -3.43, h + 1.0), (3.0, -3.43, h + 1.0)])
	box(dark, JIB_TIP - 2, JIB_TIP + 2, -2, 2, h, h + 1.5)  # trolley at the tip: the ball hangs from it
	out["Crane_Steel"] = (steel, "CraneSteel")
	out["Crane_Dark"] = (dark, "CraneDark")
	out["Crane_Weight"] = (weight, "CraneWeight")
	out["Crane_Cab"] = (cab, "CraneCab")
	out["Crane_Glass"] = (glass, "CraneGlass")

	from mathutils import Matrix
	cable, ball = bmesh.new(), bmesh.new()
	hook = BALL_Z + BALL_R + 5  # bottom of the hook block
	beam(cable, (JIB_TIP, 0, h), (JIB_TIP, 0, hook + 2.5), 0.45)
	box(cable, JIB_TIP - 1, JIB_TIP + 1, -0.8, 0.8, hook, hook + 2.5)  # hook block
	beam(cable, (JIB_TIP, 0, hook), (JIB_TIP, 0, BALL_Z + BALL_R - 0.5), 0.35)  # short chain to the ball
	bmesh.ops.create_icosphere(ball, subdivisions=2, radius=BALL_R, matrix=Matrix.Translation((JIB_TIP, 0, BALL_Z)))
	box(ball, JIB_TIP - 0.8, JIB_TIP + 0.8, -0.8, 0.8, BALL_Z + BALL_R - 0.6, BALL_Z + BALL_R + 0.6)  # lug
	out["Crane_MoverCable"] = (cable, "Cable")
	out["Crane_MoverBall"] = (ball, "Ball")
	return out


def build_hazards(spacing=70):
	"""BoostPad_*, Spinner_*, Ram_*, Crane_* side by side along x, each prop at its own offset."""
	col = clear("Hazards")
	objects = {}
	for k, builder in enumerate((boost_pad, spinner, ram, crane)):
		for name, (bm, colour) in builder().items():
			closed = not any(d in name for d in ("Glow", "Stripe", "Glass"))
			obj = to_object(name, bm, HAZARD_COLOURS[colour], col, closed=closed)
			obj.location = (k * spacing, 0, 0)
			objects[name] = obj
	return objects


def export_hazards(path):
	for obj in bpy.data.objects:  # select_all skips hidden collections: a stray selection there got exported
		obj.select_set(False)
	for obj in bpy.data.collections["Hazards"].objects:
		obj.select_set(True)
	bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True)
	print(f"exported {path}")
