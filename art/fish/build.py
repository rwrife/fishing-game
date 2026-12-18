"""Run from the project root: blender -b -t 4 --factory-startup -P art/fish/build.py
Optional: append -- trout perch to rebuild only those species.
Coordinates below are in fish lengths, Godot axes. Export converts Blender Z-up.
"""
from math import asin, cos, exp, hypot, pi, sin, sqrt
from pathlib import Path
import sys

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.dont_write_bytecode = True
import paint


# Loft stations: distance from tail, then dorsal, ventral and transverse radii
# in thousandths of a length. The last stations round over the muzzle.
X = [160, 211, 295, 420, 552, 670, 760, 845, 906, 952, 982, 994, 996]
PROFILES = {
    'largemouth': [
        [37, 41, 63, 97, 124, 126, 115, 95, 67, 40, 32, 24, 17],
        [40, 44, 60, 87, 112, 119, 117, 106, 96, 77, 56, 32, 8],
        [13, 20, 36, 56, 73, 83, 82, 72, 65, 56, 42, 23, 2]],
    'smallmouth': [
        [42, 45, 65, 107, 139, 142, 129, 108, 83, 54, 31, 16, 9],
        [42, 48, 66, 100, 127, 129, 122, 107, 80, 48, 27, 15, 6],
        [14, 22, 37, 60, 77, 86, 84, 72, 56, 37, 21, 10, 2]],
    'spotted': [
        [36, 40, 60, 94, 114, 122, 113, 91, 64, 41, 24, 15, 9],
        [37, 41, 58, 88, 109, 115, 106, 92, 79, 54, 32, 18, 6],
        [13, 18, 34, 55, 69, 77, 78, 66, 54, 40, 24, 11, 2]],
    'perch': [
        [34, 41, 64, 103, 137, 150, 129, 86, 53, 35, 24, 11, 3],
        [36, 42, 56, 84, 108, 112, 99, 77, 55, 31, 14, 7, 3],
        [12, 18, 31, 46, 62, 70, 69, 59, 46, 32, 19, 9, 2]],
    'bluegill': [
        [44, 60, 104, 164, 205, 210, 186, 139, 79, 29, 13, 7, 3],
        [46, 63, 95, 148, 184, 189, 163, 123, 86, 45, 22, 10, 5],
        [13, 18, 38, 61, 78, 87, 80, 63, 47, 29, 16, 8, 2]],
    'trout': [
        [32, 34, 46, 73, 96, 99, 88, 68, 55, 44, 32, 15, 4],
        [35, 39, 50, 76, 96, 96, 83, 62, 40, 22, 13, 7, 4],
        [13, 19, 32, 51, 67, 70, 64, 54, 45, 31, 18, 9, 2]],
    'crappie': [
        [46, 54, 86, 151, 190, 188, 152, 101, 54, 22, 16, 12, 10],
        [47, 55, 80, 139, 172, 178, 155, 124, 93, 64, 39, 17, 5],
        [11, 17, 33, 54, 66, 72, 67, 60, 50, 37, 25, 12, 2]],
}
# Gill edge, orbit centre and radius, orbital compression, tail span and fork.
HEADS = [
    (.674, .854, .033, .0225, .94, .118, .027),
    (.695, .875, .043, .024, .98, .129, .04),
    (.703, .869, .037, .0215, .92, .117, .032),
    (.725, .849, .032, .0285, .98, .129, .069),
    (.715, .84, .057, .03, .96, .14, .06),
    (.768, .898, .022, .018, .93, .101, .023),
    (.682, .853, .041, .034, 1, .139, .049),
]
# Hinge position, depth, premaxilla rise, jaw slope, bow, lower lip setback.
JAWS = [
    (.778, .079, .016, .92, -.008, 0),
    (.872, .048, .006, .83, .002, .003),
    (.836, .06, .007, 1.13, -.006, .001),
    (.898, .024, 0, .93, .002, .012),
    (.929, .028, 0, .78, -.003, .004),
    (.855, .03, 0, 1.12, .004, .009),
    (.805, .081, .009, .78, -.006, 0),
]
SPINE = [1, .71, .585, .465, .345, .23, .168, .084, 0]


def xyz(p):
    return Vector((p[0], -p[2], p[1]))


def lerp(a, b, f):
    return a+(b-a)*f


def clamp(f):
    return min(1, max(0, f))


def blend(a, b, f):
    if f <= 0:
        return {a: 1}
    if f >= 1:
        return {b: 1}
    return {a: 1-f, b: f}


def section(x):
    """Cubic interpolation smooths transitions between the measured stations."""
    x = min(996, max(160, x*1000))
    i = next(j for j in range(len(X)-1) if X[j+1] >= x)
    a, b = max(0, i-1), min(len(X)-1, i+2)
    h = X[i+1]-X[i]
    t = (x-X[i])/h
    out = []
    for p in profile:
        m = (p[i+1]-p[a])/(X[i+1]-X[a])
        n = (p[b]-p[i])/(X[b]-X[i])
        out.append((lerp(p[i], p[i+1], t*t*(3-2*t))+h*t*(1-t)*lerp(m, -n, t))*.001)
    return out


def surface(x, y):
    top, bottom, w = section(x)
    s = 2*(y+bottom)/(top+bottom)-1
    return w*max(0, 1-s*s)**.46, (x, .3125-.61*asin(max(-1, min(1, s)))/pi)


def brow(x, y):
    # Sculpt the orbit into the skull itself. Fade to the natural cheek plane
    # instead of terminating a separate socket mesh at a visible circular seam.
    c = (x-ex)/er
    s = (y-ey)/(er*compression)
    r = hypot(c, s)
    hood = clamp(.45+.63*s-.16*c)
    ridge = exp(-((r-1.10)/.33)**2)*(.079+.167*hood)
    return er*(ridge+.068*exp(-((r-1.31)/.65)**2)*hood)


def grid(nx, ny, sample, reverse=False, fin=False):
    start = len(points)
    for i in range(nx+1):
        for j in range(ny+1):
            pos, uv, weights = sample(i/nx, j/ny)
            points.append((xyz(pos), (uv[0], 1-uv[1]), weights))
            if i and j:
                v = start+i*(ny+1)+j
                f = (v-ny-2, v-1, v, v-ny-1)
                polygons.append((f[::-1] if reverse else f, int(fin)))


def joint(name, a, b, parent="Head"):
    bones[name] = (xyz(a), xyz(b), parent)


def spine(x):
    for i, center in enumerate(SPINE[1:-1]):
        radius = min(.061, (SPINE[i]-center)*.5, (center-SPINE[i+2])*.5)
        if x >= center-radius:
            return blend(chain[i], chain[i+1], .5+.5*(center-x)/radius)
    return {chain[-1]: 1}


def swatch(i, u=.5, v=.5):
    return (6+194*u)/1536, (226+64*i+52*v)/1024


def seam(x):
    p = clamp((x-hinge)/(.996-hinge))
    return rise*p**5-depth*(1-p)**slope+bow*sin(pi*p), p


def gape(p):
    return (.012+rise)*p**1.38


def muzzle(x, y, p):
    # Arch the premaxilla over the bass gape, returning to the fixed line tie.
    return x-rise*p**7*(1-p**14), y-rise*p**16


def trunk(side):
    rings = sorted(set([160+i*12 for i in range(54)] + [796, round(hinge*1000), 996] +
                       [800+i*5 for i in range(39)] + [993, 995]))

    def half(u, v):
        x = .001*rings[round(u*(len(rings)-1))]
        top, bottom, width = section(x)
        y0, p = seam(x)
        middle = (top-bottom)*.5
        height = (top+bottom)*.5
        split = asin((y0-middle)/height) if x >= hinge else 0
        if hinge-.08 < x < hinge:
            split = asin((seam(hinge)[0]-middle)/height)*clamp((x-hinge+.08)/.08)
        theta = lerp(-pi/2, split, v) if lower else lerp(split, pi/2, v)
        y = middle+height*sin(theta)
        z = width*max(0, cos(theta))**.92 * min(1, (.996-x)*1000)
        if x > .74:
            z += brow(x, y)*cos(theta)
        # Scalloped, tapering peduncle overlaps the base of the caudal rays.
        peduncle = clamp((.22-x)/.06)**2
        x -= peduncle*(.015*cos(theta)**2+.004*cos(6*theta))
        z *= 1-.8*peduncle
        y *= 1-.25*peduncle
        uv = (max(.148, x), .3125-.61*theta/pi)
        weights = spine(x)
        if lower and p > 0:
            weights = blend('Head', 'Jaw', p*4)
            y -= gape(p)
            x -= setback*p**9
        elif not lower:
            x, y = muzzle(x, y, p)
        return (x, y, side*z), uv, weights

    for lower in (False, True):
        grid(len(rings)-1, 9 if lower else 17, half, side < 0)

    def throat(u, v):
        x = lerp(hinge, .996, u)
        y, p = seam(x)
        z = surface(x, y)[0]*min(1, (.996-x)*1000)
        a, b = muzzle(x, y, p)
        pos = (lerp(a, x-setback*p**9, v)-.037*sin(v*pi)*p, lerp(b, y-gape(p), v), side*z*(1-.37*sin(v*pi)))
        return pos, swatch(0, u, v), blend('Head', 'Jaw', v*clamp(p*4))

    grid(30, 6, throat, side > 0)

    def lip(u, v):
        x = lerp(hinge, .996, u)
        y, p = seam(x)
        z = surface(x, y)[0]
        r = .0024*(.08+.86*p+.22*sin(pi*p)**2) * (1-.35*setback/.012*(1-p**12))
        angle = 2*pi*v
        mx = x + r*sin(angle)*p**16
        my = y + (r+.15*rise*p)*cos(angle) - (gape(p)+.0004 if lower else 0)
        if lower:
            mx -= setback*p**9
        else:
            mx, my = muzzle(mx, my, p)
        mz = (z + (r*sin(angle)+.0003)*(1-p**16)-.004*(1-p)**7) * min(1, (.996-x)*1000)
        weights = blend('Head', 'Jaw', p*4) if lower else {'Head': 1}
        return (mx, my, side*mz), swatch(2 if lower else 5, u, v), weights

    for lower in (True, False):
        grid(31, 8, lip, side < 0)

    # Overlapping maxilla, tapering back from the upper lip to the hinge.
    def maxilla(u, v):
        x = lerp(hinge-(.007+.13*depth)*sin(v*pi), .985, u)
        y, p = seam(x)
        y += (.002+(.008+.27*depth)*v*(1-u)**1.65)-.007*(1-u)**4
        z = surface(x, y)[0]+(.001+.02*depth)*sin(pi*v)**.7-.002*v**5-.002*(1-u)**4
        x, y = muzzle(x, y, p)
        return (x, y, side*z), surface(x, y)[1], {'Head': 1}
    grid(24, 6, maxilla, side < 0)


def face(side, suffix):
    center = surface(ex, ey)[0]

    def orbit(c, s):
        x = ex+er*(c+.065*s)
        y = ey+er*(s*compression-.053*c)
        # Set the globe in its own plane, not a decal following the skull.
        plane = center+er*(.12-.19*c-.13*s)
        return x, y, lerp(plane, surface(x, y)[0], .25)

    def disc(u, v):
        # Keep the edge flush with the sloping face, bulge only the cornea.
        c, s = cos(v*2*pi), sin(v*2*pi)
        if nostril:
            x = lerp(ex, .996, .51+.089*nostril)+.0032*u*c
            y = .009+rise*.74+.0018*u*s+.0007*u*c+.004*(2-nostril)
            z = surface(x, y)[0]+.0001+.0013*sin(pi*u**3)
            return (x, y, side*z), swatch(3, .5+.5*u*c, .5+.5*u*s), {'Head': 1}
        x, y, z = orbit(u*c, u*s)
        uv = ((104+101*u*c)/1536, (104-101*u*s)/1024)
        z += er*(.47*sqrt(1-u*u)+.075*(1-u**4))
        return (x, y, side*z), uv, {'Head': 1}

    for nostril in (0, 1, 2):
        grid(4 if nostril else 9, 10 if nostril else 32, disc, side < 0)

    joint('Gill'+suffix, (gill+.098, .048, .054*side), (gill, -.02, .07*side))

    def plate(u, v):
        s = lerp(-.86, .82, v)
        arc = sin(pi*v)**.55
        x = paint.operculum(gill, s, k) + (.127*u if not slit else -.0025*u)*arc
        top, bottom, w = section(x)
        y = lerp(-bottom, top, .5+.5*s)
        z, uv = surface(x, y)
        weight = (1-u)*arc**2
        if slit:
            uv = swatch(1, v, u)
            offset = -.0012+.005*weight
        else:
            groove = x-paint.preoperculum(gill, s)
            ridge = .004*paint.spot(groove+.009, s, .013, .56)
            ridge -= .002*paint.spot(groove, s, .005, .65)
            offset = -.001+.007*weight+arc*(ridge+.003*sin(pi*u))*(1-u**3)
            offset += brow(x, y)*sqrt(1-s*s)
        return (x, y, side*(z+offset)), uv, blend('Head', 'Gill'+suffix, weight)

    for slit in (True, False):
        grid(3 if slit else 16, 32, plate, (side < 0) != slit)

    def axil(u, v):
        c, s = cos(v*2*pi), sin(v*2*pi)
        x, y = gill-.034+.025*u*c, -.027+u*(.02*s+.009*c)
        z, uv = surface(x, y)
        z += .0055*cos(.6*pi*u)+.002*sin(pi*u)*s
        return (x, y, side*z), uv, spine(x)

    grid(4, 16, axil, side < 0)


def fin_uv(panel, u, v):
    return ((panel % 3*512+5+501*u)/1536, (645+panel//3*192+181*(1-v))/1024)


def ribs(u, v, panel):
    ray = (.5+.5*cos(2*pi*u*counts[panel]))**3
    return ray*(1-.78*v)


def tail(u, v):
    q = 2*u-1
    rim = fork*(1-(q*1.125)**2)**2 + .025*clamp((abs(q)-.89)/.11)**2
    rim += (.002+.0014*sin(u*43+k))*(1-cos(2*pi*u*counts[0]))*v
    rim += .005*(1-q*q)*sin(12*u+k)*(.5+.5*cos(q*pi))
    x = lerp(.205-.039*q*q, rim, v)
    y = q*lerp(.025, span, v**.89)+.005*sin(pi*v) - q**5*.013*sin(2*pi*v)
    y += .006*q*q*sin(3*u+k)*v*v
    z = .0037*ribs(u, v, 0)+.005*sin(4*pi*u)*v+.007*v*v*sin(8*u+k)
    return (x, y, z), fin_uv(0, u, v), spine(x)


# Front and rear insertions, swept length, height and number of rays.
DORSAL = [
    ((.69, .465, .043, .064, 10), (.47, .276, .062, .088, 13)),
    ((.68, .47, .035, .073, 10), (.48, .282, .061, .095, 14)),
    ((.686, .47, .035, .072, 10), (.48, .286, .065, .08, 13)),
    ((.718, .473, .032, .116, 13), (.445, .258, .05, .073, 14)),
    ((.72, .462, .03, .086, 10), (.48, .26, .064, .117, 11)),
    ((.585, .455, .066, .091, 11), (.266, .23, .024, .043, 3)),
    ((.615, .463, .032, .092, 7), (.48, .263, .058, .12, 16)),
]


def median(panel, name, spec):
    start, end, sweep, height, rays = spec
    weights = spine((start+end)/2)
    parent = max(weights, key=weights.get)
    sign = -1 if panel == 3 else 1
    y0 = sign*section(start)[int(sign < 0)]
    joint(name, (start, y0, 0), (start-sweep, y0+sign*height, 0), parent)

    def sample(u, v):
        x = lerp(start, end, u)
        y = sign*(section(x)[int(sign < 0)]-.011)
        trough = (1-abs(cos(pi*u*rays))) * (1+.23*sin(31*u+k))
        if panel == 1 and k != 5:
            h = (.25+.91*sin(pi*u**.61)**.8)*(1-.19*u)
            h -= (.17+.09*(k == 3))*trough
        else:
            h = (.32+.83*sin(pi*u**.72)**.69)*(1-.55*u**4)
            h -= .047*trough
        h *= 1+.048*sin(24*u+k)+.021*cos(57*u)
        if k == 5 and panel == 2:
            h = sin(pi*u)**.52
        # Keep the base skinned to adjacent vertebrae, not the fin hinge.
        weights = {bone: w*(1-v) for bone, w in spine(x).items()}
        weights[name] = v
        x -= sweep*v*(.54+.66*u+.16*sin(pi*v)+.063*sin(9*u+k))
        y += sign*v*(height*h+.011)
        z = .004*ribs(u, v, panel) + .007*sin(pi*u)*v*v+.003*v*sin(12*u)
        return (x, y, z), fin_uv(panel, u, v), weights
    grid(rays*4, 6, sample, sign > 0, True)


def paired(panel, side, suffix):
    pelvic = panel == 5
    name = ('Pelvic' if pelvic else 'Pectoral')+suffix
    base = (.498 if k == 5 else gill-.072) if pelvic else gill-.018
    sy = -section(base)[1]*.84 if pelvic else -.015
    depth = surface(base, sy)[0]
    bind_length = (.124 if pelvic else .18)*(1.23 if k == 4 else 1)
    length = bind_length if pelvic else (.196, .181, .19, .172, .251, .16, .166)[k]
    joint(name, (base, sy, side*depth), (base-bind_length, sy-.05, side*(depth+.047)),
          'Spine2' if k == 5 and pelvic else 'Head')

    def sample(u, v):
        edge = sin(pi*u)**.55
        taper = .77-.48*u**2+.24*edge-.025*(1-abs(cos(pi*counts[panel]*u)))
        if k == 4 and not pelvic:
            taper += .19*(1-u)**5-.15*edge
        x = base+(.014 if pelvic else -.015)*u-length*v*taper
        if pelvic:
            y = sy-.006*u-v*(.056+.018*u+.026*edge)
            z = depth-.02+.014*sin(pi*v)+v*.04
        else:
            y = sy-.023*u-v*(-.003+.05*u+.015*edge)+.007*v*sin(4*u+k)
            z = surface(base, sy-.026*u)[0]-.006+.014*sin(pi*v)+.014*v
        z += .0025*ribs(u, v, panel)+.004*v*sin(pi*u)
        return (x, y, side*z), fin_uv(panel, u, v), blend('Spine2' if k == 5 and pelvic else 'Head', name, v)
    grid(counts[panel]*4, 6, sample, side > 0, True)


def export(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.object.armature_add(enter_editmode=True)
    rig = bpy.context.object
    rig.name = 'Fish'
    edit = rig.data.edit_bones
    edit.remove(edit[0])
    for key, (head, tip, parent) in bones.items():
        bone = edit.new(key)
        bone.head, bone.tail = head, tip
        if parent:
            bone.parent = edit[parent]
    bpy.ops.object.mode_set(mode='OBJECT')
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([p[0] for p in points], [], [f[0] for f in polygons])
    mesh.materials.append(bpy.data.materials.new('Skin'))
    mesh.materials.append(bpy.data.materials.new('Fins'))
    uv = mesh.uv_layers.new()
    for f, (_, material) in zip(mesh.polygons, polygons):
        f.use_smooth = True
        f.material_index = material
        for i in f.loop_indices:
            uv.data[i].uv = points[mesh.loops[i].vertex_index][1]
    obj = bpy.data.objects.new('Anatomy', mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = rig
    obj.modifiers.new('Skin', 'ARMATURE').object = rig
    obj['belly_depth'] = section(.42)[1]
    obj['grip_depth'] = -seam(.974)[0]+gape(seam(.974)[1])+.004
    groups = {key: obj.vertex_groups.new(name=key) for key in bones}
    for i, (_, _, weights) in enumerate(points):
        assert abs(sum(weights.values())-1) < .0001 and len(weights) <= 4
        for key, w in weights.items():
            if w > 0:
                groups[key].add([i], w, 'REPLACE')
    bpy.ops.export_scene.gltf(filepath=str(HERE / (name+'.glb')), export_format='GLB',
                              export_extras=True, export_animations=False, export_yup=True)


targets = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else list(PROFILES)
for k, (name, profile) in enumerate(PROFILES.items()):
    if name not in targets:
        continue
    gill, ex, ey, er, compression, span, fork = HEADS[k]
    hinge, depth, rise, slope, bow, setback = JAWS[k]
    points, polygons, bones = [], [], {}
    chain = ['Head', 'Spine1', 'Spine2', 'Spine3', 'Spine4', 'Peduncle', 'Tail', 'TailTip']
    for i, key in enumerate(chain):
        joint(key, (SPINE[i], 0, 0), (SPINE[i+1], 0, 0), chain[i-1] if i else None)
    joint('Jaw', (hinge, seam(hinge)[0], 0), (.996, -.012, 0))
    anal = (.456 if k in (4, 6) else .378, .257, .067, .092 if k in (4, 6) else .071, 12)
    counts = (18, DORSAL[k][0][-1], DORSAL[k][1][-1], anal[-1], 13, 6)
    grid(4*counts[0], 8, tail, True, True)
    median(1, 'Dorsal', DORSAL[k][0])
    median(2, 'Soft', DORSAL[k][1])
    median(3, 'Anal', anal)
    for side, suffix in [(1, 'L'), (-1, 'R')]:
        trunk(side)
        face(side, suffix)
        paired(4, side, suffix)
        paired(5, side, suffix)
    export(name)
    top, bottom, _ = section(ex)
    paint.bake(HERE, name, k, gill, (ex, 2*(ey+bottom)/(top+bottom)-1), section(.552)[0], counts)
