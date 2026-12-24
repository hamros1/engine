"""The icons of the psychic's support, ours, drawn by code. Pale lilac, white and soft gold. See living_weapon_melee.py for the use."""
import math
from ink import *
from psychic_caster import limb, many, crack, ringed, person, STAND, STONE, STSH, STLT

LILAC, LSH, PALE = 'd9c4ff', '9a7fd8', 'f6efff'
AMBER, HONEY = 'c98a2c', 'fff0b8'
EVE, EVE2 = '33265e', '6a55a8'
DUSK, DUSK2 = '4a2f6e', '8d6cc4'
WINE, WINE2 = '2b2350', '574a94'
DARK, DKSH = '2a2048', '150d26'

def palm(i, x, y, s, light=PALE, shade=LSH, turn=0, flip=1, ink=6):
    """An open hand towards whoever looks: the fingers come nearer, so they grow."""
    at = lambda pts: [(px, py) for px, py in move([(a*flip, b) for a, b in pts], x, y, turn, s)]
    fingers = [([(-.26, -.1), (-.46, -.5), (-.58, -.86)], .2, .27), ([(-.1, -.2), (-.17, -.66), (-.2, -1.1)], .21, .29), ([(.1, -.2), (.15, -.66), (.19, -1.08)], .21, .28), ([(.26, -.1), (.42, -.46), (.55, -.78)], .19, .25)]
    base = curve([(-.36, -.2), (0, -.32), (.36, -.2), (.42, .16), (.26, .5), (-.2, .52), (-.4, .2)], closed=True)
    thumb = limb(at([(-.2, .3), (-.52, .16), (-.86, -.12)]), .28*s, .25*s)
    many(i, [thumb, at(base), limb(at([(.02, .3), (.03, .7), (.04, 1.3)]), .54*s, .56*s)]+[limb(at(p), a*s, b*s) for p, a, b in fingers], light, shade, ink, s*.05, s*.06, WHITE, s*.025)
    for p in ([(-.3, .02), (0, -.06), (.28, -.14)], [(-.24, .12), (.02, .06), (.24, .1)], [(-.12, -.02), (-.14, .22), (-.02, .44)]): i.ink(at(p), [0, s*.04, 0])

def heart(i, x, y, s, light=GOLD, shade=AMBER, ink=5, shine=HONEY, turn=0):
    i.solid(move(curve([(0, -.45), (.4, -.8), (.9, -.55), (.85, 0), (.4, .5), (0, .95), (-.4, .5), (-.85, 0), (-.9, -.55), (-.4, -.8)], closed=True), x, y, turn, s), light, shade, ink, s*.18, s*.18, shine, s*.09)

def pulse():
    i = Icon(EVE, EVE2, 101); i.lines(-38, 26, width=6)
    # rings that widen as they come, and what flies through them
    for k, (t, r) in enumerate(((.08, 9), (.32, 18), (.64, 30))):
        x, y = 10+t*88, 90-t*84
        pts = [(x+math.cos(a/40*math.tau)*r*.52*.8-math.sin(a/40*math.tau)*r*1.25*-.62, y+math.cos(a/40*math.tau)*r*.52*-.62+math.sin(a/40*math.tau)*r*1.25*.8) for a in range(41)]
        i.path(pts); i.c.set_source_rgb(*INK); i.c.set_line_width(9+k*4); i.c.stroke(); i.path(pts); i.c.set_source_rgb(*hexc(LSH)); i.c.set_line_width(4.6+k*3); i.c.stroke(); i.path([(a-1, b-1.2) for a, b in pts]); i.c.set_source_rgb(*hexc(PALE if k else LILAC)); i.c.set_line_width(2.6+k*2); i.c.stroke()
    i.solid([(-4, 104), (40, 52), (36, 44), (86, 12), (62, 66), (54, 60), (6, 110)], GOLD, AMBER, 6, 2, 4, HONEY, 2)
    i.star(82, 16, 15, WHITE, 8, .42, 0, 4)
    return i

def awakened_pulse():
    i = Icon('5b3fa8', 'fff0b8', 102); i.rays(50, 50, 36, 22, width=9)
    i.star(50, 50, 62, GOLD, 16, .74, 5, 5, HONEY)
    for r, w, l, s in ((45, 7, PALE, LSH), (33, 9, WHITE, LSH)):
        i.solid(ring(50, 50, r, 48), l, s, 5, 3, 3); i.solid(ring(50, 50, r-w, 48), GOLD if r > 40 else EVE2, AMBER if r > 40 else EVE, 4.5, -3, -3)
    heart(i, 50, 51, 23, HONEY, GOLD, 6, WHITE)
    return i

GLASS = [(50, 4), (88, 15), (85, 56), (50, 97), (15, 56), (12, 15)]

def shield():
    i = Icon(DUSK, DUSK2, 103); i.rays(50, 48, 26, 44, HONEY, 5)
    i.solid(GLASS, GOLD, AMBER, 7, 4, 4, HONEY, 2)
    inner = [(50+(x-50)*.8, 47+(y-47)*.8) for x, y in GLASS]; i.solid(inner, LILAC, LSH, 5, 6, 6, WHITE, 2.4)
    i.c.save(); i.path(inner); i.c.clip()
    i.flat([(14, 58), (62, 4), (78, 4), (20, 72)], WHITE); i.flat([(22, 80), (90, 6), (96, 6), (28, 86)], WHITE)
    i.c.restore()
    i.path([(50+(x-50)*.56, 46+(y-46)*.56) for x, y in GLASS]); i.c.set_source_rgb(*hexc(LSH)); i.c.set_line_width(2.6); i.c.stroke()
    return i

def rescue():
    i = Icon(EVE, EVE2, 104); i.lines(-45, 30, width=7)
    i.star(50, 50, 40, GOLD, 11, .58, 0, 5, HONEY)
    # held by the wrist, and not let go
    i.solid(limb([(-14, 114), (18, 82), (44, 56)], 34, 23), 'f4dcd2', 'b98a98', 6, 5, 5, WHITE, 2)
    i.solid(limb([(114, -14), (82, 18), (56, 44)], 34, 23), LILAC, LSH, 6, 5, 5, WHITE, 2)
    for k, (a, b, c) in enumerate((((60, 58), (72, 48), (76, 32)), ((52, 52), (66, 40), (68, 24)))): i.solid(limb([a, b, c], 13, 11), 'f4dcd2', 'b98a98', 5, 2, 2)
    for a, b, c in (((62, 34), (42, 44), (28, 64)), ((66, 42), (50, 54), (38, 74)), ((70, 52), (58, 64), (50, 80))): i.solid(limb([a, b, c], 14, 11.5), LILAC, LSH, 5, 2.4, 2.4, WHITE, 1.4)
    i.solid(limb([(56, 32), (38, 36), (24, 48)], 13, 10.5), LILAC, LSH, 5, 2, 2, WHITE, 1.4)
    i.solid([(78, 4), (98, 24), (116, 6), (116, -16), (96, -16)], GOLD, AMBER, 6, 4, 4, HONEY, 2)
    i.solid([(4, 78), (24, 98), (6, 116), (-16, 116), (-16, 96)], DARK, DKSH, 6, 4, 4, LSH, 2)
    return i

def calm():
    i = Icon(WINE, WINE2, 105); i.rays(50, 40, 24, 46, HONEY, 5)
    i.solid(ring(50, 40, 41, 40), GOLD, AMBER, 6, 5, 5, HONEY, 2.4); i.solid(ring(50, 40, 29, 40), HONEY, GOLD, 0, -3, -3)
    many(i, [[(48, 40), (52, 40), (70, 45), (84, 76), (74, 82), (65, 66), (66, 92), (34, 92), (35, 66), (26, 82), (16, 76), (30, 45)], curve([(50, 11), (62, 17), (62, 34), (50, 42), (38, 34), (38, 17)], closed=True)], PALE, LSH, 6.5, 5, 4, WHITE, 2)
    for a, b, c in (((68, 84), (90, 90), (34, 97)), ((32, 84), (10, 90), (66, 98))): i.solid(limb([a, b, c], 16, 12), PALE, LSH, 5.5, 2, 4, WHITE, 1.8)
    i.solid(curve([(50, 70), (62, 74), (62, 82), (50, 86), (38, 82), (38, 74)], closed=True), HONEY, GOLD, 5, 2, 3, WHITE, 1.6)
    i.ink([(41, 27), (45, 30), (48, 28)], [.6, 3, .6]); i.ink([(52, 28), (55, 30), (59, 27)], [.6, 3, .6])
    # what clung to him falls away
    for x, y, s, t in ((8, 28, 10, 210), (92, 26, 10, -30), (6, 60, 8, 160), (94, 58, 8, 20)): i.shard(x, y, s, t, '8a4fb0', DARK, 3.5)
    return i

def push():
    i = Icon('3a2470', PALE, 106); i.rays(50, 50, 34, 26, width=9)
    i.star(50, 48, 64, GOLD, 15, .66, 3, 6, HONEY)
    palm(i, 48, 60, 53, ink=7)
    for x, y, s, t in ((8, 74, 9, 160), (93, 70, 9, 20), (90, 12, 8, -45)): i.shard(x, y, s, t, WHITE, LSH, 3.5)
    return i

def full_push():
    i = Icon('6a3fd0', WHITE, 107); i.rays(50, 44, 40, 10, width=11)
    i.star(50, 40, 74, GOLD, 17, .7, 3, 6, WHITE)
    for a in (-90, -38, 218): i.solid(move([(20, -5), (50, -7), (48, -16), (74, 0), (48, 16), (50, 7), (20, 5)], 50, 50, a, .84), WHITE, GOLD, 5, 0, 3)
    palm(i, 27, 66, 39, HONEY, AMBER, -14, 1, 6.5); palm(i, 73, 66, 39, HONEY, AMBER, 14, -1, 6.5)
    i.star(50, 58, 15, WHITE, 9, .45, 0, 4)
    return i

def held():
    i = Icon(DUSK, DUSK2, 108); i.rays(50, 44, 26, 44, width=6)
    i.solid(ring(50, 44, 38, 40), LILAC, LSH, 7, 7, 7, WHITE, 2.6); i.solid(ring(50, 44, 30, 40), DARK, DKSH, 4, -3, -3)
    # all that has struck it goes round and round in there
    for a in (0, 120, 240):
        pts = [(50+math.cos(math.radians(a+t))*(27-t*.12), 44+math.sin(math.radians(a+t))*(27-t*.12)) for t in range(0, 181, 18)]
        i.solid(ribbon(pts, [0, 7, 9, 5], 3), GOLD, AMBER, 3.5, 1, 1.4)
    i.star(50, 44, 13, WHITE, 8, .5, 0, 3)
    i.stroke([(24, 40), (30, 24), (46, 15)], [0, 5, 0], WHITE)
    for s in (1, -1):
        m = lambda pts: [(50+s*(x-50), y) for x, y in pts]
        i.solid(limb(m([(56, 112), (76, 92), (94, 62)]), 24, 13), PALE, LSH, 6, 4, 4, WHITE, 2); i.solid(limb(m([(60, 96), (72, 82), (82, 66)]), 12, 9), PALE, LSH, 4.5, 2, 2)
    return i

def half(i, x, base, r, light, shade, ink=7):
    """A dome of thick glass."""
    arc = [(x+math.cos(math.radians(180+a))*r, base+math.sin(math.radians(180+a))*r*1.05) for a in range(0, 181, 6)]
    i.solid(arc+[(x+r, base+5), (x-r, base+5)], light, shade, ink, 5, 0, WHITE, 2.6)
    return arc

def dome():
    i = Icon(WINE, WINE2, 109); i.rays(50, 90, 28, 50, width=6)
    i.solid([(-6, 86), (106, 86), (106, 108), (-6, 108)], DARK, DKSH, 5, 0, 4)
    half(i, 50, 86, 44, LILAC, LSH); half(i, 50, 87, 35, EVE, DARK, 4)
    for x, y, s in ((31, 71, 17), (69, 71, 17), (50, 65, 24)): person(i, x, y, s, STAND, (0, -.82, .24), HONEY if x == 50 else PALE, GOLD if x == 50 else LSH, 4.5)
    i.flat([(12, 72), (18, 54), (32, 42), (46, 38), (30, 48), (20, 62), (17, 76)], WHITE)
    i.stroke([(56, 42), (74, 48), (84, 64)], [0, 3.4, 0], WHITE)
    i.star(80, 36, 17, GOLD, 9, .45, 0, 4.5, WHITE); i.solid([(84, 30), (104, -4), (112, 6), (92, 36)], '6a6488', DARK, 5, 2, 2)
    i.solid([(-4, 90), (104, 90), (104, 97), (-4, 97)], GOLD, AMBER, 4, 0, 2)
    return i

THROWN = [([(.3, 0), (.1, .12), (-.14, .04)], .36, .32), ([(.28, -.1), (-.1, -.36), (-.5, -.4)], .17, .13), ([(-.1, -.02), (-.46, -.16), (-.86, -.1)], .22, .15), ([(-.1, .08), (-.44, .3), (-.86, .34)], .22, .15)]

def shut_out():
    i = Icon('3a2470', EVE2, 110); i.rays(32, 92, 30, 60, width=8)
    for r, l, s in ((104, GOLD, AMBER), (84, HONEY, GOLD)): i.solid([(32+math.cos(math.radians(a))*r, 96+math.sin(math.radians(a))*r) for a in range(180, 361, 6)], l, s, 6, 0, -5)
    half(i, 32, 92, 42, PALE, LSH); half(i, 32, 93, 33, WHITE, HONEY, 4)
    person(i, 32, 78, 23, STAND+[([(-.18, -.5), (-.5, -.6), (-.8, -.8)], .17, .13), ([(.18, -.5), (.5, -.6), (.8, -.8)], .17, .13)], (0, -.84, .24), DARK, DKSH, 0)
    # and out they go, head over heels
    for a, b, c in (((54, 58), (62, 50), (70, 42)), ((44, 48), (50, 38), (54, 30)), ((68, 70), (78, 64), (88, 58))): i.stroke([a, b, c], [0, 5, 2], WHITE)
    out = [([(0, .16), (0, -.3)], .4, .5), ([(-.08, .16), (-.44, .5), (-.4, .98)], .26, .18), ([(.08, .16), (.36, .6), (.8, .7)], .26, .18), ([(-.18, -.32), (-.6, -.3), (-.9, .02)], .21, .16), ([(.18, -.32), (.62, -.2), (.92, .1)], .21, .16)]
    person(i, 73, 29, 34, out, (0, -.74, .26), DARK, DKSH, 5.5, LSH, 48)
    i.solid([(-4, 94), (104, 94), (104, 108), (-4, 108)], AMBER, '7a4a1c', 5, 0, 3)
    return i

def slam():
    i = Icon(EVE, EVE2, 111); i.lines(90, 34, width=8)
    i.star(50, 88, 52, GOLD, 13, .55, 4, 6, WHITE)
    many(i, [limb([(50, -16), (50, 10), (50, 34)], 40, 36), curve([(20, 34), (50, 24), (80, 34), (82, 62), (66, 76), (32, 76), (18, 62)], closed=True)], PALE, LSH, 7, 7, 4, WHITE, 2.4)
    for x, w in ((27, 16.5), (42.5, 17.5), (58.5, 17.5), (74, 16.5)): i.solid(limb([(x, 46), (x, 62), (x, 76)], w, w*.92), PALE, LSH, 5.5, 3, 3, WHITE, 1.8)
    i.solid(limb([(82, 44), (62, 48), (40, 52)], 17, 14), PALE, LSH, 5.5, 2, 4, WHITE, 1.8)
    i.solid([(26, -8), (74, -8), (72, 14), (28, 14)], GOLD, AMBER, 6, 5, 4, HONEY, 2)
    for x, y, s, t in ((8, 84, 10, 200), (92, 84, 10, -20), (16, 64, 6, 230), (86, 62, 6, -50)): i.shard(x, y, s, t, STLT, STSH, 3.5)
    return i

def reject():
    i = Icon(WINE, WINE2, 112); i.rays(50, 50, 28, 44, HONEY, 5)
    i.solid(ring(50, 52, 31, 40), PALE, LSH, 7, 5, 5, WHITE, 2.4)
    for a in range(0, 360, 30): i.ink([(50+math.cos(math.radians(a))*26, 52+math.sin(math.radians(a))*26), (50+math.cos(math.radians(a))*21, 52+math.sin(math.radians(a))*21)], [3.4, 2.4] if a % 90 == 0 else [1.8, 1.4], 1)
    i.ink([(54, 58), (50, 52), (38, 36)], [3, 6, 2], 1); i.ink([(48, 56), (50, 52), (54, 32)], [2, 4, 1.4], 1); i.solid(ring(50, 52, 4, 12), GOLD, AMBER, 3, 1, 1)
    # the hour that is taken back
    pts = [(50+math.cos(math.radians(a))*41, 52+math.sin(math.radians(a))*41) for a in range(60, -201, -12)]
    x, y = pts[-1]; i.solid(ribbon(pts, [0, 8, 12, 13], 3), GOLD, AMBER, 6, 2, 3, HONEY, 1.6)
    i.solid(move([(-1, 0), (0, -1), (1.1, 0)], x-1, y-2, 160, 17), GOLD, AMBER, 6, 2, 3, HONEY, 1.6)
    return i

def awakening():
    i = Icon('4b36a0', HONEY, 113); i.rays(50, 40, 34, 30, width=9)
    # wings of storm
    for s in (1, -1):
        m = lambda pts: [(50+s*(x-50), y) for x, y in pts]
        for k, (tx, ty, bx, by) in enumerate(((78, 100, 60, 62), (96, 90, 60, 58), (108, 68, 58, 54), (110, 42, 56, 50), (104, 10, 54, 48))):
            i.solid(ribbon(m([(bx, by), ((bx+tx)/2+8, (by+ty)/2-16+k*2), (tx, ty)]), [12, 23, 0]), PALE, LSH, 5.5, 3*s, 5, WHITE, 2)
    i.solid(ring(50, 22, 21, 30), GOLD, AMBER, 5.5, 3, 3, HONEY, 1.8); i.solid(ring(50, 22, 14.5, 30), HONEY, HONEY, 0, 0, 0)
    person(i, 50, 60, 46, [([(0, .1), (0, -.2), (0, -.4)], .28, .42), ([(-.07, .1), (-.12, .5), (-.06, 1.0)], .22, .1), ([(.07, .1), (.12, .5), (.06, 1.0)], .22, .1), ([(-.18, -.44), (-.42, -.12), (-.56, .2)], .16, .11), ([(.18, -.44), (.42, -.12), (.56, .2)], .16, .11)], (0, -.78, .2), DARK, DKSH, 5.5, LSH)
    i.flat([(42, 22), (49, 25), (44, 27)], GOLD); i.flat([(58, 22), (51, 25), (56, 27)], GOLD)
    return i

ICONS = {
    'psychic-pulse': pulse, 'psychic-shield': shield, 'psychic-push': push, 'psychic-dome': dome, 'psychic-pull': rescue, 'psychic-calm': calm, 'psychic-reject': reject,
    'psychic-slam': slam, 'psychic-held-force': held, 'psychic-shut-out': shut_out, 'psychic-full-reflection': full_push, 'psychic-awakened-pulse': awakened_pulse, 'psychic-support-awakening': awakening,
}

if __name__ == '__main__':
    write(ICONS)
