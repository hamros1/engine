"""The icons of the machine body's caster, ours, drawn by code. Volt and cyan on blue-black: wires, blocks and viruses. See living_weapon_melee.py for the use."""
import math
import cairo
from ink import *
from machine_melee import mirror

VOLT, VSH, PALE = 'd4ff36', '6fa312', 'f8ffd8'
CYAN, CSH, ICE = '35e2ff', '1173a6', 'd6fbff'
BODY, BOSH, RIM = '2b3860', '121a34', '6f8fe0'
DEEP, DEEP2 = '0a1026', '22386e'
SEA, SEA2 = '052430', '0d5a68'
ACID, ACID2 = '15220a', '4d7412'

BOLT = [(.25, -1), (-.55, .16), (-.08, .16), (-.3, 1), (.6, -.24), (.12, -.24), (.62, -1)]

def night(i, poly, dx=4, dy=4, ink=5.5, rim=RIM): i.solid(poly, BODY, BOSH, ink, dx, dy, rim, 1.8)

def volt(i, poly, dx=3, dy=3, ink=5.5): i.solid(poly, VOLT, VSH, ink, dx, dy, PALE, 1.8)

def cyan(i, poly, dx=3, dy=3, ink=5.5): i.solid(poly, CYAN, CSH, ink, dx, dy, ICE, 1.6)

def spark(i, pts, w, light=VOLT, core=PALE, ink=5):
    """A bolt that jumps from point to point."""
    n = len(pts); wide = [w*(1-k/(n-1)*.85) for k in range(n)]
    i.path(ribbon(pts, wide, 1)); i.c.set_source_rgb(*INK); i.c.set_line_width(ink); i.c.stroke(); i.flat(ribbon(pts, wide, 1), light); i.flat(ribbon(pts, [v*.4 for v in wide], 1), core)

def jag(i, x, y, turn, l, n=4, wild=9, seed=1):
    """The points of a bolt from a place outwards."""
    return move([(l*k/n, 0 if k == 0 else (wild if (k+seed) % 2 else -wild)*(1-k/n*.5)) for k in range(n+1)], x, y, turn)

def cable(i, pts, w=13, light=CYAN, shade=CSH, shine=ICE, steps=14, ink=6): i.solid(ribbon(pts, [w, w], steps), light, shade, ink, w*.16, w*.22, shine, w*.12)

def plug(i, x, y, turn, s, light=VOLT, shade=VSH, shine=PALE):
    at = lambda p: move(p, x, y, turn, s)
    for d in (-.45, .45): i.solid(at([(.7, d-.17), (1.7, d-.17), (1.9, d), (1.7, d+.17), (.7, d+.17)]), 'ffffff', '9fb4c8', 5, 1, 2)
    i.solid(at([(-1, -.5), (-.5, -.95), (.85, -.95), (.85, .95), (-.5, .95), (-1, .5)]), light, shade, 6, 3, 4, shine, 2)
    i.ink(at([(-.1, -.9), (-.1, .9)]), [3, 3], 1); i.ink(at([(.3, -.9), (.3, .9)]), [3, 3], 1)

def blocks(i, rows, x, y, cell, colours, ink=5):
    """A picture of square blocks. Each sign in the rows names a colour."""
    cells = [(x+c*cell, y+r*cell, s) for r, row in enumerate(rows) for c, s in enumerate(row) if s != '.']
    square = lambda a, b, k=0: [(a-k, b-k), (a+cell+k, b-k), (a+cell+k, b+cell+k), (a-k, b+cell+k)]
    for a, b, _ in cells: i.flat(square(a, b, ink/2), INKY)
    for a, b, s in cells:
        light, shade = colours[s]; i.flat(square(a, b, .1), shade); i.flat([(a, b), (a+cell*.82, b), (a+cell*.82, b+cell*.8), (a, b+cell*.8)], light)

def bits(i, spots, light=VOLT, shade=VSH):
    for x, y, s in spots: i.solid([(x-s, y-s), (x+s, y-s), (x+s, y+s), (x-s, y+s)], light, shade, 3.6, s*.4, s*.4)

def torn(i, bands, colour=None):
    """Cuts the picture in bands and moves them to the side, as a broken screen does."""
    i.surface.flush(); old = cairo.ImageSurface(cairo.FORMAT_ARGB32, S, S); c = cairo.Context(old); c.set_source_surface(i.surface); c.paint()
    for y0, y1, d in bands:
        i.c.save(); i.c.rectangle(0, y0, 100, y1-y0); i.c.clip(); i.c.set_source_rgb(*i.dark); i.c.paint()
        i.c.identity_matrix(); i.c.set_source_surface(old, d*S/100, 0); i.c.paint(); i.c.restore()

def wire():
    i = Icon(DEEP, DEEP2, 201); i.lines(-40, 24, width=5)
    for a, k in ((-85, 1), (-10, 2), (-48, 3)): spark(i, jag(i, 78, 24, a, 44, 4, 8, k), 8)
    cable(i, [(-10, 70), (10, 98), (34, 92), (30, 64), (46, 54)], 17)
    plug(i, 56, 45, -42, 20)
    i.star(86, 17, 16, PALE, 8, .4, 0, 4.5)
    return i

def long_wire():
    i = Icon(SEA, SEA2, 202); i.rays(76, 24, 24, 26, width=6)
    # a coil that rears up like a snake
    for y, r in ((88, 46), (74, 40), (60, 33)):
        hoop = [(44+math.cos(math.radians(a))*r, y+math.sin(math.radians(a))*r*.3) for a in range(0, 360, 20)]
        i.path(hoop); i.c.set_source_rgb(*INK); i.c.set_line_width(19); i.c.stroke(); i.path(hoop); i.c.set_source_rgb(*hexc(CSH)); i.c.set_line_width(12); i.c.stroke()
        i.path([(a, b-1.6) for a, b in hoop]); i.c.set_source_rgb(*hexc(CYAN)); i.c.set_line_width(7.5); i.c.stroke()
    cable(i, [(76, 62), (58, 50), (26, 40), (22, 18), (46, 12), (62, 20)], 14)
    plug(i, 68, 24, 24, 17)
    for a, k in ((-20, 1), (62, 2)): spark(i, jag(i, 86, 33, a, 34, 3, 6, k), 8)
    return i

def virus():
    i = Icon(ACID, ACID2, 203); i.rays(50, 50, 24, 40, width=5)
    blocks(i, ['1...1...1', '.1..1..1.', '..11111..', '.1111111.', '113313311', '.1331331.', '.1111111.', '..13131..', '.1.1.1.1.', '1...1...1'], 5, 0, 10, {'1': (VOLT, VSH), '3': (INKY, INKY)})
    i.flat([(38, 44), (44, 44), (44, 50), (38, 50)], CYAN); i.flat([(56, 44), (62, 44), (62, 50), (56, 50)], CYAN)
    return i

def worm():
    i = Icon(SEA, SEA2, 204); i.rays(58, 42, 24, 40, width=6)
    for x, y, r in ((-2, 52, 14), (0, 72, 18), (12, 90, 22), (34, 92, 25), (50, 78, 27)): cyan(i, ring(x, y, r), 6, 6, 6)
    # three jaws round a black throat
    for a in (-90, 30, 150):
        at = lambda p: move(p, 60, 44, a)
        cyan(i, at([(4, -25), (22, -28), (38, -16), (54, 0), (38, 16), (22, 28), (4, 25)]), 5, 5, 7)
        i.solid(at([(10, -18), (24, -18), (43, 0), (24, 18), (10, 18)]), BOSH, INKY, 4, 0, 0)
        for x, d, t in ((22, -20, 115), (34, -11, 125), (22, 20, -115), (34, 11, -125)): i.solid(at(move([(0, -4.5), (13, 0), (0, 4.5)], x, d, t)), PALE, VOLT, 3.4, 1, 1)
    i.solid(ring(60, 44, 17), INKY, INKY, 4, 0, 0); i.star(60, 44, 14, VOLT, 8, .5, 0, 0, PALE)
    return i

def overload():
    i = Icon(DEEP, DEEP2, 205); i.rays(50, 50, 30, 30, VSH, 6)
    for k in range(4):
        y = 24+k*17
        for m in (lambda p: p, mirror): cyan(i, m([(-4, y-4), (20, y-4), (20, y+4), (-4, y+4)]), 1, 2, 4.5)
    night(i, [(16, 14), (42, 10), (34, 44), (44, 52), (36, 92), (14, 88)], 4, 4, 6); night(i, [(84, 12), (68, 10), (58, 38), (66, 46), (54, 92), (86, 88)], 4, 4, 6)
    volt(i, move(BOLT, 50, 50, 8, 48, 56), 6, 3, 8)
    return i

def zero_day():
    i = Icon(ACID, 'a4d81e', 206); i.rays(50, 50, 36, 30, width=8)
    for a, k in ((-160, 1), (-128, 2), (-90, 1), (-52, 2), (-20, 1), (150, 2), (30, 1)): spark(i, jag(i, 50, 48, a, 74, 5, 9, k), 17, CYAN, 'ffffff', 6)
    skull = [(30, 10), (50, 4), (70, 10), (84, 28), (84, 54), (72, 66), (70, 90), (30, 90), (28, 66), (16, 54), (16, 28)]
    volt(i, skull, 7, 6, 8)
    for m in (lambda p: p, mirror): i.solid(m([(22, 38), (44, 48), (42, 62), (26, 60)]), INKY, INKY, 0, 0, 0); i.flat(m([(28, 45), (40, 51), (38, 58), (30, 56)]), WHITE)
    i.flat([(50, 58), (55, 70), (45, 70)], INKY)
    for x in (36, 45, 55, 64): i.ink([(x, 76), (x, 94)], [4, 4], 1)
    i.ink([(56, 4), (50, 16), (58, 24), (53, 36)], [5, 5, 4, 0], 1)
    return i

def awakened_overload():
    i = Icon(ACID, 'a4d81e', 207); i.rays(50, 50, 36, 30, width=9)
    # the bolt of Overload three times, one behind the other
    cyan(i, move(BOLT, 20, 46, 24, 38, 50), 4, 3, 8); cyan(i, move(BOLT, 82, 46, -14, 38, 50), 4, 3, 8)
    i.solid(move(BOLT, 50, 54, 5, 50, 60), WHITE, VOLT, 9, 8, 3)
    return i

def glitch():
    i = Icon(DEEP, DEEP2, 208); i.lines(0, 26, width=5)
    # a face on a broken screen, torn in bands
    cyan(i, [(28, 4), (72, 4), (88, 26), (86, 62), (66, 98), (34, 98), (14, 62), (12, 26)], 10, 6, 7)
    for m in (lambda p: p, mirror): i.solid(m([(19, 36), (45, 44), (43, 58), (24, 56)]), INKY, INKY, 0, 0, 0); i.flat(m([(27, 43), (41, 48), (39, 54), (29, 52)]), VOLT)
    i.solid([(34, 72), (66, 72), (62, 84), (38, 84)], INKY, INKY, 0, 0, 0)
    for x in (43, 50, 57): i.flat([(x-2, 72), (x+2, 72), (x+2, 84), (x-2, 84)], ICE)
    torn(i, ((16, 30, 15), (50, 66, -16), (78, 90, 13)))
    for y, x, w in ((16, 4, 26), (30, 78, 26), (50, 80, 26), (66, -4, 22), (78, 74, 30), (90, 10, 24)): volt(i, [(x, y-2.6), (x+w, y-2.6), (x+w, y+2.6), (x, y+2.6)], 0, 2, 4.5)
    return i

def cloud(i, x, y, r, light, shade, ink=6):
    lumps = [(0, 0, 1), (-.95, .2, .75), (.95, .15, .75), (-.45, -.6, .72), (.5, -.62, .7), (.1, .5, .8)]
    for a, b, k in lumps: i.path(ring(x+a*r, y+b*r, r*k)); i.c.set_source_rgb(*INK); i.c.set_line_width(ink); i.c.stroke()
    for a, b, k in lumps: i.flat(ring(x+a*r, y+b*r, r*k), shade)
    for a, b, k in lumps: i.flat(ring(x+a*r-r*.1, y+b*r-r*.14, r*k*.82), light)

def smoke():
    i = Icon(SEA, SEA2, 209); i.rays(50, 60, 20, 44, width=5)
    for x, y, r in ((20, 26, 17), (76, 20, 19), (48, 14, 16)): cloud(i, x, y, r, '4a7f8c', '24505e')
    cloud(i, 50, 60, 31, '8fc4c8', '4a7f8c'); cloud(i, 14, 90, 19, 'c6eceb', '6fa8ae'); cloud(i, 84, 92, 20, 'c6eceb', '6fa8ae')
    for m in (lambda p: p, mirror): i.solid(m([(20, 44), (46, 56), (42, 66), (26, 62)]), VOLT, VSH, 6, 0, 3, PALE, 1.8)
    return i

PUDDLE = [(-8, 78), (10, 66), (30, 70), (50, 62), (72, 69), (92, 64), (108, 78), (100, 94), (74, 92), (56, 102), (36, 93), (10, 98)]

def slick(i):
    i.solid(curve(PUDDLE, closed=True), '1b2036', '05060c', 7, 2, 7, CYAN, 2.6)
    i.flat(curve([(20, 78), (44, 72), (66, 76), (44, 82)], closed=True), CYAN); i.flat(curve([(32, 79), (46, 75), (60, 78), (46, 82)], closed=True), VOLT)

def oil():
    i = Icon(ACID, '7fae12', 210); i.rays(50, 74, 24, 36, width=6)
    slick(i)
    i.solid(curve([(50, -4), (58, 16), (76, 38), (74, 58), (50, 70), (26, 58), (24, 38), (42, 16)], closed=True), '1b2036', '05060c', 7, 5, 6, CYAN, 3)
    i.flat(curve([(36, 36), (42, 28), (40, 46), (46, 58), (34, 50)], closed=True), 'ffffff'); i.stroke([(66, 40), (66, 52), (54, 62)], [0, 5, 0], VOLT)
    for x, y, s in ((10, 44, 7), (90, 36, 8), (84, 54, 4)): i.solid(curve([(x, y-s*1.8), (x+s, y), (x, y+s), (x-s, y)], closed=True), '1b2036', '05060c', 4.5, 1, 1, CYAN, 1.4)
    return i

def oil_fire():
    i = Icon(SEA, SEA2, 211); i.rays(50, 70, 28, 34, VSH, 7)
    fire = [(4, 84), (-4, 54), (10, 62), (10, 30), (24, 46), (34, 4), (48, 32), (62, -4), (68, 36), (84, 14), (84, 50), (102, 40), (98, 84), (50, 94)]
    volt(i, fire, 5, 0, 7); i.flat(move(fire, 50*.36, 88*.36, 0, .64), CYAN); i.flat(move(fire, 50*.66, 88*.66, 0, .34), WHITE)
    i.solid(curve([(x, y*.55+44) for x, y in PUDDLE], closed=True), '1b2036', '05060c', 7, 2, 5, CYAN, 2.4)
    return i

def flash():
    i = Icon(DEEP, 'cfe8ff', 212); i.rays(50, 48, 36, 24, width=8)
    # a visor, and the light that leaves it
    night(i, [(20, 24), (34, 4), (66, 4), (80, 24), (84, 58), (70, 86), (58, 102), (42, 102), (30, 86), (16, 58)], 6, 5, 7)
    cyan(i, [(8, 34), (92, 34), (88, 58), (62, 62), (50, 56), (38, 62), (12, 58)], 0, 5, 6)
    i.star(50, 47, 64, WHITE, 4, .15, 0, 5); i.star(50, 47, 27, WHITE, 8, .5, 22, 0)
    return i

def counter():
    i = Icon(ACID, 'b9ec28', 213); i.rays(44, 56, 36, 24, width=8)
    # the enemy's blade breaks in a flash
    at = lambda p: move(p, 44, 56, -45)
    i.solid(at([(10, -15), (80, -15), (80, 15), (18, 15), (24, 5), (12, 0)]), 'c3d0ee', '5b6c9c', 7, 2, 8, WHITE, 2.4)
    i.solid(move([(6, -15), (-2, -4), (8, 4), (0, 15), (-28, 13), (-48, 0), (-28, -15)], 34, 70, -72), 'c3d0ee', '5b6c9c', 7, 2, 7, WHITE, 2.4)
    i.star(44, 54, 56, CYAN, 4, .3, 0, 6, None); i.star(44, 54, 30, VOLT, 8, .5, 22, 5, WHITE)
    spark(i, at([(16, 0), (30, -7), (38, 7), (52, -6), (74, 3)]), 10, ink=5)
    return i

def field():
    i = Icon(SEA, SEA2, 214); i.rays(50, 50, 24, 40, width=5)
    hexa = lambda x, y, r: [(x+math.cos(math.radians(60*k))*r, y+math.sin(math.radians(60*k))*r) for k in range(6)]
    i.solid(hexa(50, 50, 54), CYAN, CSH, 7, 0, 0)
    for k in range(6): a = math.radians(60*k+30); cyan(i, hexa(50+math.cos(a)*31, 50+math.sin(a)*31, 16.5), 3, 4, 4)
    volt(i, hexa(50, 50, 17), 4, 4, 5)
    i.flat([(6, 30), (22, 8), (32, 8), (12, 40)], WHITE, .75)
    return i

def firewall():
    i = Icon(DEEP, DEEP2, 215); i.rays(50, 30, 24, 30, VSH, 6)
    fire = [(-6, 56), (0, 22), (12, 38), (20, 4), (34, 32), (50, -6), (62, 30), (78, 2), (84, 34), (100, 16), (106, 56)]
    volt(i, fire, 4, 0, 7); i.flat(move(fire, 50*.4, 54*.4, 0, .6), PALE)
    for r in range(4):
        for c in range(-1, 4): x = c*36+(r % 2)*18-4; cyan(i, [(x+1, 40+r*17), (x+34, 40+r*17), (x+34, 56+r*17), (x+1, 56+r*17)], 4, 4, 4.5)
    i.solid([(28, 58), (50, 66), (46, 76), (32, 72)], INKY, INKY, 0, 0, 0); i.solid([(72, 58), (50, 66), (54, 76), (68, 72)], INKY, INKY, 0, 0, 0)
    i.flat([(33, 63), (45, 68), (43, 72), (35, 70)], VOLT); i.flat([(67, 63), (55, 68), (57, 72), (65, 70)], VOLT)
    return i

def crash():
    i = Icon(DEEP, DEEP2, 216); i.rays(50, 46, 26, 40, width=6)
    night(i, [(38, 80), (62, 80), (74, 102), (26, 102)], 4, 3)
    night(i, [(2, 6), (98, 6), (94, 84), (6, 84)], 5, 5, 7)
    cyan(i, [(11, 15), (89, 15), (86, 75), (14, 75)], 0, 6, 5)
    for y in (24, 34, 58, 68): i.flat([(14, y), (86, y), (86, y+3), (14, y+3)], CSH)
    i.star(52, 44, 40, INKY, 9, .4, 12, 0)
    for a, l in ((-150, 60), (-60, 56), (10, 60), (75, 56), (140, 60)): i.ink(jag(i, 52, 44, a, l, 4, 5), [9, 6, 4, 0], 1)
    volt(i, move(BOLT, 52, 45, 6, 20, 32), 3, 2, 5)
    for x, y, s, t in ((14, 90, 8, 140), (88, 92, 8, 40)): i.shard(x, y, s, t, ICE, CYAN)
    return i

def puppet():
    i = Icon(SEA, SEA2, 217); i.rays(50, 10, 24, 30, width=6)
    for a, b in (((30, 6), (12, 44)), ((70, 6), (88, 44)), ((44, 8), (44, 34)), ((56, 8), (56, 34))): i.ink([a, b], [7, 7], 1); i.stroke([a, b], [3, 3], VOLT, 1)
    # hangs by its wrists, the head fallen forward
    for m in (lambda p: p, mirror): night(i, m([(38, 58), (20, 66), (6, 46), (12, 40), (6, 26), (18, 30), (20, 42), (26, 52), (42, 46)]), 3, 3, 6)
    night(i, [(34, 48), (66, 48), (62, 78), (72, 108), (56, 108), (50, 90), (44, 108), (28, 108), (38, 78)], 5, 4, 6)
    night(i, curve([(36, 34), (50, 26), (64, 36), (62, 54), (50, 64), (38, 54)], closed=True), 4, 4, 6)
    for m in (lambda p: p, mirror): i.flat(m([(41, 47), (48, 51), (46, 56), (41, 53)]), VOLT)
    volt(i, [(12, -4), (88, -4), (88, 7), (58, 9), (50, 16), (42, 9), (12, 7)], 0, 4, 6)
    return i

def railgun():
    i = Icon(DEEP, DEEP2, 218); i.lines(-45, 30, width=6)
    at = lambda p: move(p, 50, 50, -45)
    volt(i, at([(-70, -10), (10, -10), (90, -22), (90, 22), (10, 10), (-70, 10)]), 0, 0, 7); i.flat(at([(-70, -5), (10, -5), (90, -12), (90, 12), (10, 5), (-70, 5)]), WHITE)
    for d in (-1, 1):
        night(i, at([(-90, d*11), (10, d*11), (20, d*20), (14, d*33), (-90, d*33)]), 5, 5, 7)
        cyan(i, at([(-60, d*17), (2, d*17), (6, d*21), (2, d*26), (-60, d*26)]), 1, 2, 4)
    for k, a in ((1, -88), (2, -2)): spark(i, jag(i, *at([(22, 0)])[0], a, 50, 4, 7, k), 9, CYAN, WHITE)
    return i

def camouflage():
    i = Icon(SEA, SEA2, 219); i.rays(50, 46, 20, 44, width=5)
    body = [(50, 4), (66, 10), (74, 28), (68, 48), (88, 62), (98, 106), (2, 106), (12, 62), (32, 48), (26, 28), (34, 10)]
    i.c.save(); i.path([(0, 0), (48, 0), (54, 24), (44, 44), (56, 66), (46, 106), (0, 106)]); i.c.clip(); night(i, body, 0, 0, 7); i.c.restore()
    i.c.save(); i.path([(48, 0), (100, 0), (100, 106), (46, 106), (56, 66), (44, 44), (54, 24)]); i.c.clip()
    i.flat(body, SEA2, .7); i.path(body); i.c.set_source_rgb(*hexc(CYAN)); i.c.set_line_width(5); i.c.set_dash([7, 5]); i.c.stroke(); i.c.set_dash([]); i.c.restore()
    i.solid([(30, 28), (48, 34), (45, 41), (32, 38)], VOLT, VSH, 4, 0, 2)
    bits(i, ((54, 14, 5), (52, 36, 4), (60, 50, 6), (56, 72, 5), (68, 80, 6), (52, 92, 5), (72, 62, 4), (80, 94, 4)), CYAN, CSH)
    return i

def awakening():
    i = Icon(ACID, 'a4d81e', 220); i.rays(50, 44, 34, 30, width=7)
    for m in (lambda p: p, mirror):
        for pts in ([(40, 24), (26, 6), (10, 10), (-8, -4)], [(32, 38), (14, 26), (6, 40), (-10, 32)], [(30, 54), (12, 52), (8, 68), (-10, 64)]): cable(i, m(pts), 12)
    night(i, [(-6, 106), (6, 80), (34, 72), (66, 72), (94, 80), (106, 106)], 3, 5, 7)
    night(i, [(50, 2), (72, 10), (82, 36), (78, 68), (50, 98), (22, 68), (18, 36), (28, 10)], 6, 5, 7, CYAN)
    i.flat([(50, 18), (66, 24), (72, 42), (68, 64), (50, 86), (32, 64), (28, 42), (34, 24)], INKY)
    for m in (lambda p: p, mirror): i.solid(m([(28, 40), (47, 50), (44, 60), (31, 54)]), VOLT, VSH, 0, 0, 2); i.star(*m([(37, 50)])[0], 24, WHITE, 4, .15, 0, 0)
    spark(i, [(50, 0), (45, 12), (55, 18), (50, 34)], 8, ink=3)
    i.stroke([(40, 74), (50, 70), (60, 74)], [0, 4, 0], CYAN)
    return i

ICONS = {
    'machine-wire': wire, 'machine-virus': virus, 'machine-overload': overload, 'machine-puppet': puppet, 'machine-glitch': glitch, 'machine-oil': oil, 'machine-oil-fire': oil_fire,
    'machine-flash': flash, 'machine-field': field, 'machine-crash': crash, 'machine-railgun': railgun, 'machine-worm': worm, 'machine-smoke': smoke, 'machine-firewall': firewall,
    'machine-camouflage': camouflage, 'machine-long-wire': long_wire, 'machine-zero-day': zero_day, 'machine-counter-hack': counter,
    'machine-awakened-overload': awakened_overload, 'machine-awakening-caster': awakening,
}

if __name__ == '__main__':
    write(ICONS)
