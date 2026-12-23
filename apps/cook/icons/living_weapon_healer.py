"""The icons of the living weapon's healer, ours, drawn by code. Green growth and gold. See living_weapon_melee.py for the use."""
import math
from ink import *

LEAF, LSH, FRESH = '7df08a', '1f8f56', 'e2ffd0'
WOOD, WOOD2 = '0b2f26', '17604a'
MOSS, MOSS2 = '22340f', '4a6b1c'
WARM, WARM2 = '3d1f33', '7c3f5a'
SKIN, SKSH = 'ffd6b8', 'c98a7d'

def heart(x, y, s):
    side = [(0, -.45), (.28, -.95), (.8, -.95), (1.02, -.45), (.75, .2), (0, 1)]
    right = curve(side, 8); return [(x+a*s, y+b*s) for a, b in right] + [(x-a*s, y+b*s) for a, b in right[::-1]]

def spark(i, x, y, s):
    i.star(x, y, s, GOLD, 4, .3, 0, 3.4, WHITE)

def graft():
    i = Icon(WOOD, WOOD2, 71); i.lines(18, 16, width=5)
    i.solid([(-8, 34), (40, 24), (108, 28), (108, 78), (50, 84), (-8, 80)], SKIN, SKSH, 6, 0, 8, 'fff0e2', 2)
    i.solid(curve([(28, 30), (46, 40), (52, 56), (74, 80), (60, 80), (42, 64), (34, 48)], closed=True), LEAF, LSH, 5, 3, 3, FRESH, 1.6)
    for x, y, a in ((33, 38, -28), (45, 52, -36), (55, 65, -40), (65, 77, -40)):
        i.solid(move([(-1, -.16), (0, -.3), (1, -.16), (1, .16), (0, .3), (-1, .16)], x, y, a, 17), BONE, BSH, 4, 1, 2)
    spark(i, 82, 20, 10); spark(i, 16, 92, 7)
    return i

def thread():
    i = Icon(WARM, WARM2, 72); i.rays(50, 50, 20, 42, width=5)
    i.solid(ribbon([(-8, 78), (18, 92), (34, 62), (16, 40), (40, 20), (62, 46), (80, 28)], [6, 7, 7, 7, 7, 6, 4]), LEAF, LSH, 5, 1.5, 2, FRESH, 1.2)
    i.solid([(88, 4), (97, 13), (44, 78), (24, 97), (36, 71)], BONE, BSH, 6, 3, 4, WHITE, 1.8)
    i.path(move([(-1, -.2), (0, -.36), (1, -.2), (1, .2), (0, .36), (-1, .2)], 83, 20, 129, 9)); i.c.set_source_rgb(*INK); i.c.fill()
    i.solid(ribbon([(80, 28), (84, 20), (98, 28), (108, 48)], [4, 4.5, 6, 6]), LEAF, LSH, 4, 1.5, 2)
    return i

def cocoon():
    i = Icon(MOSS, MOSS2, 73); i.rays(50, 54, 22, 40, LEAF, 4)
    i.solid(ribbon([(50, -8), (48, 6), (50, 18)], [10, 7, 12]), LEAF, LSH, 5, 2, 2)
    i.solid(curve([(50, 8), (74, 24), (84, 52), (74, 82), (50, 97), (26, 82), (16, 52), (26, 24)], closed=True), LEAF, LSH, 6, 7, 7, FRESH, 2)
    i.solid(curve([(50, 34), (62, 44), (64, 62), (50, 76), (36, 62), (38, 44)], closed=True), GOLD, 'e08a2c', 5, 3, 3, WHITE, 1.4)
    for pts in ([(24, 26), (50, 36), (77, 30)], [(17, 46), (30, 42), (38, 47)], [(63, 50), (74, 54), (84, 50)], [(20, 70), (34, 72), (42, 72)], [(60, 72), (72, 76), (78, 74)], [(30, 86), (50, 84), (70, 87)]): i.ink(pts, [1, 3.6, 1])
    return i

def gift():
    i = Icon(WOOD, WOOD2, 74); i.rays(58, 40, 24, 36, GOLD, 4)
    i.solid([(60, 2), (92, 13), (89, 46), (60, 76), (31, 46), (28, 13)], BONE, BSH, 6, 6, 6, WHITE, 2)
    i.ink([(60, 8), (60, 40), (60, 70)], [1, 3, 1]); i.solid(heart(60, 32, 16), LEAF, LSH, 5, 3, 3, FRESH, 1.6)
    i.solid([(-8, 72), (18, 66), (40, 70), (66, 66), (84, 54), (94, 58), (90, 68), (66, 90), (40, 98), (-8, 104)], FLESH, FSH, 6, 3, 7, 'c98ad6', 2)
    for x, y in ((64, 78), (50, 84), (36, 86)): i.ink([(x, y-10), (x+3, y-4), (x+1, y+3)], [.4, 2.6, .4])
    return i

def lunge():
    i = Icon(WOOD, WOOD2, 75); i.rays(78, 26, 26, 24, width=6)
    i.solid(ribbon([(-10, 104), (10, 70), (36, 74), (48, 50), (62, 42)], [24, 20, 17, 14, 12]), LEAF, LSH, 6, 3, 4, FRESH, 1.8)
    for x, y, a in ((12, 72, 215), (36, 74, 60), (46, 54, 190)): i.solid(move([(0, 0), (.5, -.36), (1, 0), (.5, .3)], x, y, a, 21), LEAF, LSH, 4.5, 2, 2)
    i.solid(heart(78, 25, 19), 'ff8fc0', 'b0437f', 5.5, 3, 3, 'ffe0ee', 1.6)
    for pts in ([(58, 48), (58, 24), (74, 4)], [(60, 46), (84, 54), (99, 36)]): i.solid(ribbon(pts, [10, 9, 0]), LEAF, LSH, 5, 2, 2, FRESH, 1.2)
    return i

def overflow():
    i = Icon(MOSS, MOSS2, 76); i.rays(50, 40, 28, 24, GOLD, 6)
    # a heart too full: what is in it runs over and down
    i.solid(ribbon([(20, 52), (12, 74), (20, 108)], [9, 15, 11]), GOLD, 'e08a2c', 5, 3, 1, WHITE, 1.4); i.solid(ribbon([(80, 52), (88, 74), (80, 108)], [9, 15, 11]), GOLD, 'e08a2c', 5, 3, 1, WHITE, 1.4)
    i.solid(heart(50, 48, 40), LEAF, LSH, 6, 6, 5, FRESH, 2.2)
    i.solid(curve([(14, 34), (26, 26), (38, 34), (50, 28), (62, 34), (74, 26), (86, 34), (78, 56), (64, 50), (52, 66), (40, 52), (24, 58)], closed=True), GOLD, 'e08a2c', 5, 2, 4, WHITE, 1.8)
    for x, y, s in ((50, 12, 11), (30, 92, 7), (68, 94, 6)): spark(i, x, y, s)
    return i

def offered():
    i = Icon(WARM, WARM2, 77); i.rays(50, 48, 22, 36, width=6)
    i.solid([(-8, 44), (30, 38), (66, 42), (108, 38), (108, 68), (66, 66), (30, 70), (-8, 72)], SKIN, SKSH, 6, 0, 8, 'fff0e2', 2)
    for s in (1, -1):
        m = lambda pts: [(x, 54+s*(y-54)) for x, y in pts]
        for x in (30, 44, 58, 72): i.solid(m([(x-6.5, 20), (x+6.5, 20), (x, 47 if x in (30, 72) else 43)]), BONE, BSH, 4.5, 3, 0, WHITE, 1.2)
        i.solid(m([(14, 26), (32, 23), (51, 21), (70, 23), (88, 26), (82, 6), (51, -8), (20, 6)]), LEAF, LSH, 6, 2, 5*s, FRESH, 1.8)
    for x in (30, 72): tear(i, x, 58, 4, GOLD, 'e08a2c')
    return i

def feeding():
    i = Icon(WOOD, WOOD2, 78); i.lines(-38, 20, width=5)
    i.solid(ribbon([(-8, 40), (12, 66), (24, 72)], [5, 6, 8]), GOLD, 'e08a2c', 4.5, 1.5, 1.5); i.solid(ribbon([(30, 108), (22, 88), (28, 74)], [5, 6, 8]), GOLD, 'e08a2c', 4.5, 1.5, 1.5)
    crystal(i, 22, 78, 84, 31, -41, LEAF, LSH, FRESH, 6)
    i.solid(heart(50, 54, 11), GOLD, 'e08a2c', 4.5, 2, 2, WHITE, 1.2)
    spark(i, 22, 20, 9); spark(i, 82, 78, 11)
    return i

def second_heart():
    i = Icon(WARM, WARM2, 79); i.rays(50, 44, 24, 38, LEAF, 4)
    for pts, w in (([(38, 66), (24, 84), (4, 92), (-6, 108)], [14, 12, 9, 5]), ([(62, 66), (76, 84), (96, 92), (106, 108)], [14, 12, 9, 5]), ([(50, 70), (46, 88), (52, 108)], [14, 11, 8])): i.solid(ribbon(pts, w), LEAF, LSH, 5.5, 2, 3, FRESH, 1.4)
    for pts, w in (([(44, 22), (40, 10), (28, 2)], [12, 11, 13]), ([(60, 24), (64, 10), (76, 4)], [12, 11, 13])): i.solid(ribbon(pts, w), 'ff8fc0', 'b0437f', 5.5, 2, 2)
    i.solid(heart(50, 48, 30), 'ff8fc0', 'b0437f', 6, 6, 5, 'ffe0ee', 2.2)
    i.solid([(14, 50), (34, 50), (41, 34), (52, 66), (60, 44), (65, 50), (86, 50), (86, 55), (62, 55), (59, 53), (52, 78), (41, 47), (37, 55), (14, 55)], WHITE, FRESH, 4, 0, 1)
    return i

ICONS = {
    'graft': graft, 'thread': thread, 'cocoon': cocoon, 'give-armour': gift, 'vine-lunge': lunge, 'overflow': overflow,
    'offered-arm': offered, 'feeding-shard': feeding, 'second-heart': second_heart,
}

if __name__ == '__main__':
    write(ICONS)
