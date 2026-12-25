"""The icons of the living weapon's caster, ours, drawn by code. Blue crystal and white light. See living_weapon_melee.py for the use."""
import math
from ink import *

ICE, ISH, PALE = '7fd4ff', '2a62c9', 'e6f8ff'
DEEP, DEEP2 = '10153f', '2b3a8c'
SEA, SEA2 = '06283f', '0f5577'
DUSK, DUSK2 = '25124a', '4b2b8a'

def shard():
    i = Icon(DEEP, DEEP2, 51); i.lines(-40, 28, width=6)
    for o in (-15, 0, 15): i.stroke([(-6+o*.6, 104+o*.7), (16+o*.6, 84+o*.7), (38+o*.5, 62+o*.6)], [0, 6 if o else 10, 0], ICE if o else PALE)
    crystal(i, 18, 82, 100, 40, -40, ink=6)
    for x, y, s, t in ((20, 40, 9, -40), (62, 88, 9, -40), (86, 62, 6, -40), (44, 16, 6, -40)): i.shard(x, y, s, t, PALE, ICE)
    return i

def splinter():
    i = Icon(SEA, SEA2, 137); i.lines(-40, 12, width=3.4)
    # three small ones, where Shard is one great one
    for x, y, l in ((12, 60, 38), (36, 84, 34), (44, 48, 44)):
        i.stroke([(x-22, y+18.5), (x-10, y+8.4), (x+4, y-3.4)], [0, 4, 0], ICE); crystal(i, x, y, l, 15, -40, ink=5)
    return i

def infest():
    i = Icon(DUSK, DUSK2, 52); i.rays(50, 54, 22, 40, width=5)
    i.solid(curve([(50, 22), (78, 32), (88, 60), (72, 88), (44, 94), (18, 82), (12, 54), (26, 30)], closed=True), FLESH, FSH, 6, 6, 7, 'c98ad6', 2)
    for x, y, l, w, a in ((30, 40, 38, 13, -118), (52, 36, 46, 17, -86), (72, 46, 38, 13, -48), (26, 66, 30, 12, 172), (76, 72, 28, 11, 20)):
        i.solid(ring(x, y, w*.78, 12), '2a1440', '16081f', 3, 0, 0); crystal(i, x, y, l, w, a, ink=4.5)
    for x, y, r in ((46, 64, 8), (58, 80, 5), (38, 82, 4)): i.solid(ring(x, y, r, 14), ICE, ISH, 3.5, 2, 2)
    return i

def beam(core=PALE, edge=ICE, shade=ISH):
    i = Icon(DEEP, DEEP2, 53); i.rays(18, 82, 24, 24, width=6)
    i.solid([(14, 70), (92, -14), (118, 12), (30, 86)], edge, shade, 6, -4, -4)
    i.flat([(17, 74), (98, -8), (111, 5), (26, 82)], core); i.flat([(20, 77), (103, -3), (107, 1), (24, 80)], WHITE)
    i.star(22, 78, 33, edge, 10, .5, 8, 5, WHITE)
    for x, y, s, t in ((40, 26, 8, -45), (72, 62, 8, -45), (56, 82, 5, -45), (16, 34, 5, -45)): i.shard(x, y, s, t, core, edge)
    return i

def burst():
    i = Icon(SEA, SEA2, 54); i.rays(50, 50, 28, 40, width=6)
    for k in range(9):
        a = k*40-90; crystal(i, 50+math.cos(math.radians(a))*12, 50+math.sin(math.radians(a))*12, (42, 34, 39)[k % 3], 15, a, ink=5)
    i.star(50, 50, 21, WHITE, 9, .55, 0, 4)
    return i

def pin():
    i = Icon(DUSK, DUSK2, 55); i.rays(48, 52, 24, 40, ICE, 4)
    i.solid(curve([(10, 108), (14, 76), (32, 62), (66, 62), (86, 76), (90, 108)]), '2a2048', '150d26', 6, 6, 3, '8f7bd0', 2)
    i.solid(curve([(48, 14), (66, 24), (66, 48), (49, 62), (32, 48), (31, 24)], closed=True), '2a2048', '150d26', 6, 5, 3, '8f7bd0', 2)
    for x in (40, 57): i.ink([(x-5, 36), (x, 39), (x+5, 36)], [2, 5, 2]); i.flat([(x-5, 35), (x+5, 35), (x+3, 39), (x-3, 39)], WHITE)
    crystal(i, 104, 24, 104, 30, 139, ink=6)
    i.star(52, 74, 17, WHITE, 9, .45, 10, 4)
    for x, y, s, t in ((30, 78, 7, 170), (46, 94, 6, 110), (70, 90, 5, 60)): i.shard(x, y, s, t, PALE, ICE)
    return i

def lunge():
    i = Icon(SEA, SEA2, 56); i.rays(76, 26, 28, 22, width=6)
    # the hand that reaches, as for the other two, with fingers of crystal
    i.solid(ribbon([(-12, 92), (10, 96), (26, 82), (40, 62)], [32, 32, 26, 24]), FLESH, FSH, 6, 4, 5, 'c98ad6', 2)
    for x, y, l, w, a in ((36, 58, 38, 17, -112), (46, 70, 42, 17, 10)): crystal(i, x, y, l, w, a)
    for x, y, l, w, a in ((23, 26, 50, 16, -24), (84, 76, 46, 16, -76), (44, 58, 48, 18, -45)): crystal(i, x, y, l, w, a)
    i.solid(ring(40, 62, 14), FLESH, FSH, 5, 3, 4, 'c98ad6', 1.6)
    i.star(82, 20, 13, WHITE, 4, .28, 0, 3)
    return i

def open_core():
    i = Icon(DUSK, DUSK2, 57); i.rays(50, 48, 26, 16, ICE, 9)
    i.star(50, 48, 42, ICE, 14, .6, 0, 5, WHITE)
    for s in (1, -1):
        m = lambda pts: [(50+s*(x-50), y) for x, y in pts]
        for y, l in ((14, 17), (36, 25), (60, 25), (82, 17)): i.solid(m([(94, y-9), (94, y+7), (80-l*.4, y+6), (76-l, y-3), (80-l*.4, y-6)]), BONE, BSH, 5, 2, 4, WHITE, 1.2)
        i.solid(m([(80, -6), (108, -6), (108, 106), (80, 106), (86, 84), (80, 70), (88, 48), (80, 26), (86, 12)]), FLESH, FSH, 6, 5*s, 4, 'c98ad6', 1.8)
    i.solid(ring(50, 48, 11), WHITE, ICE, 4, 2, 2)
    return i

def hungry_beam():
    i = Icon(DEEP, DEEP2, 58); i.rays(50, 50, 20, 40, width=5)
    i.solid([(30, 36), (110, 22), (110, 78), (30, 64)], ICE, ISH, 6, 0, -5); i.flat([(34, 43), (110, 33), (110, 67), (34, 57)], PALE); i.flat([(36, 47), (110, 42), (110, 58), (36, 53)], WHITE)
    for s in (1, -1):
        m = lambda pts: [(x, 50+s*(y-50)) for x, y in pts]
        for x, h in ((36, 20), (52, 17), (67, 12)): i.solid(m([(x-7, 22), (x+7, 20), (x+2, 22+h)]), BONE, BSH, 4.5, 3, 0, WHITE, 1.2)
        i.solid(m([(-8, 50), (6, 40), (24, 30), (52, 26), (82, 20), (74, 6), (48, 0), (20, 4), (-8, 14)]), FLESH, FSH, 6, 2, 6*s, 'c98ad6', 1.8)
        i.solid(m([(26, 12), (42, 9), (38, 18), (28, 20)]), GOLD, 'c98a2c', 4, 1, 2)
    return i

def steady():
    i = Icon(SEA, SEA2, 59); i.rays(50, 50, 24, 40, width=5)
    for x, y, a in ((24, 28, -150), (76, 28, -30), (22, 60, 165), (78, 60, 15)): crystal(i, x, y, 30, 14, a, ink=5)
    i.solid([(50, 6), (82, 18), (80, 58), (50, 96), (20, 58), (18, 18)], BONE, BSH, 6, 6, 6, WHITE, 2)
    i.ink([(50, 10), (50, 40), (50, 90)], [1, 3.4, 1])
    eye(i, 50, 46, 25, 17, ICE)
    return i

def rooting():
    i = Icon(DUSK, DUSK2, 60); i.rays(50, 80, 22, 36, width=5)
    i.solid([(34, -6), (60, -6), (60, 46), (84, 60), (92, 74), (34, 76)], '2a2048', '150d26', 5, 5, 3, '8f7bd0', 1.8)
    i.solid([(31, 26), (63, 26), (63, 36), (31, 36)], '6a55a8', '3d2f70', 4, 1, 3)
    for x, y, l, w, a in ((8, 98, 56, 17, -52), (94, 100, 48, 16, -122), (28, 102, 52, 18, -78), (74, 104, 44, 17, -96), (50, 106, 46, 20, -86)): crystal(i, x, y, l, w, a)
    i.solid([(-6, 90), (20, 86), (48, 92), (78, 86), (106, 91), (106, 108), (-6, 108)], PALE, ICE, 5, 0, 4)
    return i

def rope(i, pts, w=11):
    i.solid(ribbon(pts, [w, w*.8, w*.7, w*.8, w], 10), ICE, ISH, 5.5, 2, 3, PALE, 1.4)

def tether():
    i = Icon(DEEP, DEEP2, 61); i.lines(-45, 16, width=5)
    for x, y in ((18, 82), (82, 18)):
        for a in range(0, 360, 60): i.solid(move([(0, -.3), (1, 0), (0, .3)], x+math.cos(math.radians(a))*13, y+math.sin(math.radians(a))*13, a, 13), BONE, BSH, 4.5, 1.6, 1.6)
        i.solid(ring(x, y, 17), FLESH, FSH, 6, 4, 4, 'c98ad6', 1.8)
    rope(i, [(18, 82), (28, 50), (50, 50), (72, 50), (82, 18)]); rope(i, [(18, 82), (52, 76), (50, 50), (48, 24), (82, 18)])
    i.star(50, 50, 13, WHITE, 8, .5, 0, 3.5)
    return i

def snap():
    i = Icon(DEEP, DEEP2, 62); i.rays(50, 50, 26, 26, width=6)
    rope(i, [(-6, 106), (10, 74), (26, 80), (28, 62), (42, 58)], 15); rope(i, [(106, -6), (90, 26), (74, 20), (72, 38), (58, 42)], 15)
    i.star(50, 50, 29, GOLD, 9, .45, 12, 5, WHITE)
    for x, y, s, t in ((26, 26, 8, 225), (74, 74, 8, 45), (50, 88, 5, 90), (14, 48, 5, 180)): i.shard(x, y, s, t, PALE, ICE)
    return i

def split():
    i = Icon(SEA, SEA2, 63); i.rays(62, 40, 22, 30, width=5)
    i.solid(curve([(-10, 60), (16, 52), (30, 70), (28, 110), (-10, 110)], closed=True), FLESH, FSH, 6, 5, 5, 'c98ad6', 2)
    i.solid(ribbon([(16, 72), (34, 82), (46, 72)], [15, 5, 11]), FLESH, FSH, 5, 2, 3)
    i.solid(curve([(62, 20), (84, 30), (90, 58), (78, 80), (56, 82), (40, 64), (42, 36)], closed=True), FLESH, FSH, 6, 6, 6, 'c98ad6', 2)
    for x, y, l, w, a in ((50, 30, 26, 11, -122), (68, 24, 30, 12, -78), (84, 38, 24, 10, -36)): crystal(i, x, y, l, w, a, ink=4.5)
    eye(i, 65, 53, 20, 17, ICE, -8)
    return i

def burrow():
    i = Icon(DEEP, DEEP2, 64); i.rays(50, 58, 24, 40, width=5)
    i.solid(curve([(50, 46), (88, 54), (98, 70), (80, 86), (50, 92), (20, 86), (2, 70), (12, 54)], closed=True), '241a38', '0d0818', 5, 0, 4)
    for x, y, l, w, a in ((14, 64, 34, 13, -128), (32, 56, 38, 14, -108), (68, 56, 38, 14, -72), (86, 64, 34, 13, -52)): crystal(i, x, y, l, w, a, ink=5)
    i.solid(curve([(50, 40), (68, 52), (72, 76), (50, 84), (28, 76), (32, 52)], closed=True), '0d0818', '0d0818', 4, 0, 0)
    for s in (1, -1): i.flat([(50+s*5, 66), (50+s*17, 59), (50+s*15, 68)], ICE)
    for x, y, l, w, a in ((22, 88, 24, 12, -110), (44, 94, 24, 13, -94), (62, 94, 22, 12, -82), (82, 88, 24, 12, -66)): crystal(i, x, y, l, w, a, ink=4.5)
    return i

ICONS = {
    'shard': shard, 'splinter': splinter, 'infest': infest, 'beam': beam, 'burst': burst, 'pin': pin, 'crystal-lunge': lunge, 'open-core': open_core,
    'hungry-beam': hungry_beam, 'steady-armour': steady, 'rooting-burst': rooting, 'tether': tether, 'tether-snaps': snap, 'split-off': split, 'burrow': burrow,
}

if __name__ == '__main__':
    write(ICONS)
