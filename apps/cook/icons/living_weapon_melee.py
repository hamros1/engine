"""The icons of the living weapon's melee, ours, drawn by code.

    python3 apps/cook/icons/living_weapon_melee.py data/free/files [sheet.png]

writes one ink-NAME.rgba of 128 by 128 for each, and a sheet of all of them to look at. Needs pycairo and Pillow."""
import math
import sys
from ink import *
from PIL import Image

BONE, BSH, WHITE = 'efe9d2', 'a79a8c', 'ffffff'
MINT, MSH, GLOW = '43e0b5', '178a7d', 'c8ffe9'
FLESH, FSH = '7a3f86', '46235c'
GOLD = 'ffd35a'
INKY = '0b0913'
NIGHT, PET = '14142b', '27345a'
TEAL, TEAL2 = '0b3440', '14606a'
PLUM, PLUM2 = '2a1440', '55267a'

def slash():
    i = Icon(NIGHT, PET, 3); i.lines(-42, 22, width=5)
    # a blade of bone that has just cut: the cut is a broken white streak across the picture
    i.solid([(-6, 82), (30, 58), (66, 32), (108, -4), (104, 14), (74, 44), (40, 70), (-6, 104)], GLOW, MINT, 6, -3, -6)
    i.flat([(-6, 88), (34, 61), (70, 35), (106, 2), (76, 39), (40, 66), (-6, 97)], WHITE)
    i.solid([(4, -4), (22, -4), (50, 26), (66, 52), (70, 78), (56, 64), (34, 44), (12, 20)], BONE, BSH, 6, 5, -2, WHITE, 1.8)
    i.ink([(14, 4), (38, 32), (60, 60)], [3, 3, 0])
    for x, y, s, t in ((84, 58, 8, 40), (90, 34, 5, 10), (72, 92, 6, 80), (28, 92, 5, 150), (18, 50, 5, 200)): i.shard(x, y, s, t, WHITE, GLOW)
    return i

def rend():
    i = Icon(PLUM, PLUM2, 5); i.lines(128, 20, width=5)
    for k, (x, y, l) in enumerate(((40, -4, 58), (62, 4, 74), (88, 16, 66))):
        ux, uy = -.56, .83; at = lambda t, o=0: (x+ux*l*t - uy*o, y+uy*l*t + ux*o)
        edge = [.0, .16, .27, .4, .52, .66, .78, .92]
        wide = [3, 8, 6, 10, 7.4, 10.5, 8, 7]
        gash = [at(t, w*(1.25 if j % 2 else .8)) for j, (t, w) in enumerate(zip(edge, wide))] + [at(t, -w*(1.2 if j % 2 == 0 else .75)) for j, (t, w) in reversed(list(enumerate(zip(edge, wide))))]
        i.solid(gash, 'e34fd0', '8a2a94', 5, 3, 2)
        i.ink([at(.06), at(.5, 1), at(.95)], [1, 7, 6])
        tip = at(1.36, 3); root = at(.9, 9), at(.86, -9)
        i.solid([root[0], at(1.12, 9), tip, at(1.06, -4), root[1]], BONE, BSH, 5, 3, 3, WHITE, 1.4)
    for x, y, s in ((58, 88, 4.4), (84, 88, 3.6), (14, 74, 3.2)):
        i.solid(curve([(x, y-s*2), (x+s*.9, y+s*.2), (x, y+s), (x-s*.9, y+s*.2)], closed=True), 'e34fd0', '8a2a94', 3.4, 1.3, 1.3)
    return i

def lance(i, x0, y0, x1, y1, w):
    d = math.degrees(math.atan2(y1-y0, x1-x0)); l = math.hypot(x1-x0, y1-y0)
    body = [(0, -.36), (.55, -.42), (.62, -.95), (.7, -.5), (1, 0), (.7, .5), (.62, .95), (.55, .42), (0, .36)]
    i.solid(move(body, x0, y0, d, l, w), BONE, BSH, 6, 2.5, 5, WHITE, 1.6)
    i.ink([(x0+(x1-x0)*t, y0+(y1-y0)*t) for t in (.05, .4, .86)], [2.4, 2.4, 0])

def impale():
    i = Icon(TEAL, TEAL2, 8); i.rays(66, 34, 24, 24)
    i.star(66, 34, 40, MINT, 9, .5, 10, 6, GLOW)
    lance(i, -8, 108, 88, 12, 19)
    for x, y, s, t in ((30, 26, 7, 200), (46, 10, 6, 250), (90, 56, 7, 20), (76, 74, 6, 60), (18, 48, 4, 190)): i.shard(x, y, s, t, BONE, BSH)
    return i

def spike(i, x, base, h, w, lean, light=BONE, shade=BSH, ink=5):
    i.solid([(x-w/2, base), (x-w*.36+lean*.3, base-h*.45), (x+lean, base-h), (x+w*.3+lean*.42, base-h*.42), (x+w/2, base)], light, shade, ink, w*.34, 0)

def forest():
    i = Icon(NIGHT, PET, 4); i.rays(50, 96, 22, 40, width=6)
    i.dots(50, 100, 70, PLUM2, size=2.6)
    for x, h, w, l in ((12, 46, 15, -8), (88, 50, 15, 9), (31, 60, 17, -7), (71, 64, 17, 8)): spike(i, x, 104, h, w, l, '9f93a8', '5d5374')
    for x, h, w, l in ((51, 92, 25, 2), (20, 38, 17, -10), (82, 40, 17, 11), (36, 34, 14, -5), (67, 36, 14, 6)): spike(i, x, 106, h, w, l)
    i.flat([(0, 100), (0, 91), (16, 95), (33, 90), (50, 95), (68, 90), (84, 95), (100, 90), (100, 100)], MINT)
    for x, y, s, t in ((28, 22, 4.5, 240), (75, 18, 5, 300), (88, 34, 3.5, 320)): i.shard(x, y, s, t, BONE, BSH)
    return i

def eye(i, x, y, w, h, iris, turn=0):
    lid = curve([(-1, .1), (-.45, -.62), (.2, -.72), (1, -.05), (.4, .62), (-.4, .62)], closed=True)
    i.solid(move(lid, x, y, turn, w, h), 'fff6d8', 'd9c79a', 6, 0, -4)
    i.c.save(); i.path(move(lid, x, y, turn, w, h)); i.c.clip()
    i.solid([(x+math.cos(a/20*math.tau)*h*.62, y+math.sin(a/20*math.tau)*h*.62) for a in range(20)], iris, MSH, 3, 0, -3)
    i.path([(x+math.cos(a/8*math.tau)*h*(.13 if a % 4 == 0 else .2), y+math.sin(a/8*math.tau)*h*(.52 if a % 4 == 2 else .28)) for a in range(8)])
    i.c.set_source_rgb(*INK); i.c.fill()
    i.c.restore()
    i.flat(move([(-1, -.6), (.2, -1), (.9, -.2), (-.4, .5)], x-h*.28, y-h*.3, 0, h*.16), WHITE)
    i.ink([(p[0], p[1]) for p in move([(-1.12, .2), (-.45, -.66), (.2, -.78), (1.16, -.1)], x, y, turn, w, h)], [1, 6, 7, 1])

def shape():
    i = Icon(PLUM, PLUM2, 6); i.rays(50, 50, 20, 30)
    i.solid([(8, 62), (0, 30), (22, 4), (24, 34), (46, 58), (30, 76)], BONE, BSH, 6, 6, 2, WHITE, 1.8)          # blade
    i.solid([(92, 38), (100, 70), (78, 96), (76, 66), (54, 42), (70, 24)], MINT, MSH, 6, 5, 4, GLOW, 1.8)         # what it becomes
    for a, b in (((82, 78), (92, 72)), ((77, 64), (93, 55)), ((68, 52), (84, 38))): i.ink([a, ((a[0]+b[0])/2+2, (a[1]+b[1])/2+3), b], [1, 3.4, 1])
    for s in (1, -1):
        arc = [(50+s*math.cos(math.radians(a))*30, 50+s*math.sin(math.radians(a))*30) for a in range(-104, -20, 14)]
        i.solid(ribbon(arc, [2, 8, 10, 10]), GOLD, 'c9812e', 5, 1.5, 1.5)
        x, y = arc[-1]; i.solid(move([(-10, -11), (12, 1), (-9, 12)], x+s*2, y+s*2, 62 if s > 0 else 242, 1), GOLD, 'c9812e', 5, 1.5, 1.5)
    return i

def crack():
    i = Icon(TEAL, TEAL2, 9); i.lines(-28, 18, width=4); i.star(76, 24, 25, GOLD, 8, .4, 12, 5, WHITE)
    pts = [(-4, 92), (20, 84), (34, 62), (22, 44), (34, 26), (56, 34), (75, 25)]
    i.solid(ribbon(pts, [24, 21, 18, 15, 12, 8, 2]), BONE, BSH, 6, 3, 4)
    line = curve(pts, 10)
    for k in range(3, 52, 6):
        (x, y), (a, b) = line[k], line[k+1]; l = math.hypot(a-x, b-y) or 1; w = 12 - k*.17; nx, ny = -(b-y)/l, (a-x)/l
        i.ink([(x+nx*w, y+ny*w), (x-nx*w, y-ny*w)], [.6, 2.6, .6])
        i.solid([(x+nx*w*.8, y+ny*w*.8), (x+nx*w*1.75+(a-x)*2, y+ny*w*1.75+(b-y)*2), (a+(a-x)*2+nx*w*.6, b+(b-y)*2+ny*w*.6)], BONE, BSH, 3, 1, 1)
    return i

def bore():
    i = Icon(NIGHT, PET, 11); i.rays(74, 74, 26, 20, width=6)
    i.star(77, 77, 34, GOLD, 9, .45, 5, 5, WHITE)
    cone = [(-14, 34), (34, -14), (50, 12), (81, 81), (12, 50)]
    i.solid([(-10, 38), (38, -10), (52, 18), (80, 80), (18, 52)], BONE, BSH, 6, 5, 7, WHITE, 1.8)
    for t in (.0, .2, .4, .58, .74, .87):
        a = (18+62*t, 52+28*t); b = (52+28*t, 18+62*t); m = ((a[0]+b[0])/2+9*(1-t), (a[1]+b[1])/2+9*(1-t))
        i.ink([a, ((a[0]+m[0])/2+1, (a[1]+m[1])/2+2), m, ((b[0]+m[0])/2+2, (b[1]+m[1])/2), b], [1, 4*(1-t)+1.4, 5*(1-t)+1.4, 3*(1-t)+1, .6])
    for x, y, s, t in ((92, 52, 6, 330), (54, 92, 6, 120), (94, 92, 5, 45), (70, 95, 4, 100)): i.shard(x, y, s, t, WHITE, GOLD)
    return i

def lash():
    i = Icon(PLUM, 'a03c8f', 12); i.rays(70, 50, 24, 22, PLUM2, 7)
    i.flat([(28, 50), (70, 8), (104, 18), (104, 86), (66, 94)], '13071c')
    i.star(80, 51, 21, MINT, 9, .45, 6, 5, WHITE)
    for a, b in (((62, 30), (58, 74)), ((74, 24), (79, 80))): i.stroke([a, ((a[0]+b[0])/2+3, 52), b], [2.6, .8, 2.2], 'd9b6e8')
    up = [(-6, 26), (12, 14), (36, 12), (62, -6), (106, -6), (106, 12), (84, 22), (56, 30), (34, 48), (22, 52), (-6, 48)]
    low = [(-6, 48), (22, 52), (34, 58), (50, 76), (78, 84), (106, 88), (106, 108), (54, 108), (26, 94), (-6, 88)]
    for y, h, line in (((0, 1, 'u'), 1, [(42, 40, 17, 12), (53, 32, 23, 5), (67, 27, 26, 1), (82, 22, 24, -3), (96, 16, 22, -5)]), ((0, 1, 'l'), -1, [(43, 66, 14, 9), (55, 76, 20, 4), (69, 81, 23, 0), (84, 85, 22, -3), (98, 87, 20, -4)])):
        for x, b, l, lean in line: i.solid([(x-6, b-h*5), (x+6.5, b-h*6), (x+lean*.4+1, b+h*l)], BONE, BSH, 4, 3.4, 0)
    i.solid(up, FLESH, FSH, 6, 2, 8, 'c98ad6', 2.2)
    i.solid(low, FLESH, FSH, 6, 3, 7, 'c98ad6', 2)
    for x, y, w in ((22, 30, 7), (36, 24, 8.5), (52, 14, 10)): i.solid([(x-w, y+w*.3), (x-w*.1, y-w*.42), (x+w, y-w*.62), (x+w*.2, y+w*.25)], GOLD, 'e0762c', 3.4, 0, -1.6)
    i.ink([(2, 40), (14, 42), (26, 50)], [0, 3, 1])
    return i

def harden():
    i = Icon(TEAL, TEAL2, 13); i.rays(50, 48, 24, 40)
    for y, w, c, s in ((82, 24, '8d86a0', '544d70'), (64, 36, 'c3bcae', '7a7080'), (45, 45, BONE, BSH), (24, 40, BONE, BSH)):
        half = [(50, y-20), (50+w*.55, y-22), (50+w, y-12), (50+w*.82, y+6), (50, y+18), (50-w*.82, y+6), (50-w, y-12), (50-w*.55, y-22)]
        i.solid(half, c, s, 6, 7, 5, WHITE if y < 50 else None, 1.8)
        i.ink([(50, y-18), (50, y+15)], [.8, 3.2])
    for side in (-1, 1): i.solid([(50+side*36, 26), (50+side*49, 4), (50+side*27, 10)], BONE, BSH, 5, 3, 2)
    i.star(33, 28, 12, WHITE, 4, .2, 0, 0)
    return i

def lunge():
    i = Icon(NIGHT, PET, 14); i.rays(88, 12, 30, 14, width=6)
    i.solid(ribbon([(-12, 88), (8, 96), (26, 84), (34, 66), (46, 54)], [34, 34, 28, 24, 24]), FLESH, FSH, 6, 4, 5, 'b873c4', 2)
    for t in (4, 13, 22, 31, 40):
        p = curve([(-12, 88), (8, 96), (26, 84), (34, 66), (46, 54)])[t+6]; i.ink([(p[0]-6, p[1]-5), (p[0]+1, p[1]), (p[0]+3, p[1]+7)], [.4, 2.6, .4])
    claws = [([(38, 50), (32, 26), (48, 6), (80, 8)], [15, 15, 11, 0]), ([(52, 64), (76, 70), (94, 54), (92, 22)], [15, 15, 11, 0]), ([(47, 53), (62, 40), (74, 32), (84, 15)], [17, 14, 9, 0])]
    for pts, w in claws: i.solid(ribbon(pts, w), BONE, BSH, 6, 3, 3, WHITE, 1.5)
    i.solid(curve([(34, 52), (42, 42), (54, 46), (58, 58), (48, 68), (36, 64)], closed=True), FLESH, FSH, 5, 3, 4, 'b873c4', 1.6)
    i.star(88, 12, 10, GLOW, 4, .25, 0, 0)
    return i

def overgrowth():
    i = Icon(PLUM, PLUM2, 15); i.dots(50, 50, 74, MSH, size=2.6); i.rays(50, 50, 18, 36, MINT, 4)
    for a in range(0, 360, 40):
        d = math.radians(a+12); t = math.radians(a+44); l = 50 if a % 80 else 43
        i.solid(ribbon([(50+math.cos(d)*10, 50+math.sin(d)*10), (50+math.cos(d)*30, 50+math.sin(d)*30), (50+math.cos(t)*l, 50+math.sin(t)*l)], [18, 13, 0]), FLESH if a % 80 else BONE, FSH if a % 80 else BSH, 5, 3, 3)
    eye(i, 50, 50, 31, 25, MINT, -8)
    return i

def free():
    i = Icon(TEAL, TEAL2, 16); i.rays(50, 50, 26, 20, width=6)
    for a0, a1, ox, oy in ((-52, 24, 10, -4), (62, 140, -1, 11), (176, 262, -9, -7)):
        pts = [(50+ox+math.cos(math.radians(a0+(a1-a0)*t/6))*32, 50+oy+math.sin(math.radians(a0+(a1-a0)*t/6))*32) for t in range(7)]
        i.solid(ribbon(pts, [13, 14, 14, 14, 13]), 'a3a9cc', '535882', 6, 3, 4, WHITE, 1.6)
    for a, l in ((-100, 50), (-62, 38), (-20, 36), (38, 54), (76, 36), (112, 34), (158, 54), (205, 36), (232, 40)): spike_at(i, 50, 50, l, a)
    i.star(50, 50, 21, MINT, 9, .55, 8, 5, WHITE)
    for a in (-80, 47, 168, 100): i.shard(50+math.cos(math.radians(a+22))*44, 50+math.sin(math.radians(a+22))*44, 6, a, WHITE, 'a3a9cc')
    return i

def spike_at(i, x, y, l, a):
    i.solid(move([(-.05, -7/l), (.45, -4.6/l), (1, 0), (.45, 4.6/l), (-.05, 7/l)], x, y, a, l), BONE, BSH, 5, 2, 3)

def tear(i, x, y, s, colour='e34fd0', shade='8a2a94'):
    i.solid(curve([(x, y-s*2), (x+s*.9, y+s*.2), (x, y+s), (x-s*.9, y+s*.2)], closed=True), colour, shade, 3.4, 1.3, 1.3)

def saw(x, y, r, teeth, turn=0, lean=14, deep=.72):
    out = []
    for k in range(teeth):
        a = math.radians(turn + 360*k/teeth); b = a + math.radians(lean); out += [(x+math.cos(a)*r*deep, y+math.sin(a)*r*deep), (x+math.cos(b)*r, y+math.sin(b)*r)]
    return out

def ring(x, y, r, n=24): return [(x+math.cos(a/n*math.tau)*r, y+math.sin(a/n*math.tau)*r) for a in range(n)]

def grind():
    i = Icon(NIGHT, PET, 21); i.rays(50, 50, 26, 30, width=6)
    for x, y, r, t in ((70, 30, 33, 5), (34, 64, 42, 0)):
        i.solid(saw(x, y, r, 11, t, 22), BONE, BSH, 6, 4, 5, WHITE, 1.6); i.solid(ring(x, y, r*.46), FLESH, FSH, 5, 2, 3); i.solid(ring(x, y, r*.18), GOLD, 'c98a2c', 4, 1, 1)
        for a in (20, 140, 260): i.ink([(x+math.cos(math.radians(a+k*12))*r*.62, y+math.sin(math.radians(a+k*12))*r*.62) for k in range(5)], [.4, 3, .4])
    for x, y, s, t in ((86, 70, 9, 20), (78, 84, 7, 45), (92, 88, 5, 40), (64, 92, 5, 80)): i.shard(x, y, s, t, WHITE, GOLD)
    return i

def haul():
    i = Icon(TEAL, TEAL2, 22); i.lines(145, 24, width=5)
    pts = [(108, -8), (84, 14), (64, 22), (54, 36)]
    i.solid(ribbon(pts, [14, 14, 13, 14]), FLESH, FSH, 6, 3, 4, 'b873c4', 1.8)
    hook = [(56, 28), (62, 50), (56, 74), (34, 82), (16, 68), (14, 44)]
    i.solid(ribbon(hook, [18, 20, 20, 17, 11, 0]), BONE, BSH, 6, 4, 4, WHITE, 1.8)
    i.solid([(36, 76), (28, 54), (44, 68)], BONE, BSH, 4.5, 2, 2)
    i.solid(move([(-1, -.55), (1, -.55), (1, .55), (-1, .55)], 57, 31, -62, 9, 13), GOLD, 'c98a2c', 5, 2, 2)
    for a, b, c in (((70, 96), (84, 78), (98, 56)), ((52, 100), (58, 95), (66, 86))): i.stroke([a, b, c], [0, 6, 0], GLOW)
    return i

def rupture():
    i = Icon(PLUM, PLUM2, 23); i.rays(50, 52, 26, 22, width=7)
    i.star(50, 52, 50, 'e34fd0', 11, .5, 4, 6); i.star(50, 52, 35, 'ff9bea', 11, .5, 20, 0, WHITE)
    for a, l in ((-95, 45), (-40, 42), (15, 45), (75, 40), (140, 44), (195, 43)): i.ink([(50+math.cos(math.radians(a))*4, 52+math.sin(math.radians(a))*4), (50+math.cos(math.radians(a+9))*l*.5, 52+math.sin(math.radians(a+9))*l*.5), (50+math.cos(math.radians(a-3))*l, 52+math.sin(math.radians(a-3))*l)], [7, 5, 0])
    for x, y, s in ((14, 22, 5), (87, 24, 6), (90, 84, 4.6), (14, 88, 4)): tear(i, x, y, s)
    return i

def reap():
    i = Icon(TEAL, TEAL2, 24); i.rays(50, 50, 22, 16, width=6)
    for turn, light, shade in ((180, MINT, MSH), (0, GLOW, MINT)):
        arc = [(50+math.cos(math.radians(a+turn))*(24+(a+30)*.115), 50+math.sin(math.radians(a+turn))*(24+(a+30)*.115)) for a in range(-30, 171, 18)]
        i.solid(ribbon(arc, [0, 10, 19, 24, 18, 0]), light, shade, 6, -4, -4)
        i.stroke(arc[1:-1], [0, 4, 6, 4, 0], WHITE)
    for a in (-38, 142): i.solid(move([(-.7, -.34), (.2, -.44), (1, 0), (.2, .44), (-.7, .34)], 50+math.cos(math.radians(a))*17, 50+math.sin(math.radians(a))*17, a, 26), BONE, BSH, 5, 3, 3, WHITE, 1.4)
    i.solid(ring(50, 50, 9), FLESH, FSH, 5, 2, 3)
    for x, y, s, t in ((90, 14, 6, 320), (12, 88, 6, 140), (90, 90, 5, 40), (10, 12, 5, 210)): i.shard(x, y, s, t, WHITE, GLOW)
    return i

def step_out():
    i = Icon(NIGHT, PET, 25); i.rays(56, 44, 22, 30, width=6)
    for x, h, w, l in ((10, 70, 18, -5), (90, 76, 18, 6), (26, 52, 16, -8)): spike(i, x, 104, h, w, l, '9f93a8', '5d5374')
    i.solid([(30, 104), (34, 66), (26, 52), (38, 36), (62, 36), (76, 52), (68, 68), (72, 104)], '241a38', '0d0818', 6, 6, 3, MINT, 1.8)
    i.solid(curve([(50, 8), (64, 18), (62, 36), (50, 44), (38, 36), (36, 18)], closed=True), '241a38', '0d0818', 6, 4, 3, MINT, 1.8)
    i.flat([(39, 24), (48, 30), (40, 31)], MINT); i.flat([(61, 24), (52, 30), (60, 31)], MINT)
    for x, h, w, l in ((18, 34, 16, -6), (46, 26, 15, 3), (66, 32, 15, 5), (84, 40, 16, 5)): spike(i, x, 106, h, w, l)
    return i

def shed_skin():
    i = Icon(PLUM, PLUM2, 26); i.rays(50, 50, 24, 36, width=6)
    i.solid([(50, 14), (70, 20), (76, 42), (68, 72), (50, 92), (32, 72), (24, 42), (30, 20)], MINT, MSH, 6, 5, 5, GLOW, 2)
    for s in (1, -1):
        m = lambda pts: [(50+s*(x-50), y) for x, y in pts]
        i.solid(m([(58, 44), (64, 38), (73, 38), (68, 47), (60, 49)]), WHITE, GOLD, 4, 0, -2); i.ink(m([(53, 62), (55, 66), (53, 69)]), [0, 2.4, 0])
        # the old face, torn down the middle and falling to both sides
        i.solid(m([(54, 2), (74, 4), (92, 22), (98, 50), (92, 78), (76, 98), (70, 90), (78, 74), (72, 64), (82, 52), (74, 40), (78, 28), (66, 20), (64, 10)]), 'e3d9cb', '9c8f96', 6, 5*s, 4, WHITE, 1.8)
        i.path(m([(82, 32), (93, 38), (90, 47), (83, 42)])); i.c.set_source_rgb(*INK); i.c.fill()
        i.ink(m([(80, 78), (87, 70), (90, 62)]), [.4, 2.4, .4])
    return i

def last_bite():
    i = Icon('3a0f3d', 'a03c8f', 27); i.rays(50, 50, 24, 30, width=7)
    i.flat([(-2, 30), (50, 20), (102, 30), (102, 72), (50, 82), (-2, 72)], '13071c')
    for up in (True, False):
        s = 1 if up else -1; m = lambda pts: pts if up else [(x, 100-y) for x, y in pts]
        for x, b, l in ((8, 26, 24), (24, 22, 32), (41, 19, 27), (58, 19, 27), (75, 22, 32), (92, 26, 24)) if up else ((0, 28, 18), (16, 24, 26), (33, 20, 29), (50, 18, 24), (67, 20, 29), (84, 24, 26), (100, 28, 18)):
            i.solid(m([(x-8.4, b-4), (x+8.4, b-4), (x+1, b+l)]), BONE, BSH, 4.5, 5*1, 0, WHITE, 1.2)
        i.solid(m([(-6, -8), (106, -8), (106, 24), (84, 25), (66, 20), (50, 16), (34, 20), (16, 25), (-6, 24)]), FLESH, FSH, 6, 0, 6*s, 'c98ad6', 1.8)
    i.star(50, 50, 12, 'e34fd0', 7, .45, 0, 4, WHITE)
    return i

def flying_cuts():
    i = Icon(NIGHT, PET, 28); i.lines(-24, 26, width=5)
    for x, y, s in ((24, 68, 25), (48, 46, 32), (74, 28, 25)):
        arc = [(x+math.cos(math.radians(a))*s*1.05-s*.5, y+math.sin(math.radians(a))*s*1.05+s*.1) for a in range(-98, 58, 13)]
        i.solid(ribbon(arc, [0, s*.24, s*.44, s*.26, 0]), GLOW, MINT, 5.5, -3, -3)
        i.stroke([(p[0]+1, p[1]-1) for p in arc[1:-1]], [0, 3, 0], WHITE)
    for x, y, s, t in ((90, 60, 6, -20), (68, 82, 5, -30), (10, 34, 5, 160)): i.shard(x, y, s, t, WHITE, GLOW)
    return i

def open_vein():
    i = Icon(PLUM, PLUM2, 29); i.lines(20, 14, width=5)
    i.solid([(-8, 40), (30, 26), (66, 22), (108, 30), (108, 74), (66, 72), (30, 78), (-8, 88)], 'd9a78e', '9a5f63', 6, 0, 8, 'ffdcc4', 2)
    i.solid([(12, 58), (30, 42), (42, 50), (56, 34), (68, 46), (90, 42), (76, 56), (60, 58), (50, 70), (38, 60)], 'e34fd0', '8a2a94', 6, 2, 3)
    i.solid([(30, 55), (44, 53), (58, 44), (68, 50), (56, 52), (48, 60)], 'ff9bea', 'e34fd0', 0, 1, 1)
    for x0, x1, h in ((44, 38, 30), (62, 66, 24)): i.solid(ribbon([(x0, 60), (x0+(x1-x0)*.5, 74), (x1, 66+h)], [9, 7, 5]), 'e34fd0', '8a2a94', 4.5, 1.5, 1)
    for x, y, s in ((36, 98, 5), (78, 88, 4.4), (16, 20, 4), (84, 14, 5), (50, 14, 3.6)): tear(i, x, y, s)
    return i

def thorns():
    i = Icon(TEAL, TEAL2, 30); i.rays(50, 50, 24, 40, width=5)
    for a, l in ((-90, 50), (-55, 45), (-125, 45), (-18, 49), (198, 49), (22, 46), (158, 46), (62, 48), (118, 48)): 
        x, y = 50+math.cos(math.radians(a))*18, 50+math.sin(math.radians(a))*18; i.solid(move([(0, -.28), (1, 0), (0, .28)], x, y, a, l-16), BONE, BSH, 5, 3, 3, WHITE, 1.2)
    i.solid(ring(50, 50, 27), FLESH, FSH, 6, 6, 7, 'c98ad6', 2)
    for a in range(-90, 270, 60): i.solid(move([(0, -.34), (1, 0), (0, .34)], 50+math.cos(math.radians(a))*7, 50+math.sin(math.radians(a))*7, a, 16), BONE, BSH, 4, 1.6, 1.6)
    i.solid(ring(50, 50, 7), GOLD, 'c98a2c', 4, 2, 2)
    return i

def half_monster():
    i = Icon(PLUM, 'a03c8f', 31); i.rays(50, 46, 26, 34, width=6)
    man = [(50, 10), (30, 14), (20, 34), (22, 58), (34, 78), (50, 90)]; beast = [(50, 10), (70, 12), (84, 32), (84, 56), (72, 76), (50, 94)]
    hair = [(50, 20), (48, 2), (34, 6), (22, 0), (20, 14), (8, 18), (15, 34), (10, 48), (20, 56), (24, 38), (32, 26), (40, 30)]
    i.solid(man, 'f3d3bd', 'c08f8b', 6, -5, 2); i.solid(hair, '2c2148', '150d26', 5, 3, 2)
    for x, y, tx, ty in ((70, 16, 90, -6), (80, 28, 104, 14), (83, 46, 108, 42), (78, 64, 100, 76)): i.solid([(x-6, y-6), (tx, ty), (x+2, y+8)], BONE, BSH, 5, 2, 3, WHITE, 1.2)
    i.solid(beast, FLESH, FSH, 6, 6, 5, 'c98ad6', 2)
    i.flat([(30, 47), (44, 48), (43, 52), (32, 51)], '150d26'); i.solid([(28, 47), (36, 43), (45, 48), (38, 53)], WHITE, 'd9c79a', 3, 0, -1); i.solid(ring(38, 48, 3.2), '5b4b9c', '2c2148', 2, 0, -1)
    i.solid([(55, 52), (62, 40), (78, 36), (74, 50), (62, 55)], GOLD, 'e0762c', 4.5, 0, -3); i.path([(66, 39), (68.4, 46), (66, 53), (63.6, 46)]); i.c.set_source_rgb(*INK); i.c.fill()
    i.ink([(37, 72), (44, 73), (50, 72)], [.6, 2.6, 2])
    i.flat([(50, 68), (76, 62), (70, 78), (50, 86)], '16081f')
    for x, y, h in ((54, 68, 9), (61, 66, 11), (68, 65, 9)): i.solid([(x-3.4, y-1), (x+3.4, y-1), (x, y+h)], BONE, BSH, 2.6, 1, 0)
    i.ink([(50, 10), (49, 40), (51, 66), (50, 92)], [2, 4, 4, 2])
    return i

def dash():
    i = Icon(NIGHT, PET, 32); i.lines(-14, 34, width=6)
    # leaning far forward, arms thrown back
    trunk = [(76, 26), (84, 36), (78, 46), (62, 56), (50, 68), (38, 66), (44, 52), (58, 34)]
    arms = [[(70, 30), (50, 24), (28, 30), (4, 22), (26, 38), (50, 38), (68, 42)], [(66, 40), (48, 44), (30, 52), (12, 50), (30, 60), (50, 54), (66, 50)]]
    legs = [[(48, 56), (70, 66), (84, 62), (98, 78), (104, 74), (88, 50), (70, 54), (58, 48)], [(40, 58), (30, 76), (10, 82), (-6, 98), (14, 92), (36, 88), (52, 68)]]
    head = [(74, 22), (78, 10), (90, 6), (100, 14), (98, 26), (88, 34), (78, 32)]
    band = [(80, 12), (62, 8), (44, 12), (30, 4), (42, 18), (62, 16), (80, 19)]
    for d, col in ((-24, '16505c'), (-12, '1f8077')):
        for part in (trunk, head, *arms, *legs): i.flat([(x+d, y+3) for x, y in part], col)
    for part in (arms[0], legs[1]): i.solid(part, MINT, MSH, 5, 2, 3)
    for part in (legs[0], trunk, arms[1], head): i.solid(part, GLOW, MINT, 5, 3, 4, WHITE, 1.4)
    i.solid(band, 'e34fd0', '8a2a94', 4, 0, 2.4)
    i.ink([(90, 17), (98, 19)], [1, 4])
    return i

def third():
    i = Icon(TEAL, TEAL2, 33); i.rays(72, 74, 20, 30, width=5)
    for k, (x, col, sh) in enumerate(((20, '8d86a0', '544d70'), (42, 'c3bcae', '7a7080'), (70, GLOW, MINT))):
        w = (11, 13, 21)[k]; i.solid(ribbon([(x+20, 2-k*3), (x+9, 40), (x-13, 96+k*3)], [0, w, 0]), col, sh, 6, 3, 1, WHITE, 1.6)
    return i

def frenzy():
    i = Icon('3a0f3d', 'a03c8f', 34); i.rays(50, 50, 26, 24, width=7)
    for s, x in ((1, 0), (-1, 100)):
        for k, (a, b, c) in enumerate((((10, 98), (28, 70), (72, 14)), ((-4, 78), (16, 50), (52, 4)), ((30, 104), (52, 82), (92, 34)))):
            i.solid(ribbon([(x+s*p[0], p[1]) for p in (a, b, c)], [15, 13, 0]), BONE if s > 0 else MINT, BSH if s > 0 else MSH, 5.5, 3, 3, WHITE, 1.4)
    return i

def stored():
    i = Icon(TEAL, TEAL2, 35); i.rays(50, 52, 24, 34, GOLD, 4)
    i.solid([(50, 4), (90, 16), (86, 58), (50, 98), (14, 58), (10, 16)], BONE, BSH, 6, 7, 6, WHITE, 2)
    i.solid([(50, 16), (78, 25), (75, 54), (50, 82), (25, 54), (22, 25)], FSH, '1d0c2c', 5, -4, -4)
    i.star(50, 46, 27, GOLD, 8, .48, 10, 5, WHITE)
    for a, b in (((18, 14), (30, 30)), ((84, 60), (70, 52)), ((44, 92), (48, 76))): i.ink([a, ((a[0]+b[0])/2+3, (a[1]+b[1])/2-2), b], [4, 3, 0])
    return i

def fed():
    i = Icon(PLUM, PLUM2, 36); i.rays(50, 56, 22, 34, MINT, 4)
    i.solid(curve([(50, 6), (72, 22), (84, 52), (76, 82), (50, 96), (24, 82), (16, 52), (28, 22)], closed=True), FLESH, FSH, 6, 6, 7, 'c98ad6', 2)
    i.star(50, 60, 23, MINT, 9, .52, 0, 5, WHITE)
    for p, w in (([(20, 40), (34, 48), (30, 64)], [0, 3.4, 0]), ([(80, 42), (68, 50), (72, 66)], [0, 3.4, 0]), ([(50, 84), (46, 90), (52, 95)], [0, 3, 0])): i.ink(p, w)
    for x, h in ((34, 12), (44, 15), (56, 15), (66, 12)): i.solid([(x-5, 20), (x+5, 20), (x+(1 if x < 50 else -1)*3, 20+h)], BONE, BSH, 4, 2, 0)
    i.solid([(24, 22), (36, 10), (50, 5), (64, 10), (76, 22), (50, 20)], FLESH, FSH, 5, 2, 3, 'c98ad6', 1.6)
    return i

def whip():
    i = Icon(TEAL, TEAL2, 37); i.rays(50, 50, 20, 44, width=5)
    pts = [(50+math.cos(math.radians(a))*(6+a/22), 52+math.sin(math.radians(a))*(6+a/22)) for a in range(0, 800, 30)]
    i.solid(ribbon(pts, [4, 8, 10, 12, 13, 14, 15], 5), BONE, BSH, 5, 2, 3, WHITE, 1.4)
    line = curve(pts, 5)
    for k in range(20, len(line)-2, 6):
        (x, y), (a, b) = line[k], line[k+1]; l = math.hypot(a-x, b-y) or 1; w = 3+k/len(line)*4; i.ink([(x-(b-y)/l*w, y+(a-x)/l*w), (x+(b-y)/l*w, y-(a-x)/l*w)], [.6, 2.4, .6])
    return i

def drill():
    i = Icon(NIGHT, PET, 38); i.rays(50, 96, 24, 30, width=6)
    i.solid([(12, 4), (88, 4), (84, 26), (50, 100), (16, 26)], BONE, BSH, 6, 9, 3, WHITE, 2)
    for t in (.02, .2, .38, .55, .71, .85):
        w = 34*(1-t)+1; y = 26+70*t; i.ink([(50-w, y), (50-w*.3, y+9*(1-t)+1), (50+w*.4, y+6*(1-t)), (50+w, y-7*(1-t))], [1.4, 5.5*(1-t)+1.4, 5*(1-t)+1.2, .8])
    i.solid([(6, -6), (94, -6), (94, 16), (6, 16)], FLESH, FSH, 6, 0, 6, 'c98ad6', 2)
    return i

def surprise():
    i = Icon('4a1b10', 'c4641f', 39); i.rays(50, 52, 28, 26, GOLD, 7)
    eye(i, 50, 52, 42, 34, GOLD, -6)
    return i

def piece():
    i = Icon(TEAL, TEAL2, 40); i.rays(50, 56, 20, 38, MINT, 4)
    i.solid([(22, 26), (50, 10), (82, 22), (78, 52), (62, 66), (54, 88), (36, 70), (18, 58)], BONE, BSH, 6, 8, 7, WHITE, 2)
    i.ink([(50, 14), (46, 38), (56, 56), (53, 82)], [1, 4, 3, .6]); i.ink([(47, 38), (32, 46), (22, 56)], [3, 2.6, .4])
    for x, y, s, t in ((88, 72, 7, 40), (14, 82, 7, 130), (76, 90, 5, 80)): i.shard(x, y, s, t, BONE, BSH)
    return i

def slammed():
    i = Icon(NIGHT, PET, 41)
    for r in range(4):
        for c in range(-1, 4): i.solid([(c*34+(r % 2)*17+1, r*26+1), (c*34+(r % 2)*17+32, r*26+1), (c*34+(r % 2)*17+32, r*26+24), (c*34+(r % 2)*17+1, r*26+24)], '4a5480', '2f3760', 3, 2, 2)
    i.star(50, 50, 47, INKY, 9, .55, 6, 0); i.star(50, 50, 34, GOLD, 9, .5, 16, 5, WHITE)
    for a in (-70, 5, 100, 170, 235): i.ink([(50+math.cos(math.radians(a))*28, 50+math.sin(math.radians(a))*28), (50+math.cos(math.radians(a+8))*44, 50+math.sin(math.radians(a+8))*44), (50+math.cos(math.radians(a-3))*66, 50+math.sin(math.radians(a-3))*66)], [7, 4, 0])
    return i

def twin():
    i = lunge(); 
    i.solid([(4, 6), (24, 6), (24, 30), (4, 30)], INKY, '000000', 0)
    for x in (9, 17): i.solid(ribbon([(x+3, 8), (x+1, 18), (x-2, 29)], [0, 6, 0]), GLOW, MINT, 3, 1, 1)
    return i

ICONS = {
    'slash': slash,
    'rend': rend,
    'impale': impale,
    'bone-forest': forest,
    'lash': lash,
    'harden': harden,
    'lunge': lunge,
    'overgrowth': overgrowth,
    'break-free': free,
    'change-shape': shape,
    'crack': crack,
    'bore': bore,
    'grind': grind,
    'haul': haul,
    'rupture': rupture,
    'reap': reap,
    'bone-step': step_out,
    'shed-skin': shed_skin,
    'last-bite': last_bite,
    'flying-cuts': flying_cuts,
    'open-vein': open_vein,
    'thorns': thorns,
    'half-monster': half_monster,
    'dash': dash,
    'third-blow': third,
    'frenzy': frenzy,
    'stored-blows': stored,
    'lash-fed': fed,
    'whip': whip,
    'drill': drill,
    'surprise': surprise,
    'piece': piece,
    'slammed': slammed,
    'twin-lunge': twin,
}

if __name__ == '__main__':
    images = {name: draw().image().convert('RGBA').resize((128, 128), Image.LANCZOS) for name, draw in ICONS.items()}
    for name, image in images.items():
        with open(f'{sys.argv[1]}/ink-{name}.rgba', 'wb') as out:
            out.write(image.tobytes())
    if len(sys.argv) > 2:
        sheet = Image.new('RGB', (7 * 140 + 12, -(-len(images) // 7) * 140 + 12), (30, 29, 40))
        for k, image in enumerate(images.values()):
            sheet.paste(image.convert('RGB'), (12 + k % 7 * 140, 12 + k // 7 * 140))
        sheet.save(sys.argv[2])
