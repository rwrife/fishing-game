"""Bake the flank, eye, mouth and six fin panels in one atlas per fish."""
from math import pi

import bpy
import numpy as np


def sat(x):
    return np.clip(x, 0, 1)


def mix(a, b, f):
    return a + (np.asarray(b) - a) * sat(f)[..., None]


def noise(u, v):
    """Smooth value noise, with a fresh (seeded) lattice for each octave."""
    grid = rng.uniform(-1, 1, (256, 256))
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    a, b = u - i, v - j
    a, b = a*a*(3-2*a), b*b*(3-2*b)
    i, j = i % 255, j % 255
    return ((1-a)*grid[j, i] + a*grid[j, i+1])*(1-b) + ((1-a)*grid[j+1, i] + a*grid[j+1, i+1])*b


def spot(x, y, w, h):
    return np.exp(-((x/w)**2 + (y/h)**2))


def dots(x, y, size):
    i, j = np.floor(x), np.floor(y)
    d = (x-i-.5+.24*noise(i, j))**2 + (y-j-.5+.24*noise(i, j))**2
    return sat((size*(1+.6*noise(i, j))-d)*65)


def operculum(gill, s, k):
    flare = (.014, .01, .012, .008, .009, .004, .009)[k]
    ear = .042*np.exp(-((s-.15)/.16)**4) if k == 4 else 0
    return (gill+.119*(s-.05)**2 + flare*np.sin(6*s-.91) - ear
            + .003*np.sin(11*s+.58) - flare*.54*np.exp(-((s-.22)/.09)**2))


def preoperculum(gill, s):
    return gill+.068+.082*(s-.095)**2+.006*np.sin(s*7)


# Pearl, mid-flank, shoulder, back, melanin, iris
COLORS = [
    ("f4ebd4", "afbb76", "5f703b", "202d24", "192318", "aa8143"),
    ("f6e5c2", "bd9455", "8e663b", "322a1c", "33261a", "cb5829"),
    ("e8e9d9", "b2bf83", "607846", "20342b", "16251c", "cf8944"),
    ("f9ebcc", "e3c362", "989436", "414421", "282b19", "c5a344"),
    ("ffd890", "c58644", "71794a", "2b3c32", "24332d", "a35027"),
    ("f3efe4", "bec9c4", "739489", "293b36", "100f10", "dbc79f"),
    ("f5f4df", "d2d6bc", "83947d", "283436", "111c19", "d8c488"),
]


def rgb(code):
    return np.array(list(bytes.fromhex(code)), dtype=float)


def skin(k, gill, eye, height):
    pearl, mid, shoulder, back, ink, iris = map(rgb, COLORS[k])
    v, x = np.mgrid[0:640, 0:1536]
    angle = (.3125 - (v+.5)/1024)*pi/.61
    y = np.sin(angle)
    x = (x+.5)/1536
    z = y*height
    grain = noise(260*x, 260*z)
    cloud = noise(16*x, 20*z)
    fleck = noise(79*x, 90*z)
    pepper = noise(493*x, 441*z)
    rough = .55*cloud + .34*fleck + .19*grain
    line = .03 + .24*np.exp(-((x-.63)/.24)**2) - .09*np.exp(-((x-.25)/.1)**2)
    cover = operculum(gill, y, k)
    trunk = sat((cover-x)*150)
    tone = y + .17*rough
    color = mix(pearl, mid, (tone+.89)*1.65)
    color = mix(color, shoulder, (tone+.35)*1.18)
    color = mix(color, back, (tone-.46)*1.73)
    # Irregular, scale-sized breaks at the margins of the markings.
    d = y + .135 - .12*(x-.3) + .18*rough
    u = x + .008*fleck + .004*grain + .012*np.sin(11*y+19*x)
    if k in (0, 2):
        width = .158+.058*np.sin(59*x+cloud)+.07*noise(x*12, y)
        stripe = sat((width-abs(d))*11 + .74*cloud + fleck+.43*grain)
        blocks = noise(33*x, 9*y) + .6*fleck + .4*cloud
        bars = sat((blocks-.09)*2.4)*sat(2.4*y+.45)
        dark = (.81+.23*noise(21*x, 3*y))*stripe + .69*bars+.23*sat(blocks)*sat(.48+y)
        if k == 2:
            rows = dots(x*64+.17*fleck, 10*y+.17*cloud+.08*grain, .051)*sat((-y-.11)*8)*sat((y+.74)*8)
            dark = .97*stripe*sat(.64+2*noise(27*x, 2*y)) + .94*rows + .74*bars
        color = mix(color, ink, dark*trunk)
    elif k in (1, 3, 4):
        freq = {1: 17, 3: 11, 4: 14}[k]
        bands = np.cos(2*pi*(freq*u + .23*cloud + .071*y))
        if k == 3:
            bands = np.cos(2*pi*(11.4*(x+.003*grain+.006*fleck)+.1*y+.077*cloud+.13*np.sin(21*x)))
            dark = sat(1.7*(bands+.06+.61*y+rough))*sat(1.35*(y+.49+.26*cloud))
        else:
            dark = sat(.14+.58*bands+.72*rough)*sat(1.35*(.65+y))
        color = mix(color, ink, dark*trunk*(.89 if k == 3 else .74))
        if k == 4:
            color = mix(color, [231, 116, 30], spot(x-.67, y+.63, .17, .36))
            color = mix(color, [41, 118, 136], (1-trunk)*sat(.72-y)*sat(12*(.93-x)))
            color = mix(color, [12, 23, 29], sat((.76-x)*90)*sat((x-.68)*95)*sat((y-.48)*15))
    elif k == 5:
        color = mix(color, [200, 59, 92], .78*spot(x-.58, d, .56, .26+.08*cloud))
        color = mix(color, [221, 90, 80], .82*spot(x-.795, y+.13, .047, .48))
        specks = dots(53*x+.19*fleck+.8*cloud, 61*z+.09*grain+.82*cloud+.28*fleck, .041)
        specks *= sat(.91 + .52*noise(87*x, 70*z))
        specks += .72*dots(103*x+.52*cloud, 100*z+.37*fleck, .037)*sat(fleck+.31)
        color = mix(color, ink, specks*sat(1.72*y+.76+rough)*sat(26*(.95-x)))
    else:
        calico = .59*noise(45*u, 49*z) + .43*cloud + .54*fleck + .26*grain
        color = mix(color, ink, sat((calico+.12+.37*y)*3.5)*sat(1.1+y)*trunk)
        color = mix(color, [136, 202, 185], sat(2*fleck)*.27)

    # Cheek stripes, preopercular groove, countershaded face and gold rim.
    ex, ey = eye
    cheek = (1-trunk)*sat((ex-x+.02)*60)
    if k in (0, 1, 2, 3, 4):
        rays = sum(spot(x-ex, y-ey-slope*(x-ex)+.04*fleck, .135, .052) for slope in (-1, 2.5, 6.8))
        color = mix(color, ink, cheek*rays*(.67 if k == 1 else .44))
    edge = x-cover
    fold = x-preoperculum(gill, y)
    color = mix(color, pearl, .63*spot(edge-.006, y, .006, .68))
    color = mix(color, ink, .64*spot(fold, y, .005, .61)+.66*spot(edge+.007, y, .015, .64))
    color = mix(color, [223, 185, 119], .41*spot(fold+.006, y, .01, .59))
    # Pearlescent laminae and fine sensory pores wrap around the cheek plate.
    arch = y+.39+.21*np.sin(17*(x-gill))-.028*fleck
    nacre = (1-trunk)*sat((ex+.025-x)*23)
    color = mix(color, [155, 195, 171], nacre*sat(.19+.42*fleck+.24*grain)*spot(fold, y, .067, .53))
    color = mix(color, ink, .52*nacre*spot(fold-.012, arch, .092, .031))
    color = mix(color, pearl, .52*nacre*spot(fold-.012, arch+.047, .094, .027))
    color = mix(color, ink, .64*spot(fold-.011, y+.025, .002, .61)*sat(4.8*np.cos(y*52+.4*cloud)-3.6))
    color = mix(color, [99, 55, 52], .36*spot(fold+.031, y+.46, .049, .26))
    if k == 6:
        color = mix(color, ink, sat(2.1*fleck+.88*grain-.69)*nacre*sat(y+.65))
    if k == 4:
        color = mix(color, [56, 184, 192], .68*nacre*sat(.36+grain+.36*pepper)*sat(.23-y))
        color = mix(color, [8, 16, 17], sat((spot(x-gill+.002, y-.15, .031, .111)-.28)*9))
    color = mix(color, ink, .91*spot(x-ex+.005, y-ey-.045, .046, .29))
    color = mix(color, ink, .49*spot(x-ex+.018, y-ey-.105, .051, .118))
    color = mix(color, shoulder, .47*spot(x-.906, y-.26, .112, .36))
    color = mix(color, ink, .36*spot(x-ex-.019, y-ey+.07, .042, .18))
    color = mix(color, pearl, .4*spot(x-.97, y+.5, .057, .47))
    # Occlusion of the pectoral insertion and belly by the overlapping fins.
    axil = spot(x-gill+.034, y+.236, .029, .131)
    color = mix(color, ink, .52*axil+.49*spot(x-gill+.101, y+.355, .091, .205))
    color = mix(color, pearl, .45*spot(x-gill+.035, y+.107, .035, .027))
    color = mix(color, ink, .42*spot(x-(.49 if k == 5 else gill-.08), y+.893, .055, .092))
    color = mix(color, ink, sat(fleck+.23*grain)*.24*cheek)
    color = mix(color, [183, 204, 181], .36*spot(fold+.023, y-.13, .013, .39))
    color = mix(color, shoulder, .52*spot(x-.165, y, .047, 1.11))
    color = mix(color, ink, .47*spot(x-.187, y+.035, .025, .27))
    color = mix(color, back, .61*spot(x-.492, y-.925, .244, .064))

    # Staggered cycloid scales, with raised rims and radial growth lines.
    density = (107, 113, 119, 104, 94, 170, 96)[k]
    row = (angle-.54*line)*density*height*1.34+.18*cloud+.07*fleck
    col = x*density+.5*np.floor(row)+.7*noise(8*x, 4*y)+.18*cloud+.05*fleck
    a = (col % 1)-.5
    b = (row % 1)-.5
    silver = noise(np.floor(col), np.floor(row)) * (.52 if k == 5 else .77)
    r = np.sqrt((a-.22)**2 + (.84+.16*silver)*b*b)+.026*grain
    rim = np.exp(-((r-.64)/.059)**2)
    mask = sat(trunk+.36*cheek)*sat((1.02-abs(y))*4)*sat((.91-x)*22)
    light = mask*(.073*silver-.136*rim+.095*np.exp(-((r-.54)/.055)**2)+.017*np.sin(r*73))
    color *= (1+light+.17*rough+.102*grain+.064*pepper)[..., None]
    color += (mask*sat(silver+.25)*sat(b+.23))[..., None]*[18, 24, 28]
    color += (mask*sat(fleck+.2)*sat(grain)*spot(x-.59, y, .41, .56))[..., None]*[16, 21, 29]
    color += spot(x-.56, y-.39, .4, .19)[..., None]*[6, 12, 16]
    canal = (y-line)*height
    pores = sat(np.cos(2*pi*x*70)*1.7)
    color = mix(color, pearl, trunk*spot(x-.52, canal-.0022, .54, .0014)*.52)
    color = mix(color, ink, trunk*spot(x-.52, canal, .58, .0018)*(.31+.54*pores))
    relief = mask*(.32*rim-.35*r+.12*silver)+.046*grain+.075*fleck-.32*spot(fold, y, .004, .6)
    relief += .115*sat(silver*.98+grain+.16)*mask+.014*pepper-.23*axil
    relief -= .26*nacre*spot(fold-.012, arch, .093, .021)
    # Tiny beads break the continuous mucus film, mostly on the operculum.
    beads = dots(127*x+.09*grain, 152*z+.079*fleck, .03)*sat((fleck+.48*cloud-.69)*4)
    relief += beads*(.47+.58*cheek)
    color = mix(color, ink, .21*beads)

    # Inset atlas: limbal ring, iris fibres and convex, black pupil.
    dy, dx = (np.mgrid[0:208, 0:208]+.5-104)/100
    radius, theta = np.hypot(dx, dy), np.arctan2(dy, dx)
    fibres = noise(48*theta, radius*6)
    marble = noise(dx*9, dy*9)+.38*noise(dx*25, dy*25)
    pupil = (.63, .57, .61, .67, .64, .62, .7)[k]
    rim = np.hypot(dx-.055, dy-.025)+.018*np.sin(3*theta+k)+.008*fibres-pupil
    pigment = .67+.34*fibres+.32*marble+.46*dy+.18*np.sin(5*theta+k)
    ring = mix(ink*.33, iris, sat((.976-radius)*11)*pigment)
    ring = mix(ring, [197, 177, 119], sat((.045-abs(rim-.025))*22)*sat(.54+dy+.57*marble))
    ring = mix(ring, [76, 96, 82], sat((radius-.79)*16)*sat(1+marble-dy)*.34)
    ring = mix(ring, [5, 9, 11], sat(-rim*64))
    ring *= (1-.6*sat(-1.46*dy-.36))[..., None]
    color[:208, :208] = ring
    relief[:, :213] = 0
    b, a = np.mgrid[0:64, 0:210]
    for j, c in enumerate(("240f0b", "583936", "ad8f7a", "362012", "988560", "774f39")):
        tissue = noise(a/7, b/4)
        panel = rgb(c)*(1+.125*noise(a/3, b/4)+.12*noise(a/17, b/19))[..., None]
        if j == 0:
            panel = mix(panel, [161, 71, 55], sat((abs(b-32)-10+tissue*4)*.049))
        elif j == 1:
            panel *= (.79+.22*np.sin(1.28*a+tissue)+.31*sat(b/62))[..., None]
        elif j == 3:
            panel = mix(panel, shoulder, sat((np.hypot((a-105)/103, (b-32)/32)-.63)*6))
        else:
            panel = mix(panel, shoulder, sat((b-26)/34+.16*tissue)*.72)
            panel = mix(panel, pearl, .22*spot(a-92, b-17-tissue, 91, 4))
            panel = mix(panel, ink, .61*spot(a, b-9, 65, 12))
            panel = mix(panel, [169, 98, 86], .63*spot(a-179, b-3, 45, 13))
            if j == 4:
                panel = mix(panel, .69*shoulder+.31*mid, sat(1.34-a/96+.19*tissue))
        color[220+j*64:284+j*64, :210] = panel
    return color, relief


def fin(k, panel, count):
    # Rays fan out from the insertion and bifurcate toward the margin.
    v, u = np.mgrid[0:192, 0:512]
    x, t = (u-5)/501, 1-(v-5)/181
    p = x*count + .078*np.sin(t*5+x*8)*t
    grain = noise(x*131, t*54)
    mottles = noise(x*21, t*10)
    spine = panel == 1 and k != 5
    fork = 0 if spine else sat((t-.43+.08*np.cos(x*21))*2.4)*.19
    d = abs(abs((p+.5) % 1-.5)-fork)
    ray = np.exp(-(d/(.044+.096*(1-t)+.02*spine))**2)
    segment = sat((np.sin(157*t+1.3*np.floor(p+.5)+.59*grain)-.62)*3)
    ray *= (1-(0 if spine else .38)*segment)*(.88+.19*noise(np.floor(p+.5), t*3))
    colors = ("737644", "835d40", "747948", "96813e", "6c7151", "927b70", "818e7c")
    base = rgb(colors[k])
    if panel >= 3:
        base = rgb(("c4a571", "bb9059", "d5b67e", "f0741e", "ad8756", "cf9077", "bbb592")[k])
    tint = .28*mottles+.16*grain+.086*np.sin(2*pi*p)+.15*ray-.29*t-.21*sat((d-.1)*4)
    col = base*(1+tint[..., None])
    col = mix(col, [203, 187, 143] if k != 5 else [211, 186, 168], (.24+.13*mottles)*ray)
    dark = sat((t-.84+.07*mottles)*13)*.43 + .43*sat((.055-x)*32)
    dark += .24*sat(grain+.71*mottles-.26)+.18*sat(.52-1.34*t)
    if k == 6 or (k == 5 and panel <= 2):
        dark += dots(x*16+.21*mottles, t*9+.16*grain, .048)*.9 if k == 5 else sat(.27+1.55*mottles+.38*grain)
    if (k == 3 and panel == 1) or (k == 4 and panel == 2):
        dark += sat((spot(x-.84, t-.68, .126, .38)-.33)*6)
    col = mix(col, [28, 30, 22], dark)
    if panel == 0:
        pigment = spot(x-.51, t-.12, .19, .23)
        col = mix(col, rgb(COLORS[k][2]), sat(1.24-3*t))
        col = mix(col, rgb(COLORS[k][4]), .69*pigment*sat(.92+mottles+.52*grain))
        if k in (0, 1, 2):
            col = mix(col, rgb("262923"), .68*sat((t-.65+.12*mottles)*5))
            col = mix(col, rgb("b1ac78"), .38*sat((t-.945+.031*grain)*32))
    if panel >= 4:
        col = mix(col, rgb(COLORS[k][2]), sat(1-2.1*t)*.89)
        col *= (.64+.36*sat(3*t))[..., None]
    # Caudal rays carry more pigment than the paired fins; keep the web
    # between the spines clear. Bake this before mip filtering erases the rays.
    margin = (.54, .37, .4, .42, .34, .38)[panel]
    opacity = margin+.27*(1-t)+.38*ray+.16*sat(dark)+.12*mottles-.044*grain
    opacity -= .16*sat(.45+grain)*sat((t-.72)*4)
    if k == 5 and panel == 2:
        col = mix(rgb("837564"), rgb("443b32"), t+.2*grain)
        ray *= 0
        opacity = .93-.14*t
    return col, .87*ray + .22*np.cos(p*2*pi) + .061*grain, np.round(sat(opacity)*31)/31


def save(path, data, opacity=None):
    h, w = data.shape[:2]
    image = bpy.data.images.new(path.stem, w, h, alpha=opacity is not None)
    image.colorspace_settings.name = 'Non-Color'
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[:, :, :3] = sat(data[::-1])
    if opacity is not None:
        image.alpha_mode = 'CHANNEL_PACKED'
        rgba[:, :, 3] = opacity[::-1]
    image.pixels.foreach_set(rgba.ravel())
    image.file_format = 'WEBP'
    image.filepath_raw = str(path)
    image.save()
    bpy.data.images.remove(image)


def bake(folder, name, k, gill, eye, height, counts):
    global rng
    rng = np.random.default_rng(35841+k)
    color = np.empty((1024, 1536, 3))
    relief = np.empty((1024, 1536))
    opacity = np.ones((1024, 1536))
    color[:640], relief[:640] = skin(k, gill, eye, height)
    for i, count in enumerate(counts):
        x, y = i % 3*512, 640+i//3*192
        tile = np.s_[y:y+192, x:x+512]
        color[tile], relief[tile], opacity[tile] = fin(k, i, count)
    dy, dx = np.gradient(relief)
    normal = np.stack((-dx, dy, np.full_like(dx, .65)), axis=2)
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    save(folder / (name+'.webp'), color/255, opacity)
    save(folder / (name+'_normal.webp'), .5+.5*normal)
