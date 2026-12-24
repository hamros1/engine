"""The icons of the techniques, one for each spec, ours, drawn by code. The button as it always was is a plain circle on the paper of the vows. See living_weapon_melee.py for the use."""
import math
from ink import *
import living_weapon_melee as weapon
from psychic_caster import flames, person, rock
from curse_healer import flame
from vows import brush, paper, splash

STRING, NIGHTB, NIGHTB2 = 'd8ff5a', '0c2a2c', '15585a'

def plain():
    i = paper(131)
    pts = [(50+math.cos(math.radians(a))*30, 50+math.sin(math.radians(a))*30) for a in range(-70, 276, 15)]
    i.stroke(pts, [5, 11, 12, 11, 7, 2], '17121c', 3); splash(i, 50, 50, 44, 6); return i

def anchor():
    i = Icon(weapon.NIGHT, weapon.PET, 132); i.lines(-20, 26, width=6)
    # a wall, and a claw deep in it
    i.solid([(66, -8), (110, -8), (110, 110), (74, 110), (80, 84), (70, 66), (76, 44), (64, 22)], '9a93ad', '57506e', 6.5, 6, 4, 'd4cee4', 2)
    for p in ([(74, 50), (88, 40), (92, 22), (102, 8)], [(76, 56), (92, 66), (94, 84), (104, 96)], [(78, 53), (94, 52), (108, 58)]): i.ink(p, [6, 4, 0], 1)
    i.solid(ribbon([(-14, 92), (6, 90), (22, 72), (40, 60), (60, 54)], [36, 32, 25, 22, 22]), weapon.FLESH, weapon.FSH, 6, 4, 5, 'b873c4', 2)
    for pts, w in (([(54, 46), (58, 26), (74, 22), (88, 34)], [15, 14, 10, 0]), ([(56, 64), (66, 84), (82, 82), (92, 68)], [15, 14, 10, 0]), ([(56, 54), (72, 50), (92, 52)], [17, 13, 0])): i.solid(ribbon(pts, w), BONE, BSH, 6, 3, 3, WHITE, 1.5)
    i.star(82, 53, 12, weapon.GLOW, 6, .35, 0, 3); return i

def devour():
    i = Icon('3a0d3c', 'e0409a', 133); i.rays(56, 52, 30, 30, width=8)
    i.flat(ring(54, 52, 44, 30), '13071c')
    crystal(i, 34, 84, 66, 25, -48)
    # teeth from every side, and they close
    for k in range(13):
        a = math.radians(k*360/13); d = lambda r, t=0: (54+math.cos(a+t)*r, 52+math.sin(a+t)*r)
        i.solid([d(62, -.24), d(24 if k % 2 else 30), d(62, .24)], BONE, BSH, 5, 3, 2)
    for k in range(26):
        a = k*math.tau/26; i.solid(ring(54+math.cos(a)*62, 52+math.sin(a)*62, 13, 10), weapon.FLESH, weapon.FSH, 4, 2, 3)
    return i

def half_mask():
    i = Icon('1b0f2b', '6b1f58', 134); i.rays(50, 44, 24, 44, width=7)
    face = curve([(50, 4), (76, 10), (86, 34), (80, 62), (64, 86), (50, 97), (36, 86), (20, 62), (14, 34), (24, 10)], closed=True)
    i.solid(face, '2c1838', '1a0d24', 7, 0, 0)
    # one half is bone and grins, the other is still somebody
    i.c.save(); i.path([(50, -10), (110, -10), (110, 110), (46, 110), (54, 88), (46, 70), (55, 52), (46, 34), (53, 16)]); i.c.clip(); i.solid(face, BONE, BSH, 7, 8, 4, WHITE, 2.4)
    i.flat([(56, 74), (84, 62), (80, 80), (58, 92)], '13071c')
    for x in (60, 67, 74): i.flat([(x-3.4, 73-(x-60)*.45), (x+3.4, 71-(x-60)*.45), (x+.4, 84-(x-60)*.5)], BONE)
    i.c.restore(); i.ink([(53, 4), (46, 34), (55, 52), (46, 70), (54, 88), (50, 98)], [2, 5, 5, 5, 4, 1], 1)
    i.solid([(56, 38), (80, 26), (77, 44), (62, 50)], '13071c', '13071c', 3, 0, 0); i.flat(ring(68, 40, 5.4, 14), weapon.MINT); i.flat(ring(67, 39, 2, 10), WHITE)
    i.flat([(24, 40), (42, 45), (38, 51), (27, 48)], WHITE); i.flat(ring(34, 46, 2.8, 10), '13071c')
    for a, b, c in (((62, 8), (76, -4), (96, -4)), ((78, 18), (92, 12), (106, 18))): i.solid(ribbon([a, b, c], [13, 10, 0]), BONE, BSH, 5, 2, 2)
    return i

def second_star():
    i = Icon('120a2c', '6a2f9a', 135); i.rays(28, 24, 30, 26, 'ff8a3c', 5)
    flames(i, 73, 25, 30, 130, 60, (('b0501e', 1.2), ('ffcf5a', 1.04), (WHITE, .8)), 6, 9, 1.0); rock(i, 73, 26, 25, 31, 10, 6, 5, glow='ffc061')
    flames(i, 36, 60, 38, 130, 72, (('c23a1a', 1.2), ('ffcf5a', 1.04), (WHITE, .8)), 6, 5, 1.1); rock(i, 36, 61, 32, 12, 0, 7, 6, glow='ffc061')
    i.star(30, 100, 34, WHITE, 11, .5, 0, 5, 'ffe9a8'); return i

def strings():
    i = Icon(NIGHTB, NIGHTB2, 136); i.rays(50, 4, 22, 30, width=6)
    ends = ((25, 48), (37, 40), (50, 33), (63, 40), (75, 48))
    for k, (x, y) in enumerate(ends):
        a = (26+k*12, 14); i.ink([a, (x, y)], [6, 6], 1); i.stroke([a, (x, y)], [2.8, 2.8], STRING, 1)
    # a hand from above, and somebody small who walks because it does
    i.solid([(20, -14), (80, -14), (78, 6), (22, 6)], '1a3436', '0b1c1e', 6, 0, 4)
    for k in range(5): i.solid(ribbon([(28+k*11, 0), (27+k*11.6, 9), (26+k*12, 17)], [11, 10, 7]), '1a3436', '0b1c1e', 5, 2, 2, STRING, 1.2)
    person(i, 50, 70, 38, [([(0, .3), (0, 0), (.04, -.3)], .4, .46), ([(-.08, .28), (-.4, .56), (-.56, .98)], .26, .15), ([(.08, .28), (.44, .5), (.3, .98)], .26, .15), ([(-.14, -.3), (-.52, -.2), (-.66, -.58)], .18, .13), ([(.18, -.3), (.54, -.24), (.66, -.58)], .18, .13)], (.02, -.7, .23), 'eafbd0', '7fa04a', 5.5)
    return i

def without_walls():
    i = Icon('5a1273', 'ff7fd2', 137); i.rays(50, 38, 34, 44, width=9)
    i.solid(ring(50, 38, 35, 36), 'f545b5', '8a1f74', 6, 0, 0); i.solid(ring(50, 38, 29, 36), '120519', '120519', 4, 0, 0)
    # a gate, and nothing beside it
    i.solid([(-6, 106), (-6, 92), (50, 88), (106, 92), (106, 106)], '1a0826', '1a0826', 5, 0, 0)
    for x in (26, 74): i.solid([(x-6, 96), (x-4.4, 34), (x+4.4, 34), (x+6, 96)], 'd3263f', '7d1030', 5.5, 3, 0, 'ff8a94', 1.6)
    i.solid([(14, 50), (86, 50), (86, 58), (14, 58)], 'd3263f', '7d1030', 5, 0, 3); i.solid(curve([(2, 22), (26, 31), (50, 33), (74, 31), (98, 22)])+curve([(96, 37), (74, 43), (50, 44), (26, 43), (4, 37)]), 'd3263f', '7d1030', 6, 0, 4, 'ff8a94', 1.8)
    for a, b in (((-6, 74), (106, 18)), ((-2, 12), (84, 106)), ((22, 106), (108, 62))): i.stroke([a, ((a[0]+b[0])/2, (a[1]+b[1])/2), b], [0, 9, 0], '17121c', 1); i.stroke([a, ((a[0]+b[0])/2, (a[1]+b[1])/2), b], [0, 4.6, 0], WHITE, 1)
    return i

def in_their_place():
    i = Icon('1c1033', '5b3a86', 138); i.rays(66, 72, 26, 40, 'ffb347', 5)
    i.solid([(-6, 108), (-6, 90), (50, 86), (106, 90), (106, 108)], '120819', '120819', 5, 0, 0)
    # one kneels and goes out, and what burned in them burns in the other
    person(i, 30, 60, 42, [([(-.1, .42), (-.04, .06), (.16, -.24)], .4, .44), ([(-.1, .42), (.28, .5), (.24, .84)], .26, .17), ([(-.14, .44), (-.42, .8), (-.8, .84)], .24, .14), ([(.2, -.2), (.56, .04), (.9, .3)], .18, .13)], (.3, -.6, .23), '6d6688', '3b3558', 5.5)
    person(i, 72, 80, 40, [([(-.5, .02), (0, .0), (.42, .04)], .36, .4), ([(.4, .0), (.8, .1), (1.2, .1)], .24, .14), ([(-.3, -.04), (-.1, .3), (.3, .34)], .16, .12)], (-.74, -.08, .22), 'ffe2a8', 'd98a34', 5.5)
    flame(i, 66, 70, 42, 36); return i

def vector():
    i = Icon('24306e', '7d8be8', 139); i.rays(68, 50, 28, 36, width=7)
    i.solid(curve([(70, 2), (90, 18), (97, 50), (90, 82), (70, 98), (79, 74), (82, 50), (79, 26)], closed=True), 'c9bcff', '7466c9', 6.5, 5, 0, WHITE, 2.4)
    i.star(76, 48, 20, WHITE, 9, .45, 0, 4, 'fff0b0')
    # it comes, and goes back the way it came
    i.solid(ribbon([(-10, 20), (24, 22), (54, 32), (68, 46)], [6, 11, 13, 13]), 'd3263f', '7d1030', 5.5, 2, 3)
    i.solid(ribbon([(69, 48), (62, 68), (44, 74), (26, 74)], [13, 16, 17, 17]), 'ffd35a', 'd08a1e', 6, 2, 4, WHITE, 1.8)
    i.solid([(30, 52), (-4, 75), (31, 97)], 'ffd35a', 'd08a1e', 6, 3, 4, WHITE, 1.8); return i

ICONS = {
    'technique-plain': plain, 'anchor': anchor, 'devour': devour, 'half-mask': half_mask, 'psychic-second-star': second_star, 'machine-strings': strings,
    'curse-without-walls': without_walls, 'curse-in-their-place': in_their_place, 'psychic-vector': vector,
}

if __name__ == '__main__':
    write(ICONS)
