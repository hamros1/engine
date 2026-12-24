"""The icons of the curse user's healer, ours, drawn by code. Candle gold and pale bone on dark violet, with red thread. See living_weapon_melee.py for the use."""
import math
from ink import *
from curse_melee import at, charm, edged, half, hand, slit, COAL, COAL2

FLAME, FLSH, WARM = 'ffc94a', 'd1762a', 'fff4c8'
RED, RSH = 'ff3b55', '96163c'
WAX, WSH = 'f6ead2', 'b59a94'
NIGHTV, NIGHTV2 = '1d1034', '4b2c78'
AUB, AUB2 = '331440', '753683'
BLUE, BLUE2 = '17163a', '3b3c80'

def thread(i, pts, w=5, steps=14): i.solid(ribbon(pts, [w*.7, w, w, w*.7], steps), RED, RSH, 4.4, 1, 1.6)

def needle(i, x0, y0, x1, y1, w):
    """From the eye to the point."""
    a = math.degrees(math.atan2(y1-y0, x1-x0)); l = math.hypot(x1-x0, y1-y0)
    i.solid(at(x0, y0, a, [(0, 0), (.05, -.46), (.18, -.5), (1, 0), (.18, .5), (.05, .46)], l, w), FLAME, FLSH, 6, 0, w*.3, WARM, 1.6)
    i.path(at(x0, y0, a, [(.06, 0), (.1, -.2), (.22, -.16), (.25, 0), (.22, .16), (.1, .2)], l, w)); i.c.set_source_rgb(*INK); i.c.fill()

def flame(i, x, y, h, w, ink=6):
    f = [(0, 0), (-.46, -.14), (-.5, -.4), (-.26, -.66), (-.12, -.8), (.04, -1.06), (.16, -.78), (.44, -.54), (.48, -.24), (.3, -.05)]
    i.solid(curve([(x+a*w, y+b*h) for a, b in f], 8, True), FLAME, FLSH, ink, w*.07, w*.07); i.flat(curve([(x+a*w*.55, y-h*.05+b*h*.56) for a, b in f], 8, True), WARM)

def mend():
    i = Icon(NIGHTV, NIGHTV2, 301); i.lines(-40, 20, width=6)
    # skin, a wound that closes, and the needle
    i.solid([(-10, 20), (24, 30), (64, 62), (84, 110), (-10, 110)], WAX, WSH, 6.5, -6, 5, WHITE, 2)
    i.solid(ribbon([(2, 46), (30, 62), (52, 98)], [0, 17, 0]), '7a2450', '3d1036', 5, 2, 2)
    for x, y, a in ((14, 53, -62), (27, 62, -48), (38, 76, -34), (47, 90, -25)): thread(i, [(x-math.cos(math.radians(a))*13, y-math.sin(math.radians(a))*13), (x, y), (x+math.cos(math.radians(a))*13, y+math.sin(math.radians(a))*13)], 6, 3)
    thread(i, [(26, 48), (22, 26), (44, 8), (62, 26), (80, 24)], 5.4); needle(i, 97, 5, 47, 62, 17)
    i.star(18, 14, 11, WHITE, 4, .25, 0, 4)
    return i

def mend_reversal():
    i = Icon(AUB, AUB2, 302); i.rays(50, 50, 26, 44, FLAME, 4)
    # the needle has bent right round, and is lit
    arc = lambda r, a0, a1: [(50+math.cos(math.radians(a0+(a1-a0)*k/14))*r, 50+math.sin(math.radians(a0+(a1-a0)*k/14))*r) for k in range(15)]
    thread(i, [(24, 24), (4, 26), (-6, 6)], 6)
    i.solid(ribbon(arc(38, -140, 160), [15, 18, 17, 14, 11, 7, 0]), FLAME, FLSH, 6.5, 2, 3, WARM, 2)
    i.path(ribbon(arc(38, -134, -108), [1, 5, 5, 1])); i.c.set_source_rgb(*INK); i.c.fill()
    flame(i, 50, 76, 50, 42)
    return i

def mend_awakened():
    i = Icon(WARM, 'ffc94a', 303); i.rays(50, 56, 30, 34, WHITE, 8)
    for a in (-160, -125, -90, -55, -20):
        d = lambda r: (50+math.cos(math.radians(a))*r, 66+math.sin(math.radians(a))*r); x, y = d(30); u, v = d(20); thread(i, [(50, 74), (u+3, v+6), (x, y)], 5); needle(i, *d(24), *d(78 if a == -90 else 70), 16)
    i.solid(ring(50, 74, 25), COAL, COAL2, 6, 3, 3, FLAME, 2); flame(i, 50, 94, 40, 34, 5)
    return i

def ward():
    i = Icon(NIGHTV, NIGHTV2, 304); i.rays(50, 34, 26, 32, FLAME, 4); i.dots(50, 34, 52, AUB2, size=2.6)
    i.solid([(28, 108), (28, 62), (72, 60), (72, 108)], WAX, WSH, 6.5, 9, 0, WHITE, 2.4)
    i.solid(curve([(25, 62), (38, 55), (62, 55), (76, 60), (77, 74), (70, 80), (66, 70), (58, 70), (56, 90), (49, 92), (46, 72), (38, 70), (35, 80), (27, 78)], 6, True), WAX, WSH, 5, 2, 4, WHITE, 1.8)
    i.ink([(50, 58), (50, 50)], [4, 4]); flame(i, 50, 56, 53, 46)
    i.path(at(50, 38, 0, [(0, -1), (.4, 0), (0, 1), (-.4, 0)], 10, 10)); i.c.set_source_rgb(*hexc('96163c')); i.c.fill()
    return i

def bound():
    i = Icon(BLUE, BLUE2, 305); i.rays(50, 50, 24, 40, width=6)
    # the hand that struck, held by the thread
    i.solid([(34, 66), (66, 66), (70, 110), (30, 110)], '6a57a8', '352766', 6, 6, 0); hand(i, 50, 54, 36, 0, '6a57a8', '352766', None, .9, 6, 'a694e0')
    for a, b in (((-6, 40), (106, 66)), ((-6, 78), (106, 34)), ((-6, 58), (106, 86)), ((-6, 96), (106, 62))): thread(i, [a, ((a[0]+b[0])/2, (a[1]+b[1])/2+5), b], 7.5)
    i.solid(ring(50, 64, 9), RED, RSH, 5, 2, 3)
    return i

def tithe():
    i = Icon(AUB, AUB2, 306); i.rays(50, 40, 24, 30, FLAME, 4)
    # what they lose is caught in a cup
    i.solid([(42, 66), (58, 66), (56, 86), (76, 98), (76, 108), (24, 108), (24, 98), (44, 86)], WAX, WSH, 6, 5, 3, WHITE, 1.8)
    i.solid(curve([(8, 40), (92, 40), (86, 60), (68, 74), (50, 78), (32, 74), (14, 60)], 6, True), WAX, WSH, 6.5, 8, 6, WHITE, 2.4)
    i.solid(curve([(8, 42), (24, 34), (50, 32), (76, 34), (92, 42), (88, 52), (80, 48), (77, 66), (70, 68), (68, 50), (50, 52), (30, 50), (27, 58), (20, 58), (18, 48)], 5, True), FLAME, FLSH, 5, 2, 4, WARM, 1.8)
    tear(i, 50, 21, 11, RED, RSH)
    for x, y, s in ((22, 20, 5), (78, 20, 5)): tear(i, x, y, s, FLAME, FLSH)
    return i

def cleanse():
    i = Icon(AUB, AUB2, 307); i.rays(50, 50, 28, 20, FLAME, 6); i.star(50, 50, 52, FLAME, 11, .5, 6, 5, WARM)
    # a curse torn in two
    for s in (1, -1):
        zig = [(50, -60), (50, 4), (50+s*5, 18), (50-s*5, 32), (50+s*5, 46), (50-s*5, 58), (50+s*5, 72), (50-s*5, 84), (50, 96), (50, 160)]
        half(i, [*zig, (50+s*110, 160), (50+s*110, -60)], lambda: (charm(i, 50, 50, 58, 90, 0, WAX, WSH, '4a1a6b', 7), i.ink(zig, [6]*10, 1)), s*15, s*2, s*13)
    return i

def back():
    i = Icon(NIGHTV, NIGHTV2, 308); i.rays(50, 42, 26, 46, width=6)
    # a hand out of the grave, before a gold ring of light
    c = i.c; i.flat(ring(50, 42, 34, 40), '4b2c78')
    for w, col in ((17, INK), (11, hexc(FLSH)), (6, hexc(FLAME))): c.new_path(); c.arc(50, 42, 37, 0, math.tau); c.set_line_width(w); c.set_source_rgb(*col); c.stroke()
    i.solid([(42, 60), (58, 60), (62, 100), (38, 100)], WAX, WSH, 6, 4, 0, WHITE, 1.6); hand(i, 50, 53, 23, 0, WAX, WSH, None, 1.1, 5, WHITE)
    thread(i, [(37, 74), (50, 79), (63, 73)], 6)
    i.solid([(-6, 108), (-6, 88), (14, 80), (30, 88), (39, 80), (50, 89), (61, 79), (72, 88), (88, 80), (106, 89), (106, 108)], '4a3380', COAL2, 6, 0, 8, 'b79ae8', 2)
    return i

def reversed_():
    i = Icon(BLUE, BLUE2, 309); i.rays(50, 48, 26, 40, FLAME, 5)
    # a shield, and on it the black flame that stands on its head
    i.solid([(50, 2), (72, 12), (92, 12), (90, 52), (76, 78), (50, 98), (24, 78), (10, 52), (8, 12), (28, 12)], WAX, WSH, 6.5, 7, 6, WHITE, 2.4)
    i.solid([(50, 14), (70, 23), (81, 23), (79, 50), (68, 70), (50, 84), (32, 70), (21, 50), (19, 23), (30, 23)], FLAME, FLSH, 5, 5, 5)
    f = [(0, 0), (-.46, -.14), (-.5, -.4), (-.26, -.66), (-.12, -.8), (.04, -1.06), (.16, -.78), (.44, -.54), (.48, -.24), (.3, -.05)]
    i.solid(curve([(50-a*38, 24-b*50) for a, b in f], 8, True), COAL, COAL2, 4.5, 3, 3); i.flat(curve([(50-a*20, 29-b*28) for a, b in f], 8, True), WHITE)
    return i

def soul_thread():
    i = Icon(AUB, AUB2, 310); i.rays(50, 40, 22, 12, FLAME, 8)
    # the red thread from little finger to little finger
    for s, l, d, sh in ((1, WAX, WSH, WHITE), (-1, '8a72cc', '46337e', 'c9b8f4')):
        m = lambda pts: [(50+s*(x-50), y) for x, y in pts]
        i.solid(m(ribbon([(24, 84), (27, 50), (22, 30), (24, 8)], [18, 16, 14, 10])), l, d, 6, 3*s, 2, sh, 1.8); i.ink(m([(17, 31), (23, 34), (28, 31)]), [1, 2.4, 1])
        i.solid(m([(-8, 84), (6, 72), (30, 70), (40, 82), (36, 98), (28, 110), (-8, 110)]), l, d, 6, 4*s, 5, sh, 1.8)
        for x, y in ((15, 74), (0, 78)): i.solid(m(curve([(x-8, y+2), (x, y-9), (x+8, y+1), (x+8, y+22), (x-6, y+24)], 6, True)), l, d, 5, 2*s, 4, sh, 1.4)
        thread(i, m([(26, 46), (38, 60), (50, 50)]), 7); i.solid(m(ribbon([(14, 41), (24, 45), (35, 41)], [8, 9, 8])), RED, RSH, 5, 1, 2)
    for s in (1, -1): i.solid(curve([(50, 50), (50+s*7, 37), (50+s*16, 38), (50+s*15, 53), (50+s*8, 57)], 6, True), RED, RSH, 5, 2, 3, 'ffb0b8', 1.4); thread(i, [(50, 52), (50+s*4, 66), (50+s*7, 78)], 6)
    i.solid(ring(50, 50, 6), RED, RSH, 4.5, 1, 2)
    return i

def awakening():
    i = Icon(WARM, FLAME, 311); i.rays(50, 50, 30, 40, WHITE, 8)
    # a crown of candles, and gold in the eyes
    for x, y, h in ((14, 34, 30), (32, 24, 34), (50, 20, 38), (68, 24, 34), (86, 34, 30)): flame(i, x, y, h, 21, 5.5); i.solid([(x-6, y-2), (x+6, y-2), (x+6, y+26), (x-6, y+26)], WAX, WSH, 5, 3, 0)
    i.solid([(2, 108), (10, 60), (22, 40), (50, 32), (78, 40), (90, 60), (98, 108)], '35205c', COAL2, 6, 6, 3, '9a7ac8', 2)
    i.solid([(24, 58), (34, 48), (66, 48), (76, 58), (72, 80), (60, 96), (50, 101), (40, 96), (28, 80)], WAX, WSH, 5.5, 7, 3)
    i.flat([(20, 72), (24, 46), (50, 38), (76, 46), (80, 72), (70, 56), (58, 58), (50, 48), (42, 58), (30, 56)], '35205c')
    for s in (1, -1): i.solid([(50+s*6, 73), (50+s*13, 64), (50+s*24, 63), (50+s*21, 73), (50+s*13, 76)], FLAME, FLSH, 4.6, 0, -2); i.stroke([(50+s*14, 77), (50+s*15, 88), (50+s*12, 104)], [3.6, 3.6, 2.4], RED)
    i.ink([(43, 90), (50, 92), (57, 90)], [1, 3, 1])
    return i

ICONS = {
    'curse-mend': mend, 'curse-mend-reversal': mend_reversal, 'curse-mend-awakened': mend_awakened, 'curse-ward': ward, 'curse-thread-bind': bound, 'curse-tithe': tithe, 'curse-cleanse': cleanse,
    'curse-return': back, 'curse-reversed': reversed_, 'curse-soul-thread': soul_thread, 'curse-awakening-healer': awakening,
}

if __name__ == '__main__':
    write(ICONS)
