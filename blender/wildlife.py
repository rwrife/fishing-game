"""blender -b --factory-startup --python-exit-code 1 -P blender/wildlife.py"""
from math import cos, sin, tau
from pathlib import Path

import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
verts, colors, faces = [], [], []
ink = (.017, .025, .031)
blue = (.028, .13, .21)
teal = (.05, .38, .48)


def vertex(x, y, z, color):
    verts.append((x*.001, y*.001, z*.001))
    colors.append((*color, 1))
    return len(verts)-1


def body(stations, top, belly):
    for index, (y, z, r) in enumerate(stations):
        for j in range(10):
            a = tau*j/10
            k = vertex(r*cos(a), y, z+r*sin(a), top if j < 6 else belly)
            if index:
                other = k+1 if j < 9 else k-9
                faces.append((k-10, k, other, other-10))


def vanes(side, stations, color):
    for i, (x, y, z, chord) in enumerate(stations):
        k = vertex(side*x, y, z, color)
        vertex(side*x, y-chord, z-1, tuple(c*.63 for c in color))
        if i:
            faces.append((k-2, k, k+1, k-1))


def finish(name):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces, shade_flat=False)
    mesh.update()
    paint = mesh.color_attributes.new("Plumage", "FLOAT_COLOR", "POINT")
    for i, c in enumerate(colors):
        paint.data[i].color = c
    bpy.context.collection.objects.link(bpy.data.objects.new(name, mesh))
    verts.clear()
    colors.clear()
    faces.clear()


body([(-50, 0, 1), (-36, 0, 1.7), (-22, 0, 1.3), (-9, 0, 1.9),
      (-4, 0, 3.7), (5, 0, 4.1), (7, 0, 2.2), (9, 1, 4), (12, 1, 1)], teal, ink)
for side in [-1, 1]:
    vanes(side, [(1, 4, 1, 3), (19, 9, 2, 7), (37, 10, 3, 6), (44, 8, 4, 1)], (.49, .66, .63))
    vanes(side, [(2, 0, 1, 4), (16, -1, 1, 8), (34, -6, 3, 6), (40, -10, 4, 1)], (.41, .59, .58))
finish("Darter")

body([(-74, 6, 3), (-48, 4, 12), (-8, 0, 23), (17, 0, 25), (37, 6, 16),
      (47, 10, 17), (61, 10, 9), (75, 8, .6)], blue, (.65, .58, .46))
for side in [-1, 1]:
    vanes(side, [(8, 26, 8, 61), (55, 48, 12, 78), (87, 39, 16, 63),
                 (134, 4, 8, 34), (172, -53, -4, 3)], ink)
    vanes(side, [(0, -49, 5, 20), (21, -72, 4, 30), (44, -127, 9, 2)], ink)
finish("Swallow")

body([(-9, 0, .4), (0, 0, 1.8), (7, 0, 1.3), (9, 0, .2)], ink, ink)
for side in [-1, 1]:
    for y, span, end in [(5, 10, 12), (2, 24, -6), (-2, 18, -20)]:
        vanes(side, [(0, y, 0, 1), (span*.44, y+1, 3, .85), (span, end, -1.2, .74)], ink)
finish("Skater")
bpy.ops.export_scene.gltf(filepath=str(Path(__file__).resolve().parents[1] / "art/wildlife.glb"),
                          export_materials='NONE', export_vertex_color='ACTIVE',
                          export_active_vertex_color_when_no_material=True)
