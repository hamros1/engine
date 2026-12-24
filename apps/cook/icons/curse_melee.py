"""The icons of the curse user's melee, ours, drawn by code. Black and violet, white cuts, black lightning with a crimson edge.
Shapes that the other two specs of the curse user also use are here. See living_weapon_melee.py for the use."""
import math
from ink import *

VIO, VSH, LILAC = '9a5cf0', '4d2599', 'dcc4ff'
COAL, COAL2, CRIM = '2b1c47', '0f0819', 'ff2f4e'
NOCT, NOCT2 = '160c2c', '3f2375'
DUSK, DUSK2 = '4b2596', '7c49d6'
SMOKE, SMOKE2 = '1c2044', '3b4687'
STRAW, STSH = 'e8c37a', 'a3713a'

# Shapes that several icons use.

def at(x, y, turn, poly, l=1, w=1): return move([(a*l, b*w) for a, b in poly], x, y, turn)

def edged(i, poly, fill=COAL2, edge=CRIM, w=5, ink=5):
    """A black shape with a burning edge."""
    c = i.c; i.path(poly); c.set_source_rgb(*INK); c.set_line_width(w+ink); c.stroke()
    i.path(poly); c.set_source_rgb(*hexc(edge)); c.set_line_width(w); c.stroke(); i.flat(poly, fill)

def bolt(i, pts, widths, edge=CRIM, w=4.5, fill=COAL2): edged(i, ribbon(pts, widths, 1), fill, edge, w)

def katana(i, x0, y0, x1, y1, w, light='f4f0ff', shade='8e86b8', hilt=True, wrap=VIO):
    """From the hilt to the point. Half of the blade is dark, and the edge is white."""
    a = math.degrees(math.atan2(y1-y0, x1-x0)); l = math.hypot(x1-x0, y1-y0)
    if hilt:
        i.solid(at(x0, y0, a, [(-34, -.36), (0, -.36), (0, .36), (-34, .36), (-37, 0)], 1, w), COAL, COAL2, 5, 0, 3)
        for k in (-28, -19, -10): i.flat(at(x0, y0, a, [(k-4, 0), (k, -.3), (k+4, 0), (k, .3)], 1, w), wrap)
    i.solid(at(x0, y0, a, [(0, -.5), (.84, -.5), (1, .42), (.5, .54), (0, .5)], l, w), shade, shade, 6, 0, 0)
    i.flat(at(x0, y0, a, [(0, -.02), (.5, .06), (.86, -.1), (1, .42), (.5, .54), (0, .5)], l, w), light)
    i.flat(at(x0, y0, a, [(0, .22), (.5, .3), (.98, .34), (1, .42), (.5, .54), (0, .5)], l, w), WHITE)
    if hilt: i.solid(at(x0, y0, a, [(-3, -.95), (3, -.95), (3, .95), (-3, .95)], 1, w), wrap, VSH, 5, 1, 1)

def loop(i, line, t, light, shade):
    """A closed or open band drawn along a line: a link of a chain, a ring."""
    c = i.c
    for col, w, o in ((INK, t+5.5, 0), (hexc(shade), t, 0), (hexc(light), t*.52, -t*.13)):
        i.path([(x+o, y+o) for x, y in line]); c.set_source_rgb(*col); c.set_line_width(w); c.stroke()

def link(i, x, y, turn, l, w, t, light=VIO, shade=VSH):
    r = w/2; pts = [(l/2-r+math.cos(math.radians(a))*r, math.sin(math.radians(a))*r) for a in range(-90, 91, 18)]
    loop(i, move(pts+[(-p, -q) for p, q in pts], x, y, turn), t, light, shade)

def chain(i, x0, y0, x1, y1, size=1, light=VIO, shade=VSH, flip=0):
    """Links in turn from the front and from the side."""
    d = math.hypot(x1-x0, y1-y0); a = math.degrees(math.atan2(y1-y0, x1-x0)); n = max(1, round(d/(15*size)))
    spots = [(x0+(x1-x0)*(k+.5)/n, y0+(y1-y0)*(k+.5)/n) for k in range(n)]
    for k, (x, y) in enumerate(spots):
        if (k+flip) % 2 == 0: link(i, x, y, a, 23*size, 13*size, 5.4*size, light, shade)
    for k, (x, y) in enumerate(spots):
        if (k+flip) % 2: i.solid(at(x, y, a, [(-1, -.5), (-.8, -1), (.8, -1), (1, -.5), (1, .5), (.8, 1), (-.8, 1), (-1, .5)], 11.5*size, 3.4*size), light, shade, 5, 1, 1.6)

def spearhead(i, x, y, turn, s, light='f4f0ff', shade='8e86b8'):
    i.solid(at(x, y, turn, [(-.25, -.2), (0, -.62), (1, 0), (0, .62), (-.25, .2)], s, s), light, shade, 6, 0, 0)
    i.flat(at(x, y, turn, [(-.25, 0), (1, 0), (0, .62), (-.25, .2)], s, s), shade)

def charm(i, x, y, w, h, turn, paper='f3ead6', shade='b9a893', stroke=INKY, ink=5):
    """A slip of paper with a slit eye, thorns and a jagged line, which is no writing."""
    p = lambda poly: at(x, y, turn, poly, w/2, h/2)
    i.solid(p([(-1, -.88), (-.7, -1), (.7, -1), (1, -.88), (1, 1), (-1, 1)]), paper, shade, ink, w*.1, h*.05)
    for k in (-.5, 0, .5): i.flat(p([(k-.2, -.86), (k+.2, -.86), (k, -.56)]), stroke)
    i.flat(p([(-.84, -.14), (-.3, -.42), (.3, -.42), (.84, -.14), (.3, .14), (-.3, .14)]), stroke)
    i.flat(p([(0, -.4), (.26, -.14), (0, .12), (-.26, -.14)]), paper)
    i.flat(p([(-.6, .3), (.66, .26), (-.1, .5), (.66, .54), (-.2, .92), (.12, .66), (-.62, .6), (.04, .4)]), stroke)

def nail(i, x0, y0, x1, y1, w, light='cfc8e6', shade='6c6494'):
    """From the head to the point."""
    a = math.degrees(math.atan2(y1-y0, x1-x0)); l = math.hypot(x1-x0, y1-y0)
    i.solid(at(x0, y0, a, [(0, -.5), (.7, -.42), (1, 0), (.7, .42), (0, .5)], l, w), light, shade, 6, 0, w*.4)
    i.solid(at(x0, y0, a, [(-.5, -1.1), (.25, -1.25), (.25, 1.25), (-.5, 1.1)], w, w), light, shade, 6, 1.5, 3)

def fist(i, x, y, s, light, shade, shine=None):
    """A fist that comes at whoever looks."""
    m = lambda pts: [(x+a*s, y+b*s) for a, b in pts]
    i.solid(m([(-1, -.5), (-.8, -.86), (.8, -.8), (1, -.4), (1, .5), (.6, .95), (-.6, .95), (-1, .5)]), light, shade, 6, 4, 5)
    for k in range(4):
        a = -1.02+k*.51; t = (-.98, -1.08, -1.04, -.9)[k]
        i.solid(m([(a, t+.2), (a+.1, t), (a+.42, t), (a+.51, t+.2), (a+.5, .18), (a+.38, .34), (a+.12, .34), (a, .18)]), light, shade, 4.6, 2.4, 6, shine, 1.4)
    i.solid(m([(-1.06, .22), (-.7, .1), (.3, .26), (.5, .5), (.3, .74), (-.5, .74), (-1.04, .7)]), light, shade, 5, 3, 4, shine, 1.4)

def hand(i, x, y, s, turn, light, shade, claw=None, spread=1, ink=5, shine=None):
    """An open hand with the fingers upwards; claw is the colour of the nails."""
    p = lambda pts: move(pts, x, y, turn, s)
    for bx, by, a, l, w in ((-.62, .3, -58, 1.05, .36), (-.5, -.35, -20, 1.2, .3), (-.17, -.5, -6, 1.42, .32), (.17, -.48, 7, 1.32, .31), (.48, -.32, 21, 1.05, .27)):
        a = math.radians(a*spread-90); ex, ey = bx+math.cos(a)*l, by+math.sin(a)*l; b = a+(.28 if bx < 0 else -.28)*(1 if claw else .3)
        tx, ty = bx+math.cos(a)*l*.55, by+math.sin(a)*l*.55; fx, fy = tx+math.cos(b)*l*.5, ty+math.sin(b)*l*.5
        i.solid(p(ribbon([(bx, by+.2), (tx, ty), (fx, fy)], [w*1.1, w*1.05, w*(.5 if claw else .85)])), light, shade, ink, 1.6, 1.6, shine, 1.2)
        if claw: i.solid(p([(fx-math.sin(b)*w*.42, fy+math.cos(b)*w*.42), (fx+math.cos(b)*w*2, fy+math.sin(b)*w*2), (fx+math.sin(b)*w*.42, fy-math.cos(b)*w*.42)]), claw, claw, ink*.8, 0, 0)
    i.solid(p(curve([(-.62, -.42), (0, -.62), (.6, -.38), (.62, .3), (.36, .8), (-.36, .8), (-.7, .3)], 8, True)), light, shade, ink, 3, 4, shine, 1.4)
    i.flat(p(curve([(-.5, -.36), (0, -.52), (.48, -.34), (.48, .2), (.2, .5), (-.3, .5), (-.52, .2)], 8, True)), light)

def skull(i, x, y, s, light=BONE, shade=BSH, glow=CRIM):
    m = lambda pts: [(x+a*s, y+b*s) for a, b in pts]
    i.solid(m([(-.55, .5), (.55, .5), (.5, 1.08), (.24, 1.2), (-.24, 1.2), (-.5, 1.08)]), light, shade, 6, 4, 4)
    i.solid(m(curve([(0, -1.05), (.62, -.88), (.96, -.32), (.86, .22), (.62, .46), (.5, .76), (-.5, .76), (-.62, .46), (-.86, .22), (-.96, -.32), (-.62, -.88)], 8, True)), light, shade, 6, 6, 5, WHITE, 1.8)
    for k in (1, -1):
        i.flat(m([(k*.14, .1), (k*.3, -.26), (k*.74, -.36), (k*.7, .12), (k*.4, .28)]), COAL2)
        if glow: i.flat(m([(k*.28, .06), (k*.42, -.12), (k*.6, -.14), (k*.52, .08)]), glow)
    i.flat(m([(0, .2), (.14, .46), (0, .4), (-.14, .46)]), COAL2)
    for k in (-.36, -.18, 0, .18, .36): i.ink(m([(k, .62), (k, .84), (k*.96, 1.06)]), [2.6, 2.6, 1])
    i.ink(m([(-.52, .8), (0, .86), (.52, .8)]), [1, 2.6, 1])

def half(i, clip, draw, dx, dy, turn=0):
    """Draws the part of something that lies inside clip, moved away."""
    c = i.c; c.save(); c.translate(50+dx, 50+dy); c.rotate(math.radians(turn)); c.translate(-50, -50); i.path(clip); c.clip(); draw(); c.restore()

def slit(i, x, y, w, h, iris, shade, turn=0, white='fff3e6', wsh='cbb0bd', heavy=1, round=False):
    """An eye that is not a person's. With round, it is one."""
    lid = curve([(-1, .1), (-.45, -.66), (.2, -.76), (1, -.1), (.4, .62), (-.4, .62)], closed=True)
    i.solid(move(lid, x, y, turn, w, h), white, wsh, 6*heavy, 0, -4*heavy)
    i.c.save(); i.path(move(lid, x, y, turn, w, h)); i.c.clip()
    i.solid(ring(x, y, h*.68), iris, shade, 3.4*heavy, 0, -h*.16)
    if round: i.path(ring(x, y, h*.27))
    else: i.path(at(x, y, turn, [(0, -.64), (.2, 0), (0, .64), (-.2, 0)], h, h))
    i.c.set_source_rgb(*INK); i.c.fill(); i.c.restore()
    i.flat(move([(-1, -.6), (.2, -1), (.9, -.2), (-.4, .5)], x-h*.3, y-h*.3, 0, h*.17), WHITE)
    i.ink(move([(-1.16, .24), (-.45, -.7), (.2, -.82), (1.2, -.18)], x, y, turn, w, h), [1, 6*heavy, 7*heavy, 1])

def gash(i, x0, y0, x1, y1, w, edge=VIO, ink=4.5):
    """A cut of white light."""
    l = [(x0, y0), ((x0+x1)/2, (y0+y1)/2), (x1, y1)]
    i.solid(ribbon(l, [0, w, 0], 8), edge, edge, ink, 0, 0); i.stroke(l, [0, w*.62, 0], WHITE)

# The melee.

def cut():
    i = Icon(NOCT, NOCT2, 101); i.lines(-40, 24, width=6)
    # the whole sweep of the blade as one white moon
    arc = [(40+math.cos(math.radians(a))*46, 58+math.sin(math.radians(a))*46) for a in range(-150, 75, 15)]
    i.solid(ribbon(arc, [0, 14, 27, 34, 30, 17, 0]), VIO, VSH, 6, 0, 0); i.stroke([(x+2.5, y-2) for x, y in arc[1:-1]], [0, 10, 20, 26, 22, 11, 0], WHITE)
    katana(i, 24, 80, 97, 7, 15)
    for x, y, s, t in ((12, 44, 8, 200), (62, 92, 8, 80), (88, 88, 5, 60)): i.shard(x, y, s, t, WHITE, VIO)
    return i

def hundred():
    i = Icon('f1e9ff', 'b48cff', 126); i.rays(50, 50, 30, 30, width=7)
    # one body, and a rain of cuts
    body(i)
    for k, (x0, y0, x1, y1) in enumerate(((-8, 26, 92, -4), (4, 58, 108, 20), (-10, 76, 70, 40), (22, 104, 110, 52), (-8, 104, 44, 78), (40, 116, 112, 86), (8, 8, 60, -8))):
        gash(i, x0, y0, x1, y1, (8, 11, 7, 9, 7, 8, 5)[k], CRIM, 4)
    katana(i, 112, 104, 34, 22, 13, hilt=False)
    return i

def second():
    i = Icon(NOCT, NOCT2, 102); i.rays(38, 58, 26, 30, width=6)
    # the same blow a second time: the fist, and behind it the one that comes late
    for k, (x, y, s) in enumerate(((74, 26, 26), (62, 38, 28))): fist(i, x, y, s, (VSH, VIO)[k], ('2b1360', VSH)[k])
    fist(i, 40, 60, 33, 'f0dcd2', 'a98298', WHITE)
    for a in (150, 175, 200, 115): i.shard(40+math.cos(math.radians(a))*43, 60+math.sin(math.radians(a))*43, 7, a, WHITE, VIO)
    return i

def spark():
    i = Icon(DUSK, DUSK2, 103); i.rays(50, 50, 26, 26, LILAC, 6)
    # one great bolt of black
    edged(i, [(66, -12), (106, -12), (72, 34), (94, 34), (16, 112), (40, 58), (14, 60)], w=7, ink=6)
    i.stroke([(84, -6), (52, 42), (72, 43), (36, 84)], [0, 5, 4, 0], WHITE, 1)
    for p in ([(20, 44), (8, 34), (14, 28), (-6, 14)], [(82, 58), (92, 66), (86, 74), (106, 88)]): bolt(i, p, [10, 7, 6, 0], w=4)
    return i

def tense():
    i = Icon(NOCT, NOCT2, 104); i.rays(50, 50, 30, 46, VIO, 4)
    # the moment before: a ring that closes round one point
    for r, w, col, sh, a0 in ((45, 10, VSH, '2b1360', 20), (30, 9, VIO, VSH, 200)):
        for k in range(3): i.solid(ribbon([(50+math.cos(math.radians(a0+k*120+a))*r, 50+math.sin(math.radians(a0+k*120+a))*r) for a in range(0, 91, 15)], [2, w, w, w]), col, sh, 5, 1.5, 1.5)
    for a in (0, 90, 180, 270): i.solid(at(50+math.cos(math.radians(a))*47, 50+math.sin(math.radians(a))*47, a+180, [(0, -.5), (1, 0), (0, .5)], 24, 13), WHITE, LILAC, 5, 0, 2)
    edged(i, [(56, 34), (45, 48), (54, 49), (43, 67), (62, 47), (52, 46), (62, 34)], w=5)
    return i

def early():
    i = Icon(SMOKE, SMOKE2, 105); i.lines(75, 14, width=4)
    # the bolt has broken, and both halves are grey
    for pts, w in (([(76, -8), (46, 26), (62, 34), (46, 46)], [27, 19, 20, 15]), ([(56, 62), (38, 74), (50, 80), (24, 112)], [15, 19, 16, 0])):
        i.solid(ribbon(pts, w, 1), '9a96b4', '4c4868', 6, 4, 3, 'd9d6ea', 1.6)
    for x, y, s, t in ((26, 48, 12, 190), (78, 54, 13, 10), (30, 62, 7, 160), (70, 68, 8, 40), (72, 44, 6, -20)): i.shard(x, y, s, t, '9a96b4', '4c4868', 4)
    i.stroke([(8, 52), (40, 56), (60, 50), (94, 58)], [0, 3.4, 3.4, 0], WHITE, 1)
    return i

def spark_awakened():
    i = Icon('f1e9ff', 'a274ff', 106); i.rays(50, 50, 30, 34, width=8)
    arms_ = []
    for k in range(5):
        a = math.radians(72*k-62); f = lambda along, side: (50+math.cos(a)*along-math.sin(a)*side, 50+math.sin(a)*along+math.cos(a)*side)
        arms_.append([f(0, -15), f(38, -21), f(34, -7), f(74, -8), f(42, 20), f(45, 6), f(0, 15)])
    c = i.c
    for extra, col in ((11, INK), (4.5, hexc(CRIM)), (0, hexc(COAL2))):
        for poly in arms_:
            i.path(poly); c.set_source_rgb(*col)
            if extra: c.set_line_width(extra); c.stroke_preserve()
            c.fill()
    i.star(50, 50, 23, WHITE, 9, .5, 10, 4.5)
    return i


def ruin():
    i = Icon('b48cff', '8a4ae6', 107); i.lines(90, 26, 'e6d6ff', width=7)
    # a hand out of the sky that crushes everything under it
    i.solid([(-5, 106), (-5, 92), (18, 86), (34, 95), (50, 88), (66, 95), (84, 86), (105, 92), (105, 106)], VSH, '2b1360', 6, 0, 5)
    fingers = [([(22, 20), (6, 40), (8, 62)], 16, (13, 92)), ([(34, 28), (24, 54), (30, 72)], 17, (36, 100)), ([(52, 32), (52, 58), (52, 74)], 17, (53, 104)), ([(68, 28), (80, 52), (76, 70)], 17, (71, 98)), ([(80, 14), (98, 34), (97, 54)], 15, (91, 82))]
    for pts, w, tip in fingers:
        x, y = pts[2]; edged(i, [(x-w*.42, y-2), (x+w*.42, y-2), tip], CRIM, CRIM, 0, 6); edged(i, ribbon(pts, [w*1.15, w, w*.82]), COAL2, CRIM, 4, 5)
    edged(i, [(24, -20), (76, -20), (76, -4), (92, 8), (84, 34), (60, 46), (38, 44), (16, 28), (12, 10), (26, -4)], COAL2, CRIM, 4, 5)
    for pts, w, tip in fingers: i.stroke([(x-2, y) for x, y in pts], [0, 4, 0], VSH)
    i.stroke([(26, 14), (40, 30), (60, 32), (78, 16)], [0, 5, 5, 0], VSH)
    return i


def execute():
    i = Icon(NOCT, '8a45f5', 108); i.rays(50, 46, 36, 14, width=9)
    # the head falls apart in two halves, and the light of the cut stands between them
    i.solid([(38, -10), (78, -10), (70, 50), (62, 110), (22, 110), (32, 50)], CRIM, CRIM, 6, 0, 0)
    zig = [(58, -60), (54, 4), (47, 22), (53, 38), (47, 56), (52, 72), (45, 100), (42, 160)]
    for s in (1, -1): half(i, [*zig, (50+s*110, 160), (50+s*110, -60)], lambda: (skull(i, 50, 45, 43), i.ink(zig, [6]*8, 1)), s*14, (3, -3)[s > 0], s*15)
    i.solid([(66, -20), (58, 46), (36, 120), (45, 46)], WHITE, WHITE, 4, 0, 0)
    for x, y, s, t in ((50, 90, 9, 110), (66, 8, 8, -70), (38, 10, 7, 230)): i.shard(x, y, s, t, BONE, BSH, 4)
    return i

def body(i, light=COAL, shade=COAL2):
    i.solid([(4, 108), (8, 66), (22, 50), (42, 44), (42, 36), (58, 36), (58, 44), (78, 50), (92, 66), (96, 108)], light, shade, 6, 6, 4, VIO, 2)
    i.solid(curve([(50, 4), (66, 12), (68, 28), (58, 42), (50, 45), (42, 42), (32, 28), (34, 12)], closed=True), light, shade, 6, 5, 3, VIO, 2)
    for s in (1, -1): i.flat([(50+s*4, 27), (50+s*13, 23), (50+s*12, 28)], WHITE)

def dead():
    i = Icon('8a55e0', 'c9a8ff', 109); i.rays(50, 40, 26, 36, width=7)
    # already in slices, and still standing
    lines = [((-10, 30), (110, 8)), ((-10, 34), (110, 62)), ((-10, 88), (110, 60)), ((-10, 90), (110, 108))]
    edges = [((-10, -30), (110, -30))]+lines+[((-10, 150), (110, 150))]
    for k in range(5): half(i, [*edges[k], *edges[k+1][::-1]], lambda: body(i), (5, -4, 4, -5, 4)[k], (-3, 0, 1, 2, 4)[k])
    for (x0, y0), (x1, y1) in lines: gash(i, x0, y0, x1, y1+1, 9, CRIM, 3.6)
    return i

def execute_point():
    i = Icon('f1e9ff', 'b48cff', 110); i.rays(46, 32, 30, 20, width=9)
    edged(i, move(curve([(0, -1.05), (.62, -.88), (.96, -.32), (.86, .22), (.62, .46), (.5, 1.1), (.24, 1.22), (-.24, 1.22), (-.5, 1.1), (-.62, .46), (-.86, .22), (-.96, -.32), (-.62, -.88)], 6, True), 50, 48, 0, 45), w=7, ink=6)
    skull(i, 50, 48, 45, '3a2662', COAL2, None)
    for k in (1, -1): i.flat([(50+k*8, 56), (50+k*17, 42), (50+k*31, 38), (50+k*28, 54)], WHITE)
    for pts in ([(48, 28), (28, 24), (24, 14), (2, 12)], [(48, 28), (52, 52), (46, 64), (54, 84), (50, 106)], [(48, 28), (70, 32), (76, 26), (98, 34)]):
        i.flat(ribbon(pts, [11, 8, 6, 3, 0], 1), CRIM); i.flat(ribbon(pts, [5, 3.4, 2.4, 1, 0], 1), WHITE)
    katana(i, 116, -56, 48, 30, 19, hilt=False); i.star(48, 28, 20, WHITE, 8, .36, 0, 4.5)
    return i

def death_point():
    i = Icon(NOCT, NOCT2, 111); i.rays(50, 50, 20, 40, width=6)
    # the eye that sees where a thing dies: every line runs into one point
    slit(i, 50, 52, 47, 34, VIO, VSH, 0, round=True)
    for a in ((50, 52, 8, 2), (50, 52, 94, -2), (50, 52, 106, 78), (50, 52, 40, 106), (50, 52, -6, 82)):
        x0, y0, x1, y1 = a; m = ((x0+x1)/2+5, (y0+y1)/2-4); i.ink([(x0, y0), m, (x1, y1)], [6.5, 6.5, 4], 2); i.flat(ribbon([(x0, y0), m, (x1, y1)], [3.4, 3.4, 2], 2), WHITE)
    i.solid(ring(50, 52, 8), CRIM, CRIM, 4.5, 0, 0); i.flat(ring(50, 52, 3.6), WHITE)
    return i

def sheathe():
    i = Icon(SMOKE, SMOKE2, 112); i.lines(-45, 26, width=5)
    i.solid([(-10, 96), (4, 110), (62, 54), (46, 38)], COAL, COAL2, 6, -4, -5, VIO, 2)
    for t in (.3, .66): i.solid([(-10+56*t, 96-58*t), (4+58*t, 110-56*t), (12+58*t, 102-56*t), (-2+56*t, 88-58*t)], VIO, VSH, 4.5, 1, 1)
    i.solid([(50, 36), (64, 50), (74, 40), (60, 26)], WHITE, LILAC, 6, 2, 2)
    i.solid([(84, 0), (100, 16), (120, -4), (104, -20)], COAL, COAL2, 6, 0, 3)
    i.solid(move([(-4, -20), (4, -20), (4, 20), (-4, 20)], 72, 28, -45), VIO, VSH, 6, 2, 2)
    i.solid(move([(0, -8), (40, -8), (40, 8), (0, 8)], 75, 25, -45), COAL, COAL2, 6, 0, 3)
    for k in (9, 21): i.flat(move([(k-6, 0), (k, -6), (k+6, 0), (k, 6)], 75, 25, -45), VIO)
    i.star(58, 40, 30, WHITE, 4, .16, 0, 4)
    return i

def hook_chain():
    i = Icon(NOCT, NOCT2, 113); i.lines(40, 24, width=6)
    chain(i, -8, 4, 56, 56, 1.25); spearhead(i, 60, 60, 40, 42)
    for s in (1, -1): i.solid(at(62, 62, 40, [(0, s*.3), (-.1, s*1.0), (-1.1, s*1.35), (-.5, s*.75), (-.4, s*.2)], 20, 20), 'f4f0ff', '8e86b8', 5, 1, 2)
    for x, y, s, t in ((84, 40, 8, 40), (50, 90, 8, 40), (86, 18, 5, 40)): i.shard(x, y, s, t, WHITE, VIO)
    return i

def two_chains():
    i = Icon(SMOKE, SMOKE2, 114); i.rays(50, 46, 26, 26, width=6)
    chain(i, 104, 106, 42, 34, 1.1, '8d92d8', '444a90'); chain(i, -4, 106, 58, 34, 1.1)
    for x, a, l, sh in ((40, -131, 'c9ccf4', '6a70b4'), (60, -49, 'f4f0ff', '8e86b8')): spearhead(i, x, 41, a, 36, l, sh)
    return i

def seal():
    i = Icon(NOCT, NOCT2, 115); i.rays(50, 74, 24, 40, width=6)
    # the ground opens its seal, and chains come up out of it
    c = i.c; c.save(); c.translate(50, 78); c.scale(1, .42)
    for r, col, w in ((50, INK, 16), (50, hexc(VIO), 7), (32, INK, 11), (32, hexc(LILAC), 5)): c.new_path(); c.arc(0, 0, r, 0, math.tau); c.set_source_rgb(*col); c.set_line_width(w); c.stroke()
    c.restore()
    for x0, x1, y1 in ((16, 34, -8), (84, 66, -8)): chain(i, x0, 76, x1, y1, 1.0)
    charm(i, 50, 48, 34, 62, 0, stroke='4a1a7c', ink=6)
    return i

def bound():
    i = Icon(SMOKE, SMOKE2, 116); i.rays(50, 40, 22, 34, width=6); body(i)
    chain(i, -4, 48, 104, 96, 1.1); chain(i, 104, 48, -4, 96, 1.1)
    link(i, 50, 72, 0, 26, 24, 8, LILAC, VIO)
    return i

def arms(i, light, shade, wrap, wsh, shine):
    """Forearms crossed before the face."""
    for s in (1, -1):
        m = lambda pts: [(50+s*(x-50), y) for x, y in pts]
        i.solid(m([(-6, 108), (24, 108), (76, 42), (62, 24), (52, 26)]), light, shade, 6.5, 4*s, 5, shine, 2)
        i.solid(m([(58, 30), (56, 12), (66, 0), (84, 4), (92, 18), (86, 34), (74, 42)]), light, shade, 6, 4*s, 5, shine, 2)
        for x in (64, 72, 80): i.ink(m([(x-3, 5+(x-64)*.1), (x, 13), (x-1, 19)]), [1, 3, 1])
        for t in (.2, .42, .64, .84): i.solid(m([(-2+56*t, 104-78*t), (6+56*t, 97-78*t), (36+42*t, 105-66*t), (28+42*t, 112-66*t)]), wrap, wsh, 4, 1.5, 2)

def guard():
    i = Icon(NOCT, '5a2fb0', 117); i.rays(50, 48, 26, 30, width=6); arms(i, '4a3380', COAL, VIO, VSH, LILAC)
    return i

def grudge():
    i = Icon('3a0f3d', '8a2ad0', 118); i.rays(50, 40, 28, 30, width=7)
    # pain has woken it: a horned face made of black fire, with the arms before it
    face = [(50, 100), (24, 88), (12, 62), (18, 44), (4, 34), (-2, 4), (18, 24), (32, 28), (36, 10), (50, 22), (64, 10), (68, 28), (82, 24), (102, 4), (96, 34), (82, 44), (88, 62), (76, 88)]
    edged(i, face, COAL2, CRIM, 6, 6)
    for s in (1, -1): i.solid([(50+s*8, 54), (50+s*34, 36), (50+s*30, 54), (50+s*17, 60)], WHITE, LILAC, 0, 0, -2)
    i.flat([(24, 70), (38, 66), (50, 70), (62, 66), (76, 70), (68, 90), (50, 97), (32, 90)], CRIM)
    for k in range(5): i.flat([(27+k*10, 67), (37+k*9.4, 67), (32+k*9.6, 81)], WHITE)
    for k in range(4): i.flat([(33+k*9, 91+(3 if k in (1, 2) else 0)), (41+k*9, 91+(3 if k in (1, 2) else 0)), (37+k*9, 80)], WHITE)
    return i

def cursed_blade():
    i = Icon(NOCT, NOCT2, 119); i.rays(50, 40, 24, 34, width=6)
    fl = curve([(50, -14), (62, 10), (72, 4), (72, 26), (86, 24), (78, 48), (90, 56), (70, 76), (30, 76), (10, 56), (22, 48), (14, 24), (28, 26), (28, 4), (38, 10)], 6, True)
    i.solid(fl, VIO, VSH, 6, 0, 0, LILAC, 2.2); i.flat(move(fl, 14, 14, 0, .72), COAL2)
    i.solid([(50, -4), (61, 12), (59, 74), (41, 74), (39, 12)], COAL, COAL2, 6, 0, 0); i.flat([(50, -4), (61, 12), (59, 74), (54, 74), (55, 14)], WHITE); i.flat([(50, -4), (39, 12), (41, 74), (45, 74), (45, 14)], LILAC)
    for y in (18, 36, 54): i.flat([(50, y), (54, y+7), (50, y+14), (46, y+7)], CRIM)
    i.solid([(20, 70), (50, 76), (80, 70), (76, 82), (50, 86), (24, 82)], VIO, VSH, 6, 2, 3, LILAC, 1.6); i.solid([(44, 85), (56, 85), (55, 108), (45, 108)], COAL, COAL2, 5, 2, 0)
    return i

def straw_doll():
    i = Icon(NOCT, NOCT2, 120); i.rays(52, 52, 24, 36, VIO, 5)
    for pts, w in (([(50, 54), (24, 50), (2, 40)], [22, 18, 20]), ([(50, 54), (76, 50), (98, 40)], [22, 18, 20]), ([(46, 60), (36, 82), (28, 106)], [24, 19, 22]), ([(54, 60), (64, 82), (72, 106)], [24, 19, 22])): i.solid(ribbon(pts, w), STRAW, STSH, 6, 3, 4)
    i.solid([(34, 40), (66, 40), (68, 72), (32, 72)], STRAW, STSH, 6, 5, 5); i.solid(curve([(50, 0), (66, 6), (70, 24), (60, 40), (40, 40), (30, 24), (34, 6)], closed=True), STRAW, STSH, 6, 5, 5, 'fff0c4', 1.8)
    for a in ([(40, 6), (38, 20), (43, 34)], [(52, 4), (53, 18), (51, 32)], [(62, 8), (61, 22), (57, 34)], [(40, 60), (38, 80), (32, 98)], [(60, 60), (62, 80), (68, 98)], [(12, 42), (24, 48), (36, 50)], [(88, 42), (76, 48), (64, 50)]): i.ink(a, [0, 2.2, 0])
    for x0, x1, y in ((38, 62, 40), (33, 67, 70)): i.solid([(x0-3, y-4), (x1+3, y-4), (x1+3, y+4), (x0-3, y+4)], CRIM, '8c1838', 5, 0, 2)
    nail(i, 92, 6, 50, 58, 13); i.star(49, 58, 13, WHITE, 8, .4, 0, 3.5)
    return i

def seven():
    i = Icon(SMOKE, SMOKE2, 121); i.rays(63, 62, 24, 26, width=6)
    # a line in ten parts, and the blade falls where seven meet three
    for k in range(10):
        x = 2+k*9.6+(5 if k > 6 else -3); i.solid([(x, 54), (x+9.6, 54), (x+9.6, 78), (x, 78)], VIO if k < 7 else CRIM, VSH if k < 7 else '8c1838', 5, 1, 5, LILAC if k < 7 else 'ffb0b8', 1.4)
    i.solid([(48, -12), (84, -12), (84, 26), (67, 62), (48, 34)], 'f4f0ff', '8e86b8', 6.5, 0, 0); i.flat([(60, -12), (84, -12), (84, 26), (67, 62), (60, 34)], WHITE); i.ink([(60, -12), (60, 34), (67, 58)], [2.6, 2.6, 0], 1)
    i.star(67, 66, 25, WHITE, 8, .34, 0, 4.5); 
    return i

def own_flesh():
    i = Icon(NOCT, NOCT2, 122); i.rays(52, 54, 24, 34, VIO, 5)
    i.solid([(-8, 70), (22, 60), (58, 62), (108, 54), (108, 92), (60, 90), (22, 96), (-8, 104)], 'f0dcd2', 'a98298', 6, 0, 9, WHITE, 2)
    bolt(i, [(50, 74), (28, 66), (22, 76), (-4, 74)], [9, 7, 6, 0], w=3.6); bolt(i, [(54, 74), (76, 68), (82, 78), (104, 70)], [9, 7, 6, 0], w=3.6)
    i.solid([(38, -2), (42, 30), (47, 74), (57, 74), (62, 30), (66, -2)], 'cfc8e6', '6c6494', 6, 6, 0, WHITE, 1.8); i.solid([(26, -8), (78, -8), (76, 9), (28, 9)], 'cfc8e6', '6c6494', 6, 3, 5)
    i.star(52, 74, 17, CRIM, 9, .45, 5, 4.5, WHITE)
    return i

def small_circle():
    i = Icon(DUSK, DUSK2, 123); i.rays(50, 80, 26, 46, NOCT, 7)
    c = i.c; c.save(); c.translate(50, 80); c.scale(1, .34); c.new_path(); c.arc(0, 0, 44, 0, math.tau); c.set_source_rgb(*hexc('ece2ff')); c.fill_preserve(); c.restore()
    c.set_source_rgb(*INK); c.set_line_width(12); c.stroke_preserve(); c.set_source_rgb(1, 1, 1); c.set_line_width(5.5); c.stroke()
    # somebody low over the sword, and what comes up from the ground stops at the ring
    i.solid([(30, 86), (22, 78), (34, 62), (30, 46), (44, 32), (58, 34), (68, 50), (66, 62), (80, 78), (72, 88), (60, 72), (46, 72), (38, 88)], COAL, COAL2, 6, 5, 4, LILAC, 2)
    i.solid(curve([(54, 12), (66, 16), (68, 28), (58, 37), (46, 32), (44, 18)], closed=True), COAL, COAL2, 6, 4, 3, LILAC, 2); i.flat([(56, 26), (66, 23), (64, 28)], WHITE)
    katana(i, 32, 52, 92, 42, 8)
    for x, h, l in ((3, 34, 5), (97, 36, -5), (12, 20, 3), (89, 18, -3)): i.solid([(x-9, 104), (x+l, 100-h), (x+9, 104)], CRIM, '8c1838', 5, 2, 0)
    return i

def marked_step():
    i = Icon(SMOKE, SMOKE2, 124); i.lines(135, 30, width=6)
    loop(i, ring(88, 12, 10), 6, 'f4f0ff', '8e86b8')
    i.solid(move([(12, -5), (44, -5), (44, 5), (12, 5)], 92, 8, 135), COAL, COAL2, 6, 1, 2)
    i.solid([(66, 34), (72, 58), (10, 90), (42, 28)], 'f4f0ff', '8e86b8', 6.5, 0, 0); i.flat([(66, 34), (72, 58), (10, 90)], '8e86b8'); i.ink([(66, 34), (40, 60), (12, 88)], [2.6, 2.6, 0], 1)
    charm(i, 80, 58, 20, 46, -24, stroke='6a1fb0', ink=5)
    i.star(16, 84, 20, WHITE, 4, .2, 45, 4)
    return i

def awakening():
    i = Icon('f1e9ff', 'b48cff', 125); i.rays(50, 50, 30, 38, width=8); i.rays(50, 50, 12, 42, CRIM, 4)
    hair = [(20, 74), (6, 78), (12, 60), (-4, 52), (10, 42), (-2, 22), (16, 24), (14, 2), (32, 12), (42, -8), (54, 8), (72, -6), (72, 12), (92, 6), (86, 26), (104, 28), (90, 44), (104, 58), (88, 62), (94, 80), (78, 74)]
    edged(i, hair, COAL2, CRIM, 5.5, 6)
    i.solid([(22, 40), (34, 28), (50, 36), (66, 28), (78, 40), (76, 68), (62, 90), (50, 98), (38, 90), (24, 68)], 'f0dcd2', 'a98298', 5, 8, 2)
    i.flat([(16, 48), (22, 26), (38, 18), (62, 18), (78, 26), (84, 48), (72, 42), (66, 54), (56, 40), (48, 56), (40, 40), (30, 52), (26, 42)], COAL2)
    for s in (1, -1): i.solid([(50+s*5, 64), (50+s*24, 52), (50+s*25, 60), (50+s*14, 68)], WHITE, CRIM, 4.5, 0, -3)
    i.flat([(36, 80), (50, 77), (66, 74), (58, 86), (46, 87)], COAL2); i.flat([(40, 80), (50, 78.5), (62, 76.5), (57, 81), (46, 82.5)], WHITE)
    return i

ICONS = {
    'curse-cut': cut, 'curse-hundred': hundred, 'curse-second': second, 'curse-spark': spark, 'curse-tense': tense, 'curse-early': early, 'curse-spark-awakened': spark_awakened, 'curse-ruin': ruin,
    'curse-execute': execute, 'curse-execute-point': execute_point, 'curse-death-point': death_point, 'curse-dead': dead, 'curse-sheathe': sheathe, 'curse-chain': hook_chain, 'curse-two-chains': two_chains,
    'curse-seal': seal, 'curse-bound': bound, 'curse-guard': guard, 'curse-grudge': grudge, 'curse-blade': cursed_blade, 'curse-doll': straw_doll, 'curse-seven': seven,
    'curse-own-flesh': own_flesh, 'curse-small-circle': small_circle, 'curse-marked-step': marked_step, 'curse-awakening-melee': awakening,
}

if __name__ == '__main__':
    write(ICONS)
