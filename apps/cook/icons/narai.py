"""The icons of Narai, the boss that learns, ours, drawn by code. Bone, mint and night. See living_weapon_melee.py for the use."""
import math
from ink import *
from psychic_caster import limb, many, person, STAND

NIGHT2, SEA = '0a1220', '1c4450'
DEEP, DEEP2 = '0d1f2e', '1f6660'
RED = 'e8344a'
DARK, DKSH = '1b2636', '0a0f1a'

def mask(i, x, y, s, eyes=MINT, ink=5):
    """The smooth face that has seen everything once already."""
    at = lambda pts: move(pts, x, y, 0, s)
    for k in (1, -1): i.solid(at([(k*.42, -.62), (k*.86, -1.05), (k*.74, -1.62), (k*1.3, -1.0), (k*1.06, -.36), (k*.72, -.1)]), BONE, BSH, ink, s*.1*k, s*.08, WHITE, s*.05)
    i.solid(at([(0, -.98), (.5, -.86), (.8, -.4), (.72, .24), (.4, .76), (0, 1.12), (-.4, .76), (-.72, .24), (-.8, -.4), (-.5, -.86)]), BONE, BSH, ink, s*.16, s*.12, WHITE, s*.06)
    for k in (1, -1): i.solid(at([(k*.12, .06), (k*.66, -.24), (k*.58, .12), (k*.3, .24)]), eyes, MSH if eyes == MINT else 'ff9a3a', ink*.8, 0, -s*.05)
    i.ink(at([(0, -.98), (.04, -.6), (-.05, -.3), (0, -.06)]), [s*.02, s*.09, s*.07, 0])

def long_arms():
    i = Icon(NIGHT2, SEA, 141); i.rays(84, 16, 28, 20, width=7)
    many(i, [[(66, 50), (68, 28), (84, 18), (104, 22), (112, 60), (84, 60)]], DARK, DKSH, 6, 4, 4, MINT, 1.6); mask(i, 84, 20, 13, ink=4)
    # one arm that has already arrived, joint after joint
    line = [(96, 48), (88, 68), (72, 76), (56, 68)]; w = [13, 17, 22]
    for k in range(3):
        (a, b), (c, d) = line[k], line[k+1]; t = math.degrees(math.atan2(d-b, c-a)); l = math.hypot(c-a, d-b)
        i.solid(move([(-.1, -.5), (.2, -.36), (.75, -.5), (1.12, -.62), (1.12, .62), (.75, .5), (.2, .36), (-.1, .5)], a, b, t, l, w[k]), BONE, BSH, 5.5, 2, 5, WHITE, 1.6)
    # a hand that is nothing but reach
    for (a, b), (c, d), (e, f), q in (((46, 46), (50, 26), (34, -2), 14), ((38, 48), (28, 28), (6, 6), 15), ((32, 56), (12, 46), (-10, 42), 15), ((34, 66), (18, 72), (0, 88), 15), ((48, 72), (46, 88), (26, 104), 14)):
        i.solid(limb([(a, b), ((a+c)/2, (b+d)/2), (c, d)], q, q*.8), BONE, BSH, 6, 3, 4, WHITE, 1.8)
        t = math.degrees(math.atan2(f-d, e-c)); l = math.hypot(e-c, f-d); i.solid(move([(-.12, -.5), (.35, -.46), (1, 0), (.35, .3), (-.12, .5)], c, d, t, l, q*1.1), MINT, MSH, 5.5, 2, 4, GLOW, 1.6)
    i.solid(curve([(48, 42), (58, 58), (54, 74), (38, 74), (28, 62), (32, 48)], closed=True), BONE, BSH, 6, 5, 5, WHITE, 2)
    i.ink([(38, 50), (42, 60), (40, 70)], [0, 3, 0]); i.ink([(46, 48), (49, 59), (48, 70)], [0, 3, 0])
    return i

def spears():
    i = Icon(DEEP, DEEP2, 142); i.rays(50, 100, 26, 30, width=7)
    i.star(50, 100, 46, MINT, 13, .6, 0, 5, GLOW)
    for x0, x1, y1, w in ((26, 0, 34, 12), (74, 100, 34, 12), (38, 24, 6, 14), (62, 76, 6, 14), (50, 50, -6, 18)):
        d = math.degrees(math.atan2(y1-108, x1-x0)); l = math.hypot(x1-x0, y1-108)
        i.solid(move([(0, -.24), (l*.55, -.2), (l*.46, -1.0), (l*.62, -.78), (l, 0), (l*.62, .78), (l*.46, 1.0), (l*.55, .2), (0, .24)], x0, 108, d, 1, w), BONE, BSH, 6, 0, 0, WHITE, 1.6)
        i.flat(move([(l*.56, 0), (l, 0), (l*.62, .78), (l*.5, .9), (l*.56, .3)], x0, 108, d, 1, w), BSH); i.ink(move([(l*.55, 0), (l*.7, 0), (l*.9, 0)], x0, 108, d), [2.4, 2, 0], 1)
        i.solid(move([(l*.4, -.34), (l*.47, -.34), (l*.47, .34), (l*.4, .34)], x0, 108, d, 1, w), MINT, MSH, 4, 1, 1)
    for x, h in ((4, 12), (24, 16), (43, 12), (60, 13), (78, 16), (97, 12)): i.solid([(x-14, 110), (x-8, 102-h*.4), (x+1, 106-h), (x+10, 102-h*.3), (x+14, 110)], DARK, DKSH, 4.5, 3, 2, MINT, 1.4)
    return i

def cross():
    i = Icon(NIGHT2, MSH, 143); i.rays(50, 40, 34, 30, width=8)
    i.solid(ring(50, 40, 37, 40), DEEP2, DEEP2, 0, 0, 0); i.solid(ring(50, 40, 30, 40), MSH, MSH, 0, 0, 0)
    c = [(39, -10), (61, -10), (57, 31), (106, 26), (106, 54), (57, 49), (64, 104), (36, 104), (43, 49), (-6, 54), (-6, 26), (43, 31)]
    i.solid(c, MINT, MSH, 7, 3, 3); i.flat([(50+(x-50)*(.62 if abs(x-50) < 20 else 1), 40+(y-40)*(.6 if abs(y-40) < 20 else 1)) for x, y in c], GLOW); i.flat([(50+(x-50)*(.32 if abs(x-50) < 20 else 1), 40+(y-40)*(.3 if abs(y-40) < 20 else 1)) for x, y in c], WHITE)
    i.star(50, 40, 25, WHITE, 8, .5, 0, 0)
    i.solid([(-6, 90), (10, 84), (24, 90), (38, 86), (62, 86), (78, 90), (92, 83), (106, 90), (106, 110), (-6, 110)], DARK, DKSH, 5, 0, 3, MINT, 1.6)
    person(i, 50, 74, 21, STAND+[([(-.2, -.48), (-.38, -.1), (-.36, .2)], .16, .12), ([(.2, -.48), (.38, -.1), (.36, .2)], .16, .12)], (0, -.84, .24), DARK, DKSH, 0)
    return i

def needles():
    i = Icon(DEEP, DEEP2, 144); i.rays(50, 50, 26, 46, width=5)
    for k in range(20):
        a = k*18+4; l = (52, 40, 47, 38)[k % 4]; q = math.radians(a)
        i.solid(move([(0, -.13), (1, 0), (0, .13)], 50+math.cos(q)*12, 50+math.sin(q)*12, a, l-10, 40), BONE if k % 2 == 0 else MINT, BSH if k % 2 == 0 else MSH, 4, 1, 1)
    i.solid(ring(50, 50, 25, 30), DARK, DKSH, 6, 5, 5, MINT, 2)
    i.solid(curve([(30, 50), (50, 38), (70, 50), (50, 62)], closed=True), GLOW, MINT, 3.5, 0, -2); i.flat([(50, 37), (55, 50), (50, 63), (45, 50)], INKY)
    return i

def tides():
    i = Icon(NIGHT2, SEA, 145); i.rays(50, 38, 26, 20, width=7)
    def tide(s, light, shade, shine, y):
        m = lambda pts: [(50+s*(a-50), b+y) for a, b in pts]
        i.solid(m([(-8, 110), (-8, 30), (4, 10), (22, 0), (42, 4), (54, 18), (56, 32), (50, 28), (49, 40), (42, 31), (39, 42), (33, 32), (27, 42), (24, 56), (30, 72), (46, 86), (70, 94), (70, 110)]), light, shade, 6.5, 5*s, 6, shine, 2.2)
        i.stroke(m([(6, 100), (4, 60), (12, 32), (30, 16)]), [0, 5, 4, 0], shade); i.stroke(m([(26, 104), (14, 74), (16, 46), (28, 28)]), [0, 4.4, 3.4, 0], shade)
        for a, b, r in ((52, 46, 2.6), (44, 50, 2), (58, 40, 1.8)): i.solid(m(ring(a, b, r, 10)), shine, light, 2, 0, 0)
    tide(-1, MINT, MSH, GLOW, 12); tide(1, BONE, BSH, WHITE, 2)
    return i

def rage():
    i = Icon('0a0f1a', '8a1f34', 146); i.rays(50, 56, 32, 32, width=9)
    # it burns from the shoulders
    fire = [(-6, 108), (-4, 62), (4, 70), (6, 34), (16, 52), (20, 14), (30, 40), (38, 4), (46, 30), (52, -8), (58, 30), (66, 4), (72, 40), (82, 14), (84, 52), (95, 34), (96, 70), (105, 62), (106, 108)]
    i.solid(fire, RED, '8a1f34', 6, 3, 3); i.flat([(50+(x-50)*.82, 108+(y-108)*.78) for x, y in fire], 'ff9a3a')
    many(i, [[(-6, 110), (4, 90), (30, 82), (70, 82), (96, 90), (106, 110)]], DARK, DKSH, 6, 0, 4, MINT, 1.8)
    mask(i, 50, 56, 35, 'fff0b8', 6.5)
    # the smooth face has a mouth after all
    i.solid([(34, 74), (42, 78), (50, 76), (58, 78), (66, 74), (60, 90), (50, 97), (40, 90)], '3a0a18', '3a0a18', 4, 0, 0)
    for x, y, h in ((41, 77, 9), (50, 76, 8), (59, 77, 9)): i.solid([(x-4, y-1), (x+4, y-1), (x, y+h)], WHITE, BSH, 2.4, 1, 0)
    for x in (45.5, 54.5): i.solid([(x-3.4, 95), (x+3.4, 95), (x, 86)], WHITE, BSH, 2.4, 1, 0)
    return i

ICONS = {
    'narai-long-arms': long_arms, 'narai-rising-spears': spears, 'narai-cross-of-light': cross, 'narai-needle-star': needles, 'narai-two-tides': tides, 'narai-rage': rage,
}

if __name__ == '__main__':
    write(ICONS)
