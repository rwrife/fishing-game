"""Rebuild the reel, crank, rod and lures: blender -b --factory-startup -P art/blender/tackle.py

Dimensions are mm in tackle space (+Y up, -Z toward the tip). Meshes are
batched by finish, except for the moving parts that need their own pivots.
"""

import math
import random
from collections import defaultdict
from pathlib import Path

import bpy
from mathutils import Vector

ART = Path(__file__).resolve().parents[1]
X, Y, Z = (Vector(v) for v in ((1, 0, 0), (0, 1, 0), (0, 0, 1)))
O = Vector()
STEEL = '929da2'
GUN = '41494f'
BLACK = '161c21'
RUBBER = '24282a'
BRONZE = 'c08244'
GOLD = 'edbd78'
PEARL = 'c3c9c7'
INK = '1d292e'
RAND = random.Random(122)


def blender(v):
    return Vector((v.x, -v.z, v.y)) * .001


def frame(axis):
    u = axis.cross(Z if abs(axis.z) < .95 else X).normalized()
    return u, axis.cross(u)


class Part:
    def __init__(self):
        self.points = []
        self.colors = []
        self.faces = []
        self.joints = defaultdict(list)
        self.parent = None

    def loft(self, rings, close=True, caps=False):
        first = len(self.points)
        for k, ring in enumerate(rings):
            n = len(ring)
            base = len(self.points)
            for p, color in ring:
                if self.parent:
                    self.joints[self.parent].append(len(self.points))
                self.points.append(blender(p))
                self.colors.append(tuple(v / 255 for v in bytes.fromhex(color)) + (1,))
            if k:
                for i in range(n if close else n - 1):
                    j = (i + 1) % n
                    self.faces.append((base - n + i, base - n + j, base + j, base + i))
        if caps:
            self.faces.append(tuple(reversed(range(first, first + n))))
            self.faces.append(tuple(range(base, base + n)))

    def turn(self, center, axis, profile, color, n=32, oval=1):
        u, v = frame(axis)
        rings = []
        for d, r, *tone in profile:
            p = center + d * axis
            rings.append([(p + r * (math.cos(a) * u + oval * math.sin(a) * v), tone[0] if tone else color)
                          for a in (math.tau * i / n for i in range(n))])
        self.loft(rings, caps=True)

    def band(self, center, axis, r, length, color, n=32):
        h = length * .5
        b = min(r * .15, h * .32)
        self.turn(center, axis, [(-h, r - b), (b - h, r), (h - b, r), (h, r - b)], color, n)

    def oval(self, center, axis, length, radius, color, oval=1, n=20):
        self.turn(center, axis, [(length * math.sin(a), radius * math.cos(a))
                                 for a in ((i / 12 - .5) * 3.11 for i in range(13))], color, n, oval)

    def wire(self, path, r, color, n=8):
        points = list(map(Vector, path))
        rings = []
        u = frame((points[1] - points[0]).normalized())[0]
        for i, p in enumerate(points):
            axis = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
            u = u.orthogonal().normalized() if abs(axis.dot(u)) > .999 else (u - axis * axis.dot(u)).normalized()
            v = axis.cross(u)
            size = r[i] if isinstance(r, list) else r
            rings.append([(p + size * (u * math.cos(a) + v * math.sin(a)), color)
                          for a in (math.tau * j / n for j in range(n))])
        self.loft(rings, caps=True)

    def loop(self, center, axis, r, wire, color, n=24):
        u, v = frame(axis)
        self.wire([center + r * (u * math.cos(a) + v * math.sin(a))
                   for a in (math.tau * i / n for i in range(n + 1))], wire, color)

    def mesh(self, name, rig):
        data = bpy.data.meshes.new(name)
        data.from_pydata(self.points, [], self.faces)
        data.update()
        for f in data.polygons:
            f.use_smooth = True
        pigment = data.color_attributes.new(name='Color', type='FLOAT_COLOR', domain='POINT')
        for c, value in zip(pigment.data, self.colors):
            c.color = value
        obj = bpy.data.objects.new(name, data)
        bpy.context.collection.objects.link(obj)
        if rig:
            obj.parent = rig
            obj.modifiers.new('Flex', 'ARMATURE').object = rig
            for bone, indices in self.joints.items():
                obj.vertex_groups.new(name=bone).add(indices, 1, 'REPLACE')


def export(name, rig=None):
    for finish, part in parts.items():
        part.mesh(finish, rig)
    bpy.ops.export_scene.gltf(filepath=str(ART / f'{name}.glb'), export_animations=False,
                              export_materials='NONE', export_vertex_color='ACTIVE',
                              export_armature_object_remove=True)
    parts.clear()
    bpy.ops.wm.read_factory_settings(use_empty=True)


def reel():
    housing, metal, trim = parts['paint'], parts['metal'], parts['plastic']
    # Streamlined side plates with a rising nose, recessed rim and rolled lip.
    for side in (-1, 1):
        for part, x, scale, tone in ((housing, 26, 1, INK), (metal, 20.6, .92, BRONZE),
                                     (trim, 19.5, .91, BLACK)):
            rings = []
            for z, y, h, width in [(-50, 24, 1, 1), (-47, 25, 7, 5), (-38, 26, 15, 8),
                                   (-22, 28, 21, 10), (-5, 29, 25, 11), (10, 30, 26, 11),
                                   (23, 30, 23, 10), (34, 28, 16, 8), (39, 26, 9, 6), (42, 25, 1, 1)]:
                rings.append([(Vector((side * x + width * (1 if x == 26 else .16) * math.cos(a),
                                       y + h * scale * math.sin(a), z * scale)), tone)
                              for a in (math.tau * i / 32 for i in range(32))])
            part.loft(rings, caps=True)
        port = Vector((side * 35, 29, 3))
        metal.band(port, X, 18, 4, GUN)
        metal.loop(port + side * 2 * X, X, 16, .8, BRONZE)
        housing.band(port + side * 2 * X, X, 15, 2, INK)
        for a in range(8):
            screw = port + side * 3 * X + Vector((0, 12 * math.cos(a * math.tau / 8), 12 * math.sin(a * math.tau / 8)))
            trim.band(screw, X, 2.2, 1, BLACK, 12)
            metal.band(screw + side * .5 * X, X, 1.3, 1, STEEL, 6)
        metal.wire([(side * x, y, z) for x, y, z in
                    [(25, 31, -46), (25, 42, -35), (25, 49, -22), (25, 54, -5),
                     (25, 55.4, 10), (25, 52.6, 23), (25, 44, 34), (25, 34, 39)]], .64, BRONZE)
    # Open frame, hood, thumb clutch and a recessed grip pad.
    housing.turn(Vector((0, 12, -4)), Z, [(-39, 4), (-31, 8), (-17, 9), (27, 8), (41, 4)], INK, oval=3.7)
    housing.turn(Vector((0, 47, -21)), X, [(-25, 7), (-18, 6), (-11, 4.8), (11, 4.8), (18, 6), (25, 7)],
                 GUN, oval=1.15)
    metal.wire([(-23, 53.5, -19), (-15, 52, -19), (-10, 51.5, -19), (10, 51.5, -19),
                (15, 52, -19), (23, 53.5, -19)], .7, GOLD)
    housing.turn(Vector((0, 22, 34)), X, [(-24, 6), (-17, 7), (0, 6), (17, 7), (24, 6)], GUN, oval=1.3)
    for i in range(5):
        trim.wire([(-17, 23 + i, 40 - i * .43), (0, 22 + i, 40 - i * .43), (17, 23 + i, 40 - i * .43)], .65, BLACK)
    # Wound braid, flanged spool, worm drive and traversing level wind.
    spool = parts['spool']
    spool.turn(O, X, [(-20, 19, GUN), (-18.5, 20, GOLD), (-17.6, 20, BRONZE), (-17, 17, BLACK),
                      (-16, 17.2), (-10, 17), (0, 16.8), (10, 17), (16, 17.2), (17, 17, BLACK),
                      (17.6, 20, BRONZE), (18.5, 20, GOLD), (20, 19, GUN)], '879252', 56)
    for i in range(14):
        a = math.tau * i / 14
        for side in (-1, 1):
            spool.band(Vector((side * 18, 19.85 * math.cos(a), 19.85 * math.sin(a))),
                       Vector((0, math.cos(a), math.sin(a))), .73, .5, BLACK, 8)
    metal.band(Vector((0, 26, -36)), X, 3, 47, STEEL)
    metal.wire([(-20 + i / 4, 26 + 3 * math.sin(i * .37), -36 + 3 * math.cos(i * .37))
                for i in range(161)], .48, GUN, 5)
    parts['traveler'].loop(O, Z, 4, 1.3, GOLD)
    parts['traveler'].band(Vector((0, -8, 0)), X, 4.8, 9, GUN)
    # Gear box, tension cap, star drag and side-plate fasteners.
    hub = Vector((-40, 29, 0))
    metal.turn(hub, X, [(-13, 6), (-12, 8, GOLD), (-10, 8), (-9, 6), (-3, 6), (-2, 9), (5, 10)], GUN)
    for i in range(5):
        a = i * math.tau / 5
        metal.wire([hub - X * dx + Vector((0, r * math.cos(a + b), r * math.sin(a + b)))
                    for r, dx, b in [(5, 6, 0), (14, 6, .14), (19, 5, .24), (22, 4, .33)]],
                   [4, 3, 2.6, 2], GUN)
    cap = Vector((-36, 25, 28))
    metal.band(cap, X, 8, 9, BLACK)
    metal.band(cap - 4 * X, X, 6.9, 2, BRONZE)
    for i in range(24):
        a = i * math.tau / 24
        metal.band(cap + Vector((0, 8 * math.cos(a), 8 * math.sin(a))), X, .48, 6, GUN, 6)
    # Split cork grip, reel lock, exposed butt blank and trigger.
    trim.turn(O, Z, [(-101, 7), (-93, 10), (-82, 12.4), (-66, 12.4), (-56, 10.7),
                     (-51, 13), (-40, 14.5), (22, 15), (40, 16), (59, 15.9), (142, 8), (263, 7)], BLACK)
    parts['cork'].turn(O, Z, [(39, 15), (42, 16.2), (54, 16.5), (77, 16.2), (107, 15.5),
                              (136, 14.6), (145, 14.1), (149, 12.5)], '997246', 48)
    parts['cork'].turn(O, Z, [(210, 11), (216, 14), (251, 16), (259, 16), (262, 14)], 'b48b62', 48)
    trim.turn(O, Z, [(256, 14), (261, 16), (269, 16), (272, 14)], RUBBER)
    trim.wire([(0, -10, 5), (0, -24, 3), (0, -34, 0), (0, -37, -6)], [9, 7, 4, 2.6], RUBBER, 16)
    for z, r, w, c in [(-98, 9, 2, BRONZE), (-93, 10, 3, GUN), (-65, 13, 2, GOLD),
                       (-55, 12, 8, GUN), (42, 16.6, 3, GUN), (146, 14.5, 4, GUN),
                       (150, 12.5, 2, BRONZE), (211, 13, 3, BRONZE), (258, 16.5, 2, GUN)]:
        metal.band(z * Z, Z, r, w, c)
    for i in range(8):
        trim.loop(Z * (-88 + i * 2.5), Z, 12.2, .6, GUN, 32)
    export('baitcaster')


def crank():
    metal, knob = parts['metal'], parts['rubber']
    for side in (-1, 1):
        center = side * 49 * Y
        for edge in (-1, 1):
            metal.wire([(x, side * y, edge * z + side * twist) for x, y, z, twist in
                        [(0, 3, 4, 0), (0, 11, 4.5, .6), (-3, 24, 4, 2), (-4, 38, 3.5, 2),
                         (-4, 46, 4.4, 0), (-4, 50, 3, 0)]], 2.1, GUN, 10)
        metal.band(center - X * 6, X, 7, 7, GUN)
        metal.band(center - X * 25, X, 5, 37, STEEL)
        for x in (-11, -41):
            metal.band(center + X * x, X, 8, 2, BRONZE)
        knob.turn(center, X, [(-41, 8), (-40, 10.9), (-38, 12), (-32, 11.3), (-23, 10.5),
                              (-16, 10.8), (-13, 11.1), (-12, 10)], RUBBER, 32)
        for i in range(6):
            knob.loop(center - X * (17 + 2.6 * i), X, 10.62, .38, BLACK)
        metal.band(center - X * 42, X, 6.3, 2.7, BLACK)
        metal.band(center - X * 43, X, 3.3, 1, STEEL, 6)
    metal.band(O, X, 9.5, 7, GUN)
    metal.band(-X * 4, X, 7, 4, BRONZE, 6)
    metal.band(-X * 6, X, 4.8, 2, BLACK)
    export('crank')


def rod():
    data = bpy.data.armatures.new('Rod')
    rig = bpy.data.objects.new('Rod', data)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode='EDIT')
    blank = parts['blank']
    last = None
    # Guide seats coincide with individual cross-sections. Each guide eye
    # has its own marker in the skeleton, used by the line simulation.
    eyes = [6, 11, 16, 21, 25, 29, 32, 35, 37]
    for i in range(38):
        p = -50 * i * Z
        bone = data.edit_bones.new('Station%02d' % i)
        bone.head = blender(p)
        bone.tail = bone.head + blender(10 * Y)
        bone.parent = last
        last = bone
        blank.parent = bone.name
        r = 1.12 + 4.95 * (1 - i / 37) ** 1.13
        start = len(blank.points)
        blank.loft([[(p + (X * math.cos(a) + Y * math.sin(a)) * r, '151b1e')
                     for a in (math.tau * k / 20 for k in range(20))]])
        if i:
            for k in range(20):
                j = (k + 1) % 20
                blank.faces.append((prev + k, start + k, start + j, prev + j))
        prev = start
        if i not in eyes:
            continue
        radius = 2.4 + 4.4 * (1 - i / 37) ** 1.55
        thickness = .49 + .45 * (1 - i / 37)
        eye = p + Y * (r + 1.98 * radius)
        marker = data.edit_bones.new('Eye%02d' % i)
        marker.parent = bone
        marker.head = blender(eye)
        marker.tail = marker.head + blender(5 * Y)
        blank.loop(eye, Z, radius, thickness, '101719')
        blank.loop(eye, Z, radius + thickness, thickness * .61, STEEL)
        for side in (1, -1):
            blank.wire([p + Z * 17 + Y * r, p + Z * 10 + X * side * r * .6 + Y * r,
                        p + Z * 4 + X * side * radius * .78 + Y * (r + radius * .55),
                        eye + radius * (side * X * .91 - Y * .44)], thickness, GUN)
        blank.turn(p, Z, [(-1, r), (1, r + .5), (3, r + .63, BRONZE), (4, r + .66, GOLD),
                          (5, r + .7), (18, r + .7), (19, r + .71, BRONZE), (20, r + .73, GOLD),
                          (21, r + .68), (23, r + .5), (24, r)], '532e27', 20)
    bpy.ops.object.mode_set(mode='OBJECT')
    export('graphite', rig)


def lure(kind):
    body, wire = parts['paint'], parts['metal']
    wire.loop(O, Z, 1.9, .57, STEEL, 16)
    head = Vector((-12, -13 if kind == 'firetail' else 0, 0))
    if kind == 'minnow':
        # Foil flanks, countershaded back, gill plates and diving lip.
        rings = []
        for x, h in [(-82, 1), (-77, 3), (-59, 5), (-45, 7.6), (-28, 9.1),
                     (-16, 9), (-10, 7.5), (-4, 4), (-1, 1.2)]:
            ring = []
            for i in range(24):
                a = math.tau * i / 24
                level = math.cos(a)
                color = '254d51' if level > .53 else ('6a9999' if level > .2 else ('f19242' if level < -.9 else PEARL))
                ring.append((Vector((x, level * h, math.sin(a) * h * .7)), color))
            rings.append(ring)
        body.loft(rings, caps=True)
        for side in (-1, 1):
            wire.wire([(-17, 6, side * 4.7), (-21, 3, side * 6.3), (-22, -2, side * 6.4),
                       (-19, -6, side * 5)], .45, STEEL)
            body.oval(Vector((-26, 1, side * 6)), Z, .6, 2.1, BLACK, n=12)
        wire.wire([(-11, -4, 0), (-7, -8, 0), (2, -14, 0)], 1.1, STEEL)
        for x, y in ((-29, -9), (-81, -1)):
            p = X * x + Y * y
            wire.loop(p, Z, 2, .55, STEEL, 16)
            wire.wire([p, p - 14 * Y], .74, GUN)
            for i in range(3):
                d = Vector((math.cos(math.tau * i / 3), 0, math.sin(math.tau * i / 3)))
                wire.wire([p - 13 * Y, p - 16 * Y + d * 1.4, p - 16.5 * Y + d * 4,
                           p - 14 * Y + d * 6, p - 9 * Y + d * 5.3], [.74, .74, .72, .64, .08], STEEL)
    else:
        wire.wire([O, head], .76, STEEL)
        body.oval(head, X, 11, 7, 'bc491b' if kind == 'craw' else BRONZE)
        base = head - 35 * X
        wire.wire([head, base, base - 6 * X + 2 * Y, base - 8 * X + 6 * Y,
                   base - 7 * X + 11 * Y, base - 4 * X + 13 * Y, base + 6 * X + 13 * Y],
                  [1.05, 1.05, 1, 1, 1, .85, .08], GUN)
        for i in range(30):
            a = i * 2.4
            d = Vector((0, math.sin(a), math.cos(a)))
            tip = head - RAND.uniform(38, 54) * X + d * RAND.uniform(5, 16)
            body.wire([head - 6 * X, head - 16 * X + d * 6, head - 25 * X + d * 8, tip],
                      [.72, .83, .69, .15], RAND.choice(['dd701c', '9a2e11', BLACK, 'e7370f']), 5)
        if kind == 'craw':
            for i in range(7):
                body.oval(head - X * (10 + 5 * i), X, 4, 5 - .24 * i, '722d13', n=12)
            for s in (-1, 1):
                body.wire([(-46, 0, 0), (-58, s * 9, 0), (-69, s * 13, 0), (-78, s * 10, 0)],
                          [3, 4, 5, 1], 'c74f1b')
                body.wire([(-65, s * 12, 0), (-74, s * 17, 0), (-80, s * 16, 0)],
                          [3, 3, .5], '933512')
        else:
            tip = Vector((-39, 16, 0))
            wire.wire([O, tip], .74, STEEL)
            wire.loop(tip, Z, 2, .6, STEEL)
            wire.oval(tip - 15 * X + 3 * Y, X, 17, 7.6, GOLD, oval=.19)
            wire.oval(tip + 13 * X - 7 * Y, X, 11, 5, STEEL, oval=.23)
    for s in (-1, 1):
        eye = head + Y * 1.6 + Z * s * (4.9 if kind == 'minnow' else 6.2)
        wire.oval(eye, Z, 1.1, 2.8, GOLD, n=12)
        body.oval(eye + Z * s, Z, .8, 1.7, BLACK, n=12)
    export(kind)


bpy.ops.wm.read_factory_settings(use_empty=True)
parts = defaultdict(Part)
reel()
crank()
rod()
for style in ('craw', 'minnow', 'firetail'):
    lure(style)
