"""Run from the project root: blender -b -t 1 --factory-startup -P art/blender/angler.py

Start from the original four posed scans, not the last generated skin. To
rebuild without Git, pass -- /directory/containing/the/original/GLBs.
"""

import math
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import bmesh
import bpy
from mathutils import Quaternion, Vector

ART = Path(__file__).resolve().parents[1]
Z = Vector((0, 0, 1))


def smooth(low, high, x):
    t = max(0, min(1, (x - low) / (high - low)))
    return t * t * (3 - 2 * t)


def sculpt(name, skin, axis, wrist):
    mesh = skin.data
    bpy.context.view_layer.objects.active = skin
    bpy.ops.mesh.customdata_custom_splitnormals_clear()
    ao_data = [c.color[0] for c in mesh.color_attributes[0].data]
    mesh.color_attributes.remove(mesh.color_attributes[0])
    colors = mesh.color_attributes.new(name='Color', type='FLOAT_COLOR', domain='CORNER')
    for c, value in zip(colors.data, ao_data):
        c.color = (value, 0, 1, 1)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    old_axis = (skin.parent.data.bones['Elbow'].head_local - wrist).normalized()
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if (v.co - wrist).dot(old_axis) > .246], context='VERTS')
    layer = bm.verts.layers.deform.active
    pigment = bm.loops.layers.float_color.active
    turn = old_axis.rotation_difference(axis)
    groups = {group.name: group.index for group in skin.vertex_groups}
    for v in bm.verts:
        weights = v[layer]
        offset = v.co - wrist
        along = offset.dot(old_axis)
        radial = offset - along * old_axis
        arm = sum(weights.get(groups[g], 0) for g in ('Forearm', 'Twist', 'Elbow'))
        thumb = sum(weights.get(groups['Thumb' + str(i)], 0) for i in range(1, 4))
        finger = max(0, 1 - arm - thumb - weights.get(groups['Palm'], 0))
        # Restore the pads, metacarpal arch and thenar eminence lost in posing.
        v.co += v.normal * (.0008 * finger + .0018 * thumb + .0014 * weights.get(groups['Palm'], 0))
        if name == 'grasp':
            # Bring the thumb pad onto the spool; wrap the last phalanges
            # around the cork instead of letting them sink into it.
            v.co += Vector((-.004, .0025, -.001)) * weights.get(groups['Thumb3'], 0)
            radius = Vector((v.co.x, 0, v.co.z))
            if radius.length > .001 and v.co.y < -.016:
                v.co += radius.normalized() * max(0, .0161 - radius.length) * finger
        if name == 'wind':
            r = Vector((0, v.co.y, v.co.z))
            if .0001 < r.length < .011 and -.013 < v.co.x < .019:
                v.co += r.normalized() * (.011 - r.length) * (thumb + finger)
        # Repose each arm around the carpus. Widen the wrist, build up the
        # brachioradialis on the radial side and ease into the elbow taper.
        if along > -.062:
            t = smooth(-.062, .057, along)
            bulk = .175 + .054 * math.exp(-((along - .062) / .077) ** 2)
            ridge = radial.normalized().dot(old_axis.cross(Z).normalized())
            bulk += .065 * ridge * math.exp(-((along - .12) / .073) ** 2)
            v.co = wrist + Quaternion().slerp(turn, t) @ (v.co - wrist + radial * t * bulk)
        if along > -.045 and thumb + finger < .01:
            palm = 1 - smooth(-.045, .008, along)
            flex = smooth(.008, .071, along)
            twist = smooth(.055, .205, along)
            weights.clear()
            for group, weight in (('Palm', palm), ('Carpus', 1 - palm - flex),
                                  ('Forearm', flex * (1 - twist)), ('Twist', flex * twist)):
                if weight > .0001:
                    weights[groups[group]] = weight
        flush = .16 * finger + .28 * thumb
        for group in ('Thumb', 'Index', 'Middle', 'Ring', 'Pinky'):
            for joint in ('2', '3'):
                delta = v.co - skin.parent.data.bones[group + joint].head_local
                flush += .47 * math.exp(-delta.length_squared / .00018)
        for loop in v.link_loops:
            ao = loop[pigment][0]
            cuff = smooth(.164, .192, along)
            loop[pigment] = (max(.45, ao) * (1 - .29 * cuff), min(1, flush), .6 + .4 * arm, 1)
    # Relax the ridges from the original linear skinning, not UV seams.
    for _ in range(3):
        bmesh.ops.smooth_vert(bm, verts=bm.verts[:], factor=.39, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    for f in bm.faces:
        f.smooth = True
    for edge in bm.edges:
        edge.smooth = True
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()


def sleeve(skin, axis, wrist):
    """Rolled twill cuff, topstitching and a full sleeve to the shoulder."""
    bm = bmesh.new()
    bm.from_mesh(skin.data)
    deform = bm.verts.layers.deform.active
    pigment = bm.loops.layers.float_color.active
    uv = bm.loops.layers.uv.active
    across = axis.cross(Z).normalized()
    up = across.cross(axis)
    rings = [
        (.169, .040, .38), (.159, .045, .48), (.155, .052, .64), (.156, .055, .92),
        (.159, .057, 1.04), (.162, .058, .98), (.163, .058, 1.24), (.164, .058, .91),
        (.171, .059, 1), (.182, .058, .85), (.184, .059, 1.11), (.185, .059, .92),
        (.190, .058, .86), (.193, .056, .56), (.194, .056, .54), (.191, .061, .78),
        (.194, .063, .96), (.199, .064, 1), (.207, .064, .9), (.222, .062, .75),
        (.226, .058, .54), (.227, .059, .48), (.224, .065, .76), (.229, .066, 1),
    ]
    rings = [(z + .031, r + .002, tone) for z, r, tone in rings]
    for i in range(60):
        z = .265 + .0065 * i
        fold = math.sin(z * 163) * math.exp(-((z - .31) / .084) ** 2)
        rings.append((z, .061 + .013 * smooth(.38, .6, z) + .003 * fold, .86 + .09 * fold))
    last = []
    sides = 56
    for z, radius, shade in rings:
        ring = []
        for i in range(sides):
            a = math.tau * i / sides
            d = z + .007 * math.sin(2 * a + z * 13) + .003 * math.sin(5 * a + z * 39)
            wrinkle = math.sin(7 * a + d * 23) + .57 * math.cos(13 * a - d * 39)
            r = radius + .0016 * wrinkle + .002 * math.cos(2 * a)
            v = bm.verts.new(wrist + d * axis + (across * math.cos(a) + up * math.sin(a)) * r)
            # The middle influence rotates half as far as the upper arm,
            # preserving the volume on the outside of a bent elbow.
            lower = 1 - smooth(.242, .31, d)
            upper = smooth(.31, .378, d)
            for name, weight in (('Twist', lower), ('Fold', 1 - lower - upper), ('Elbow', upper)):
                if weight > .0001:
                    v[deform][skin.vertex_groups[name].index] = weight
            ring.append(v)
        if last:
            for i in range(sides):
                j = (i + 1) % sides
                f = bm.faces.new((last[i], ring[i], ring[j], last[j]))
                f.smooth = True
                for k, loop in enumerate(f.loops):
                    tone = shade if k in (1, 2) else prev_shade
                    loop[pigment] = (tone * (.76 if i in (0, 1) else .93), 0, 0, 1)
                    loop[uv].uv = ((i + int(k > 1)) / sides, z if k in (1, 2) else prev_z)
        prev_z = z
        prev_shade = shade
        last = ring
    bm.to_mesh(skin.data)
    bm.free()
    skin.data.update()


def build(name, original):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(original), bone_heuristic='BLENDER', merge_vertices=True)
    skin = bpy.data.objects['skin']
    rig = skin.parent
    bones = rig.data.bones
    wrist = bones['Palm'].head_local.copy()
    axis = Vector({
        'grasp': (.31, -.92, -.23), 'wind': (-.60, -.67, -.44),
        'pinch': (.43, -.75, -.51), 'support': (-.39, -.66, -.64),
    }[name]).normalized()
    skin.vertex_groups.new(name='Carpus')
    sculpt(name, skin, axis, wrist)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode='EDIT')
    edit = rig.data.edit_bones
    carpus = edit.new('Carpus')
    carpus.parent = edit['Palm']
    carpus.head = wrist
    carpus.tail = wrist + Z * .05
    carpus.roll = edit['Forearm'].roll
    for joint, distance in (('Twist', .118), ('Elbow', .31), ('Fold', .31), ('Shoulder', .64)):
        if joint not in edit:
            bone = edit.new(joint)
            bone.parent = edit['Twist' if joint == 'Fold' else 'Elbow']
            skin.vertex_groups.new(name=joint)
        bone = edit[joint]
        bone.head = wrist + axis * distance
        bone.tail = bone.head + Z * .05
        bone.roll = edit['Forearm'].roll
    bpy.ops.object.mode_set(mode='OBJECT')
    sleeve(skin, axis, wrist)
    bpy.ops.object.select_all(action='DESELECT')
    rig.select_set(True)
    skin.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(ART / f'{name}.glb'), use_selection=True,
                              export_animations=False, export_materials='NONE',
                              export_vertex_color='ACTIVE', export_armature_object_remove=True)


with TemporaryDirectory() as tmp:
    for pose in ('grasp', 'wind', 'pinch', 'support'):
        if '--' in sys.argv:
            source = Path(sys.argv[sys.argv.index('--') + 1]) / f'{pose}.glb'
        else:
            source = Path(tmp) / f'{pose}.glb'
            source.write_bytes(subprocess.check_output(['git', 'show', f'aa41091:art/{pose}.glb'], cwd=ART))
        build(pose, source)
