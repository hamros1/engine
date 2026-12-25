"""The icons of the psychic's caster, ours, drawn by code. Torn stone, violet-white light, an indigo sky. See living_weapon_melee.py for the use."""
import math, random
from ink import *

SKY, SKY2 = '120d38', '3a2b8c'
DEEP, DEEP2 = '1c0f45', '5a35a8'
STONE, STSH, STLT = 'aaa7ba', '57536f', 'e2e0ee'
LIGHT, VIO, VSH = 'efe4ff', 'b18aff', '6a3fd0'
DARK, DKSH = '221a3e', '0d0820'
SKIN, SKSH = 'f4dcd2', 'b98a98'

# Helpers that the psychic's support uses as well

def limb(points, a, b, steps=8):
    """A finger, an arm or a leg: a ribbon with round ends, a wide where it begins and b wide where it ends."""
    line = curve(points, steps); n = len(line); left = []; right = []; caps = []
    for k, (x, y) in enumerate(line):
        p, q = line[max(k-1, 0)], line[min(k+1, n-1)]; t = math.atan2(q[1]-p[1], q[0]-p[0]); w = (a + (b-a)*k/(n-1))/2
        left.append((x-math.sin(t)*w, y+math.cos(t)*w)); right.append((x+math.sin(t)*w, y-math.cos(t)*w)); caps.append((x, y, t, w))
    x, y, t, w = caps[-1]; end = [(x+math.cos(t+math.pi/2-math.pi*k/8)*w, y+math.sin(t+math.pi/2-math.pi*k/8)*w) for k in range(1, 8)]
    x, y, t, w = caps[0]; start = [(x+math.cos(t-math.pi/2-math.pi*k/8)*w, y+math.sin(t-math.pi/2-math.pi*k/8)*w) for k in range(1, 8)]
    return left + end + right[::-1] + start

def many(i, polys, light, shade, ink=5, dx=3, dy=3, shine=None, sx=1.6):
    """As solid, but several shapes become one body with one outline."""
    c = i.c
    def way(p): return p if sum(a[0]*b[1]-b[0]*a[1] for a, b in zip(p, p[1:]+p[:1])) > 0 else p[::-1]
    def path(x=0, y=0):
        c.new_path()
        for poly in polys:
            for k, p in enumerate(way(poly)): (c.move_to if k == 0 else c.line_to)(p[0]+x, p[1]+y)
            c.close_path()
    if ink: path(); c.set_source_rgb(*INK); c.set_line_width(ink); c.stroke()
    c.save(); path(); c.clip(); c.set_source_rgb(*hexc(shade)); c.paint(); path(-dx, -dy); c.set_source_rgb(*hexc(light)); c.fill()
    if shine:
        c.push_group(); c.set_source_rgb(*hexc(shine)); c.paint(); c.set_operator(cairo.OPERATOR_DEST_OUT); path(sx, sx); c.fill(); c.pop_group_to_source(); c.paint()
    c.restore()

def crack(i, points, w=3.4, glow=VIO, core=LIGHT):
    """A crack with light in it."""
    i.ink(points, [w*.8, w*2.1, w*.3], 1); i.stroke(points, [w*.3, w*1.25, 0], glow, 1); i.stroke(points, [0, w*.6, 0], core, 1)

def rock(i, x, y, r, seed, turn=0, ink=5, cracks=3, light=STONE, shade=STSH, shine=STLT, glow=VIO):
    """A piece torn out of the ground: corners, a lit face and cracks of light."""
    g = random.Random(seed); n = 9
    at = [(math.radians(turn+360*k/n+g.uniform(-12, 12)), r*g.uniform(.84, 1.1)) for k in range(n)]
    poly = [(x+math.cos(a)*l, y+math.sin(a)*l) for a, l in at]
    i.solid(poly, light, shade, ink, r*.24, r*.24)
    top = [(px, py) for px, py in poly if px-x+py-y < r*.35]
    top.sort(key=lambda p: math.atan2(p[1]-y, p[0]-x) % math.tau)
    i.c.save(); i.path(poly); i.c.clip()
    i.flat([(px*.97+x*.03, py*.97+y*.03) for px, py in top] + [(x-r*.1, y-r*.32), (x-r*.38, y+r*.02)], shine)
    i.c.restore()
    for k in range(cracks):
        a = math.radians(turn+40+360*k/max(cracks, 1)+g.uniform(-20, 20)); b = a+g.uniform(-.7, .7); c = a+g.uniform(-.3, .3)
        crack(i, [(x+math.cos(a)*r*.08, y+math.sin(a)*r*.08), (x+math.cos(b)*r*.42, y+math.sin(b)*r*.42), (x+math.cos(c)*r*.6, y+math.sin(c)*r*.6), (x+math.cos(a)*r*.93, y+math.sin(a)*r*.93)], r*.09, glow)

def chunk(i, x, y, s, turn, ink=5, light=STONE, shade=STSH, shine=STLT, glow=VIO):
    """A corner of a house, with its iron still in it."""
    for a, b in (((-.5, -.3), (-1.25, -.42)), ((-.55, .02), (-1.4, .06)), ((-.45, .34), (-1.15, .5))):
        i.solid(move(limb([a, ((a[0]+b[0])/2, (a[1]+b[1])/2-.05), b], .13, .1), x, y, turn, s), 'c98a5c', '7a4638', ink*.7, .6, .6)
    i.solid(move([(-.5, -.62), (.5, -.72), (1, -.22), (.86, .5), (.1, .74), (-.36, .52), (-.7, .3), (-.44, .08), (-.78, -.2)], x, y, turn, s), light, shade, ink, 0, 0)
    i.flat(move([(-.5, -.62), (.5, -.72), (1, -.22), (.12, -.06), (-.44, .08), (-.78, -.2)], x, y, turn, s), shine)
    i.flat(move([(.12, -.06), (1, -.22), (.86, .5), (.1, .74)], x, y, turn, s), shade)
    crack(i, move([(.12, -.06), (.02, .22), (.18, .42), (.1, .72)], x, y, turn, s), s*.1, glow)
    crack(i, move([(.12, -.06), (-.14, -.2), (-.06, -.42), (-.2, -.64)], x, y, turn, s), s*.08, glow)

def ringed(i, x, y, rx, ry, w, a, b, light, shade, ink=5, n=26):
    """Part of a flat ring, from the angle a to b, thickest in its middle."""
    pts = [(x+math.cos(math.radians(a+(b-a)*k/n))*rx, y+math.sin(math.radians(a+(b-a)*k/n))*ry) for k in range(n+1)]
    i.solid(ribbon(pts, [0, w, w*1.15, w, 0], 2), light, shade, ink, 1.4, 1.8)

def person(i, x, y, s, limbs, head, light=DARK, shade=DKSH, ink=4, shine=None, turn=0):
    """A body of limbs, each (points, width, width), in units of its own size, and a head (x, y, radius)."""
    polys = [move(limb(p, a, b), x, y, turn, s) for p, a, b in limbs] + [move(ring(*head, 14), x, y, turn, s)]
    many(i, polys, light, shade, ink, s*.06, s*.06, shine, s*.045)

def flames(i, x, y, r, turn, reach, colours, seed=1, tongues=7, wide=1.0):
    """Fire behind something round that falls along the angle turn: tongues that stream away from it."""
    g = random.Random(seed); ls = [g.uniform(.62, 1.0) for _ in range(tongues)]; ls[tongues//2] = 1.1
    for k, (col, f) in enumerate(colours):
        pts = [(r*f*.9, 0), (r*f*.6, r*f*.8*wide)]
        for t in range(tongues):
            v = 1-2*t/(tongues-1); pts += [(-r*.5-reach*ls[t]*f*(1-.45*abs(v)), v*r*f*1.02*wide)]
            if t < tongues-1: pts += [(-r*.35-reach*.24*f, (v-1/(tongues-1))*r*f*.95*wide)]
        pts += [(r*f*.6, -r*f*.8*wide)]
        poly = move(pts, x, y, turn)
        if k == 0: i.path(poly); i.c.set_source_rgb(*INK); i.c.set_line_width(6); i.c.stroke()
        i.flat(poly, col)

# The pictures

def debris():
    i = Icon(SKY, SKY2, 71); i.lines(-32, 34, width=7)
    for o in (-20, 0, 20): i.stroke([(-14+o*.5, 104+o*.8), (12+o*.4, 86+o*.7), (46+o*.3, 60+o*.6)], [0, 9 if o else 15, 0], VIO if o else LIGHT)
    chunk(i, 58, 46, 41, -32, 6)
    for x, y, s, t in ((20, 40, 8, 150), (84, 86, 8, 60), (44, 90, 6, 120), (14, 16, 5, 200)): i.shard(x, y, s, t, STLT, STSH)
    return i

def pebble():
    i = Icon(DEEP, DEEP2, 138); i.lines(-32, 12, width=3.4)
    # one stone that fits into a hand, where Debris is the corner of a house
    i.stroke([(-6, 92), (22, 74), (56, 50)], [0, 9, 14], VIO); i.stroke([(4, 86), (28, 70), (54, 52)], [0, 3, 7], LIGHT)
    rock(i, 64, 45, 20, 139, 10, 6, 1)
    return i

def awakened_debris():
    i = Icon('2a1270', 'c9a8ff', 72); i.lines(-42, 30, width=8)
    for x, y, s in ((30, 26, 26), (80, 72, 26), (58, 46, 37)):
        u, v = .743, -.669
        i.stroke([(x-u*95, y-v*95), (x-u*45, y-v*45), (x+u*8, y+v*8)], [0, s*1.1, s*1.7], INKY); i.stroke([(x-u*90, y-v*90), (x-u*45, y-v*45), (x+u*8, y+v*8)], [0, s*.85, s*1.45], VIO); i.stroke([(x-u*80, y-v*80), (x-u*40, y-v*40), (x, y)], [0, s*.5, s*.9], WHITE)
        chunk(i, x, y, s, -42, 5.5, 'cfc8ea', '6a5aa8', WHITE, 'd9b8ff')
    return i

def skyline(i, base, colour, seed):
    g = random.Random(seed); x = -4; pts = [(-4, 106)]
    while x < 104:
        w = g.uniform(6, 12); h = g.uniform(4, 15); pts += [(x, base-h), (x+w, base-h)]; x += w
    i.flat(pts+[(104, 106)], colour)

def meteor():
    i = Icon('0e0a30', '4a2fb0', 73); i.lines(128, 30, width=6)
    # the sky over a whole town
    i.flat(curve([(-20, 70), (30, 62), (64, 78), (120, 84), (120, 120), (-20, 120)], closed=True), '7a46ff'); i.flat(curve([(-20, 80), (26, 74), (58, 88), (100, 94), (100, 120), (-20, 120)], closed=True), WHITE)
    flames(i, 39, 53, 40, 131, 74, (('5a2be0', 1.2), ('ff8be4', 1.04), (LIGHT, .84), (WHITE, .6)), 12, 5, 1.0)
    rock(i, 37, 55, 34, 8, 10, 7, 0, '8b86a6', '3f3a5e', 'c9c5de')
    for p, w in (([(8, 42), (23, 47), (32, 59), (30, 72), (41, 87)], 6.4), ([(23, 47), (38, 38), (42, 24)], 5), ([(32, 59), (47, 56), (55, 65), (69, 62)], 6), ([(30, 72), (17, 75), (8, 70)], 4.4)): crack(i, p, w, 'ff8be4', WHITE)
    # the air burns before it
    ringed(i, 40, 53, 45, 45, 15, 76, 192, WHITE, 'ff8be4', 5)
    skyline(i, 103, INKY, 11)
    for x, y, s, t in ((90, 62, 9, 20), (80, 78, 7, 60), (8, 14, 8, 100), (24, 6, 5, 100)): i.shard(x, y, s, t, STLT, STSH)
    return i

def second_meteor():
    i = Icon('2a1048', 'ffcf7a', 74); i.rays(50, 70, 34, 40, width=9)
    flames(i, 50, 34, 47, 90, 60, (('b0501e', 1.12), (GOLD, 1.03), (WHITE, .9)), 6, 9, 1.05)
    rock(i, 50, 32, 42, 21, 0, 7, 6, glow='ffc061')
    # the first one, that it lands on
    i.star(50, 80, 40, WHITE, 13, .55, 0, 5, 'ffe9a8')
    rock(i, 50, 94, 20, 5, 30, 5.5, 3)
    for x, y, s, t in ((14, 82, 10, 200), (86, 82, 10, -20), (24, 96, 7, 170), (78, 97, 7, 10)): i.shard(x, y, s, t, STLT, STSH, 3.5)
    return i

def grip():
    i = Icon('170c3a', DEEP2, 75); i.rays(50, 30, 26, 34, width=6)
    # an arm that nobody sees, and somebody in it
    many(i, [limb([(64, 112), (62, 92), (58, 74)], 30, 32), curve([(28, 56), (50, 46), (80, 50), (84, 72), (66, 90), (38, 88), (26, 72)], closed=True)], VIO, VSH, 6, 5, 5, LIGHT, 2)
    person(i, 50, 54, 42, [([(0, .5), (0, .1), (0, -.3)], .4, .5), ([(-.18, -.32), (-.62, -.46), (-.94, -.98)], .2, .15), ([(.18, -.32), (.62, -.5), (.86, -1.08)], .2, .15)], (.04, -.78, .25), 'f4efff', 'b7a6d8', 5.5)
    for k, y in enumerate((53, 65, 77, 88)): i.solid(limb([(86, y+4), (62, y-3), (28+k*2.6, y+1+k*.4)], 15, 13-k*.5), VIO, VSH, 5, 2, 3.4, LIGHT, 1.6)
    i.solid(limb([(20, 88), (15, 64), (32, 45)], 17, 13), VIO, VSH, 5, 3, 3, LIGHT, 1.6)
    return i

def throw():
    i = Icon(SKY, SKY2, 76); i.lines(-12, 34, width=7)
    i.solid([(72, -6), (108, -6), (108, 108), (76, 108), (82, 82), (72, 64), (80, 44), (70, 22)], STONE, STSH, 6, 5, 4, STLT, 2)
    i.star(70, 42, 38, WHITE, 10, .5, 6, 5, LIGHT)
    for p in ([(84, 40), (92, 28), (90, 14), (100, 2)], [(84, 50), (94, 60), (92, 78), (102, 92)], [(86, 45), (96, 44), (106, 48)]): i.ink(p, [5, 4, 0], 1)
    # flung backwards, bent in the middle
    person(i, 48, 48, 44, [([(.36, -.02), (.12, .1), (-.14, .02)], .34, .3), ([(.3, -.1), (-.1, -.42), (-.6, -.46)], .16, .12), ([(.32, .1), (-.04, .42), (-.48, .52)], .16, .12), ([(-.1, -.04), (-.5, -.12), (-1.02, -.2)], .22, .14), ([(-.12, .08), (-.52, .2), (-1.0, .22)], .22, .14)], (.58, -.16, .19), LIGHT, VIO, 5.5, WHITE)
    for x, y, s, t in ((92, 16, 8, -50), (62, 86, 8, 110), (56, 10, 6, 240)): i.shard(x, y, s, t, STLT, STSH)
    return i

def gravity():
    i = Icon(DEEP, '3b2180', 77)
    for x, w, b in ((8, 10, 88), (27, 13, 62), (50, 17, 52), (73, 13, 60), (92, 10, 88)):
        i.solid([(x-w*.5, -8), (x+w*.5, -8), (x+w*.5, b-16), (x+w*.95, b-16), (x, b), (x-w*.95, b-16), (x-w*.5, b-16)], VIO if w < 15 else LIGHT, VSH if w < 15 else VIO, 5, 2.5, 0)
    i.solid([(-6, 82), (16, 86), (30, 95), (70, 95), (84, 86), (106, 82), (106, 108), (-6, 108)], STONE, STSH, 5, 0, 5, STLT, 1.6)
    for p in ([(30, 96), (22, 100), (24, 108)], [(70, 96), (80, 100), (78, 108)], [(50, 96), (52, 102), (48, 108)]): i.ink(p, [3, 3, 1], 1)
    # on hands and knees
    person(i, 50, 74, 38, [([(-.42, .02), (-.05, -.28), (.42, -.12)], .4, .36), ([(-.4, .05), (-.62, .3), (-.52, .56)], .2, .16), ([(-.24, .08), (-.24, .34), (-.3, .56)], .2, .16), ([(.42, -.04), (.28, .3), (.66, .54)], .26, .18)], (-.72, .12, .2), 'f4efff', VIO, 5.5)
    return i

def press():
    i = Icon(DEEP, 'a97cff', 78); i.rays(50, 76, 30, 20, width=8)
    i.solid([(-6, 84), (28, 78), (72, 78), (106, 84), (106, 108), (-6, 108)], STONE, STSH, 5, 0, 5)
    i.star(50, 78, 50, LIGHT, 13, .5, 0, 5, WHITE)
    for s in (1, -1): person(i, 50+s*31, 82, 34, [([(-s*.5, 0), (0, -.02), (s*.42, .1)], .24, .16), ([(s*.4, .1), (s*.6, .0), (s*.66, -.14)], .1, .07), ([(s*.4, .1), (s*.62, .1), (s*.74, .06)], .1, .07)], (s*.44, .1, .1), 'f4efff', VIO, 4.5)
    # a whole block of nothing but weight
    i.solid([(12, -8), (88, -8), (92, 58), (78, 74), (22, 74), (8, 58)], STONE, STSH, 7, 10, 0, STLT, 2.4)
    i.solid([(8, 58), (92, 58), (78, 74), (22, 74)], '6d6888', '3d3858', 4, 6, 0)
    crack(i, [(50, 58), (44, 40), (56, 24), (48, -4)], 3.6); crack(i, [(47, 44), (30, 34), (24, 18)], 2.8); crack(i, [(53, 30), (68, 24), (78, 6)], 2.8)
    for x, y, s, t in ((8, 74, 9, 200), (92, 74, 9, -20), (18, 92, 7, 160), (82, 92, 7, 20)): i.shard(x, y, s, t, STLT, STSH, 3.5)
    return i

STAND = [([(0, .1), (0, -.2), (0, -.42)], .3, .42), ([(-.08, .1), (-.2, .5), (-.26, .95)], .2, .14), ([(.08, .1), (.2, .5), (.26, .95)], .2, .14)]
SPREAD = [([(-.18, -.5), (-.5, -.36), (-.74, -.56)], .15, .11), ([(.18, -.5), (.5, -.36), (.74, -.56)], .15, .11)]

def wave():
    i = Icon('0e0a30', SKY2, 79); i.rays(50, 56, 26, 42, width=6)
    i.solid(curve([(-10, 88), (50, 78), (110, 88), (110, 112), (-10, 112)]), STONE, STSH, 5, 0, 5)
    for r, w, l, s in ((26, 7, VIO, VSH), (39, 10, LIGHT, VIO), (55, 15, WHITE, VIO)):
        ringed(i, 50, 56, r, r*.98, w, 124, 236, l, s, 5); ringed(i, 50, 56, r, r*.98, w, 56, -56, l, s, 5)
    person(i, 50, 60, 31, STAND+[([(-.18, -.5), (-.3, -.86), (-.24, -1.2)], .16, .12), ([(.18, -.5), (.3, -.86), (.24, -1.2)], .16, .12)], (0, -.82, .2), WHITE, VIO, 5)
    for x, y, s, t in ((8, 92, 11, 200), (92, 92, 11, -20), (27, 96, 8, 220), (74, 97, 8, -40)): i.shard(x, y, s, t, STLT, STSH, 3.5)
    return i

def overflow():
    i = Icon('3a1a8a', 'd9c2ff', 80); i.rays(50, 56, 34, 26, width=9)
    i.star(50, 54, 60, VSH, 16, .72, 4, 5); i.star(50, 54, 50, LIGHT, 16, .7, 10, 0, WHITE)
    i.solid([(34, -8), (66, -8), (60, 40), (74, 108), (26, 108), (40, 40)], WHITE, LIGHT, 0, 0, 0)
    for s in (1, -1): i.ink([(50+s*17, -6), (50+s*11, 40), (50+s*25, 106)], [5, 4, 5])
    for a, b in ((100, 260), (80, -80)): ringed(i, 50, 56, 45, 42, 12, a, b, VIO, VSH, 5.5)
    person(i, 50, 60, 42, STAND+[([(-.18, -.48), (-.52, -.2), (-.82, -.34)], .16, .12), ([(.18, -.48), (.52, -.2), (.82, -.34)], .16, .12)], (0, -.8, .2), ink=0)
    # the hair stands up, and light where the eyes are
    i.flat([(41, 26), (36, 8), (45, 16), (50, 0), (55, 16), (64, 8), (59, 26)], DARK)
    i.flat([(43, 25), (49, 28), (44, 30)], WHITE); i.flat([(57, 25), (51, 28), (56, 30)], WHITE)
    for x, y, s, t in ((8, 16, 9, 220), (92, 16, 9, -40), (8, 88, 9, 150), (92, 88, 9, 30)): i.shard(x, y, s, t, STLT, STSH, 3.5)
    return i

def barrier():
    i = Icon(DEEP, DEEP2, 81); i.rays(50, 44, 26, 40, width=6)
    # slabs of the ground, risen and locked together
    for x, t, h, w in ((10, 34, -6, 34), (90, 34, 6, 34), (28, 16, -3, 36), (72, 16, 3, 36), (50, 3, 0, 40)):
        s = 1 if x > 50 else -1
        i.solid([(x-w/2, 108), (x-w/2+h, t+15), (x-w*.1*s+h-w*.12, t), (x-w*.1*s+h+w*.12, t), (x+w/2+h, t+15), (x+w/2, 108)], STONE, STSH, 6, 6, 4, STLT, 2.4)
    crack(i, [(50, 104), (42, 78), (56, 56), (47, 10)], 4); crack(i, [(20, 104), (24, 76), (16, 52), (23, 26)], 3); crack(i, [(80, 104), (76, 78), (84, 54), (76, 26)], 3)
    i.star(50, 48, 30, VIO, 10, .45, 8, 5, WHITE)
    for x, y, s, t in ((20, 60, 7, 200), (82, 62, 7, -30), (68, 84, 6, 60), (34, 86, 6, 120)): i.shard(x, y, s, t, LIGHT, VIO)
    return i

def collapse():
    i = Icon(SKY, SKY2, 82); i.rays(50, 50, 28, 40, width=6)
    for k, (col, w) in enumerate(((VSH, 17), (VIO, 13), (LIGHT, 9))):
        for a in (0, 120, 240):
            pts = [(50+math.cos(math.radians(a+t*2.1+k*9))*(66-t*.36), 50+math.sin(math.radians(a+t*2.1+k*9))*(66-t*.36)) for t in range(0, 121, 12)]
            if k == 0: i.ink(pts, [0, w+6, w+3, 5], 3)
            i.stroke(pts, [0, w, w*.8, 0], col, 3)
    i.solid(ring(50, 50, 25), WHITE, WHITE, 5, 0, 0); i.flat(ring(50, 50, 21.5), INKY)
    i.stroke([(36, 58), (38, 38), (56, 34)], [0, 2.6, 0], VIO)
    for x, y, r, s in ((14, 24, 9, 1), (84, 20, 8, 2), (87, 78, 10, 3), (20, 84, 8, 4)): rock(i, x, y, r, s, 0, 4, 0)
    return i

def moon():
    i = Icon('0b0828', '33267a', 83); i.lines(110, 26, width=6)
    x, y, r = 60, 36, 50
    i.solid(ring(x, y, r+6, 40), VIO, VIO, 5, 0, 0)
    i.solid(ring(x, y, r, 40), 'fbf6ff', 'a59cc6', 5, 13, 10)
    i.c.save(); i.path(ring(x, y, r, 40)); i.c.clip()
    for a, b, s in ((36, 20, 11), (70, 8, 8), (82, 38, 13), (48, 52, 9), (26, 44, 5), (68, 70, 7), (60, 30, 4)): i.solid(curve([(a+math.cos(k*1.05)*s*(1, .86, 1.06)[k % 3], b+math.sin(k*1.05)*s*.9) for k in range(6)], closed=True), 'b9b0d6', '877db0', 2.6, -2, -2)
    i.c.restore()
    # it comes apart where it is pulled
    i.solid([(8, 56), (22, 70), (34, 72), (40, 90), (26, 84), (14, 76)], 'e6dff5', 'a59cc6', 5, 3, 3); i.solid([(6, 78), (16, 82), (18, 92), (8, 88)], 'e6dff5', 'a59cc6', 4, 2, 2)
    i.ink([(12, 52), (26, 56), (32, 66), (44, 70), (48, 86)], [2, 5, 4, 5, 2], 1)
    # one hand is enough to pull it down
    i.solid([(-6, 98), (40, 95), (106, 92), (106, 110), (-6, 110)], STSH, '37334e', 5, 0, 3)
    person(i, 77, 86, 18, STAND+[([(-.18, -.5), (-.44, -.8), (-.66, -1.6)], .22, .18), ([(.18, -.5), (.46, -.3), (.4, .1)], .2, .15)], (0, -.84, .24), DARK, DKSH, 4)
    return i

def breaking():
    i = Icon(DEEP, 'a03c8f', 84); i.rays(56, 34, 28, 26, width=7)
    # what has been held in all the time
    i.solid([(30, 44), (4, 34), (22, 26), (2, 6), (32, 12), (34, -10), (50, 6), (64, -12), (70, 8), (98, -4), (86, 20), (106, 30), (88, 38), (92, 50)], VIO, VSH, 6, 3, 3)
    i.solid([(38, 48), (22, 32), (36, 28), (32, 10), (50, 18), (60, 2), (68, 18), (86, 14), (78, 32), (90, 40), (82, 52)], WHITE, LIGHT, 0, 3, 3)
    head = [(34, 40), (28, 52), (31, 58), (20, 70), (30, 73), (29, 80), (33, 83), (30, 92), (42, 96), (50, 92), (52, 110), (88, 110), (84, 88), (93, 68), (92, 46), (84, 38), (78, 47), (70, 37), (62, 48), (52, 36), (46, 46)]
    i.solid(head, STONE, STSH, 6, 7, 4, STLT, 2)
    crack(i, [(62, 47), (68, 62), (60, 74), (72, 90)], 3.2); crack(i, [(46, 46), (52, 58), (44, 66)], 2.4)
    i.ink([(32, 56), (40, 54), (47, 57)], [2, 4.6, 0]); i.flat([(34, 61), (45, 59), (42, 65), (35, 65)], WHITE)
    for x, y, s, t in ((26, 40, 6, 190), (80, 28, 7, -50), (50, 28, 6, -100)): i.shard(x, y, s, t, STLT, STSH)
    return i

def outburst():
    i = Icon('24104f', VSH, 85); i.rays(50, 50, 30, 24, LIGHT, 7)
    i.star(50, 50, 50, VIO, 12, .5, 0, 5, LIGHT)
    for k, (a, d, l) in enumerate(((-100, 16, 40), (-58, 18, 50), (-14, 16, 40), (30, 18, 48), (72, 16, 38), (122, 18, 50), (166, 16, 40), (214, 18, 50))):
        x, y = 50+math.cos(math.radians(a))*d, 50+math.sin(math.radians(a))*d; w = l*.3
        at = lambda pts: move([(p*l, q*w) for p, q in pts], x, y, a)
        i.solid(at([(0, -.12), (.62, -.9), (.98, -.62), (1.06, .3), (.7, .9), (0, .12)]), STONE, STSH, 5, 2, 2); i.flat(at([(0, -.12), (.62, -.9), (.98, -.62), (.68, -.08)]), STLT); crack(i, at([(.68, -.08), (.8, .2), (.72, .85)]), 2)
    i.star(50, 50, 20, WHITE, 9, .5, 10, 4)
    return i

def clap():
    i = Icon(SKY, 'b18aff', 86); i.rays(50, 30, 30, 30, width=8)
    for s, col, sh, sleeve in ((-1, SKIN, SKSH, VSH), (1, 'cbb6ff', '7f5fc8', DARK)):
        m = lambda pts: [(50+s*(x-50), y) for x, y in pts]
        # held upright, a hand's breadth apart, the fingers a little fanned
        for a, b, w in (((84, 54), (90, 24), 12), ((77, 52), (80, 12), 13), ((69, 52), (69, 7), 13.5)): i.solid(limb(m([a, ((a[0]+b[0])/2+1, (a[1]+b[1])/2), b]), w, w*.8), col, sh, 5, 2.4, 1.6)
        many(i, [limb(m([(75, 56), (76, 66), (80, 82)]), 29, 24), limb(m([(62, 56), (60, 34), (59, 15)]), 14, 10)], col, sh, 5.5, 4, 3)
        i.solid(limb(m([(72, 72), (62, 62), (55, 48)]), 14, 10), col, sh, 5, 2, 2)
        i.solid(m([(66, 84), (94, 76), (112, 92), (112, 112), (70, 112)]), sleeve, DKSH, 6, 3, 4, VIO, 1.6)
    i.star(50, 34, 32, WHITE, 9, .36, 10, 5)
    return i

def shell():
    i = Icon(DEEP, DEEP2, 87); i.rays(50, 50, 26, 46, width=7)
    out = [(50+math.cos(math.radians(a))*r, 50+math.sin(math.radians(a))*r) for a, r in ((-100, 47), (-72, 45), (-38, 48), (-10, 45), (22, 48), (52, 45), (84, 47), (118, 45), (150, 48), (182, 45), (212, 48), (240, 45))]
    i.solid(out, STONE, STSH, 7, 11, 11, STLT, 3)
    gap = [(18, 44), (36, 36), (52, 42), (70, 34), (86, 44), (80, 58), (62, 54), (48, 62), (32, 56), (20, 60)]
    # stones that have locked into each other: every seam ends at the slit or at the rim
    for p in ([(36, 36), (30, 22), (34, 6)], [(52, 42), (56, 24), (50, 4)], [(70, 34), (76, 24), (84, 18)], [(56, 24), (76, 24)], [(30, 22), (12, 28)], [(32, 56), (26, 74), (14, 78)], [(48, 62), (52, 78), (46, 96)], [(62, 54), (74, 72), (84, 82)], [(26, 74), (52, 78), (74, 72)], [(80, 58), (96, 62)]):
        i.ink(p, [6.5, 7, 6], 1); i.stroke(p, [3, 3.2, 2], VIO, 1)
    i.solid(gap, INKY, INKY, 9, 0, 0); i.path(gap); i.c.set_source_rgb(*hexc(VIO)); i.c.set_line_width(2.4); i.c.stroke()
    i.flat([(28, 46), (45, 51), (40, 55), (31, 52)], WHITE); i.flat([(76, 45), (58, 50), (62, 53), (74, 51)], WHITE)
    return i

def field():
    i = Icon('2a1468', VSH, 88)
    def eight(r, t=22.5): return [(50+math.cos(math.radians(t+k*45))*r, 50+math.sin(math.radians(t+k*45))*r) for k in range(8)]
    for k, (r, l) in enumerate(((66, VSH), (54, LIGHT), (44, VIO), (34, LIGHT), (24, VIO), (15, WHITE))): i.solid(eight(r), l, VIO if l in (LIGHT, WHITE) else VSH, 5, 2, 2)
    # a blade that comes no further, and bends
    i.star(50, 50, 22, WHITE, 9, .42, 5, 4)
    i.solid(move([(0, 0), (.3, -.17), (1.4, -.2), (1.4, .2), (.3, .17)], 49, 51, -40, 62), '6a6488', DARK, 6, 0, 6, STLT, 2)
    i.ink([(56, 45), (76, 28), (100, 8)], [1, 3.4, 3.4], 1)
    return i

def orbit():
    i = Icon(SKY, SKY2, 89); i.rays(50, 50, 28, 40, width=8)
    def at(a): return (50+math.cos(math.radians(a))*46*.93+math.sin(math.radians(a))*19*.37, 50-math.cos(math.radians(a))*46*.37+math.sin(math.radians(a))*19*.93)
    def arc(a, b, w, l, s): i.solid(ribbon([at(a+(b-a)*k/24) for k in range(25)], [w*.7, w, w*.7], 2), l, s, 5.5, 1.5, 2)
    arc(180, 360, 8, VIO, VSH)
    for a, s in ((236, 61), (300, 62)): rock(i, *at(a), 10.5, s, 0, 5, 0)
    i.solid(ring(50, 50, 24, 30), LIGHT, VIO, 6, 7, 7, WHITE, 2.6); i.solid(ring(43, 41, 5, 14), WHITE, WHITE, 0, 0, 0)
    arc(0, 180, 12, WHITE, VIO)
    for a, r, s in ((4, 15, 63), (170, 15, 64), (76, 13, 65)): rock(i, *at(a), r, s, 0, 5.5, 1)
    return i

RUN = [([(-.02, .16), (.1, -.14), (.2, -.36)], .3, .38), ([(-.04, .16), (.36, .3), (.34, .72), (.52, .76)], .22, .13), ([(-.04, .16), (-.3, .5), (-.74, .58)], .22, .13), ([(.1, -.44), (-.26, -.3), (-.42, -.58)], .15, .11), ([(.26, -.42), (.42, -.12), (.74, -.26)], .15, .11)]

def blink():
    i = Icon('170c3a', DEEP2, 90); i.lines(0, 26, width=6)
    # what is still here, cut in strips that are already gone
    body = lambda x, l, s, k: person(i, x, 52, 60, RUN, (.36, -.68, .2), l, s, k)
    for k, (y, h, off) in enumerate(((0, 25, 10), (27, 17, -12), (46, 17, 12), (65, 16, -10), (83, 17, 8))):
        i.c.save(); i.c.rectangle(-20, y, 140, h); i.c.clip()
        body(50+off-20, VSH, VSH, 0); body(50+off, WHITE, VIO, 6)
        i.c.restore()
    for y, a, b in ((26, 100, 20), (45, 0, 84), (64, 100, 14), (82, 0, 80)): i.stroke([(a, y), ((a+b)/2, y), (b, y)], [3.4, 2.6, 0], LIGHT, 1)
    return i

def floating():
    i = Icon(SKY, SKY2, 91); i.rays(50, 104, 26, 30, width=8)
    i.solid(curve([(50, 91), (78, 93), (88, 97), (50, 102), (12, 97), (22, 93)], closed=True), INKY, INKY, 0, 0, 0)
    ringed(i, 50, 95, 38, 6, 5, 170, 10, LIGHT, VIO, 4)
    for x, y, r, s in ((13, 74, 11, 71), (88, 70, 12, 72), (10, 22, 7, 74), (90, 18, 8, 75)): rock(i, x, y, r, s, 0, 4.5, 1 if r > 9 else 0)
    # a coat and hair that the wind lifts from below
    i.solid([(50, 26), (66, 34), (96, 30), (84, 42), (94, 54), (68, 52), (50, 46), (32, 52), (6, 54), (16, 42), (4, 30), (34, 34)], VSH, '3a1f8a', 5.5, 2, 4, VIO, 1.8)
    i.solid([(38, 24), (28, 4), (42, 9), (48, -8), (56, 7), (70, -4), (64, 24), (50, 30)], VIO, VSH, 5.5, 3, 3, LIGHT, 1.6)
    person(i, 50, 43, 40, [([(0, .2), (0, -.1), (0, -.34)], .34, .46), ([(-.09, .2), (-.12, .6), (-.05, 1.04)], .25, .11), ([(.09, .2), (.42, .42), (.2, .78)], .25, .12), ([(-.2, -.36), (-.54, -.1), (-.86, -.26)], .18, .13), ([(.2, -.36), (.54, -.1), (.86, -.26)], .18, .13)], (0, -.66, .21), WHITE, VIO, 5.5)
    return i

def ghost():
    i = Icon('0f1238', '2f3f9a', 92); i.rays(56, 34, 26, 40, width=7)
    # the body stays behind, its head hanging
    many(i, [curve([(-10, 114), (-6, 88), (12, 78), (36, 82), (52, 114)], closed=True), curve([(20, 62), (36, 64), (40, 80), (28, 92), (12, 86), (8, 70)], closed=True)], '4a3f78', '221a3e', 6, 4, 3, VIO, 2)
    for s, pts in ((1, [(74, 46), (90, 52), (95, 34)]), (-1, [(46, 44), (24, 48), (15, 30)])):
        x, y = pts[-1]
        for a in (-150, -100, -50): i.solid(move([(0, -.3), (1, 0), (0, .3)], x, y, a+s*18, 19), LIGHT, VIO, 4.5, 1, 1)
        i.solid(limb(pts, 17, 13), LIGHT, VIO, 5.5, 3, 3, WHITE, 1.8)
    many(i, [ribbon([(62, 10), (62, 20), (61, 36), (66, 56), (72, 74), (54, 86), (32, 74)], [30, 40, 44, 36, 24, 14, 2]), [(41, 24), (30, 2), (46, 8), (52, -8), (62, 5), (76, -8), (78, 8), (94, 4), (83, 24), (62, 30)]], LIGHT, VIO, 6, 6, 4, WHITE, 2.2)
    i.flat([(43, 21), (58, 30), (56, 36), (45, 32)], INKY); i.flat([(81, 21), (66, 30), (68, 36), (79, 32)], INKY); i.flat([(47, 26), (55, 31), (52, 33)], WHITE); i.flat([(77, 26), (69, 31), (72, 33)], WHITE)
    i.flat([(46, 42), (55, 41), (62, 44), (69, 41), (78, 42), (70, 54), (62, 57), (54, 54)], INKY)
    return i

def catch():
    i = Icon(DEEP, DEEP2, 93); i.rays(14, 80, 28, 24, width=8)
    # somebody else's lance of light, stopped in the air
    at = lambda pts: move(pts, 6, 88, -42)
    i.solid(at([(-2, 0), (42, -20), (34, -7.5), (150, -8.5), (150, 8.5), (34, 7.5), (42, 20)]), WHITE, VIO, 6.5, 0, 5)
    i.ink(at([(6, 0), (26, 0), (42, 0)]), [0, 2.6, 0], 1)
    many(i, [limb([(98, 110), (88, 90), (78, 70)], 26, 24), curve([(50, 46), (68, 34), (84, 48), (88, 68), (74, 76), (57, 65)], closed=True)], SKIN, SKSH, 6, 5, 4)
    for x, y, w in ((47, 42, 15), (57, 32, 15.5), (67, 23, 15), (76, 15, 13)): i.solid(limb([(x+17, y+21), (x+7, y+7), (x+1, y+1), (x+3, y+14)], w*.85, w*.8), SKIN, SKSH, 5, 2.4, 2.4)
    i.solid(limb([(69, 74), (56, 73), (45, 62)], 15, 11), SKIN, SKSH, 5, 2.4, 2.4)
    i.solid([(76, 94), (100, 76), (116, 96), (112, 116), (86, 116)], VSH, DKSH, 6, 4, 4, VIO, 1.8)
    for x, y, s, t in ((14, 54, 7, 200), (42, 90, 7, 60), (24, 36, 5, 220)): i.shard(x, y, s, t, WHITE, VIO)
    return i

def awakening():
    i = Icon('4a22b8', LIGHT, 94); i.rays(50, 54, 34, 30, width=9)
    i.star(50, 50, 58, VIO, 15, .72, 0, 5, WHITE)
    # everything that hangs stands up
    hair = [(20, 60), (12, 36), (22, 40), (12, 8), (30, 26), (32, -6), (45, 18), (52, -10), (59, 18), (72, -6), (73, 26), (92, 8), (80, 40), (90, 36), (82, 60), (74, 50), (28, 50)]
    i.solid(hair, DARK, DKSH, 6, 4, 3, VIO, 2)
    i.solid([(26, 44), (36, 40), (42, 47), (50, 38), (58, 47), (66, 40), (75, 44), (74, 70), (62, 88), (50, 95), (38, 88), (27, 70)], SKIN, SKSH, 6, 5, 4)
    for s in (1, -1):
        m = lambda pts: [(50+s*(x-50), y) for x, y in pts]
        i.ink(m([(53, 57), (62, 51), (75, 48)]), [5, 6, 1]); i.solid(m([(56, 62), (63, 57), (74, 52), (70, 61), (62, 65)]), WHITE, LIGHT, 4, 0, -1.5)
        i.stroke(m([(68, 55), (80, 40), (82, 26)]), [6, 5, 0], WHITE)
    i.ink([(42, 82), (50, 80), (58, 82)], [1, 4, 1])
    for x, y, r, s in ((9, 80, 10, 81), (92, 78, 11, 82)): rock(i, x, y, r, s, 0, 5, 1)
    return i

ICONS = {
    'psychic-debris': debris, 'psychic-pebble': pebble, 'psychic-meteor': meteor, 'psychic-grip': grip, 'psychic-throw': throw, 'psychic-gravity': gravity, 'psychic-press': press, 'psychic-wave': wave,
    'psychic-barrier': barrier, 'psychic-ghost': ghost, 'psychic-catch': catch, 'psychic-collapse': collapse, 'psychic-swap': clap, 'psychic-breaking-point': breaking, 'psychic-outburst': outburst,
    'psychic-shell': shell, 'psychic-moon': moon, 'psychic-field': field, 'psychic-orbit': orbit, 'psychic-blink': blink, 'psychic-float': floating, 'psychic-overflow': overflow,
    'psychic-second-meteor': second_meteor, 'psychic-awakened-debris': awakened_debris, 'psychic-caster-awakening': awakening,
}

if __name__ == '__main__':
    write(ICONS)
