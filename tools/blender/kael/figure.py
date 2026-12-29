"""G1 blocking mesh of Kael: size, silhouette and colours, no finished art.

Original shapes after Art Direction 5: gatewarden's coat, one bare arm with the Seal, half mask, asymmetric.
Everything is lofted from rings; a ring knows the bones it follows, so joints bend softly.
"""
import math

import bpy
from mathutils import Vector

# Name: (colour, roughness, metallic). Colours are sRGB hex values near the palette in Art Direction 3.
MATERIALS = {
    "M_kael_coat": ("34303A", 0.85, 0.0),
    "M_kael_dark": ("17171C", 0.8, 0.0),
    "M_kael_skin": ("A5806B", 0.7, 0.0),
    "M_kael_seal": ("7A1F3D", 0.6, 0.0),
    "M_kael_metal": ("8C7A54", 0.45, 0.6),
}
COAT, DARK, SKIN, SEAL, METAL = range(5)


class Builder:
    def __init__(self):
        self.vertices, self.faces, self.materials, self.weights = [], [], [], []

    def vertex(self, position, weights):
        self.vertices.append(tuple(position))
        total = sum(weights.values())
        self.weights.append({bone: value / total for bone, value in weights.items() if value > 0.001})
        return len(self.vertices) - 1

    def face(self, corners, material):
        self.faces.append(tuple(corners))
        self.materials.append(material)

    def ring(self, centre, u, v, sides, weights, arc=(0.0, 360.0), power=2.0):
        """Points around `centre`; `u` and `v` are the half axes. power > 2 makes the section boxier."""
        first, last = arc
        closed = last - first >= 360
        result = []
        for i in range(sides):
            a = math.radians(first + (last - first) * i / (sides if closed else sides - 1))
            c, s = math.cos(a), math.sin(a)
            c = math.copysign(abs(c) ** (2 / power), c)
            s = math.copysign(abs(s) ** (2 / power), s)
            result.append(self.vertex(Vector(centre) + Vector(u) * c + Vector(v) * s,
                                      weights(a) if callable(weights) else weights))
        return result

    def loft(self, rings, material, closed=True, caps=(True, True)):
        for k, (a, b) in enumerate(zip(rings, rings[1:])):
            count = len(a)
            for i in range(count if closed else count - 1):
                j = (i + 1) % count
                self.face((a[i], a[j], b[j], b[i]), material[k] if isinstance(material, list) else material)
        for has_cap, ring, k in ((caps[0], rings[0][::-1], 0), (caps[1], rings[-1], -1)):
            if has_cap:
                self.face(ring, material[k] if isinstance(material, list) else material)

    def box(self, centre, size, weights, material, taper=1.0):
        x, y, z = (value / 2 for value in size)
        low = [self.vertex(Vector(centre) + Vector((a * x, b * y, -z)), weights) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        high = [self.vertex(Vector(centre) + Vector((a * x * taper, b * y * taper, z)), weights) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        self.loft([low, high], material)


def _limb(builder, points, axis, material, sides=10, across=None):
    """points: (position, half width, half depth, weights) along a limb."""
    u, v = across
    rings = [builder.ring(position, Vector(u) * a, Vector(v) * b, sides, weights) for position, a, b, weights in points]
    builder.loft(rings, material)


def _torso(b):
    rows = [
        (0.90, 0.150, 0.105, {"Hips": 1}), (0.98, 0.165, 0.115, {"Hips": 1}),
        (1.08, 0.150, 0.105, {"Hips": .5, "Spine": .5}), (1.17, 0.145, 0.102, {"Spine": 1}),
        (1.26, 0.162, 0.112, {"Spine": .4, "Chest": .6}), (1.36, 0.185, 0.122, {"Chest": .5, "UpperChest": .5}),
        (1.44, 0.190, 0.118, {"UpperChest": 1}), (1.50, 0.140, 0.092, {"UpperChest": 1}),
        (1.535, 0.075, 0.070, {"UpperChest": .7, "Neck": .3}),
    ]
    rings = [b.ring((0, 0.005, z), (x, 0, 0), (0, y, 0), 14, w, power=2.5) for z, x, y, w in rows]
    b.loft(rings, [DARK, DARK] + [COAT] * 6)
    # Neck and head.
    neck = [b.ring((0, y, z), (x, 0, 0), (0, d, 0), 10, w) for z, y, x, d, w in (
        (1.51, 0.01, 0.062, 0.062, {"UpperChest": .4, "Neck": .6}), (1.60, 0.0, 0.056, 0.060, {"Neck": .6, "Head": .4}))]
    b.loft(neck, SKIN, caps=(False, False))
    head = {"Head": 1}
    skull = [(1.585, -0.030, 0.034, 0.045), (1.61, -0.026, 0.055, 0.074), (1.65, -0.016, 0.068, 0.090),
             (1.70, -0.008, 0.075, 0.098), (1.75, -0.004, 0.077, 0.100), (1.80, 0.002, 0.066, 0.088), (1.835, 0.004, 0.038, 0.055)]
    b.loft([b.ring((0, y, z), (x, 0, 0), (0, d, 0), 12, head) for z, y, x, d in skull], SKIN)
    # Half mask over nose, mouth and jaw.
    mask = [(1.575, -0.034, 0.040, 0.054), (1.61, -0.030, 0.063, 0.084), (1.655, -0.020, 0.077, 0.102), (1.695, -0.012, 0.081, 0.108)]
    b.loft([b.ring((0, y, z), (x, 0, 0), (0, d, 0), 9, head, (185, 355)) for z, y, x, d in mask], METAL, False, (False, False))
    b.box((0, -0.128, 1.665), (0.024, 0.024, 0.07), head, METAL, 0.6)
    # Hair: swept back, longer on the left, so the head shows its direction.
    hair = [(1.62, 0.040, 0.066, 0.076), (1.68, 0.030, 0.085, 0.094), (1.75, 0.020, 0.090, 0.106), (1.81, 0.010, 0.080, 0.100), (1.85, 0.012, 0.042, 0.058)]
    rows = [b.ring((0, y, z), (x, 0, 0), (0, d, 0), 11, head, (-25, 205) if z < 1.7 else (-70, 250) if z < 1.79 else (-89, 269)) for z, y, x, d in hair]
    b.loft(rows, DARK, False, (False, True))
    b.box((0.045, 0.125, 1.67), (0.07, 0.06, 0.15), head, DARK, 0.75)


def _coat(b):
    """Open in front, longer on the left, moves with the thighs. Belt and high collar."""
    rows = [(1.12, 0.166, 0.122, 1.0), (1.02, 0.186, 0.138, 0.95), (0.90, 0.205, 0.160, 0.7), (0.74, 0.225, 0.185, 0.5),
            (0.58, 0.245, 0.205, 0.38), (0.44, 0.262, 0.222, 0.3)]
    rings = []
    for k, (z, x, y, hips) in enumerate(rows):
        def weights(angle, hips=hips, z=z):
            left = 0.5 + 0.5 * math.cos(angle) if abs(math.cos(angle)) < 0.35 else (1.0 if math.cos(angle) > 0 else 0.0)
            return {"Hips": hips, "LeftUpperLeg": (1 - hips) * left, "RightUpperLeg": (1 - hips) * (1 - left)}
        ring = b.ring((0, 0.01, z), (x, 0, 0), (0, y, 0), 17, weights, (-68, 248))
        for index in ring:
            px, py, pz = b.vertices[index]
            b.vertices[index] = (px, py, pz - k * 0.022 * max(0.0, px / 0.25))
        rings.append(ring)
    b.loft(rings, COAT, False, (False, False))
    belt = [b.ring((0, 0.005, z), (0.172, 0, 0), (0, 0.128, 0), 14, {"Hips": .4, "Spine": .6}) for z in (1.085, 1.14)]
    b.loft(belt, DARK, caps=(False, False))
    b.box((0.0, -0.130, 1.112), (0.075, 0.03, 0.065), {"Hips": .4, "Spine": .6}, METAL)
    collar = [b.ring((0, 0.012, z), (x, 0, 0), (0, y, 0), 13, {"UpperChest": 1}, (-62, 242)) for z, x, y in (
        (1.49, 0.125, 0.092), (1.55, 0.105, 0.098), (1.625, 0.122, 0.118))]
    b.loft(collar, COAT, False, (False, False))
    # Strap from the right shoulder to the left hip, front and back.
    for side in (-1, 1):
        points = [(-0.12, 0.075, 1.49), (-0.04, 0.126, 1.38), (0.05, 0.121, 1.26), (0.125, 0.105, 1.14)]
        strap = []
        for (x, y, z), w in zip(points, ({"UpperChest": 1}, {"UpperChest": .5, "Chest": .5}, {"Chest": .5, "Spine": .5}, {"Spine": 1})):
            strap.append([b.vertex((x + dx, side * (y + dy), z + dx * 0.6), w) for dx, dy in ((-0.025, 0), (0.025, 0), (0.025, 0.014), (-0.025, 0.014))])
        b.loft(strap if side < 0 else [ring[::-1] for ring in strap], DARK)


def _arm(b, side, s):
    upper, lower, shoulder, hand = (side + name for name in ("UpperArm", "LowerArm", "Shoulder", "Hand"))
    is_bare = s > 0
    wide = 1.0 if is_bare else 1.22
    rows = [(0.150, 0.056, 0.060, {"UpperChest": .5, shoulder: .5}), (0.205, 0.062, 0.066, {shoulder: .5, upper: .5}),
            (0.27, 0.055, 0.058, {upper: 1}), (0.36, 0.050, 0.052, {upper: 1}), (0.45, 0.044, 0.045, {upper: .8, lower: .2}),
            (0.49, 0.042, 0.044, {upper: .5, lower: .5}), (0.53, 0.044, 0.045, {upper: .2, lower: .8}),
            (0.60, 0.043, 0.042, {lower: 1}), (0.70, 0.033, 0.031, {lower: 1}), (0.765, 0.027, 0.024, {lower: .5, hand: .5})]
    # The Seal on the bare left arm: a band, then hand and forearm.
    material = [SKIN, SKIN, SEAL, SKIN, SKIN, SEAL, SEAL, SEAL, SEAL] if is_bare else [COAT] * 9
    if not is_bare:
        rows[-2:] = [(0.70, 0.040, 0.038, {lower: 1}), (0.75, 0.046, 0.044, {lower: 1})]
    _limb(b, [((x * s, 0, 1.485), d * wide, h * wide, w) for x, d, h, w in rows], None, material, 10,
          ((0, -s, 0), (0, 0, 1)))
    fist = {hand: 1}
    glove = SEAL if is_bare else DARK
    # A closed fist around a handle that runs along Y, 3.5 cm below the wrist line.
    b.box((0.815 * s, 0, 1.489), (0.10, 0.082, 0.034), fist, glove)
    b.box((0.878 * s, 0, 1.462), (0.032, 0.086, 0.076), fist, glove)
    b.box((0.842 * s, 0, 1.416), (0.07, 0.086, 0.024), fist, glove)
    b.box((0.812 * s, -0.050, 1.452), (0.05, 0.026, 0.05), fist, glove)
    if not is_bare:
        # Plates on the right shoulder make the outline uneven.
        plates = [(0.135, 0.085, 0.092, 0.035), (0.20, 0.108, 0.112, 0.03), (0.27, 0.100, 0.100, 0.018), (0.325, 0.082, 0.078, 0.008)]
        rings = [b.ring((x * s, 0, 1.485 + up), (0, -s * d, 0), (0, 0, h), 9, {shoulder: .45, upper: .55}, (-25, 205)) for x, d, h, up in plates]
        b.loft(rings, METAL, False, (False, False))


def _leg(b, side, s):
    upper, lower, foot, toes = (side + name for name in ("UpperLeg", "LowerLeg", "Foot", "Toes"))
    x = 0.10 * s
    rows = [(0.94, 0.082, 0.098, {"Hips": .6, upper: .4}, 0.01), (0.84, 0.084, 0.096, {upper: 1}, 0.005), (0.68, 0.070, 0.080, {upper: 1}, 0.0),
            (0.56, 0.058, 0.064, {upper: .8, lower: .2}, 0.0), (0.51, 0.055, 0.062, {upper: .5, lower: .5}, -0.004),
            (0.46, 0.055, 0.060, {upper: .2, lower: .8}, 0.0), (0.42, 0.066, 0.070, {lower: 1}, 0.005), (0.34, 0.064, 0.072, {lower: 1}, 0.012),
            (0.20, 0.050, 0.054, {lower: 1}, 0.008), (0.10, 0.046, 0.054, {lower: .5, foot: .5}, 0.004), (0.03, 0.044, 0.062, {foot: 1}, 0.0)]
    _limb(b, [((x, y, z), w, d, weights) for z, w, d, weights, y in rows], None, DARK, 10, ((1, 0, 0), (0, 1, 0)))
    sole = [(0.065, 0.040, 0.050, {foot: 1}), (0.0, 0.045, 0.052, {foot: 1}), (-0.08, 0.047, 0.040, {foot: 1}),
            (-0.14, 0.049, 0.032, {foot: .5, toes: .5}), (-0.205, 0.036, 0.022, {toes: 1})]
    rings = [b.ring((x, y, h), (w, 0, 0), (0, 0, h), 8, weights, power=3.0) for y, w, h, weights in sole]
    b.loft(rings, DARK)


def _linear(hex_colour):
    values = [int(hex_colour[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in values] + [1.0]


def build_mesh(rig):
    builder = Builder()
    _torso(builder)
    _coat(builder)
    for side, sign in (("Left", 1), ("Right", -1)):
        _arm(builder, side, sign)
        _leg(builder, side, sign)
    mesh = bpy.data.meshes.new("SK_kael")
    mesh.from_pydata(builder.vertices, [], builder.faces)
    for name, (colour, roughness, metallic) in MATERIALS.items():
        material = bpy.data.materials.new(name)
        material.use_nodes = True
        shader = material.node_tree.nodes["Principled BSDF"]
        shader.inputs["Base Color"].default_value = _linear(colour)
        shader.inputs["Roughness"].default_value = roughness
        shader.inputs["Metallic"].default_value = metallic
        # Coat, collar, hair and mask are single sheets.
        material.use_backface_culling = False
        mesh.materials.append(material)
    mesh.polygons.foreach_set("material_index", builder.materials)
    mesh.polygons.foreach_set("use_smooth", [True] * len(builder.faces))
    mesh.set_sharp_from_angle(angle=math.radians(48))
    body = bpy.data.objects.new("SK_kael_body", mesh)
    bpy.context.collection.objects.link(body)
    groups = {}
    for index, weights in enumerate(builder.weights):
        assert len(weights) <= 4
        for bone, weight in weights.items():
            if bone not in groups:
                groups[bone] = body.vertex_groups.new(name=bone)
            groups[bone].add([index], weight, "REPLACE")
    body.modifiers.new("Armature", "ARMATURE").object = rig
    body.parent = rig
    return sum(len(face) - 2 for face in builder.faces)
