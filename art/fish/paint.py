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
    return (gill+.119*(s-.05)**2 + flare*np.sin(6*s-.91)
            + .003*np.sin(11*s+.58) - flare*.54*np.exp(-((s-.22)/.09)**2))


# Pearl, mid-flank, shoulder, back, melanin, iris
COLORS = [
    ("f5eaca", "b6bf76", "707a3b", "253323", "1c2718", "ba8b45"),
    ("fae8bc", "c29551", "946634", "392e1f", "34271a", "c1431e"),
    ("f0f0d1", "bdc786", "728143", "2a3a2a", "1c2417", "cf8944"),
    ("fff1cd", "eed05c", "9c9f37", "464921", "222918", "dbb652"),
    ("ffd890", "c58644", "71794a", "2b3c32", "24332d", "a35027"),
    ("f9f7ed", "c5c9bd", "869d86", "304344", "161819", "d0b47a"),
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
        stripe = sat((.21-abs(d))*16 + .7*cloud + fleck)
        blocks = noise(33*x, 9*y) + .6*fleck + .4*cloud
        bars = sat((blocks-.09)*2.4)*sat(2.4*y+.45)
        dark = .84*stripe + .6*bars
        if k == 2:
            rows = dots(x*62+.17*fleck, 10*y+.2*cloud, .059)*sat((-y-.11)*8)*sat((y+.72)*8)
            dark = .97*stripe*sat(.64+2*noise(27*x, 2*y)) + .94*rows + .74*bars
        color = mix(color, ink, dark*trunk)
    elif k in (1, 3, 4):
        freq = {1: 17, 3: 11, 4: 14}[k]
        bands = np.cos(2*pi*(freq*u + .23*cloud + .071*y))
        if k == 3:
            bands = np.cos(2*pi*(11.4*(x+.004*grain+.006*fleck)+.1*y+.04*cloud))
            dark = sat(2.2*(bands+.12+.52*y+rough))*sat(1.45*(y+.63+.19*cloud))
        else:
            dark = sat(.14+.58*bands+.72*rough)*sat(1.35*(.65+y))
        color = mix(color, ink, dark*trunk*(.89 if k == 3 else .74))
        if k == 4:
            color = mix(color, [231, 116, 30], spot(x-.67, y+.63, .17, .36))
            color = mix(color, [41, 118, 136], (1-trunk)*sat(.72-y)*sat(12*(.93-x)))
            color = mix(color, [12, 23, 29], sat((.76-x)*90)*sat((x-.68)*95)*sat((y-.48)*15))
    elif k == 5:
        color = mix(color, [211, 84, 97], .85*spot(x-.58, d, .56, .25+.08*cloud))
        color = mix(color, [219, 82, 85], .65*spot(x-.795, y+.13, .065, .5))
        specks = dots(65*x+.14*fleck+.46*cloud, 67*z+.13*grain+.68*cloud, .048)
        color = mix(color, ink, specks*sat(1.43*y+.64+rough)*sat(26*(.95-x)))
    else:
        calico = .65*noise(45*u, 49*z) + .54*cloud + .46*fleck + .21*grain
        color = mix(color, ink, sat((calico+.12+.37*y)*3.5)*sat(1.1+y)*trunk)
        color = mix(color, [136, 202, 185], sat(2*fleck)*.27)

    # Cheek stripes, preopercular groove, countershaded face and gold rim.
    ex, ey = eye
    cheek = (1-trunk)*sat((ex-x+.02)*60)
    if k in (0, 1, 2, 3, 4):
        rays = sum(spot(x-ex, y-ey-slope*(x-ex)+.04*fleck, .135, .052) for slope in (-1, 2.5, 6.8))
        color = mix(color, ink, cheek*rays*(.67 if k == 1 else .44))
    edge = x-cover
    fold = x-gill-.064-.091*(y-.095)**2-.006*np.sin(y*7)
    color = mix(color, pearl, .51*spot(edge-.006, y, .007, .68))
    color = mix(color, ink, .51*spot(fold, y, .005, .61)+.5*spot(edge+.003, y, .013, .64))
    color = mix(color, [232, 188, 99], .37*spot(fold+.006, y, .01, .59))
    if k == 4:
        color = mix(color, [8, 16, 17], sat((spot(x-gill+.004, y-.15, .041, .13)-.28)*9))
    color = mix(color, ink, .91*spot(x-ex+.005, y-ey-.045, .048, .31))
    color = mix(color, shoulder, .47*spot(x-.906, y-.26, .112, .36))
    color = mix(color, ink, .36*spot(x-ex-.019, y-ey+.07, .042, .18))
    color = mix(color, pearl, .4*spot(x-.97, y+.5, .057, .47))
    color = mix(color, ink, .51*spot(x-gill+.077, y+.25, .095, .23))
    color = mix(color, ink, sat(fleck+.23*grain)*.24*cheek)
    color = mix(color, [183, 204, 181], .36*spot(fold+.023, y-.13, .013, .39))
    color = mix(color, shoulder, .6*spot(x-.165, y, .055, 1.11))

    # Staggered cycloid scales, with raised rims and radial growth lines.
    density = (107, 113, 119, 104, 94, 170, 96)[k]
    row = (angle-.54*line)*density*height*1.34+.18*cloud+.07*fleck
    col = x*density+.5*np.floor(row)+.7*noise(8*x, 4*y)+.18*cloud+.05*fleck
    a = (col % 1)-.5
    b = (row % 1)-.5
    silver = noise(np.floor(col), np.floor(row))
    r = np.sqrt((a-.22)**2 + (.84+.16*silver)*b*b)+.026*grain
    rim = np.exp(-((r-.64)/.059)**2)
    mask = sat(trunk+.22*cheek)*sat((1.02-abs(y))*4)*sat((.91-x)*22)
    light = mask*(.073*silver-.136*rim+.095*np.exp(-((r-.54)/.055)**2)+.017*np.sin(r*73))
    color *= (1+light+.16*rough+.084*grain)[..., None]
    color += (mask*sat(silver+.25)*sat(b+.23))[..., None]*[29, 36, 44]
    color += (mask*sat(fleck+.2)*sat(grain)*spot(x-.59, y, .41, .56))[..., None]*[16, 21, 29]
    color += spot(x-.56, y-.39, .4, .19)[..., None]*[6, 12, 16]
    canal = (y-line)*height
    pores = sat(np.cos(2*pi*x*70)*1.7)
    color = mix(color, pearl, trunk*spot(x-.52, canal-.0022, .54, .0014)*.52)
    color = mix(color, ink, trunk*spot(x-.52, canal, .58, .0018)*(.31+.54*pores))
    relief = mask*(.32*rim-.35*r+.12*silver)+.046*grain+.075*fleck-.32*spot(fold, y, .004, .6)

    # Inset atlas: limbal ring, iris fibres and convex, black pupil.
    dy, dx = (np.mgrid[0:208, 0:208]+.5-104)/100
    radius, theta = np.hypot(dx, dy), np.arctan2(dy, dx)
    fibres = noise(48*theta, radius*6)
    marble = noise(dx*9, dy*9)+.38*noise(dx*25, dy*25)
    pupil = (.65, .56, .62, .69, .67, .59, .72)[k]
    rim = np.hypot(dx-.07, dy-.05)+.038*np.sin(3*theta+k)+.009*fibres-pupil
    pigment = .75+.32*fibres+.26*marble+.57*dy+.15*np.sin(5*theta+k)
    ring = mix(ink*.38, iris, sat((1.05-radius)*7)*pigment)
    ring = mix(ring, [239, 207, 147], sat((.055-abs(rim-.02))*19)*sat(.31+dy+.54*marble))
    ring = mix(ring, [6, 10, 13], sat(-rim*54))
    ring *= (1-.63*sat(-1.55*dy-.31))[..., None]
    color[:208, :208] = ring
    relief[:, :213] = 0
    b, a = np.mgrid[0:64, 0:210]
    for j, c in enumerate(("2b0d0c", "875f40", "dcba8f", "443620", "100e0c", "b07850")):
        panel = rgb(c)*(1+.21*noise(a/4, b/5)+.14*noise(a/17, b/19))[..., None]
        if j == 0:
            panel = mix(panel, [161, 71, 55], sat((abs(b-32)-9)*.047))
        color[220+j*64:284+j*64, :210] = panel
    return color, relief


def fin(k, panel, count):
    # Rays fan out from the insertion and bifurcate toward the margin.
    v, u = np.mgrid[0:192, 0:512]
    x, t = (u-5)/501, 1-(v-5)/181
    p = x*count + .11*np.sin(t*5+x*8)*t
    grain = noise(x*131, t*54)
    mottles = noise(x*21, t*10)
    fork = 0 if panel == 1 and k != 5 else sat((t-.42)*2.1)*.19
    d = abs(abs((p+.5) % 1-.5)-fork)
    ray = np.exp(-(d/(.048+.062*(1-t)))**2)
    colors = ("7d8349", "9c7246", "838753", "af8534", "797a54", "ae8e84", "9ca68b")
    base = rgb(colors[k])
    if panel >= 3:
        base = rgb(("c4a571", "bb9059", "d5b67e", "f0741e", "ad8756", "cf9077", "bbb592")[k])
    tint = .23*mottles+.16*grain+.15*np.sin(2*pi*p)+.24*ray-.24*t+.1*np.cos(140*t)*ray
    col = base*(1+tint[..., None])
    col = mix(col, [227, 207, 151], .42*ray)
    dark = sat((t-.85+.06*mottles)*12)*.42 + .4*sat((.055-x)*32)
    if k == 6 or (k == 5 and panel <= 2):
        dark += dots(x*16+.21*mottles, t*9+.16*grain, .048)*.9 if k == 5 else sat(.27+1.55*mottles+.38*grain)
    if (k == 3 and panel == 1) or (k == 4 and panel == 2):
        dark += sat((spot(x-.84, t-.68, .126, .38)-.33)*6)
    col = mix(col, [28, 30, 22], dark)
    if panel == 0:
        col = mix(col, rgb(COLORS[k][2]), sat(1.5-3*t))
    if panel >= 4:
        col = mix(col, rgb(COLORS[k][2]), sat(1-2.4*t)*.76)
    # Caudal rays carry more pigment than the paired fins; keep the web
    # between the spines clear. Bake this before mip filtering erases the rays.
    margin = (.54, .37, .4, .42, .34, .38)[panel]
    opacity = margin+.32*(1-t)+.41*ray+.12*sat(dark)+.03*mottles
    if k == 5 and panel == 2:
        col = mix(rgb("837564"), rgb("443b32"), t+.2*grain)
        ray *= 0
        opacity = .93-.14*t
    return col, .91*ray + .24*np.cos(p*2*pi) + .08*grain, sat(opacity)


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
