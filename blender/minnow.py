"""blender -b --factory-startup --python-exit-code 1 -P blender/minnow.py"""
from math import cos, sin, tau
from pathlib import Path

import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
verts, colors, faces = [], [], []
back = (.075, .10, .065)
silver = (.58, .65, .57)
stripe = (.04, .062, .049)
fin = (.15, .19, .145)


def vertex(p, color):
    verts.append(p)
    colors.append((*color, 1))
    return len(verts) - 1


# Normalized length, muzzle +X. Dark stripe below an olive back, silvery belly.
for index, (x, r) in enumerate([(-.34, .03), (-.24, .042), (-.07, .074), (.15, .092),
                                (.29, .087), (.4, .065), (.49, .014)]):
    for i in range(12):
        a = tau * i / 12
        c = stripe if i in (0, 6) else (back if i < 6 else silver)
        k = vertex((x, .7 * r * cos(a), r * sin(a)), c)
        if index:
            j = k + 1 if i < 11 else k - 11
            faces.append((k - 12, j - 12, j, k))


def panel(points, color):
    faces.append(tuple(vertex(p, color) for p in points))


for side in [-1, 1]:
    panel([(-.30, 0, 0), (-.5, 0, .096 * side), (-.45, 0, 0)], fin)
    panel([(.23, 0, 0), (.01, .139 * side, -.055), (.09, 0, -.065)], fin)
    panel([(.36 + .021 * cos(i * tau / 8), .052 * side, .02 + .021 * sin(i * tau / 8))
           for i in range(8)], (.008, .008, .006))
panel([(.09, 0, .07), (-.11, 0, .16), (-.14, 0, .04)], fin)

mesh = bpy.data.meshes.new("Minnow")
mesh.from_pydata(verts, [], faces, shade_flat=False)
mesh.update()
paint = mesh.color_attributes.new("Scales", "FLOAT_COLOR", "POINT")
for i, color in enumerate(colors):
    paint.data[i].color = color
bpy.context.collection.objects.link(bpy.data.objects.new("Minnow", mesh))
bpy.ops.export_scene.gltf(filepath=str(Path(__file__).resolve().parents[1] / "art/shiner.glb"),
                          export_materials='NONE', export_vertex_color='ACTIVE',
                          export_active_vertex_color_when_no_material=True)
