"""The icons of the curse user's caster, ours, drawn by code. Deep magenta and violet, paper charms and eyes. See living_weapon_melee.py for the use."""
import math
from ink import *
from curse_melee import at, bolt, chain, charm, edged, half, hand, loop, nail, skull, slit, COAL, COAL2, LILAC, VIO, VSH

MAG, MDK, PINK = 'f545b5', '8c1d7d', 'ffc4ec'
WINE, WINE2 = '2b0a35', '7a1f84'
DUSK, DUSK2 = '1d0f42', '4c2a9c'
ROSE, ROSE2 = '7d1c86', 'c93fb4'
PAPER, PSH = 'f6ecd8', 'b99fb4'

def mark():
    i = Icon('1c0a2c', '3d1450', 201)
    # must be read at 20 pixels: one eye, three thorns, one slit
    for x, l in ((22, -10), (50, 0), (78, 10)): i.solid([(x-11, 46), (x+l, 2 if l == 0 else 12), (x+11, 46)], MAG, MDK, 6, 0, 0)
    lid = curve([(3, 60), (26, 38), (50, 30), (74, 38), (97, 60), (74, 82), (50, 90), (26, 82)], 8, True)
    i.solid(lid, MAG, MDK, 7, 0, 7, PINK, 3); i.path(at(50, 60, 0, [(0, -1), (.38, 0), (0, 1), (-.38, 0)], 27, 27)); i.c.set_source_rgb(*INK); i.c.fill()
    return i

def fire(i, x, y, turn, l, w, light=MAG, shade=MDK, core=PINK):
    """A tail of fire that streams away from a point."""
    f = [(0, -.5), (.25, -.62), (.42, -.4), (.62, -.6), (.68, -.28), (1, -.22), (.78, .04), (.95, .34), (.6, .3), (.5, .62), (.3, .46), (0, .5)]
    i.solid(at(x, y, turn, f, l, w), light, shade, 6, 0, 0); i.flat(at(x, y, turn, [(a*.72, b*.52) for a, b in f], l, w), core)

def hexed():
    i = Icon(WINE, WINE2, 202); i.lines(-45, 24, width=6)
    fire(i, 44, 58, -45, 84, 60); charm(i, 36, 65, 42, 70, 45, stroke=MDK, ink=6)
    return i

def one_nail():
    i = Icon(DUSK, DUSK2, 223); i.lines(-45, 12, width=3.4)
    # one nail in flight, with a thin tail of the curse, and nothing written
    fire(i, 40, 60, 135, 62, 34); nail(i, 36, 64, 90, 10, 10, 'e8def8', '8f7fb8')
    return i

def hex_resonant():
    i = Icon(DUSK, DUSK2, 203); i.rays(50, 50, 24, 40, MAG, 4)
    # the nail strikes, and every mark answers
    for r, col in ((49, MDK), (37, MAG)): i.solid([(50+math.cos(k/28*math.tau)*r*(1.07 if k % 2 else .86), 52+math.sin(k/28*math.tau)*r*(1.07 if k % 2 else .86)) for k in range(28)], col, col, 5, 0, 0)
    i.flat(ring(50, 52, 28), DUSK); charm(i, 50, 56, 38, 66, 0, stroke=MDK, ink=6)
    nail(i, 90, 0, 50, 51, 15, 'e8def8', '8f7fb8'); i.star(50, 51, 11, WHITE, 8, .42, 5, 4)
    return i

def hex_awakened():
    i = Icon('ffd9f4', 'f08ad6', 204); i.rays(50, 50, 28, 40, WHITE, 8)
    # everything that was ever swallowed, in one whirl
    pts = [(50+math.cos(math.radians(a))*(4+a*.066), 50+math.sin(math.radians(a))*(4+a*.066)) for a in range(20, 800, 24)]
    c = i.c; body = ribbon(pts, [3, 13, 18, 21, 25, 26, 20], 4)
    i.solid(body, MAG, MDK, 6.5, 3, 3); i.stroke([(x-1.6, y-1.6) for x, y in pts], [0, 2, 3.4, 4, 4, 3, 0], PINK, 4)
    for a in (430, 545, 650): r = 4+a*.066; slit(i, 50+math.cos(math.radians(a))*r, 50+math.sin(math.radians(a))*r, 11, 8, MAG, MDK, a+90, heavy=.6)
    i.star(50, 50, 13, WHITE, 8, .45, 0, 4)
    return i

def mouth(i, open_=1):
    """A mouth as wide as the world."""
    out = curve([(-4, 48), (14, 18), (36, 2), (50, 8), (64, 2), (86, 18), (104, 48), (88, 84), (50, 100), (12, 84)], 8, True)
    ins = curve([(10, 48), (26, 24), (50, 20), (74, 24), (90, 48), (76, 76), (50, 84), (24, 76)], 8, True)
    i.solid(out, MAG, MDK, 7, 5, 6, PINK, 2.4); i.solid(ins, '240a2e', '240a2e', 5, 0, 0)
    c = i.c; c.save(); i.path(ins); c.clip()
    i.solid(curve([(50, 54), (74, 60), (78, 90), (22, 90), (26, 60)], 8, True), 'b23fd0', '6a2394', 5, 4, 4)
    for k in range(6): i.solid([(10+k*13.6, 6), (23+k*13.6, 6), (23+k*13.6, 36-abs(k-2.5)*1.2), (17+k*13.6, 40-abs(k-2.5)*1.2), (10+k*13.6, 36-abs(k-2.5)*1.2)], WHITE, PSH, 4, 2, 5)
    for k in (0, 1, 4, 5): i.solid([(12+k*13, 96), (25+k*13, 96), (24+k*13, 73), (18+k*13, 69), (12+k*13, 73)], WHITE, PSH, 4, 2, 0)
    c.restore()

def command():
    i = Icon(DUSK, DUSK2, 205); i.rays(50, 50, 26, 42, width=7); mouth(i)
    # the sign on its tongue
    i.path(at(50, 70, 0, [(-1, 0), (0, -.55), (1, 0), (0, .55)], 15, 15)); i.c.set_source_rgb(*INK); i.c.fill(); i.flat(at(50, 70, 0, [(0, -.5), (.3, 0), (0, .5), (-.3, 0)], 13, 13), PINK)
    return i

def command_broken():
    i = Icon('ffd9f4', MAG, 206); i.rays(50, 50, 32, 20, width=9); i.star(50, 48, 62, MDK, 11, .68, 5, 6)
    # whoever disobeys: the head bursts from inside
    a, b, d, e = (42, -60), (160, 34), (54, 160), (-60, 58); m = (50, 46)
    for clip, dx, dy, t in (([m, a, (-60, -60), e], -8, -6, -8), ([m, a, (160, -60), b], 8, -7, 8), ([m, b, (160, 160), d], 7, 7, -7), ([m, d, (-60, 160), e], -7, 8, 7)):
        half(i, clip, lambda: skull(i, 50, 43, 38, PAPER, PSH, MAG), dx, dy, t)
    i.star(50, 45, 25, WHITE, 8, .3, 12, 5)
    for x, y, s, t in ((10, 22, 9, 210), (90, 20, 9, 330), (92, 80, 9, 40), (8, 82, 9, 140)): i.shard(x, y, s, t, PAPER, PSH, 4)
    return i


def still():
    i = Icon(DUSK, DUSK2, 207); i.rays(50, 50, 24, 36, width=6)
    i.solid([(38, -8), (70, -8), (66, 40), (68, 66), (92, 78), (98, 94), (36, 94), (40, 46)], PAPER, PSH, 6.5, 7, 4, WHITE, 2); i.ink([(42, 84), (64, 85), (96, 87)], [2, 3.4, 2])
    # a hand out of the ground that does not let go
    i.solid([(-5, 106), (-5, 95), (20, 98), (48, 93), (74, 98), (105, 94), (105, 106)], COAL2, COAL2, 5, 0, 0)
    i.solid(curve([(2, 110), (4, 72), (6, 40), (18, 14), (32, 20), (34, 46), (30, 72), (34, 110)], 8, True), VIO, VSH, 6.5, 5, 3, LILAC, 2)
    for y, l in ((13, 76), (32, 82), (51, 79)):
        i.solid(ribbon([(20, y), (42, y-6), (62, y), (l-4, y+7)], [11, 10.5, 9.5, 7.5]), VIO, VSH, 5.5, 1, 4, LILAC, 1.4); i.solid([(l-8, y+3), (l+1, y+3), (l+2, y+21)], MAG, MDK, 4.5, 1.5, 1)
    return i


def quiet():
    i = Icon(WINE, WINE2, 208); i.rays(50, 54, 26, 40, width=6)
    i.solid([(34, 72), (66, 72), (72, 110), (28, 110)], PAPER, PSH, 6, 6, 0); hand(i, 50, 60, 37, 0, PAPER, PSH, None, 1, 6, WHITE)
    charm(i, 50, 66, 29, 50, 8, MAG, MDK, '2b0a35', 5.5); nail(i, 78, 24, 51, 60, 11, 'e8def8', '8f7fb8')
    return i

def detonate():
    i = Icon(DUSK, '7a2ab0', 209); i.rays(50, 50, 30, 30, width=8)
    i.star(50, 50, 58, MDK, 12, .66, 4, 6); i.star(50, 50, 40, PINK, 12, .6, 12, 0)
    # the mark itself, torn open
    lid = curve([(8, 52), (28, 32), (50, 24), (72, 32), (92, 52), (72, 72), (50, 80), (28, 72)], 6, True)
    for s in (1, -1):
        zig = [(50, -10), (50+s*5, 38), (50-s*4, 48), (50+s*5, 58), (50, 110)]
        half(i, [*zig, (50+s*110, 160), (50+s*110, -60)], lambda: (i.solid(lid, MAG, MDK, 7, 0, 6, PINK, 2.6), i.ink([(50, 24), (50, 52), (50, 80)], [16, 30, 16], 2), i.ink(zig, [5]*5, 1)), s*10, 0, s*12)
    i.flat([(50, -4), (55, 40), (60, 50), (55, 60), (50, 104), (45, 60), (40, 50), (45, 40)], WHITE)
    for x, y, a in ((16, 14, 225), (84, 14, 315), (86, 88, 45), (14, 88, 135)): i.shard(x, y, 10, a, MAG, MDK, 4)
    return i


def circle():
    i = Icon(WINE, WINE2, 210); i.rays(50, 50, 22, 46, width=5)
    loop(i, ring(50, 50, 40, 40), 9, MAG, MDK)
    # hooks that turn in the ring
    for k in range(3):
        a = 120*k-90; f = lambda d, r: (50+math.cos(math.radians(a+d))*r, 50+math.sin(math.radians(a+d))*r)
        i.solid(ribbon([f(0, 37), f(-22, 27), f(-62, 21), f(-116, 23)], [18, 17, 12, 0]), PINK, MAG, 5.5, 2, 3)
    i.solid(ring(50, 50, 8), WHITE, PINK, 5, 2, 2)
    return i

def silence():
    i = Icon(WINE, WINE2, 211); i.rays(50, 50, 24, 44, width=6)
    # sewn shut
    i.solid(curve([(-2, 50), (20, 26), (38, 18), (50, 25), (62, 18), (80, 26), (102, 50), (78, 76), (50, 84), (22, 76)], 8, True), VIO, VSH, 7, 4, 7, LILAC, 2.4)
    i.ink([(0, 50), (26, 47), (50, 53), (74, 47), (100, 50)], [2, 6, 7, 6, 2])
    for x in (18, 34, 50, 66, 82):
        for s in (1, -1): i.ink([(x-7*s, 33), (x, 50), (x+7*s, 67)], [6.6, 7.6, 6.6], 4)
        for s in (1, -1): i.stroke([(x-6.6*s, 34), (x, 50), (x+6.6*s, 66)], [3.4, 4, 3.4], PAPER, 4)
    return i

def wreath():
    i = Icon(DUSK, DUSK2, 212); i.rays(50, 60, 22, 40, width=5)
    f = lambda x, y, h, w, lean: (i.solid(curve([(x-w/2, y), (x-w*.42, y-h*.35), (x-w*.1+lean*.4, y-h*.62), (x+lean, y-h), (x+w*.34+lean*.3, y-h*.5), (x+w/2, y)], 6), MAG, MDK, 5.5, -2, -2), i.flat(curve([(x-w*.22, y), (x-w*.14, y-h*.3), (x+lean*.5, y-h*.6), (x+w*.2, y-h*.25), (x+w*.24, y)], 6), PINK))
    for x, h, l in ((26, 46, -6), (74, 46, 6), (42, 40, -3), (58, 40, 3)): f(x, 58, h, 22, l)
    i.solid([(36, 82), (38, 52), (44, 46), (56, 46), (62, 52), (64, 82)], COAL, COAL2, 5, 3, 2); i.solid(ring(50, 38, 10.5), COAL, COAL2, 5, 3, 2)
    for s in (1, -1): i.flat([(50+s*2, 39), (50+s*7, 36), (50+s*7, 40)], WHITE)
    for x, y, h, l in ((8, 78, 58, 4), (92, 78, 58, -4), (22, 90, 50, 3), (78, 90, 50, -3), (40, 97, 44, 1), (60, 97, 44, -1)): f(x, y+5, h, 25, l)
    return i

def domain():
    i = Icon('5a1273', 'ff7fd2', 213); i.rays(50, 40, 36, 44, width=9)
    # a black sun with an eye in it over somebody very small
    corona = lambda a, b: [(50+math.cos((k+.3)/32*math.tau)*(a if k % 2 else b), 40+math.sin((k+.3)/32*math.tau)*(a if k % 2 else b)) for k in range(32)]
    i.solid(corona(58, 45), MAG, MDK, 6, 0, 0); i.flat(corona(50, 43), WHITE); i.solid(ring(50, 40, 40, 40), '120519', '120519', 4, 0, 0)
    i.solid(curve([(12, 42), (28, 22), (50, 14), (72, 22), (88, 42), (72, 59), (50, 66), (28, 59)], 6, True), 'fff3f8', PINK, 5, 0, -5)
    i.solid(ring(50, 40, 23, 30), MAG, MDK, 5, 0, -6); i.path(at(50, 40, 0, [(0, -1), (.3, 0), (0, 1), (-.3, 0)], 24, 24)); i.c.set_source_rgb(*INK); i.c.fill()
    i.flat([(36, 30), (43, 25), (42, 33), (37, 37)], WHITE)
    i.solid([(-6, 106), (-6, 90), (24, 86), (50, 90), (76, 86), (106, 90), (106, 106)], '1a0826', '1a0826', 5, 0, 0)
    for s in (1, -1):
        for k, h in enumerate((30, 20, 12)): i.solid([(50+s*(49-k*12)-6, 98), (50+s*(46-k*12), 88-h), (50+s*(49-k*12)+6, 98)], COAL, COAL2, 4.5, 1, 0)
    i.solid([(38, 104), (43, 84), (30, 72), (33, 67), (46, 74), (54, 74), (67, 67), (70, 72), (57, 84), (62, 104)], '1a0826', '1a0826', 6, 0, 0, PINK, 1.6); i.solid(ring(50, 67, 6.5), '1a0826', '1a0826', 5, 0, 0, PINK, 1.6)
    return i

def domain_sure():
    i = Icon('ffe3f6', 'f545b5', 214); i.rays(50, 50, 34, 34, width=9)
    i.solid([(50+math.cos(k/26*math.tau)*(54 if k % 2 else 44), 50+math.sin(k/26*math.tau)*(54 if k % 2 else 44)) for k in range(26)], MDK, MDK, 6, 0, 0)
    i.solid(ring(50, 50, 40, 40), '120519', '120519', 5, 0, 0); i.solid(curve([(50, 13), (68, 28), (74, 50), (68, 72), (50, 87), (32, 72), (26, 50), (32, 28)], 6, True), MAG, MDK, 5, 6, 3, PINK, 2.2)
    i.path(at(50, 50, 0, [(0, -1), (.3, 0), (0, 1), (-.3, 0)], 31, 31)); i.c.set_source_rgb(*INK); i.c.fill()
    # nothing misses here: nails from every side
    for a in (-38, 38, 142, 218, 0, 180): d = lambda r: (50+math.cos(math.radians(a))*r, 50+math.sin(math.radians(a))*r); nail(i, *d(49), *d(11), 10, WHITE, PSH)
    i.star(50, 50, 13, WHITE, 8, .45, 0, 4)
    return i


def jackpot():
    i = Icon(WINE, 'd9379f', 215); i.rays(50, 50, 30, 38, width=8); i.star(50, 50, 60, 'ffd35a', 13, .74, 0, 6, None)
    # three times the same eye
    i.solid([(6, 20), (94, 20), (98, 26), (98, 74), (94, 80), (6, 80), (2, 74), (2, 26)], MAG, MDK, 6.5, 4, 5, PINK, 2)
    for k in range(3):
        x = 21+k*29; i.solid([(x-12.5, 28), (x+12.5, 28), (x+12.5, 72), (x-12.5, 72)], WHITE, PSH, 5, 0, 5)
        i.path(at(x, 50, 0, curve([(-1, 0), (0, -.85), (1, 0), (0, .85)], 6, True), 11, 14)); i.c.set_source_rgb(*hexc(MAG)); i.c.fill_preserve(); i.c.set_source_rgb(*INK); i.c.set_line_width(2.6); i.c.stroke()
        i.path(at(x, 50, 0, [(0, -1), (.34, 0), (0, 1), (-.34, 0)], 9.5, 9.5)); i.c.set_source_rgb(*INK); i.c.fill()
    for x, y, s in ((14, 10, 12), (88, 90, 12)): i.star(x, y, s, WHITE, 4, .25, 0, 4)
    return i

def beast():
    i = Icon(ROSE, ROSE2, 216); i.lines(12, 26, PINK, width=5)
    head = [(-10, 14), (8, 20), (4, 2), (22, 14), (26, -8), (42, 14), (58, 24), (82, 24), (98, 32), (96, 44), (80, 46), (52, 54), (46, 62), (62, 74), (84, 74), (88, 82), (72, 94), (46, 92), (34, 88), (30, 108), (-10, 108)]
    edged(i, head, '1a0b2c', MAG, 6, 6)
    i.flat([(52, 54), (80, 46), (96, 44), (84, 74), (62, 74), (46, 62)], MDK)
    for x, y, h in ((90, 43, 19), (78, 45, 15), (67, 49, 12), (57, 52, 9)): i.solid([(x-5, y-1), (x+5, y-2), (x+1, y+h)], WHITE, PSH, 3.4, 2, 0)
    for x, y, h in ((82, 76, 17), (71, 76, 13), (61, 75, 10)): i.solid([(x-5, y), (x+5, y), (x+1, y-h)], WHITE, PSH, 3.4, 2, 0)
    i.flat([(42, 34), (54, 28), (64, 34), (52, 38)], WHITE); i.flat([(92, 30), (98, 33), (96, 38), (90, 36)], MAG)
    for a in ([(20, 26), (24, 40), (18, 54)], [(8, 40), (14, 56), (8, 72)], [(28, 60), (24, 74), (28, 86)]): i.stroke(a, [0, 5, 0], '5b2a7a')
    return i

def sure_hit():
    i = Icon(DUSK, DUSK2, 217); i.rays(62, 60, 24, 40, width=6)
    for r, a, b in ((34, PAPER, PSH), (23, MAG, MDK), (12, PAPER, PSH)): i.solid(ring(62, 60, r, 36), a, b, 5.5, 3, 3)
    # it turns in the air, and hits all the same
    i.solid(ribbon([(-8, 78), (6, 44), (20, 14), (52, 4), (74, 14), (72, 34)], [6, 10, 13, 15, 15, 13]), VIO, VSH, 6, 2, 4, LILAC, 2)
    i.solid(at(70, 30, 100, [(0, -.5), (1, 0), (0, .5), (.14, 0)], 32, 34), WHITE, LILAC, 6, 3, 2); i.star(62, 62, 9, WHITE, 6, .4, 0, 3)
    return i

def shared_fate():
    i = Icon(WINE, 'a32a9c', 218); i.rays(50, 40, 26, 14, width=7)
    # two who look at each other, and one nail through both
    face = [(6, 14), (18, 3), (32, 7), (37, 20), (36, 27), (46, 40), (40, 43), (41, 49), (38, 53), (37, 61), (25, 65), (24, 72), (42, 78), (45, 108), (-10, 108), (-10, 80), (5, 72), (7, 56), (-1, 38)]
    for s, l, d, e in ((1, PAPER, PSH, MDK), (-1, '4a2a78', COAL2, MAG)):
        m = lambda pts: [(50+s*(x-50), y) for x, y in pts]; i.solid(m(face), l, d, 6.5, 4*s, 4, WHITE if s > 0 else MAG, 2.2); i.flat(m([(20, 34), (34, 28), (31, 38), (23, 40)]), e)
    nail(i, 5, 90, 101, 90, 12, MAG, MDK)
    for x in (24, 74): i.star(x, 90, 12, WHITE, 8, .42, 8, 4)
    return i

DOLL = [(38, 6), (50, 1), (62, 6), (66, 18), (60, 32), (56, 35), (98, 40), (96, 66), (68, 62), (78, 98), (22, 98), (32, 62), (4, 66), (2, 40), (44, 35), (40, 32), (34, 18)]

def decoy():
    i = Icon(DUSK, DUSK2, 219); i.rays(50, 50, 26, 40, width=6)
    # what they strike is only paper
    i.solid(move(DOLL, 12, -5, 6, 1), VSH, VSH, 0, 0, 0); i.solid(DOLL, PAPER, PSH, 6.5, 5, 5, WHITE, 2)
    i.flat([(41, 18), (48, 16), (48, 21)], INKY); i.flat([(59, 18), (52, 16), (52, 21)], INKY)
    i.flat([(34, 56), (50, 45), (66, 56), (50, 67)], MDK); i.flat([(50, 47), (56, 56), (50, 65), (44, 56)], PAPER); i.flat([(34, 74), (66, 72), (46, 82), (68, 82), (38, 94), (50, 85), (32, 82), (48, 76)], MDK)
    i.ink([(-4, 24), (12, 44), (28, 52)], [0, 2.6, 0], 2)
    return i

def paper_bomb():
    i = Icon('ffd9f4', MAG, 220); i.rays(50, 46, 30, 30, width=8)
    i.star(50, 48, 62, MDK, 11, .66, 0, 6); i.star(50, 48, 49, 'ffd35a', 11, .64, 14, 0)
    for clip, dx, dy, t in (([(-60, -60), (160, -60), (160, 36), (50, 46), (-60, 30)], 3, -5, 12), ([(-60, 30), (50, 46), (46, 160), (-60, 160)], -7, 2, 10), ([(160, 36), (50, 46), (46, 160), (160, 160)], 7, 4, -12)):
        half(i, clip, lambda: (i.solid(move(DOLL, 7, 8, 0, .86), PAPER, PSH, 6.5, 5, 5, WHITE, 2), i.path([(42, 22), (49, 24), (48, 28), (42, 27)]), i.path([(42, 22), (49, 24), (48, 28), (42, 27)]), i.c.set_source_rgb(*INK), i.c.fill(), i.flat([(58, 22), (51, 24), (52, 28), (58, 27)], INKY)), dx, dy, t)
    i.star(50, 50, 22, WHITE, 9, .42, 0, 4.5)
    return i

def paper_step():
    i = Icon(DUSK, DUSK2, 221); i.lines(-40, 26, width=6)
    # whoever was here is a butterfly of paper now
    p = lambda pts: move(pts, 53, 48, 28, .84)
    for s in (1, -1):
        m = lambda pts: p([(s*x, y) for x, y in pts])
        i.solid(m([(3, 4), (30, 8), (36, 30), (18, 42), (4, 20)]), MAG, MDK, 6, 4, 4, PINK, 2); i.ink(m([(4, 8), (18, 20), (26, 34)]), [2, 2.4, 0], 1)
        i.solid(m([(2, -4), (14, -40), (44, -48), (54, -26), (44, 4), (14, 8)]), PAPER, PSH, 6.5, 5, 5, WHITE, 2); i.ink(m([(3, 0), (24, -22), (48, -44)]), [2, 2.6, 0], 1)
        i.flat(m([(26, -30), (38, -37), (42, -26), (32, -22)]), MDK); i.flat(m([(26, -10), (40, -14), (38, -3), (24, -2)]), MDK)
        i.ink(m([(1, -14), (6, -28), (3, -38)]), [3, 3, 0])
    i.solid(p([(0, -18), (5, -8), (4, 18), (0, 30), (-4, 18), (-5, -8)]), COAL, COAL2, 5, 1, 1)
    for x, y, t in ((12, 90, -30), (30, 96, 15), (8, 68, 40)): i.solid(at(x, y, t, [(-1, -.6), (1, -.6), (1, .6), (-1, .6)], 8, 8), PAPER, PSH, 4.5, 1, 2)
    return i

def awakening():
    i = Icon('ffe3f6', 'f58ad8', 222); i.rays(50, 50, 30, 38, width=8)
    hair = [(18, 108), (-2, 92), (8, 76), (-8, 58), (8, 46), (-6, 22), (12, 26), (8, -4), (28, 10), (38, -10), (50, 6), (62, -10), (72, 10), (92, -4), (88, 26), (106, 22), (92, 46), (108, 58), (92, 76), (102, 92), (82, 108)]
    edged(i, move(hair, 4, 4, 0, .92), '2a0f45', MAG, 7, 6)
    i.solid([(20, 44), (32, 30), (68, 30), (80, 44), (77, 70), (62, 92), (50, 99), (38, 92), (23, 70)], PAPER, PSH, 5.5, 8, 3)
    i.flat([(16, 54), (22, 26), (50, 16), (78, 26), (84, 54), (72, 40), (28, 40)], '2a0f45')
    for s in (1, -1): i.solid([(50+s*13, 62), (50+s*20, 50), (50+s*32, 47), (50+s*29, 60), (50+s*20, 65)], MAG, MDK, 5, 0, -3); i.star(50+s*22, 56, 7, WHITE, 4, .3, 0, 0)
    i.ink([(38, 84), (50, 88), (62, 84)], [1, 3.4, 1])
    charm(i, 50, 36, 23, 62, 0, 'fff6e0', PSH, MDK, 5.5)
    return i

ICONS = {
    'curse-mark': mark, 'curse-hex': hexed, 'curse-nail': one_nail, 'curse-hex-resonant': hex_resonant, 'curse-hex-awakened': hex_awakened, 'curse-command': command, 'curse-command-broken': command_broken, 'curse-detonate': detonate,
    'curse-still': still, 'curse-quiet': quiet, 'curse-silence': silence, 'curse-circle': circle, 'curse-wreath': wreath, 'curse-domain': domain, 'curse-domain-sure': domain_sure,
    'curse-jackpot': jackpot, 'curse-beast': beast, 'curse-sure-hit': sure_hit, 'curse-shared-fate': shared_fate, 'curse-decoy': decoy, 'curse-paper-bomb': paper_bomb, 'curse-paper-step': paper_step,
    'curse-awakening-caster': awakening,
}

if __name__ == '__main__':
    write(ICONS)
