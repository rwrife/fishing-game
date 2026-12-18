"""Build from the repo root: blender -b --factory-startup --python-exit-code 1 -P blender/peninsula.py"""

from math import cos, exp, hypot, pi, sin, sqrt, tau
from pathlib import Path
from random import Random

import bmesh
import bpy
import numpy as np
from mathutils import Vector, noise
from mathutils.bvhtree import BVHTree

ART = Path(__file__).resolve().parents[1] / "art"
rng = Random(3716)
uniform = rng.uniform
bpy.ops.wm.read_factory_settings(use_empty=True)


def paint(hex_rgb, value=1):
    return tuple(min(1, int(hex_rgb[i:i+2], 16) / 255 * value) for i in (0, 2, 4))


class Batch:
    """One mesh per Godot material. Author in metres, +Y toward open water."""

    def __init__(self, name):
        self.name = name
        self.vertices, self.faces, self.colors, self.uv = [], [], [], []

    def point(self, p, uv, rgb):
        self.vertices.append(p)
        self.uv.append(uv)
        self.colors.append((*rgb, 1))
        return len(self.vertices) - 1

    def build(self):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.vertices, [], self.faces, shade_flat=False)
        mesh.update()
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        uv = mesh.uv_layers.new()
        for loop in mesh.loops:
            uv.data[loop.index].uv = self.uv[loop.vertex_index]
        color = mesh.color_attributes.new("Tint", "FLOAT_COLOR", "POINT")
        for i, c in enumerate(self.colors):
            color.data[i].color = c


def field(x, y, scale):
    return noise.noise((x * scale, y * scale, 2.37), noise_basis='PERLIN_NEW')


def trail(y):
    return .24 * sin(min(y, 0) * .84) + .09 * sin(y * 1.5)


def height(x, y):
    # An undercut on the current side and a shallower, deposited fan on the lake side.
    width = 2.24 - .53 * exp(-((y + 3.3) / 1.75)**2) + max(-y - 5, 0) * .2
    bend = trail(y) * min(1, abs(y) * .6)
    d = (1 - hypot((x - bend) / width, max(y, 0) / 2.53)) * 2.3
    d += .22 * field(x, y, 1.2) + .097 * field(x, y, 3.6) + .042 * field(x, y, 8)
    ripple = .023 * field(x, y, 4.5) + .012 * field(x, y, 14)
    if d < 0:
        return max(-4.9, d * (.48 - x * .046) + .25 * min(0, d + .48)**3 + ripple)
    return .28 * (1 - max(0, 1 - d / 1.65)**2) + ripple * min(1, x*x + y*y)


ground = Batch("Shingle")
stones = Batch("Flint")
wood = Batch("Willow")
plants = Batch("Sedge")

xs = [-6, -4.8, -3.7, -3.15, *np.linspace(-2.85, 2.85, 111), 3.15, 3.7, 4.8, 6]
ys = [-14, -13, -12, -11, -10, -9, -8, -7, -6, -5.3, -4.65, -4.1, -3.6, -3.1,
      *np.linspace(-2.7, 3.05, 111), 3.3, 3.8, 4.4, 5.3]
for row, y in enumerate(ys):
    for col, u in enumerate(xs):
        x, v = float(u) + uniform(-.011, .011), float(y) + uniform(-.011, .011)
        path = abs(x - trail(v)) * .94 + field(x, v, 1.6) * .32
        i = ground.point((x, v, height(x, v)), (x, v), (max(0, min(1, path)), 1, 1))
        if col and row:
            j = i - len(xs)
            ground.faces.extend([(j - 1, j, i), (j - 1, i, i - 1)])


def sphere(level):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=level, radius=1)
    bm.verts.index_update()
    points = [v.co.copy() for v in bm.verts]
    faces = [tuple(v.index for v in f.verts) for f in bm.faces]
    bm.free()
    return points, faces


spheres = [sphere(i) for i in range(1, 5)]
palette = ["706255", "867563", "534e47", "756956", "827264", "524f4a", "575a59",
           "564638", "383b39", "978973", "8c806f", "704e3c", "a99780", "64645e"]
occupied = []


def cobble(x, y, radius, tint=None):
    seat = height(x, y)
    if seat < -.32 or any(hypot(x - u, y - v) < (r + radius) * .83 for u, v, r in occupied):
        return
    occupied.append((x, y, radius))
    angle = uniform(-pi, pi)
    along = Vector((cos(angle), sin(angle), uniform(-.29, .29)))
    across = Vector((-sin(angle), cos(angle), uniform(-.24, .24))) * uniform(.55, .96)
    thick = uniform(.33, .73)
    roundness = uniform(.48, .94)
    center = Vector((x, y, seat + radius * uniform(-.24, .04)))
    tone = paint(tint or rng.choice(palette), uniform(.74, .99))
    points, faces = spheres[(radius > .03) + (radius > .093) + (radius > .21)]
    start = len(stones.vertices)
    for p in points:
        q = p * (1 + .29 * field(x + p.x, y + p.y + .31 * p.z, 1.37))
        a, b, h = (abs(v)**roundness * (-1 if v < 0 else 1) for v in q)
        h = min(h, .81 + .25*b - .16*a)
        pos = center + (along * (a + .15*b) + across * b + Vector((0, 0, h*thick))) * radius
        gap = pos.z - height(pos.x, pos.y)
        shade = .45 + .55 * min(1, max(0, gap) / min(.065, radius * .42))
        stones.point(pos, (x + a * radius, y + b * radius), tuple(c * shade for c in tone))
    stones.faces.extend(tuple(start + i for i in face) for face in faces)


for rock in [(-1.27, 1.92, .276, "625d53"), (-1.57, 1.66, .19, "837462"),
             (-.91, 2.1, .155, "957962"), (-1.98, .72, .26, "514e48"),
             (-2.21, .03, .172, "877f6f"), (-2, -.91, .34, "676354"),
             (.72, 2.35, .16, "645549"), (1.72, 1.41, .22, "7c7661"),
             (2.1, .61, .174, "61594e"), (2.19, -.45, .23, "706855"),
             (1.82, -1.49, .29, "5d5649")]:
    cobble(*rock)
for size, count in [(.12, 80), (.061, 225), (.029, 580)]:
    for _ in range(count):
        angle = uniform(-1.01, pi + 1.01)
        r = uniform(.7, 1.19)
        x, y = 2.26 * r * cos(angle), 2.52 * r * sin(angle)
        if field(x, y, 1.65) + uniform(-.45, .7) > x * .09:
            cobble(x, y, size * uniform(.44, 1))


def root(path, radius):
    # Bury the ends of branched, fluted roots. The third coordinate is exposure above the soil.
    knots = [Vector((x, y, height(x, y) + z)) for x, y, z in path]
    curve = []
    for i in range(len(knots) - 1):
        a, b = knots[i:i+2]
        prev, following = knots[max(0, i-1)], knots[min(len(knots)-1, i+2)]
        for j in range(5):
            t = j / 5
            curve.append(a.lerp(b, t*t*(3-2*t)) + ((b-prev)*(1-t) - (following-a)*t) * (.5*t*(1-t)))
    curve.append(knots[-1])
    sides = 12 if radius > .025 else 7
    distance = 0
    for i, p in enumerate(curve):
        t = i / (len(curve) - 1)
        if i:
            distance += (p - curve[i-1]).length
        axis = (curve[min(i+1, len(curve)-1)] - curve[max(i-1, 0)]).normalized()
        left = Vector((-axis.y, axis.x, 0)).normalized()
        up = axis.cross(left)
        for j in range(sides + 1):
            angle = tau * j / sides - pi * .5
            r = radius * (1 - .83*t) * (1 + .115*cos(angle*4 + t*8) + .14*sin(t*24))
            q = p + (left * cos(angle) + up * sin(angle)) * r
            shade = .42 + .51 * min(1, max(0, q.z - height(q.x, q.y)) / radius)
            tone = paint("ffe7d0", shade + .12*sin(angle*4 + t*8))
            k = wood.point(q, (distance * 1.63, j / sides * .68), tone)
            if i and j:
                wood.faces.append((k-sides-2, k-sides-1, k, k-1))


root([(1.64, .85, -.06), (1.56, 1.29, .07), (1.3, 1.54, .035), (1.18, 1.85, .065),
      (.93, 1.97, .045), (.61, 2.19, .012), (.49, 2.46, -.04)], .092)
root([(1.36, 1.46, .015), (1.07, 1.74, .068), (.76, 1.8, .015), (.52, 1.96, -.017)], .049)
root([(1.13, 1.86, .045), (1.08, 2.06, .04), (.96, 2.21, .03), (.99, 2.42, -.02)], .033)
root([(1.54, 1.28, .025), (1.58, 1.6, .07), (1.41, 1.84, -.019)], .04)
root([(-1.53, -1.32, -.058), (-1.68, -.8, .04), (-1.82, -.51, .093),
      (-1.85, -.21, .027), (-2.08, .17, .052), (-2.29, .36, -.03)], .089)
root([(-1.88, -.15, .027), (-2.13, -.28, .041), (-2.27, -.65, -.033)], .04)
root([(-1.36, 1.26, -.057), (-1.14, 1.66, .04), (-.86, 1.88, .061),
      (-.75, 2.11, .018), (-.54, 2.28, -.025)], .056)
root([(-1.03, 1.76, .028), (-.74, 1.86, .012), (-.49, 2.06, .027), (-.32, 2.04, -.02)], .024)
root([(-.76, 2.07, .015), (-.79, 2.23, .019), (-.69, 2.42, -.03)], .018)
root([(.89, 1.99, .039), (.85, 2.18, .021), (.68, 2.31, -.02)], .022)
root([(1.5, 1.34, .048), (1.81, 1.24, .043), (1.92, 1.06, .019), (2.12, .92, -.02)], .039)
root([(-1.85, -.26, .041), (-1.76, .01, .03), (-1.95, .35, .018), (-1.9, .53, -.02)], .036)


def tuft(x, y, length, count):
    color = rng.choice(["939942", "719032", "657c26", "637e32", "a39849", "749132"])
    for _ in range(count):
        a = uniform(0, tau)
        out = Vector((cos(a), sin(a), 0))
        side = Vector((-sin(a), cos(a), 0))
        blade = length * uniform(.54, 1.19)
        width = uniform(.003, .009)
        bow = uniform(.1, 1.19)
        flattened = (sin(a*7.63 + x*3.72 + y*6.2) > .41)
        if flattened:
            bow = 1.23 + .16 * cos(a*3.7)
            blade *= .82
        base = Vector((x, y, 0)) + out * (bow * length * .24)
        base.z = height(base.x, base.y) - .019
        tint = color if rng.random() < .82 else rng.choice(["c5a567", "b18a4d", "d2b075"])
        twist, value = uniform(-1.4, 1.4), uniform(.67, 1.15)
        for j in range(5):
            t = j * .25
            p = base + blade * (out * (bow * t**1.5) + Vector((.13*t*t, 0, t - .69*bow*t*t)))
            if j == 4 and not flattened:
                k = plants.point(p, (.5, 0), paint(tint, value))
                plants.faces.append((k-2, k-1, k))
                break
            edge = (side*cos(t*twist) + out*sin(t*twist)) * width * (1-(.73 if flattened else 1)*t**2)
            for s in (-1, 1):
                k = plants.point(p + s*edge, ((s+1)/2, 1-t), paint(tint, value * (.25 + .77*t + .08*s)))
            if j:
                plants.faces.append((k-3, k-2, k, k-1))


for x, y, size in [(-1.72, 1.36, .28), (-.95, 1.92, .35), (1.38, 1.49, .34),
                   (-1.94, .33, .3), (-1.84, -.68, .34), (1.81, .9, .31),
                   (2.06, -.21, .24), (1.63, -1.18, .36), (-1.15, -2.07, .51),
                   (1.29, -2.26, .37), (-.55, 2.02, .14), (.62, 1.81, .17),
                   (-1.37, 1.78, .24), (.96, 1.97, .25), (-2.08, -.41, .18),
                   (2.11, -.83, .25), (2.14, .29, .16), (1.82, 1.27, .2)]:
    for _ in range(7):
        tuft(x + uniform(-.18, .18), y + uniform(-.15, .15), size * uniform(.48, 1.25), rng.randint(12, 31))
for _ in range(48):
    y = uniform(-10, -2.6)
    tuft(trail(y) + rng.choice((-1, 1)) * uniform(.8, 1.56), y, uniform(.25, .63), 17)

# Narrow spikelets above the older tussocks, in several stages of ripening.
for x, y in [(-1.65, 1.33), (-1.04, 1.9), (1.45, 1.51), (-2, .29), (1.93, .92),
             (-1.89, -.64), (2.01, -.28), (1.72, -1.18)]:
    for _ in range(6):
        angle = uniform(0, tau)
        out = Vector((cos(angle), sin(angle), 0))
        side = Vector((-out.y, out.x, 0))
        base = Vector((x, y, height(x, y) - .031))
        length = uniform(.235, .403)
        bend = uniform(.09, .27)
        tint = rng.choice(["948344", "a49c52", "b79855", "9e733e"])
        for j, (t, width) in enumerate([(0, .0027), (.5, .002), (.82, .0018), (.84, .007), (.95, .005), (1, .0004)]):
            p = base + out * (bend * t**1.7) + Vector((.06*t*t, 0, length*t))
            for s in (-1, 1):
                k = plants.point(p + s*side*width, ((s+1)/2, 1-t), paint(tint, .37 + t*.57 + .12*s))
            if j:
                plants.faces.append((k-3, k-2, k, k-1))

for x, y in [(-.43, 2.44), (.53, 2.37), (-2.15, .42), (2.16, -.2)]:
    cobble(x, y, .12, "8d826f")
    for _ in range(30):
        cobble(x + uniform(-.22, .22), y + uniform(-.15, .14), uniform(.014, .044))
tuft(.69, 2.32, .175, 38)
tuft(-.64, 2.32, .12, 19)


def bake_contacts():
    # A short-range cosine hemisphere bake in ground space keeps the contact shadows
    # independent of sun position, including in the WebGL renderer without SSAO.
    soil = BVHTree.FromPolygons(ground.vertices, ground.faces, all_triangles=True)
    vertices, faces = [], []
    for batch in (stones, wood, plants):
        offset = len(vertices)
        vertices.extend(batch.vertices)
        faces.extend(tuple(offset + i for i in f) for f in batch.faces)
    occluders = BVHTree.FromPolygons(vertices, faces)
    size, rays = 768, 24
    samples = []
    for i in range(rays):
        t = (i + .5) / rays
        samples.append(Vector((sqrt(t)*cos(i*2.4), sqrt(t)*sin(i*2.4), sqrt(1-t))))
    ao = np.ones((size, size), dtype=np.float32)
    for row in range(size):
        for col in range(size):
            x, y = ((p + .5) * 6.4 / size - 3.2 for p in (col, row))
            if not 1 < x*x + y*y < 9.8:
                continue
            p = soil.ray_cast((x, y, 1), (0, 0, -1))[0]
            if p.z < -.5:
                continue
            total = 0
            for ray in samples:
                distance = occluders.ray_cast(p, ray, .23)[3]
                if distance is not None:
                    total += 1 - distance / .23
            ao[row, col] = 1 - .89 * total / rays
    for axis in (0, 1):
        ao = (np.roll(ao, 1, axis) + ao*2 + np.roll(ao, -1, axis)) * .25
    image = bpy.data.images.new("Contact", width=size, height=size, alpha=False)
    image.colorspace_settings.name = 'Non-Color'
    image.pixels.foreach_set(np.repeat(ao, 4).ravel())
    image.filepath_raw = str(ART / "peninsula_ao.png")
    image.file_format = 'PNG'
    image.save()


# Narrow the tip without shortening the trail. Drop the submerged skirt steeply
# enough that the far edge of the gravel doesn't silhouette against deeper water.
for batch in (ground, stones, wood, plants):
    batch.vertices = [(x * .93, y * .825 if y > 0 else y, z if z >= 0 else 1.55 * z)
                      for x, y, z in batch.vertices]
    batch.build()
bake_contacts()
bpy.ops.export_scene.gltf(filepath=str(ART / "peninsula.glb"), export_materials='NONE',
                          export_vertex_color='ACTIVE', export_active_vertex_color_when_no_material=True)
