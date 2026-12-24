"""The icons of the machine body's melee, ours, drawn by code. Gunmetal, amber and white heat. See living_weapon_melee.py for the use."""
import math
from ink import *

STEEL, SSH, SHINE = 'c3cad6', '667085', 'ffffff'
GUN, GSH, GRIM = '566078', '2b3246', '9aa6c0'
AMBER, ORANGE, RUST, HOT = 'ffb52e', 'f26a16', 'a83a0c', 'fff4c8'
COLD, COLD2 = '151a28', '35415c'
EMBER, EMBER2 = '2b1206', '7a3410'
FURY, FURY2 = '6b2a06', 'e07a18'

def mirror(poly): return [(100-x, y) for x, y in poly]

def plate(i, poly, dx=4, dy=4, ink=5.5, shine=SHINE): i.solid(poly, STEEL, SSH, ink, dx, dy, shine, 1.6)

def dark(i, poly, dx=4, dy=4, ink=5.5): i.solid(poly, GUN, GSH, ink, dx, dy, GRIM, 1.5)

TONGUE = [(0, -.42), (.2, -.62), (.36, -.44), (.62, -.6), (.6, -.3), (1, -.08), (.7, .1), (.84, .42), (.5, .36), (.3, .62), (.16, .46), (0, .42)]

def flame(i, x, y, turn, l, w, ink=5):
    """A jet of fire from a point: orange, amber, and white at its root."""
    i.solid(move(TONGUE, x, y, turn, l, w), ORANGE, ORANGE, ink, 0, 0)
    i.flat(move(TONGUE, x, y, turn, l*.74, w*.66), AMBER); i.flat(move(TONGUE, x, y, turn, l*.46, w*.38), HOT)

def bolt_line(i, pts, w, light=HOT, shade=AMBER, ink=4): i.solid(ribbon(pts, [w*.5, w, w, 0], 1), light, shade, ink, 1, 1)

def side_fist(i, x, y, turn, s):
    """A fist of steel that flies to the right, with its forearm."""
    at = lambda p: move(p, x, y, turn, s)
    dark(i, at([(-2.6, -.75), (-1, -.56), (-1, .52), (-2.6, .8)]))
    i.solid(at([(-1.9, -.4), (-1.3, -.34), (-1.3, .3), (-1.9, .38)]), AMBER, ORANGE, 4, 0, 4)
    plate(i, at([(-1.15, -.7), (-.75, -.72), (-.75, .7), (-1.15, .7)]), 2, 3)
    plate(i, at([(-.75, -.58), (-.1, -.86), (.25, -.78), (.25, .7), (-.1, .8), (-.75, .56)]))
    for k in range(4):
        y0 = -.84 + k*.4; plate(i, at([(.05, y0), (.66, y0), (.92, y0+.1), (.92, y0+.3), (.66, y0+.4), (.05, y0+.4)]), 4, 3, 5)
    plate(i, at([(-.35, .42), (.2, .24), (.56, .34), (.58, .6), (.2, .7), (-.2, .92)]), 3, 4, 5)

def front_fist(i, x, y, s, turn=0, ink=5.5, hot=False):
    """A fist of steel that comes at you."""
    at = lambda p: move(p, x, y, turn, s); k = s/36
    dark(i, at([(-.95, -.5), (-.6, -1.06), (.7, -1.06), (1.02, -.5), (.9, .7), (-.8, .8)]), 4*k, 4*k, ink)
    for f in range(4):
        a = -1.08 + f*.54; top = (-.72, -.86, -.84, -.66)[f]
        i.solid(at([(a+.05, top), (a+.45, top), (a+.54, top+.16), (a+.54, .06), (a+.44, .18), (a+.08, .18), (a, .06), (a, top+.16)]), AMBER if hot else STEEL, ORANGE if hot else SSH, ink, 6*k, 6*k, HOT if hot else SHINE, 1.8*k)
        plate(i, at([(a+.04, .16), (a+.5, .16), (a+.46, .62), (a+.1, .62)]), 5*k, 5*k, ink)
    plate(i, at([(-1.12, .3), (-.7, .24), (.3, .38), (.62, .56), (.5, .86), (-.2, .92), (-.9, .84)]), 5*k, 6*k, ink)

def palm(i, x, y, s, turn=0, colours=(STEEL, SSH, SHINE), dim=(GUN, GSH, GRIM), spread=1, ink=5):
    """An open hand of steel, the palm towards you."""
    at = lambda p: move(p, x, y, turn, s); k = s/34
    for a, bx, by, l in ((-24, -.5, -.3, .95), (-8, -.17, -.42, 1.16), (8, .18, -.42, 1.1), (24, .5, -.3, .88)):
        for t0, t1, w in ((-.1, l*.56, .17), (l*.5, l, .14)):
            finger = move([(-w, -t0), (-w, -t1+.06), (-w*.5, -t1-.04), (w*.5, -t1-.04), (w, -t1+.06), (w, -t0)], bx, by, a*spread, 1)
            c = dim if t0 < 0 else colours; i.solid(at(finger), c[0], c[1], ink, 3*k, 2*k, c[2], 1.2*k)
    for t in ([(.5, .35), (.92, -.1), (1.12, .02), (.96, .4), (.62, .75)], [(.84, -.02), (1.06, -.48), (1.24, -.4), (1.18, .06), (1.04, .14)]):
        i.solid(at(t), colours[0], colours[1], ink, 3*k, 3*k, colours[2], 1.2*k)
    i.solid(at([(-.72, -.3), (-.4, -.5), (.42, -.5), (.72, -.3), (.74, .4), (.42, .95), (-.42, .95), (-.7, .45)]), colours[0], colours[1], ink, 5*k, 5*k, colours[2], 1.6*k)
    i.solid(at([(-.46, .92), (.46, .92), (.56, 2), (-.56, 2)]), dim[0], dim[1], ink, 5*k, 3*k, dim[2], 1.4*k)

def helm(i, x, y, s, eyes=HOT, glare=AMBER, turn=0, colours=(STEEL, SSH, SHINE)):
    """The machine's face."""
    at = lambda p: move(p, x, y, turn, s); k = s/36
    i.solid(at([(-.62, -.5), (-.34, -.98), (.34, -.98), (.62, -.5), (.74, .1), (.54, .6), (.2, 1), (-.2, 1), (-.54, .6), (-.74, .1)]), *colours[:2], 6, 6*k, 5*k, colours[2], 1.8*k)
    i.flat(at([(-.56, -.34), (0, -.12), (.56, -.34), (.6, .16), (.3, .34), (-.3, .34), (-.6, .16)]), INKY)
    for d in (-1, 1): i.solid(at([(d*.1, .1), (d*.52, -.2), (d*.54, .06), (d*.24, .2)]), eyes, glare, 0, 0, 2*k)
    i.solid(at([(-.32, .34), (0, .2), (.32, .34), (.22, .92), (-.22, .92)]), GUN, GSH, 4, 3*k, 3*k)
    for d in (-.12, 0, .12): i.ink(at([(d, .42), (d, .62), (d, .84)]), [2.6*k]*2)

def shell(i, x, y, turn, l, w, light=AMBER, shade=ORANGE, ink=5.5):
    """An artillery shell: brass below, steel at the tip."""
    at = lambda p: move(p, x, y, turn, l, w)
    i.solid(at([(-.5, -.5), (.16, -.5), (.16, .5), (-.5, .5)]), light, shade, ink, 0, w*.24, HOT, 1.6)
    i.solid(at([(-.56, -.6), (-.44, -.6), (-.44, .6), (-.56, .6)]), light, shade, ink*.8, 0, w*.2)
    i.solid(at([(.16, -.52), (.36, -.48), (.52, -.26), (.6, 0), (.52, .26), (.36, .48), (.16, .52)]), STEEL, SSH, ink, 0, w*.22, SHINE, 1.6)

def missile(i, x, y, turn, l, w, ink=5):
    at = lambda p: move(p, x, y, turn, l, w)
    flame(i, *at([(-.42, 0)])[0], turn+180, l*.5, w*1.1, ink*.8)
    for d in (-1, 1): i.solid(at([(-.5, d*.5), (-.56, d*1.25), (-.34, d*1.2), (-.1, d*.5)]), ORANGE, RUST, ink*.9, 1, 1)
    i.solid(at([(-.46, -.5), (.14, -.5), (.14, .5), (-.46, .5)]), STEEL, SSH, ink, 0, w*.25, SHINE, 1.4)
    i.solid(at([(.14, -.5), (.38, -.36), (.56, 0), (.38, .36), (.14, .5)]), ORANGE, RUST, ink, 0, w*.2, AMBER, 1.4)

def puff(i, x, y, r, light='fff0d2', shade='d99a5a', ink=5):
    """A cloud of steam."""
    lumps = [(0, 0, 1), (-.8, .25, .7), (.8, .2, .72), (-.4, -.55, .7), (.45, -.55, .66)]
    for a, b, k in lumps: i.path(ring(x+a*r, y+b*r, r*k)); i.c.set_source_rgb(*INK); i.c.set_line_width(ink); i.c.stroke()
    for a, b, k in lumps: i.flat(ring(x+a*r, y+b*r, r*k), shade)
    for a, b, k in lumps: i.flat(ring(x+a*r-r*.12, y+b*r-r*.16, r*k*.84), light)

def jab():
    i = Icon(COLD, COLD2, 136); i.lines(0, 12, width=3.4)
    # the fist sits on a rod that has just shot out of its cylinder
    dark(i, [(-6, 30), (22, 34), (22, 70), (-6, 74)]); i.solid([(16, 30), (26, 30), (26, 74), (16, 74)], AMBER, ORANGE, 5, 1, 5)
    i.solid([(26, 45), (54, 45), (54, 59), (26, 59)], STEEL, SSH, 5.5, 0, 6, SHINE, 1.6)
    side_fist_only(i, 66, 52, 23)
    for y, l in ((26, 14), (78, 14)): i.stroke([(28, y), (28+l, y), (30+2*l, y)], [0, 4, 0], HOT)
    return i

def side_fist_only(i, x, y, s):
    """The fist of side_fist without its forearm."""
    at = lambda p: move(p, x, y, 0, s)
    plate(i, at([(-.75, -.58), (-.1, -.86), (.25, -.78), (.25, .7), (-.1, .8), (-.75, .56)]))
    for k in range(4):
        y0 = -.84 + k*.4; plate(i, at([(.05, y0), (.66, y0), (.92, y0+.1), (.92, y0+.3), (.66, y0+.4), (.05, y0+.4)]), 4, 3, 5)
    plate(i, at([(-.35, .42), (.2, .24), (.56, .34), (.58, .6), (.2, .7), (-.2, .92)]), 3, 4, 5)

def strike():
    i = Icon(COLD, COLD2, 101); i.lines(-24, 26, width=5)
    i.star(86, 30, 58, AMBER, 11, .55, 8, 6, HOT)
    flame(i, 22, 76, 148, 46, 40)
    side_fist(i, 57, 49, -24, 38)
    return i

def third():
    i = Icon(FURY, FURY2, 102); i.rays(50, 50, 30, 40, AMBER, 7)
    i.star(50, 50, 62, ORANGE, 12, .66, 5, 6, AMBER)
    front_fist(i, 50, 51, 34, -8, hot=True)
    return i

def barrage():
    i = Icon(EMBER, EMBER2, 103); i.rays(50, 50, 34, 14, AMBER, 6)
    for x, y, s, t in ((24, 22, 23, -16), (80, 20, 20, 14), (18, 78, 21, -10)): front_fist(i, x, y, s, t, 5, hot=True)
    front_fist(i, 63, 64, 33, 8, 6)
    return i

def rush():
    i = Icon(EMBER, EMBER2, 104); i.lines(0, 34, width=6)
    # the head comes first, like a ram, and its fire streams behind it
    for y, l, w, t in ((20, 60, 30, 188), (48, 70, 36, 180), (78, 60, 34, 174)): flame(i, 48, y, t, l, w)
    plate(i, [(28, 18), (52, 8), (76, 18), (96, 46), (102, 62), (92, 74), (66, 88), (36, 90), (44, 70), (30, 56), (40, 40)], 6, 8, 7)
    i.solid([(56, 40), (84, 46), (90, 56), (64, 54)], HOT, AMBER, 6, 0, 3, WHITE, 1.4)
    dark(i, [(62, 66), (98, 62), (92, 74), (66, 88), (56, 78)], 4, 4, 5)
    for x in (72, 80, 88): i.ink([(x, 68), (x-3, 78)], [3, 2], 1)
    i.solid([(40, 26), (58, 14), (84, 16), (108, 34), (80, 32), (60, 38), (46, 40)], AMBER, ORANGE, 6, 2, 5, HOT, 2)
    return i

def burning():
    i = Icon(EMBER, 'a8480f', 105); i.lines(0, 26, width=5)
    for x, l, w, t in ((2, 92, 38, -98), (24, 78, 36, -102), (44, 58, 32, -106), (60, 38, 26, -112)): flame(i, x, 94, t, l, w, 6)
    # the boot that has just left the ground on fire
    dark(i, [(38, -8), (72, -8), (78, 22), (56, 34)], 5, 3)
    plate(i, [(52, 18), (82, 12), (88, 40), (84, 56), (58, 62), (50, 40)], 7, 5, 6)
    plate(i, [(56, 56), (86, 50), (104, 66), (106, 82), (58, 84), (46, 74)], 4, 6, 6)
    i.solid([(44, 82), (108, 80), (108, 92), (48, 93)], AMBER, ORANGE, 5, 0, 5, HOT, 2)
    i.solid([(58, 24), (76, 20), (77, 28), (59, 32)], AMBER, ORANGE, 4, 0, 3)
    return i

def launcher():
    i = Icon(COLD, COLD2, 106); i.lines(-45, 26, width=5)
    wire = [(-6, 22), (14, 18), (26, 34), (8, 46), (8, 62), (30, 72)]
    i.ink(wire, [8, 8]); i.stroke(wire, [3.6, 3.6], AMBER)
    flame(i, 40, 62, 135, 64, 54, 6)
    palm(i, 65, 37, 27, 45, spread=1.3)
    i.solid(move([(-15, 28), (15, 28), (18, 42), (-18, 42)], 65, 37, 45), AMBER, ORANGE, 5, 0, 5, HOT, 1.6)
    i.solid(ring(64, 38, 8.5), HOT, AMBER, 4.5, 2, 2)
    return i

def reel():
    i = Icon(EMBER, EMBER2, 107); i.rays(76, 26, 28, 24, width=7)
    for a, b in (((8, 44), (62, 8)), ((62, 84), (74, 14))): i.ink([a, b], [11, 9], 1); i.stroke([a, b], [5.6, 4.4], AMBER, 1)
    plate(i, ribbon([(70, 4), (80, 20), (94, 32), (90, 54), (70, 56), (62, 40)], [15, 14, 17, 17, 13, 0]), 4, 4, 6)
    dark(i, ring(69, 9, 11, 8), 3, 3, 5); i.solid(ring(69, 9, 4.6), HOT, AMBER, 3, 1, 1)
    plate(i, saw(32, 70, 39, 12, 0, 15, .84), 7, 7)
    i.solid(ring(32, 70, 25), AMBER, ORANGE, 5, 4, 4)
    for r in (20.5, 16): i.path(ring(32, 70, r)); i.c.set_source_rgb(*INK); i.c.set_line_width(2.8); i.c.stroke()
    dark(i, ring(32, 70, 11, 6), 3, 3)
    return i

def hamstring():
    i = Icon(EMBER, 'a8480f', 108); i.lines(8, 26, width=6)
    # somebody's leg, cut off at the ankle by one low sweep
    plate(i, [(30, -8), (74, -8), (78, 14), (66, 48), (66, 66), (92, 80), (104, 98), (34, 98), (26, 84), (36, 60), (26, 30)], 9, 5, 7)
    i.ink([(38, 8), (52, 14), (76, 8)], [2, 4, 2]); i.ink([(30, 88), (60, 89), (100, 89)], [3, 3, 3], 1)
    i.solid(ribbon([(-10, 24), (4, 50), (38, 64), (80, 52), (114, 14)], [0, 17, 22, 14, 0]), AMBER, ORANGE, 7, -1, -5, HOT, 3)
    i.star(38, 58, 24, HOT, 9, .42, 8, 6, WHITE)
    for x, y, s, t in ((14, 80, 8, 150), (88, 58, 7, 30)): i.shard(x, y, s, t, SHINE, STEEL)
    return i

def shock_palm():
    i = Icon(EMBER, EMBER2, 109)
    for r, col in ((66, 'a8480f'), (52, 'e07a18'), (39, AMBER)):
        i.path(saw(50, 54, r, 18, r, 10, .88)); i.c.set_source_rgb(*hexc(col)); i.c.set_line_width(5); i.c.stroke()
    palm(i, 47, 58, 37)
    i.star(47, 64, 21, AMBER, 9, .55, 0, 4.5, HOT)
    return i

def vent():
    i = Icon(COLD, EMBER2, 110); i.rays(50, 50, 24, 40, width=6)
    for y, l, w, t in ((22, 46, 32, -14), (52, 50, 34, 0), (80, 46, 32, 14)):
        flame(i, 64, y, t, l, w); flame(i, 36, y, 180-t, l, w)
    dark(i, [(34, -4), (66, -4), (74, 12), (70, 96), (60, 106), (40, 106), (30, 96), (26, 12)], 5, 2)
    for y in (25, 52, 79):
        i.solid([(33, y-8), (67, y-8), (67, y+9), (33, y+9)], HOT, AMBER, 4, 0, 5)
        plate(i, [(24, y-17), (76, y-17), (69, y-3), (31, y-3)], 0, 4, 5)
    return i

def meltdown():
    i = Icon(FURY, FURY2, 111); i.rays(50, 34, 28, 34, AMBER, 6)
    i.solid(curve([(-10, 104), (-4, 86), (14, 80), (26, 86), (40, 78), (60, 78), (74, 86), (88, 80), (104, 86), (110, 104)], closed=True), ORANGE, RUST, 6, 0, 7, AMBER, 2.4)
    i.solid([(36, 40), (64, 40), (60, 62), (70, 92), (30, 92), (40, 62)], AMBER, ORANGE, 6, 6, 0, HOT, 2.4)
    i.flat([(46, 40), (54, 40), (52, 62), (58, 90), (42, 90), (48, 62)], HOT)
    cap = [(10, 40), (6, 26), (18, 14), (30, 12), (42, 2), (60, 3), (70, 11), (84, 14), (94, 28), (89, 42), (74, 50), (60, 46), (50, 52), (38, 46), (24, 50)]
    i.solid(curve(cap, closed=True), ORANGE, RUST, 6, 3, 9, AMBER, 3)
    i.solid(curve([(26, 32), (34, 18), (50, 12), (68, 18), (75, 32), (62, 38), (50, 34), (38, 38)], closed=True), AMBER, AMBER, 0, 0, 0); i.flat(curve([(36, 28), (50, 18), (65, 27), (50, 30)], closed=True), HOT)
    i.solid(ribbon([(16, 62), (36, 70), (64, 70), (84, 62)], [0, 8, 8, 0]), HOT, AMBER, 4, 0, 2)
    return i

def core_shot():
    i = Icon(COLD, COLD2, 112); i.rays(50, 58, 28, 30, ORANGE, 7)
    dark(i, [(34, 4), (44, -4), (56, -4), (66, 4), (64, 24), (36, 24)]); i.flat([(38, 10), (48, 14), (47, 18), (39, 15)], AMBER); i.flat([(62, 10), (52, 14), (53, 18), (61, 15)], AMBER)
    for m in (lambda p: p, mirror):
        plate(i, m([(-8, 34), (6, 18), (26, 16), (34, 28), (26, 50), (-2, 60)]), 3, 5)
        plate(i, m([(24, 26), (42, 22), (34, 44), (30, 70), (40, 100), (16, 100), (12, 60)]), 3, 4)
    i.star(50, 60, 44, ORANGE, 12, .6, 7, 6, AMBER); i.star(50, 60, 27, HOT, 10, .7, 0, 0, WHITE)
    return i

def both_fists():
    i = Icon(FURY, FURY2, 113); i.lines(0, 26, AMBER, .8, 5)
    for y in (27, 73):
        i.solid([(38, y-13), (108, y-19), (108, y+19), (38, y+13)], AMBER, ORANGE, 6, 0, 6); i.flat([(38, y-7), (108, y-11), (108, y+9), (38, y+6)], WHITE)
        dark(i, [(-6, y-16), (26, y-18), (26, y+18), (-6, y+16)])
        plate(i, [(20, y-21), (36, y-17), (40, y), (36, y+17), (20, y+21)], 3, 5)
        i.solid([(2, y-9), (14, y-9), (14, y+9), (2, y+9)], AMBER, ORANGE, 4, 0, 4)
        i.star(47, y, 20, HOT, 9, .55, 12, 4.5, WHITE)
    return i

def missiles():
    i = Icon(COLD, COLD2, 114); i.rays(0, 100, 24, 30, width=7)
    for pts in ([(-6, 104), (4, 88), (8, 76), (15, 62)], [(-6, 106), (14, 92), (24, 82), (40, 64)], [(-6, 106), (20, 104), (34, 96), (52, 86)]): i.solid(ribbon(pts, [15, 13, 12, 8]), 'fff0d2', 'd99a5a', 5, 2, 3)
    missile(i, 22, 32, -76, 42, 15, 5); missile(i, 80, 80, -12, 42, 15, 5)
    missile(i, 64, 38, -46, 62, 21, 6)
    return i

def stake(i, x, y, turn, l, w, light=STEEL, shade=SSH, shine=SHINE):
    i.solid(move([(0, -.36), (.5, -.36), (.54, -.5), (.64, -.5), (1, 0), (.64, .5), (.54, .5), (.5, .36), (0, .36)], x, y, turn, l, w), light, shade, 6, 0, w*.3, shine, 1.8)

def bunker():
    i = Icon(COLD, COLD2, 115); i.lines(45, 18, width=5)
    i.star(70, 70, 44, AMBER, 11, .5, 8, 6, HOT)
    for a, b in ((-74, -9), (9, 74)): plate(i, move([(a, -8), (b, -8), (b+(6 if a < 0 else 0), 0), (b, 9), (a, 9), (a-(6 if a > 0 else 0), 0)], 66, 66, -45), 3, 4, 6)
    stake(i, 20, 20, 45, 100, 34)
    dark(i, move([(-40, -25), (24, -25), (32, -17), (32, 17), (24, 25), (-40, 25)], 20, 20, 45), 6, 6, 6)
    for t in (-14, 2, 18): i.solid(move([(t-5, -15), (t+5, -15), (t+5, 15), (t-5, 15)], 20, 20, 45), AMBER, ORANGE, 4, 0, 4)
    return i

def chambered():
    i = Icon(FURY, FURY2, 116); i.rays(50, 84, 34, 30, AMBER, 7)
    i.star(50, 84, 50, ORANGE, 13, .6, 4, 6, AMBER)
    stake(i, 50, 20, 90, 80, 44, HOT, AMBER, WHITE)
    dark(i, [(14, -8), (86, -8), (86, 24), (76, 36), (24, 36), (14, 24)], 6, 5, 6)
    for x in (30, 50, 70): i.solid([(x-6, 2), (x+6, 2), (x+6, 27), (x-6, 27)], HOT, AMBER, 4.5, 2, 3)
    shell(i, 13, 56, -125, 30, 13, ink=4.5); shell(i, 88, 54, -50, 30, 13, ink=4.5)
    return i

def grapple():
    i = Icon(COLD, COLD2, 117); i.rays(60, 40, 26, 30, ORANGE, 6)
    i.ink([(-6, 106), (50, 50)], [15, 15], 1); i.stroke([(-6, 106), (50, 50)], [8, 8], AMBER, 1)
    for t in range(6): i.ink(move([(-1, -5), (4, 5)], 4+t*8, 96-t*8, -45), [2.4, 2.4], 1)
    at = lambda p: move(p, 57, 43, -45)
    for d in (1, -1): plate(i, ribbon(at([(20, d*2), (38, d*14), (32, d*36), (8, d*42), (-16, d*24)]), [17, 18, 17, 14, 0]), 4, 4, 6)
    plate(i, ribbon(at([(-20, 0), (10, 0), (44, 0)]), [16, 19, 0]), 3, 5, 6); i.solid(ring(52, 48, 9), HOT, AMBER, 5, 2, 2)
    return i

def fins(i, x, y, w, h, n=5):
    for k in range(n):
        a = x-w/2 + w*k/n; plate(i, [(a+1, y), (a+w/n-2, y), (a+w/n-2, y+h), (a+1, y+h)], 2.4, 2, 4, None)

def sink():
    i = Icon(EMBER, EMBER2, 118); i.rays(50, 48, 26, 40, ORANGE, 5)
    dark(i, [(50, 2), (94, 14), (90, 62), (50, 102), (10, 62), (6, 14)], 5, 5, 6)
    i.c.save(); i.path([(50, 10), (86, 20), (82, 59), (50, 92), (18, 59), (14, 20)]); i.c.clip(); fins(i, 50, 0, 80, 100, 7); i.c.restore()
    i.solid(ring(50, 46, 29), INKY, INKY, 5, 0, 0)
    for k in range(3):
        a = k*120; pts = [(50+math.cos(math.radians(a+t))*r, 46+math.sin(math.radians(a+t))*r) for t, r in ((0, 29), (45, 22), (95, 13), (150, 4))]; i.stroke(pts, [12, 11, 7, 1], (AMBER, ORANGE, AMBER)[k])
    i.star(50, 46, 10, HOT, 8, .6, 0, 0)
    return i

def locking():
    i = Icon(FURY, FURY2, 119); i.rays(50, 60, 28, 40, AMBER, 6)
    plate(i, ribbon([(24, 52), (24, 22), (50, 6), (76, 22), (76, 52)], [16, 16, 17, 16, 16]), 4, 5, 6)
    dark(i, [(8, 42), (92, 42), (96, 52), (92, 94), (82, 102), (18, 102), (8, 94), (4, 52)], 5, 5, 6)
    fins(i, 50, 48, 78, 48, 7)
    i.solid(ring(50, 70, 21), AMBER, ORANGE, 5, 4, 4, HOT, 2)
    i.solid([(44, 62), (50, 57), (56, 62), (54, 70), (58, 84), (42, 84), (46, 70)], INKY, INKY, 0, 0, 0)
    return i

HEART = [(50, 34), (40, 22), (22, 20), (9, 34), (12, 56), (28, 76), (50, 98), (72, 76), (88, 56), (91, 34), (78, 20), (60, 22)]

def overdrive():
    i = Icon(FURY, FURY2, 120); i.rays(50, 56, 30, 40, AMBER, 6)
    for x, t, l in ((25, -108, 34), (50, -90, 40), (75, -72, 34)):
        flame(i, *move([(10, 0)], x, 22, t)[0], t, l, 26); dark(i, move([(-14, -7), (12, -8), (12, 8), (-14, 7)], x, 26, t), 2, 2)
    i.solid(HEART, AMBER, ORANGE, 6, 7, 7, HOT, 2.6)
    plate(i, [(10, 46), (30, 40), (42, 52), (58, 52), (70, 40), (90, 46), (86, 58), (72, 56), (60, 66), (40, 66), (28, 56), (14, 58)], 2, 4, 5)
    i.star(50, 58, 21, HOT, 9, .55, 0, 5, WHITE)
    return i

def burnt_out():
    i = Icon(COLD, COLD2, 121)
    for x, y, r in ((26, 12, 12), (72, 8, 14), (50, 2, 10)): puff(i, x, y, r, '8d93a8', '565d74')
    for x, t in ((25, -108), (75, -72)): dark(i, move([(-14, -7), (12, -8), (12, 8), (-14, 7)], x, 26, t), 2, 2)
    i.solid(HEART, '4a4452', '26222f', 6, 7, 7, '7d7688', 2)
    i.ink([(50, 32), (42, 48), (57, 60), (46, 74), (52, 98)], [9, 8, 8, 5, 2], 1); i.stroke([(49, 38), (44, 48), (56, 60), (48, 72)], [0, 2.4, 2.4, 0], ORANGE, 1)
    for a, b in (((44, 48), (22, 52)), ((56, 60), (76, 50))): i.ink([a, b], [5, 0], 1)
    return i

def reboot():
    i = Icon(COLD, COLD2, 122); i.rays(50, 54, 30, 40, ORANGE, 6)
    for a in (-20, 35, 145, 200): bolt_line(i, [(50+math.cos(math.radians(a+t))*r, 55+math.sin(math.radians(a+t))*r) for t, r in ((0, 34), (9, 46), (-5, 50), (4, 68))], 8, ink=5)
    arc = [(50+math.cos(math.radians(a))*33, 57+math.sin(math.radians(a))*33) for a in range(-52, 233, 12)]
    i.solid(ribbon(arc, [18, 18], 4), AMBER, ORANGE, 7, 4, 4, HOT, 2.4)
    i.solid([(40, 2), (60, 2), (60, 54), (50, 62), (40, 54)], HOT, AMBER, 7, 5, 3, WHITE, 2)
    return i

def overheated():
    i = Icon(FURY, FURY2, 123); i.rays(66, 26, 28, 24, AMBER, 7)
    i.star(68, 26, 50, ORANGE, 11, .5, 6, 6, AMBER)
    at = lambda p: move(p, 26, 74, 40)
    flame(i, 62, 32, -50, 50, 36)
    i.solid(at([(-13, -56), (-7, -46), (0, -56), (6, -46), (13, -58), (13, -18), (22, -8), (25, 6), (18, 20), (0, 27), (-18, 20), (-25, 6), (-22, -8), (-13, -18)]), STEEL, SSH, 7, 4, 4, SHINE, 2)
    i.solid(at([(-6, -44), (6, -44), (6, -14), (15, -5), (17, 6), (11, 15), (0, 19), (-11, 15), (-17, 6), (-15, -5), (-6, -14)]), HOT, ORANGE, 4, 5, 5)
    for y in (-42, -33, -24): i.ink(at([(12, y), (24, y)]), [5, 4], 1)
    for x, y, s, t in ((30, 18, 10, 200), (88, 62, 10, 20), (14, 40, 7, 170), (72, 80, 7, 60)): i.shard(x, y, s, t, SHINE, STEEL)
    return i

def gauge(level):
    i = Icon((COLD, EMBER, FURY)[level], (COLD2, 'b04c10', AMBER)[level], 124+level); i.rays(50, 66, (14, 24, 34)[level], 44, width=(3, 5, 8)[level])
    if level == 2:
        for a, l in ((-160, 34), (-135, 42), (-112, 40), (-90, 46), (-68, 40), (-45, 42), (-20, 34)): flame(i, *move([(38, 0)], 50, 66, a)[0], a, l, 24, 4.5)
    face = [(50+math.cos(math.radians(a))*46, 68+math.sin(math.radians(a))*46) for a in range(-190, 11, 8)]
    i.solid(face, (GUN, STEEL, AMBER)[level], (GSH, SSH, ORANGE)[level], 7, 5, 5, (GRIM, SHINE, HOT)[level], 2.4)
    for k in range(5):
        a0, a1 = -180+k*36+3, -180+(k+1)*36-3; on = k < (1, 3, 5)[level]
        seg = [(50+math.cos(math.radians(a))*r, 68+math.sin(math.radians(a))*r) for r, span in ((38, (a0, (a0+a1)/2, a1)), (24, (a1, (a0+a1)/2, a0))) for a in span]
        i.flat(seg, ((AMBER,)*5, (AMBER, AMBER, ORANGE)+(ORANGE,)*2, (WHITE,)*5)[level][k] if on else '161a26')
    a = (-158, -92, -10)[level]
    i.solid(move([(-9, -6), (0, -7), (41, 0), (0, 7), (-9, 6)], 50, 68, a), (STEEL, HOT, INKY)[level], (SSH, AMBER, INKY)[level], 5, 1, 2)
    dark(i, ring(50, 68, 9), 2, 2, 5)
    dark(i, [(4, 78), (96, 78), (92, 96), (8, 96)], 0, 5, 6)
    for k in range(3): i.solid(ring(28+22*k, 87, 5.4), HOT if k <= level else '161a26', AMBER if k <= level else '161a26', 3, 1.5, 1.5)
    return i

def hot_shell():
    i = Icon(EMBER, EMBER2, 128); i.lines(0, 26, width=5)
    # the glowing images that it leaves behind
    for x, y, s, col in ((16, 52, 34, RUST), (32, 52, 39, ORANGE)):
        head = [(-.62, -.5), (-.34, -.98), (.34, -.98), (.62, -.5), (.74, .1), (.54, .6), (.2, 1), (-.2, 1), (-.54, .6), (-.74, .1)]; i.solid(move(head, x, y, 0, s), col, col, 5, 0, 0)
        i.flat(move([(-.56, -.3), (0, -.1), (0, .3), (-.3, .34), (-.6, .16)], x, y, 0, s), INKY)
    i.solid(move([(-.62, -.5), (-.34, -.98), (.34, -.98), (.62, -.5), (.74, .1), (.54, .6), (.2, 1), (-.2, 1), (-.54, .6), (-.74, .1)], 60, 52, 0, 47), AMBER, ORANGE, 7, 8, 5, HOT, 3)
    for d in (-1, 1): i.flat(move([(d*.06, .06), (d*.56, -.24), (d*.58, .1), (d*.24, .24)], 60, 52, 0, 47), INKY)
    for d in (-.18, 0, .18): i.ink(move([(d, .42), (d, .82)], 60, 52, 0, 47), [4, 4], 1)
    for p in ([(60, 6), (54, 22), (64, 30), (58, 42)], [(92, 60), (80, 66), (82, 78)]): i.ink(p, [6, 5, 4, 0][:len(p)], 1)
    return i

def shed_armour():
    i = Icon(EMBER, EMBER2, 129); i.rays(50, 48, 34, 16, AMBER, 9)
    # the breastplate splits, and light comes out of the gap
    i.star(50, 48, 60, AMBER, 12, .6, 0, 6, HOT); i.star(50, 48, 30, WHITE, 9, .6, 10, 0)
    for m, t in ((lambda p: p, -13), (mirror, 13)):
        at = lambda p: [(50+(x-50)*math.cos(math.radians(t))-(y-104)*math.sin(math.radians(t)), 104+(x-50)*math.sin(math.radians(t))+(y-104)*math.cos(math.radians(t))) for x, y in m(p)]
        plate(i, at([(43, 24), (39, 40), (45, 56), (40, 72), (45, 100), (22, 96), (12, 70), (10, 48), (2, 38), (10, 16), (24, 10), (30, 22)]), 6, 6, 7)
        i.ink(at([(42, 50), (28, 56), (12, 50)]), [4, 4, 1]); i.ink(at([(40, 68), (28, 72), (14, 68)]), [3.4, 3.4, .8]); i.ink(at([(42, 83), (30, 86), (18, 82)]), [3.4, 3.4, .8])
        i.solid(at([(16, 30), (32, 32), (33, 40), (15, 38)]), AMBER, ORANGE, 4, 0, 3)
    for x, y, s, t in ((50, 16, 8, -90), (42, 34, 5, -110), (60, 32, 5, -60)): i.shard(x, y, s, t, STEEL, SSH)
    return i

def afterburner():
    i = Icon(COLD, COLD2, 130); i.lines(135, 26, width=5)
    flame(i, 56, 44, 135, 88, 62, 6)
    for t in (.24, .42, .58): i.solid(move([(-9, 0), (0, -6*(1.6-t)), (9, 0), (0, 6*(1.6-t))], 56-t*62, 44+t*62, 135), WHITE, HOT, 0, 0, 0)
    at = lambda p: move(p, 66, 34, 135)
    dark(i, at([(-60, -20), (-14, -22), (-14, 22), (-60, 20)]), 5, 5, 6)
    plate(i, at([(-20, -22), (14, -34), (20, -30), (20, 30), (14, 34), (-20, 22)]), 5, 5, 6)
    for y in (-18, 0, 18): i.ink(at([(-16, y*.8), (0, y), (17, y*1.2)]), [1.4, 3.4, 4])
    i.solid(at([(-46, -14), (-32, -15), (-32, 15), (-46, 14)]), AMBER, ORANGE, 4.5, 0, 4)
    return i

def alarm():
    i = Icon(COLD, '4a1a10', 131); i.rays(50, 50, 18, 40, width=5)
    for m in (lambda p: p, mirror): i.solid(m([(46, 44), (-20, 0), (-20, 84)]), AMBER, AMBER, 5, 0, 0); i.flat(m([(46, 44), (-20, 22), (-20, 62)]), HOT)
    i.solid([(24, 74), (24, 38), (32, 20), (50, 12), (68, 20), (76, 38), (76, 74)], 'ff5a1f', 'b02a10', 7, 8, 4, HOT, 3)
    i.star(50, 47, 21, HOT, 8, .5, 0, 4.5, WHITE)
    dark(i, [(12, 72), (88, 72), (96, 102), (4, 102)], 4, 6, 6)
    i.solid([(20, 82), (80, 82), (82, 90), (18, 90)], AMBER, ORANGE, 4, 0, 3)
    for x in (30, 46, 62): i.flat([(x, 81), (x+7, 81), (x+1, 91), (x-6, 91)], INKY)
    return i

def shutdown():
    i = Icon('0e111b', '232a3c', 132); i.dots(50, 100, 90, '232a3c', size=2.8)
    puff(i, 78, 10, 13, '7a8094', '4a5064')
    i.ink([(20, 20), (4, 40), (14, 70), (6, 104)], [8, 7, 7, 6]); i.stroke([(20, 20), (4, 40), (14, 70), (6, 104)], [3.4, 3, 3, 3], RUST)
    helm(i, 52, 56, 45, '2f3850', '1c2233', 13, ('6d768c', '363d50', '9aa6c0'))
    i.ink([(70, 8), (60, 26), (70, 38), (58, 52), (66, 64)], [8, 7, 6, 4, 0], 1); i.ink([(60, 26), (46, 30), (40, 24)], [5, 4, 0], 1)
    i.flat([(63, 58), (73, 55), (73, 58), (64, 61)], ORANGE)
    return i

def awakened_shells():
    i = Icon(FURY, FURY2, 133); i.lines(-45, 30, AMBER, .8, 7)
    # three heavy shells side by side, out of the shoulders
    for x, y, s in ((30, 26, .86), (76, 72, .86), (56, 46, 1.12)):
        at = lambda p: move(p, x, y, -45, s)
        flame(i, *at([(-24, 0)])[0], 135, 56*s, 34*s)
        i.solid(at([(-30, -13), (0, -13), (22, -9), (42, 0), (22, 9), (0, 13), (-30, 13)]), STEEL, SSH, 6, 1, 6, SHINE, 2)
        i.solid(at([(-30, -15), (-20, -15), (-20, 15), (-30, 15)]), AMBER, ORANGE, 5, 1, 4); i.solid(at([(2, -13), (10, -12), (10, 12), (2, 13)]), ORANGE, RUST, 4, 1, 4)
    return i

def awakening():
    i = Icon(FURY, FURY2, 134); i.rays(50, 40, 34, 30, HOT, 6)
    for a, l in ((-165, 52), (-140, 60), (-90, 56), (-40, 60), (-15, 52)): flame(i, *move([(18, 0)], 50, 50, a)[0], a, l, 40, 5)
    for m in (lambda p: p, mirror):
        plate(i, m([(-8, 74), (10, 62), (34, 80), (40, 106), (-8, 106)]), 4, 6, 6)
        i.solid(m([(48, 34), (24, 12), (2, -2), (14, 28), (38, 48)]), AMBER, ORANGE, 6, 2, 4, HOT, 2.4)
    helm(i, 50, 59, 41, WHITE, HOT)
    i.solid([(41, 34), (50, 14), (59, 34), (50, 46)], ORANGE, RUST, 5, 2, 3)
    for x in (37, 63): i.star(x, 60, 19, WHITE, 4, .16, 0, 0)
    return i

ICONS = {
    'machine-strike': strike, 'machine-piston-jab': jab, 'machine-third-blow': third, 'machine-barrage': barrage, 'machine-rush': rush, 'machine-burning-rush': burning,
    'machine-launcher': launcher, 'machine-reel': reel, 'machine-hamstring': hamstring, 'machine-shock-palm': shock_palm, 'machine-pile-bunker': bunker,
    'machine-chambered': chambered, 'machine-core-shot': core_shot, 'machine-both-fists': both_fists, 'machine-missiles': missiles, 'machine-awakened-shells': awakened_shells,
    'machine-vent': vent, 'machine-meltdown': meltdown, 'machine-overdrive': overdrive, 'machine-burnt-out': burnt_out, 'machine-reboot': reboot, 'machine-sink': sink,
    'machine-attack-barrier': locking, 'machine-grapple': grapple, 'machine-afterburner': afterburner, 'machine-shed-armour': shed_armour, 'machine-hot-shell': hot_shell,
    'machine-overheated': overheated, 'machine-alarm': alarm, 'machine-warm': lambda: gauge(0), 'machine-hot': lambda: gauge(1), 'machine-glowing': lambda: gauge(2),
    'machine-shutdown': shutdown, 'machine-awakening-melee': awakening,
}

if __name__ == '__main__':
    write(ICONS)
