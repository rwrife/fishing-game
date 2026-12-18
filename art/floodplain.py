"""Rebuild creek assets: blender --background --factory-startup --python art/floodplain.py"""

from math import cos, pi, sin, tau
from pathlib import Path
from random import Random

import bpy
import numpy as np
from mathutils import Vector

ART = Path(__file__).resolve().parent
rng = Random(7125)
rand = rng.uniform
up = Vector((0, 0, 1))
white = Vector((1, 1, 1))
scene = bpy.context.scene
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()


def radial(angle, radius=1, z=0):
    return Vector((cos(angle) * radius, sin(angle) * radius, z))


class Mesh:
    def __init__(self):
        self.points, self.colors, self.uv, self.faces = [], [], [], []

    def add(self, point, color, u=0, v=0):
        self.points.append(point)
        self.colors.append((*color, 1))
        self.uv.append((u, v))

    def stem(self, points, radii, sides, tint=white):
        # Transport the bark seam along each limb instead of twisting it between rings.
        across = (points[1] - points[0]).orthogonal()
        ribs = [rand(.82, 1.15) for i in range(sides)]
        height = 0
        for j, (p, r) in enumerate(zip(points, radii)):
            tangent = (points[min(j + 1, len(points) - 1)] - points[max(j - 1, 0)]).normalized()
            side = tangent.cross(across).normalized()
            across = side.cross(tangent)
            if j:
                height += (p - points[j - 1]).length
            for k in range(sides + 1):
                angle = tau * k / sides
                d = across * cos(angle) + side * sin(angle)
                self.add(p + d * r * ribs[k % sides], tint, k / sides * min(1, radii[0] * 5), height * .62)
                if j and k:
                    i = len(self.points) - 1
                    self.faces.append((i - sides - 2, i - sides - 1, i, i - 1))

    def object(self, name, material=None):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.points, [], self.faces, shade_flat=False)
        uv = mesh.uv_layers.new()
        uv.data.foreach_set("uv", np.asarray([self.uv[k.vertex_index] for k in mesh.loops], np.float32).ravel())
        colors = mesh.color_attributes.new(name="tint", type="BYTE_COLOR", domain="POINT")
        colors.data.foreach_set("color", np.array(self.colors, np.float32).ravel())
        mesh.color_attributes.active_color = colors
        mesh.update()
        obj = bpy.data.objects.new(name, mesh)
        scene.collection.objects.link(obj)
        if material:
            mesh.materials.append(material)
        return obj


def material(name, texture=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    shader = nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = .9
    col = nodes.new("ShaderNodeVertexColor")
    col.layer_name = "tint"
    if texture:
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(str(ART / texture))
        mix = nodes.new("ShaderNodeMixRGB")
        mix.blend_type = "MULTIPLY"
        mix.inputs[0].default_value = 1
        links.new(col.outputs[0], mix.inputs[1])
        links.new(tex.outputs[0], mix.inputs[2])
        links.new(tex.outputs[1], shader.inputs["Alpha"])
        col = mix
    links.new(col.outputs[0], shader.inputs["Base Color"])
    return mat


def bake(name, width, height, span):
    camera.data.ortho_scale = span
    camera.location = (span / 2, -30, span / 2 * height / width)
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.filepath = str(ART / name)
    bpy.ops.render.render(write_still=True)


def leaflet(mesh, p, axis, width, tint):
    side = Vector((-axis.z, rand(-.8, .8) * axis.length, axis.x)).normalized() * width
    normal = axis.cross(side).normalized()
    first = len(mesh.points)
    for i, w in enumerate([0, .8, 1, .67, 0]):
        t = i / 4
        center = p + t * axis + normal * width * t * t * .6
        for j in [-1, 0, 1]:
            mesh.add(center + j * w * side + normal * abs(j) * width * .32 * w,
                     tint * (.62 + .47 * t + (.24 if not j else 0)))
            k = len(mesh.points) - 1
            if k >= first + 3 and j > -1:
                mesh.faces.append((k - 4, k - 3, k, k - 1))


def boughs():
    mesh = Mesh()
    for cell in range(4):
        origin = Vector((cell % 2 + .5, 0, cell // 2 + .025))
        wood = Vector((.16, .095, .041))
        stem = [origin + Vector((.023 * sin(i * .83), 0, .067 * i)) for i in range(12)]
        mesh.stem(stem, [.013 - .001 * i for i in range(12)], 6, wood)
        needle = cell == 3
        for i in range(1, 12):
            for side in [-1, 1]:
                start = stem[i]
                branch = Vector((side * rand(.22, .36) * (1 - (i / 13) ** 3),
                                 rand(-.12, .12), rand(.13, .26) * (1 - i / 17)))
                twig = [start, start + branch * .55 - up * .024, start + branch]
                mesh.stem(twig, [.006, .004, .001], 4, wood)
                for j in range(6 if needle else 9):
                    p = start + branch * (.14 + j * (.16 if needle else .106)) - up * (.02 if j < 5 else 0)
                    length = rand(.055, .115)
                    a = rand(-.9, .85)
                    shoot = Vector((sin(a) * length, rand(-.075, .075), cos(a) * length))
                    hue = Vector((rand(.09, .24), rand(.19, .34), rand(.024, .073)))
                    if needle:
                        for k in range(16):
                            needle_axis = Vector((rand(-.058, .058), rand(-.033, .033), rand(.024, .074)))
                            leaflet(mesh, p + k / 16 * shoot, needle_axis, .005, hue * rand(.4, 1))
                    else:
                        for k in [-1, 1]:
                            axis = shoot + Vector((k * .05, rand(-.05, .05), -.038))
                            leaflet(mesh, p, axis, rand(.011, .020) if cell == 2 else rand(.019, .038),
                                    hue * rand(.55, 1.13))
    obj = mesh.object("Sprays", material("Lamina"))
    bake("boughs.png", 1024, 1024, 2)
    bpy.data.objects.remove(obj, do_unlink=True)


def spray(mesh, start, axis, cell, tint):
    direction = axis.normalized()
    side = direction.cross(up).normalized()
    side = (side + direction.cross(side) * rand(-1.7, 1.7)).normalized() * axis.length * rand(.36, .54)
    bow = direction.cross(side) * rand(-.38, .38)
    i = len(mesh.points)
    for t in [0, .51, 1]:
        for s in [-1, 1]:
            p = start + axis * t + side * s + (bow if t == .51 else Vector())
            u, v = ((s + 1) * .49 + .01, .01 + t * .98)
            mesh.add(p, tint * (.72 + .28 * t), (cell % 2 + u) / 2, (cell // 2 + v) / 2)
    mesh.faces.extend([(i, i + 1, i + 3, i + 2), (i + 2, i + 3, i + 5, i + 4)])


def tree(name, conifer=False, willow=False):
    wood, crown = Mesh(), Mesh()
    height = 14 if conifer else (8 if willow else 10)
    lean = radial(rand(0, tau), .23 if conifer else (2.4 if willow else .94))
    foot = Vector((0, 0, -.43))
    for i in range(8):
        ray = radial(i * 2.4, rand(.64, 1.42))
        bend = radial(i * 2.4 + pi / 2, .14 * sin(i * 5))
        wood.stem([up * .49, ray * .25 + up * .22, ray * .49 + bend + up * .116,
                   ray * .78 + bend, ray + foot], [.14, .16, .112, .074, .019], 7)
        wood.stem([ray * .49 + bend + up * .10, ray * .78 - bend, ray - bend * 2 + foot],
                  [.066, .048, .011], 5)
    trunk = [foot]
    for i in range(1, 15):
        trunk.append(trunk[-1] + up * (height / 14) + lean / 14 + radial(rand(0, tau), .048 if conifer else .22))
    wood.stem(trunk, [.46, .29] + [.28 * (1 - j / 14) for j in range(1, 14)], 11)
    for i in range(46 if conifer else 21):
        h = 3 + int(i / (46 if conifer else 21) * 12)
        start = trunk[h]
        angle = i * 2.4 + rand(-.48, .48)
        length = rand(2.6, 4.3) * (1.12 - (h / 15) ** (1.3 if conifer else 3))
        rise = rand(-.52, .28) if conifer else rand(.47, 2.35)
        axis = radial(angle, length, rise)
        crook = radial(angle + pi / 2, rand(-.55, .55), -.31)
        limb = [start, start + axis * .36 + crook, start + axis * .68 + crook * .85, start + axis]
        radius = (.047 if conifer else .11) * (1.21 - h * .042)
        wood.stem(limb, [radius, radius * .78, radius * .55, .012], 5)
        for j in range(3 if conifer else 6):
            root = limb[1 + j % 3]
            direction = angle + (-1 if j % 2 else 1) * rand(.33, 1.56)
            twig = radial(direction, rand(.42, .95), rand(.23, 1.17) if not conifer else rand(-.32, .12))
            tip = root + twig
            wood.stem([root, tip], [radius * .35, .008], 4)
            if h < 5 and rng.random() < .46:
                continue
            color = Vector((rand(.72, 1), rand(.78, 1), rand(.61, .92))) * rand(.6, 1)
            for k in range(3 if conifer else 5):
                drape = rand(-2.45, -.85) if willow and k < 3 else rand(.14, 1.44)
                ray = radial(direction + rand(-1.7, 1.7), rand(.66, 1.68), drape)
                if conifer:
                    ray = radial(direction + rand(-.8, .8), rand(.73, 1.45), rand(-.51, .49))
                    ray *= min(1, (16 - h) * .23)
                spray(crown, tip - twig * rng.random() * .76, ray, 3 if conifer else (2 if willow else k % 2), color)
    if conifer:
        for i in range(18):
            spray(crown, trunk[-1] - up * (i * .083), radial(i * 2.4, .09 + i * .055, .68), 3, white)
    return [wood.object(name + "_wood", bark), crown.object(name + "_crown", leaves)]


def snag():
    wood = Mesh()
    spine = [Vector((0, 0, -.54)), Vector((.04, 0, .67)), Vector((-.14, -.05, 1.68)),
             Vector((-.23, .18, 2.64)), Vector((-.11, .26, 3.8)), Vector((.1, .47, 5.3))]
    wood.stem(spine, [.38, .29, .235, .18, .12, .072], 13)
    for i in range(12):
        a = 2.4 * i + rand(-.32, .32)
        p = spine[1 + i % 5].lerp(spine[i % 5], rand(0, .7))
        reach = rand(.4, 1.93)
        elbow = p + radial(a, .42 * reach, rand(-.34, .36))
        bend = elbow + radial(a + rand(-1, 1), .31 * reach, rand(.03, .66))
        end = bend + radial(a, .24 * reach, rand(-.08, .87))
        radius = reach * .066
        wood.stem([p, elbow, bend, end], [radius, radius * .72, radius * .47, .014], 7)
        for j in range(4):
            fork = elbow.lerp(bend, j / 3)
            d = a + rand(-1.75, 1.75)
            tip = fork + radial(d, rand(.16, .56), rand(-.29, .46))
            wood.stem([fork, tip, tip + radial(d - .8, .19, rand(-.25, .45))], [.028, .014, .004], 4)
            wood.stem([tip, tip + radial(d + 1, .23, rand(-.02, .38))], [.011, .002], 3)
    for i in range(9):
        p = spine[-1] + radial(i * 2.4, .045, -.08)
        wood.stem([p, p + up * rand(.1, .4)], [.034, .003], 4)
    return wood.object("snag", bark)


def grove(trees):
    # Orthographic Cycles bakes replace hundreds of fully modelled trees beyond the casting bank.
    clones = []
    for i in range(8):
        fir = i % 4 in (0, 2)
        for j in range(3 if fir else 2):
            size = (1 if not j else rand(.45, .78)) * (.95 if fir else .8)
            x = 8 + (j - 1.5) * rand(5, 7) if j else 8
            turn = rand(0, tau)
            for obj in trees[2 if fir else i // 4]:
                clone = obj.copy()
                scene.collection.objects.link(clone)
                clone.location = (16 * (i % 4) + x, -j * 2, 16 * (i // 4) + .4)
                clone.scale *= size
                clone.rotation_euler.z = turn
                clone.rotation_euler.y = .05 * (i % 4 - 2)
                clones.append(clone)
    bake("grove.png", 1024, 512, 64)
    for obj in clones:
        bpy.data.objects.remove(obj, do_unlink=True)


def save_map(name, values):
    n = values.shape[0]
    img = bpy.data.images.new(name, width=n, height=n, alpha=True, is_data=True)
    img.alpha_mode = "CHANNEL_PACKED"
    img.pixels.foreach_set(values.clip(0, 1).astype(np.float32).ravel())
    img.filepath_raw = str(ART / name)
    img.file_format = "PNG"
    img.save()


def waves():
    # Tileable random sea spectrum: signed slopes in RG, refractive focusing and crest height in BA.
    n = 512
    x, y = np.meshgrid(np.fft.fftfreq(n) * n, np.fft.fftfreq(n) * n)
    k = np.hypot(x, y * .54)
    random = np.random.default_rng(31)
    spectrum = np.fft.fft2(random.standard_normal((n, n)))
    height = np.fft.ifft2(spectrum * np.exp(-((k - 14) / 32) ** 2) / (k ** 2 + 86)).real
    height /= height.std()
    dy, dx = np.gradient(height)
    yy, xy = np.gradient(dy)
    xx = np.gradient(dx)[1]
    focus = (1 + 24 * xx) * (1 + 24 * yy) - (24 * xy) ** 2
    values = np.stack((.5 + .17 * dx / dx.std(), .5 + .17 * dy / dy.std(),
                       np.exp(-abs(focus) * 3), .5 + .17 * height), axis=-1)
    save_map("wavelets.png", values)

    # Periodic broad cloud banks, fine foam and spray. No edge discontinuity on the horizon.
    channels = []
    for cutoff, slope in [(5, 1.73), (19, 1.32), (78, 1.13)]:
        spectrum = np.fft.fft2(random.standard_normal((n, n)))
        noise = np.fft.ifft2(spectrum / (x*x + y*y + cutoff**2) ** (slope / 2)).real
        channels.append(.5 + .17 * noise / noise.std())
    save_map("surface.png", np.stack([*channels, np.ones_like(k)], axis=-1))


scene.render.engine = "CYCLES"
scene.cycles.samples = 6
scene.cycles.max_bounces = 1
scene.cycles.transparent_max_bounces = 24
scene.render.film_transparent = True
scene.render.resolution_percentage = 100
scene.view_settings.view_transform = "Standard"
scene.world.node_tree.nodes["Background"].inputs[0].default_value = (.85, .93, 1, 1)
bpy.ops.object.light_add(type="SUN", rotation=(.56, -.72, -.12))
bpy.context.object.data.energy = 2.9
bpy.context.object.data.angle = .19
bpy.ops.object.camera_add(rotation=(pi / 2, 0, 0))
camera = scene.camera = bpy.context.object
camera.data.type = "ORTHO"
waves()
boughs()
rng.seed(661)
bark = material("Bark", "bark_willow.webp")
leaves = material("Leaf", "boughs.png")
trees = [tree("sycamore"), tree("sallow", willow=True), tree("cedar", conifer=True)]
snag()
bpy.ops.object.select_all(action="DESELECT")
for obj in scene.objects:
    if obj.type == "MESH":
        obj.select_set(True)
        obj.hide_render = True
bpy.ops.export_scene.gltf(filepath=str(ART / "floodplain.glb"), export_materials="NONE",
                          export_vertex_color="ACTIVE", export_active_vertex_color_when_no_material=True,
                          export_animations=False, use_selection=True)
for pair in trees:
    for obj in pair:
        obj.hide_render = False
        obj.location.x = -40
grove(trees)
