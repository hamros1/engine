"""The icons of the four long controls, ours, drawn by code. See living_weapon_melee.py for the use."""
import math
from ink import *
from curse_caster import DUSK, DUSK2, LILAC, MAG, MDK, PINK, VIO, VSH
from living_weapon_melee import NIGHT, PET
from machine_caster import torn
from psychic_caster import person, rock

def sleep():
    i = Icon('4b2a86', '8a5ad0', 401); i.rays(50, 60, 22, 48, width=6)
    # the moon, and under it an eye that has fallen shut
    d = lambda x, y, r, a: (x+math.cos(math.radians(a))*r, y+math.sin(math.radians(a))*r)
    i.solid([d(60, 25, 23, a) for a in range(0, 360, 10)], 'fff0c0', 'e0b04a', 6.5, 3, 4, WHITE, 2)
    i.solid([d(71, 17, 20, a) for a in range(0, 360, 10)], '4b2a86', '4b2a86', 5, 0, 0)
    lid = curve([(3, 56), (24, 46), (50, 42), (76, 46), (97, 56), (78, 72), (50, 79), (22, 72)], 8, True)
    for x, y, dx, l in ((13, 66, -10, 19), (29, 74, -6, 23), (50, 78, 0, 24), (71, 74, 6, 23), (87, 66, 10, 19)): i.solid(ribbon([(x, y-4), (x+dx*.6, y+l*.6), (x+dx, y+l)], [12, 9, 0], 5), PINK, MAG, 5, 2, 2)
    i.solid(lid, 'f1dcff', 'a97be0', 7, 0, 8, WHITE, 2.6)
    i.ink([(1, 56), (22, 71), (50, 78), (78, 71), (99, 56)], [3, 9, 11, 9, 3])
    return i

def swallow():
    i = Icon('3a0d3c', 'a83078', 402); i.rays(50, 50, 28, 40, width=8)
    # two jaws out of the ground, and somebody small between them
    i.solid(ring(50, 52, 33, 30), '16071c', '16071c', 5, 0, 0)
    person(i, 50, 56, 27, [([(0, -.3), (0, .1), (0, .5)], .5, .42), ([(-.1, .4), (-.3, .9), (-.2, 1.3)], .26, .18), ([(.1, .4), (.35, .85), (.5, 1.2)], .26, .18), ([(-.2, -.2), (-.7, -.4), (-.9, -.9)], .22, .15), ([(.2, -.2), (.7, -.3), (.95, -.8)], .22, .15)], (0, -.75, .3), 'ffe2a8', 'd98a34', 5)
    for s in (1, -1):
        j = lambda pts: [(50+s*(x-50), y) for x, y in pts]
        i.solid(j(curve([(48, 110), (90, 112), (112, 70), (108, 24), (84, -10), (50, -8), (56, 6), (74, 14), (84, 34), (85, 58), (78, 78), (60, 92)], 7, True)), FLESH, FSH, 6.5, 4*s, 4, 'b873c4', 2)
        for x, y, a, l, w in ((63, 8, 108, 21, 8), (80, 26, 150, 21, 9), (84, 52, 184, 18, 9), (73, 80, 225, 21, 9)):
            c, d = math.cos(math.radians(a)), math.sin(math.radians(a)); i.solid(j([(x-d*w, y+c*w), (x+c*l, y+d*l), (x+d*w, y-c*w)]), BONE, BSH, 5, 1.5, 2, WHITE, 1.2)
    return i

def blackout():
    i = Icon('0a0c12', '1d2a33', 403); i.lines(0, 26, width=5)
    face = curve([(50, 3), (77, 10), (88, 36), (82, 64), (66, 88), (50, 97), (34, 88), (18, 64), (12, 36), (23, 10)], 8, True)
    i.solid(face, '59636f', '2b323c', 7, 7, 4, '9fb0bf', 2.2)
    i.solid([(10, 38), (90, 38), (86, 58), (14, 58)], '05070a', '05070a', 5.5, 0, 0)
    # one thin line is all that is left in the visor
    i.flat([(14, 47), (50, 45.6), (86, 47), (86, 49), (50, 50.4), (14, 49)], 'e9fbff'); i.star(50, 48, 11, 'e9fbff', 4, .16, 0, 0)
    i.ink([(38, 78), (50, 78), (62, 78)], [2, 4, 2])
    # and the picture stands still in pieces
    torn(i, ((16, 25, 13), (58, 66, -15), (80, 88, 11)))
    return i

def prison():
    i = Icon('2a1f78', '6f5fe0', 404); i.rays(50, 50, 28, 46, width=8)
    # a ball of rubble. The last of the light comes out between the stones
    i.solid(ring(50, 50, 43, 40), 'e9e2ff', '9b84ff', 7, 0, 0)
    for pts in ([(4, 34), (18, 14), (30, 16), (40, 3), (55, 10), (50, 25), (34, 31), (26, 45)], [(60, 5), (78, 4), (80, 16), (97, 28), (90, 43), (74, 37), (57, 28)], [(80, 45), (98, 50), (93, 66), (97, 78), (80, 88), (68, 70), (72, 55)],
        [(75, 92), (58, 90), (45, 99), (31, 91), (41, 74), (62, 71)], [(25, 92), (10, 80), (12, 68), (1, 56), (4, 42), (22, 52), (36, 70)], [(33, 40), (48, 33), (70, 42), (62, 62), (43, 66), (29, 52)]):
        i.solid(pts, 'a39dbb', '4d4870', 5.5, 6, 6, 'e4e0f4', 2)
    for x, y, s, a in ((8, 8, 9, 40), (94, 10, 8, 130), (95, 94, 9, 220), (6, 95, 8, 310)): i.shard(x, y, s, a, 'a39dbb', '4d4870', 4)
    for p in ([(40, 40), (47, 50), (43, 56), (52, 63)], [(60, 18), (66, 26), (74, 27)], [(20, 28), (30, 24), (34, 30)]): i.stroke(p, [2, 4, 0], '7a5cff', 1)
    return i

ICONS = {'long-sleep': sleep, 'long-swallow': swallow, 'long-blackout': blackout, 'long-prison': prison}

if __name__ == '__main__':
    write(ICONS)
