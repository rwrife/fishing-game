"""blender -b --factory-startup --python-exit-code 1 -P blender/snags.py"""
from math import cos, sin, tau
from pathlib import Path
from random import Random

import bpy
from mathutils import Vector

bpy.ops.wm.read_factory_settings(use_empty=True)
rng = Random(6009)
verts, faces, colors, uvs = [], [], [], []


def limb(stations, sides=12, split=False):
    """Sweep fluted bark along a branch; fold the broken end back into a hollow."""
    points = [Vector(p[:3]) for p in stations]
    radii = [p[3] for p in stations]
    axis = (points[-1] - points[0]).normalized()
    right = axis.orthogonal().normalized()
    grooves = [rng.uniform(-.09, .07) for _ in range(sides)]
    tear = [rng.uniform(-.26, .58) if split else rng.uniform(-.22, .19) for _ in grooves]
    if split:
        for j in rng.sample(range(sides), 4):
            tear[j] += rng.uniform(.36, 1.04)
    distance = 0
    for i in range(len(points) + 3):
        end = i - len(points) + 1
        if end <= 0:
            center = points[i]
            axis = (points[min(i+1, len(points)-1)] - points[max(0, i-1)]).normalized()
            right = (right - axis * right.dot(axis)).normalized()
            across = axis.cross(right)
            radius = radii[i]
            if i:
                distance += (points[i] - points[i-1]).length
        else:
            radius = radii[-1] * [1, .78, .48, .03][end]
            center = points[-1] - axis * radii[-1] * [0, .08, .56, .77][end]
        for j in range(sides + 1):
            a = tau * j / sides
            v = cos(a) * right + sin(a) * across
            flute = grooves[j % sides] + .075 * sin(5*a + distance) + .042 * cos(9*a)
            jag = radii[-1] * tear[j % sides] if end in (0, 1) else 0
            p = center + v * (radius * (1 + flute)) + axis * jag
            verts.append(p)
            moss = .39 + .39 * max(0, v.z) + .21 * sin(a * 2 + 1.6 * distance)
            colors.append((1.0 if end > 0 else .0, moss if end <= 0 else .0,
                           [.8, 1, .4, .2][max(0, end)] + flute, 1))
            uvs.append((j / sides * max(.19, tau * radii[1]), distance + jag + .065 * max(0, end)))
            if i and j:
                k = len(verts) - 1
                faces.append((k - sides - 2, k - sides - 1, k, k - 1))


def stump(x, y, radius, height, lean):
    limb([(x, y, -4.9, radius * 1.33), (x, y, -.38, radius * 1.27),
          (x, y, .04, radius * 1.21), (x + .28*lean, y, height*.41, radius),
          (x + .77*lean, y + .04, height*.78, radius*.86),
          (x + lean, y + .02, height, radius*.74)], 40, True)
    for i in range(7):
        a = i * 2.4
        reach = Vector((cos(a), sin(a), 0)) * radius
        limb([(*((Vector((x, y, 0)) + reach * d).xy), z * radius, r * radius)
              for d, z, r in [(.62, 1.41, .27), (1, .62, .36), (1.5, .19, .32),
                              (rng.uniform(1.9, 2.7), -.47, .22), (2.89, -1.38, .09)]])


stump(-.96, .32, .34, 1.96, -.27)
stump(1.03, -.91, .41, .62, .06)
stump(2.08, .77, .19, 1.02, .22)
limb([(-1.11, .34, 1.01, .19), (-.81, .38, 1.42, .16), (-.6, .35, 1.97, .105),
      (-.19, .32, 2.33, .06), (.14, .46, 2.86, .019)], 19, True)
limb([(-.62, .35, 1.95, .063), (-.64, .48, 2.35, .046), (-.51, .5, 2.73, .012)])
limb([(-1.14, .26, 1.37, .12), (-1.61, .17, 1.68, .102), (-1.85, .12, 1.71, .068),
      (-2.39, -.06, 2.07, .034), (-2.6, -.01, 2.14, .016)])
limb([(-1.76, .13, 1.68, .044), (-1.98, .16, 2.17, .02), (-2.15, .13, 2.31, .008)])
limb([(-.98, .27, .44, .13), (-1.5, -.22, .71, .12), (-1.96, -.54, .82, .08)], 16, True)
limb([(2.15, .8, .37, .09), (2.64, .7, .63, .044), (2.97, .65, .64, .012)])
limb([(-3.42, .65, -.32, .13), (-2.67, .51, .04, .19), (-2.31, .45, .1, .17),
      (-1.52, .28, .14, .22), (-1.03, .33, .22, .225)], 24)
limb([(-2.62, .51, .04, .08), (-2.83, .45, .42, .058), (-3.08, .31, .56, .023)])

# Splits follow the grain on the weathered crowns, with pale exposed tips.
for base, radius in [((-1.23, .34, 1.92), .26), ((1.09, -.89, .6), .31), ((2.3, .79, .99), .15)]:
    for j in range(7):
        a = j * 2.4
        radial = Vector((cos(a), sin(a), 0))
        start = Vector(base) + radial * (.84 * radius)
        tip = start + radial * rng.uniform(-.08, .12) + Vector((0, 0, rng.uniform(.08, .25)))
        mid = start.lerp(tip, .65) + Vector((.018, -.006, 0))
        limb([(*start, .035), (*mid, .024), (*tip, rng.uniform(.007,.021))], 6, True)

mesh = bpy.data.meshes.new("Storm breaks")
mesh.from_pydata(verts, [], faces, shade_flat=False)
mesh.update()
uv = mesh.uv_layers.new()
for loop in mesh.loops:
    uv.data[loop.index].uv = uvs[loop.vertex_index]
mask = mesh.color_attributes.new("Bark", "FLOAT_COLOR", "POINT")
for i, c in enumerate(colors):
    mask.data[i].color = c
bpy.context.collection.objects.link(bpy.data.objects.new("Snags", mesh))

# The inner edges catch against wood, leaving pockets of open water between mats.
verts, faces, colors = [], [], []
for x, y, width, depth in [(-2.34, -.22, 1.14, .81), (-1.37, -.8, .74, .66),
                            (1.56, -1.36, 1.22, .92), (2.62, .61, .85, .57),
                            (-2.93, -1.81, .58, .5), (.76, -2.65, .49, .39)]:
    for _ in range(int(width * depth * 92)):
        a, d = rng.uniform(0, tau), rng.random() ** .57
        cx, cy = x + width * d * cos(a), y + depth * d * sin(a)
        level, tone = rng.uniform(.009, .021), rng.uniform(.22, .97)
        radius = rng.uniform(.052, .31) * (1.12 - d * .7)
        center = len(verts)
        verts.append((cx, cy, level + .01))
        colors.append((tone, 0, 1, 1))
        for j in range(8):
            r = radius * rng.uniform(.54, 1.45)
            theta = tau * j / 8
            verts.append((cx + r*cos(theta), cy + r*sin(theta), level + rng.uniform(-.029, .006)))
            colors.append((tone * rng.uniform(.42, 1), 0, 1, 1))
            faces.append((center, center + 1 + j, center + 1 + (j+1) % 8))
        # Wet fronds dip below the surface where the mat feathers out.
        if d > .5:
            for j in range(4):
                k = len(verts)
                a = rng.uniform(0, tau)
                length = rng.uniform(.07, .24)
                for f in (0, .44, 1):
                    p = Vector((cx + f * length * cos(a), cy + f * length * sin(a), level - f*f*length*.52))
                    w = (1.02-f)*.017
                    verts.extend([p+Vector((w, 0, 0)), p-Vector((w, 0, 0))])
                    colors.extend([(tone * (1-.57*f), 0, 1, 1)] * 2)
                faces.extend([(k, k+1, k+3, k+2), (k+2, k+3, k+5, k+4)])

# Uneven trailing moss, attached along the branch rather than floating billboards.
for start, end, drop in [((-1.6, .16, 1.69), (-1.83, .12, 1.71), .81),
                         ((-1.83, .12, 1.71), (-2.37, -.05, 2.06), .46),
                         ((-.58, .35, 1.98), (-.24, .33, 2.31), .79),
                         ((-1.53, -.24, .73), (-1.91, -.52, .81), .4),
                         ((2.46, .75, .55), (2.72, .67, .63), .34)]:
    for _ in range(31):
        t = rng.random()
        anchor = Vector(start).lerp(Vector(end), t)
        anchor.y += rng.uniform(-.035, .035)
        length = drop * rng.uniform(.3, 1) * (.76 + .24 * sin(11*t))
        phase, shade = rng.uniform(0, tau), rng.uniform(.18, .81)
        for j in range(8):
            f = j / 7
            w = .02 * (1 - .94 * f) * rng.uniform(.52, 1.28)
            p = anchor + Vector((.031 * sin(5*f+phase), -.052-.04*sin(4*f), -length*f))
            k = len(verts)
            verts.extend((p + Vector((-w, 0, 0)), p + Vector((w, .005, 0))))
            colors.extend([(shade, f, 0, 1)] * 2)
            if j:
                faces.append((k-2, k-1, k+1, k))

mesh = bpy.data.meshes.new("Trailing moss")
mesh.from_pydata(verts, [], faces, shade_flat=False)
mesh.update()
mask = mesh.color_attributes.new("Fronds", "FLOAT_COLOR", "POINT")
for i, c in enumerate(colors):
    mask.data[i].color = c
bpy.context.collection.objects.link(bpy.data.objects.new("Moss", mesh))
bpy.ops.export_scene.gltf(filepath=str(Path(__file__).resolve().parents[1] / "art/snags.glb"),
                          export_materials='NONE', export_vertex_color='ACTIVE',
                          export_active_vertex_color_when_no_material=True)
