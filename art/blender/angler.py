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
from mathutils.bvhtree import BVHTree

ART = Path(__file__).resolve().parents[1]
Z = Vector((0, 0, 1))
X = Vector((1, 0, 0))
Y = Vector((0, -1, 0))
GRIP_SHIFT = Vector((.001, .012, .007))
DIGITS = ('Thumb', 'Index', 'Middle', 'Ring', 'Pinky')

# Flexion at each knuckle in degrees, relative to the previous phalanx.
# X bends around the crank spindle, -Y around the rod, Z across the palm.
FLEX = {
    'wind': {
        'Thumb': ((-1, 0, 0), (0, 0, -2), (-2, 3, 1)),
        'Index': ((-2, 10, 1), (5, 0, -3), (21, 4, 0)),
        'Middle': ((1, -12, 0), (-22, 3, -2), (-9, 0, 0)),
        'Ring': ((-9, -5, 0), (-25, 0, -3), (-12, 0, 4)),
        'Pinky': ((-18, -9, 0), (-15, 0, 0), (-6, 0, 5)),
    },
    'grasp': {
        'Middle': ((0, -2, 0), (0, -2, 0), (0, -4, 1)),
        'Ring': ((0, -2, 0), (0, -1, 0), (0, -4, 0)),
        'Pinky': ((0, -3, 1), (0, -1, 0), (0, -2, 0)),
    },
    'pinch': {
        'Thumb': ((0, 1, -3), (0, 4, -3), (0, -10, 16)),
        'Index': ((0, 5, 9), (0, 9, -2), (0, 18, -2)),
        'Middle': ((0, -5, -6), (0, -14, -2), (0, -16, 3)),
        'Ring': ((0, -4, -5), (0, -9, -1), (0, -14, 2)),
        'Pinky': ((0, -2, -3), (0, -4, 1), (0, -11, 5)),
    },
    'support': {
        'Thumb': ((6, -12, 2), (2, -6, 0), (-17, -10, 0)),
        'Index': ((-5, 0, -2), (13, 0, 2), (16, 0, 3)),
        'Middle': ((-4, 0, 1), (12, 0, 3), (11, 0, 1)),
        'Ring': ((0, 0, 5), (8, 0, 3), (8, 0, 7)),
        'Pinky': ((8, 13, 1), (12, 6, 3), (7, 2, 4)),
    },
}


def smooth(low, high, x):
    t = max(0, min(1, (x - low) / (high - low)))
    return t * t * (3 - 2 * t)


def articulate(name, skin):
    rig = skin.parent
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode='EDIT')
    bones = rig.data.edit_bones
    transforms = {}
    for digit, angles in FLEX[name].items():
        rotation = Quaternion()
        delta = Vector()
        for j, angle in enumerate(angles, 1):
            bone = bones[digit + str(j)]
            origin = bone.head.copy()
            joint = rotation @ origin + delta
            for axis, value in zip((X, Y, Z), angle):
                rotation = Quaternion(axis, math.radians(value)) @ rotation
            delta = joint - rotation @ origin
            transforms[skin.vertex_groups[bone.name].index] = (rotation, delta)
            bone.translate(joint - origin)
    # Seat the lip between opposing pads. Roll the winding hand about the
    # paddle itself, leaving its axle and the first-person arm solver intact.
    offset = Vector((-.014, 0, .002)) if name == 'pinch' else Vector()
    roll = Quaternion(X, math.radians(-12 if name == 'wind' else 0))
    for bone in bones:
        bone.translate(roll @ bone.head + offset - bone.head)
    bpy.ops.object.mode_set(mode='OBJECT')
    for v in skin.data.vertices:
        p = v.co.copy()
        for weight in v.groups:
            if weight.group in transforms:
                q, d = transforms[weight.group]
                v.co += (q @ p + d - p) * weight.weight
        v.co = roll @ v.co + offset
    skin.data.update()


def knuckles(bones, v, weights, groups):
    """Dorsal tendons, metacarpal heads and the two folds at a flexed PIP."""
    relief = 0
    fold = 0
    for name in DIGITS[1:]:
        mcp, pip, dip = (bones[name + joint].head_local for joint in '123')
        forward = (pip - mcp).normalized()
        arch = (forward - (dip - pip).normalized()).normalized()
        outward = max(0, v.normal.dot(arch))
        to_joint = v.co - pip
        across = to_joint.dot(arch.cross(X).normalized())
        joint = math.exp(-(to_joint.length_squared / .00014))
        head = math.exp(-((v.co - mcp).length_squared / .00028))
        relief += .0024 * head + .0012 * joint
        if weights.get(groups[name + '1'], 0) + weights.get(groups[name + '2'], 0) > .3:
            crease = math.exp(-((across - .0015) / .00115) ** 2) + .6 * math.exp(-((across + .002) / .001) ** 2)
            fold += crease * outward * joint
        base = v.co - mcp
        toward_wrist = (bones['Palm'].head_local - mcp).normalized()
        d = base.dot(toward_wrist)
        if 0 < d < .075:
            ridge = math.exp(-((base.dot(toward_wrist.cross(Z).normalized())) / .004) ** 2)
            relief += .00125 * ridge * math.sin(math.pi * d / .075) * max(0, v.normal.z)
    v.co += v.normal * (relief - .001 * fold)
    return fold


def contact_shadows(bm, pigment, wrist, axis):
    # Local occlusion in the finger webs and palm creases is too small for
    # the river's directional shadow map. Bake it on the final posed skin.
    bm.normal_update()
    tree = BVHTree.FromBMesh(bm)
    rays = []
    for i in range(40):
        z = math.sqrt((i + .5) / 40)
        r = math.sqrt(1 - z * z)
        rays.append(Vector((r * math.cos(2.4 * i), r * math.sin(2.4 * i), z)))
    for v in bm.verts:
        if (v.co - wrist).dot(axis) > .025:
            continue
        direction = Z.rotation_difference(v.normal)
        origin = v.co + .0002 * v.normal
        shade = 0
        for ray in rays:
            depth = tree.ray_cast(origin, direction @ ray, .028)[3]
            if depth is not None:
                shade += 1 - smooth(.004, .028, depth)
        for loop in v.link_loops:
            loop[pigment][0] *= 1 - .48 * shade / len(rays)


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
    radial_side = (skin.parent.data.bones['Index1'].head_local - skin.parent.data.bones['Pinky1'].head_local)
    radial_side = (radial_side - old_axis * radial_side.dot(old_axis)).normalized()
    groups = {group.name: group.index for group in skin.vertex_groups}
    for v in bm.verts:
        weights = v[layer]
        offset = v.co - wrist
        along = offset.dot(old_axis)
        radial = offset - along * old_axis
        arm = sum(weights.get(groups[g], 0) for g in ('Forearm', 'Twist', 'Elbow'))
        thumb = sum(weights.get(groups['Thumb' + str(i)], 0) for i in range(1, 4))
        finger = max(0, 1 - arm - thumb - weights.get(groups['Palm'], 0))
        tips = sum(weights.get(groups[digit + '3'], 0) for digit in DIGITS)
        palm_pad = weights.get(groups['Palm'], 0)
        # Restore the pads, metacarpal arch and thenar eminence lost in posing.
        v.co += v.normal * (.00035 * finger + .0015 * thumb + .0014 * weights.get(groups['Palm'], 0) - .00081 * tips)
        contact = 0
        fold = 0
        if name == 'grasp':
            # Fill the thenar pad under the thumb instead of making a narrow
            # continuous curve from the knuckle to the inside of the wrist.
            pad = (v.co - skin.parent.data.bones['Thumb1'].head_local).length
            v.co += v.normal * (.0061 * math.exp(-(pad / .031) ** 2))
            # Slight opposition at the base of the thumb while the pad remains
            # planted on the spool. Round the web into the heel of the palm.
            v.co += Vector((.005, -.001, -.004)) * weights.get(groups['Thumb1'], 0)
            knuckle = (v.co - skin.parent.data.bones['Thumb2'].head_local).length
            v.co += v.normal * (.00165 * math.exp(-(knuckle / .012) ** 2))
            # Bring the thumb pad onto the spool; wrap the last phalanges
            # around the cork instead of letting them sink into it.
            v.co += Vector((-.004, .0025, -.001)) * weights.get(groups['Thumb3'], 0)
            radius = Vector((v.co.x, 0, v.co.z))
            if radius.length > .001 and v.co.y < -.016:
                contact = (1 - smooth(.016, .023, radius.length)) * finger
                v.co += radius.normalized() * max(0, .0164 - radius.length) * finger
            spool = Vector((0, v.co.y + .008, v.co.z - .032))
            contact += thumb * (1 - smooth(.017, .024, spool.length))
        if name in ('wind', 'pinch', 'support') and along < -.008:
            fold = knuckles(skin.parent.data.bones, v, weights, groups)
        if name == 'wind':
            r = Vector((0, v.co.y, v.co.z))
            if r.length > .0001:
                grip = 1 - smooth(.014, .021, abs(v.co.x))
                contact = grip * (1 - smooth(.011, .02, r.length))
                v.co += r.normalized() * max(0, .0112 - r.length) * grip
        if name == 'pinch':
            contact = 1 - smooth(.012, .031, v.co.length)
        if name == 'support':
            contact = (1 - smooth(.035, .072, abs(v.co.x))) * smooth(-.032, .002, v.co.z) * (1 - thumb * .68)
            # Re-form the flattened finger pads and bring the thumb across
            # the flank rather than keeping it fully extended in the hold.
            v.co += Vector((.006, .001, .005)) * weights.get(groups['Thumb2'], 0)
            v.co += Vector((.009, .002, .004)) * weights.get(groups['Thumb3'], 0)
            v.co += v.normal * (.0016 * palm_pad + .00046 * tips)
        # Repose each arm around the carpus. Widen the wrist, build up the
        # brachioradialis on the radial side and ease into the elbow taper.
        if along > -.056:
            influence = 1 - smooth(0, .6, thumb + finger)
            t = smooth(-.046, .046, along) * influence
            bulk = .164 + .055 * math.exp(-((along - .097) / .076) ** 2)
            ridge = radial.normalized().dot(old_axis.cross(Z).normalized())
            bulk += .037 * ridge * math.exp(-((along - .12) / .073) ** 2)
            # The wrist stays elliptical between the two bony prominences.
            side = radial.normalized().dot(radial_side)
            styloid = math.exp(-((along - .009 + .005 * side) / .014) ** 2) * side**6
            profile = radial * (t * bulk) + radial.normalized() * .0022 * styloid * influence
            v.co = wrist + Quaternion().slerp(turn, t) @ (v.co - wrist + profile)
            # A soft tissue envelope across the radius and ulna, not the
            # compressed tendon furrows of the flexed source pose.
            section = (v.co - wrist).dot(axis)
            across = v.co - wrist - section * axis
            fill = smooth(-.024, .014, section) * (1 - smooth(.068, .178, section))
            radius = .027 + .008 * (1 - side*side) + .006 * smooth(.013, .126, section)
            if across.length > .001:
                v.co += across.normalized() * (radius - across.length) * fill * .54 * influence
            if name == 'grasp':
                v.co += GRIP_SHIFT * smooth(-.064, .03, along) * influence
                base = math.exp(-((section + .012) / .026)**2)
                v.co += radial_side * (.0066 * base * max(0, side)**2 * influence)
        if along > -.032 and thumb + finger < .01:
            palm = 1 - smooth(-.025, 0, along)
            flex = smooth(0, .026, along)
            twist = smooth(.055, .205, along)
            weights.clear()
            for group, weight in (('Palm', palm), ('Carpus', 1 - palm - flex),
                                  ('Forearm', flex * (1 - twist)), ('Twist', flex * twist)):
                if weight > .0001:
                    weights[groups[group]] = weight
        flush = .14 * finger + .17 * thumb + .25 * contact
        for group in DIGITS:
            for joint in ('1', '2', '3'):
                delta = v.co - skin.parent.data.bones[group + joint].head_local
                flush += .68 * math.exp(-delta.length_squared / .00019)
        for loop in v.link_loops:
            ao = loop[pigment][0]
            cuff = smooth(.164, .192, along)
            tan = .63 + .08 * arm
            if name == 'wind':
                tan = 1 - .11 * arm
            loop[pigment] = (max(.69, ao) * (1 - .29 * cuff - .23 * contact - .21 * fold), min(1, flush), tan,
                             1 - .5 * tips - .26 * palm_pad)
    # Relax the ridges from the original linear skinning, not UV seams.
    for _ in range(3):
        bmesh.ops.smooth_vert(bm, verts=bm.verts[:], factor=.39, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    # Relax only the inside of the grip, preserving the spool and fingertip contacts.
    if name == 'grasp':
        heel = [v for v in bm.verts if -.042 < (v.co-wrist).dot(axis) < .072
                and v.co.x > .034 and (v.co-wrist).length < .086]
        for _ in range(17):
            bmesh.ops.smooth_vert(bm, verts=heel, factor=.46, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    if name in ('support', 'pinch'):
        palm = [v for v in bm.verts if v[layer].get(groups['Palm'], 0) > .33]
        for _ in range(7):
            bmesh.ops.smooth_vert(bm, verts=palm, factor=.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    for f in bm.faces:
        f.smooth = True
    for edge in bm.edges:
        edge.smooth = True
    contact_shadows(bm, pigment, wrist, axis)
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
    articulate(name, skin)
    bones = rig.data.bones
    wrist = bones['Palm'].head_local.copy()
    # Start the IK chain neutral, in line with the third metacarpal.
    axis = (wrist - bones['Middle1'].head_local).normalized()
    if name == 'grasp':
        axis = axis.lerp(Vector((.17, -.85, -.49)), .45).normalized()
    skin.vertex_groups.new(name='Carpus')
    sculpt(name, skin, axis, wrist)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode='EDIT')
    edit = rig.data.edit_bones
    if name == 'grasp':
        wrist += GRIP_SHIFT
        for joint in ('Palm', 'Forearm'):
            edit[joint].translate(GRIP_SHIFT)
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
    # Map the forearm lengthwise so the pigment and hairs follow the skin.
    mesh = skin.data
    detail = mesh.uv_layers.new(name="Forearm", do_init=False)
    mesh.uv_layers.active_index = 0
    side = axis.orthogonal().normalized()
    up = side.cross(axis)
    coords = []
    for v in mesh.vertices:
        p = v.co - wrist
        coords.append((math.atan2(p.dot(up), p.dot(side)) / math.tau, 1 - p.dot(axis)))
    for face in mesh.polygons:
        values = [coords[i] for i in face.vertices]
        seam = max(values)[0] - min(values)[0] > .5
        for i, (u, v) in zip(face.loop_indices, values):
            detail.data[i].uv = (u + int(seam and u < 0), v)
    bpy.ops.object.select_all(action='DESELECT')
    rig.select_set(True)
    skin.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(ART / f'{name}.glb'), use_selection=True,
                              export_animations=False, export_materials='NONE', export_texcoords=True,
                              export_vertex_color='ACTIVE', export_armature_object_remove=True)


with TemporaryDirectory() as tmp:
    for pose in ('grasp', 'wind', 'pinch', 'support'):
        if '--' in sys.argv:
            source = Path(sys.argv[sys.argv.index('--') + 1]) / f'{pose}.glb'
        else:
            source = Path(tmp) / f'{pose}.glb'
            source.write_bytes(subprocess.check_output(['git', 'show', f'aa41091:art/{pose}.glb'], cwd=ART))
        build(pose, source)
