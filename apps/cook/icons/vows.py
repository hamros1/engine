"""The icons of the five vows, and the two marks that everybody can have, ours, drawn by code. Black ink on old paper with one strong colour. See living_weapon_melee.py for the use."""
import math, random
from ink import *
from psychic_caster import person
from psychic_support import palm

PAPER, PAPER2, PALE = 'e9d8ad', 'd3bb85', 'f7ecd0'
BLACK, SOOT = '17121c', '17121c'
HOT = 'fff0b0'
BLUE, TEALY, VIOLET, ORANGE, BLOOD = '2f63d8', '12a594', '8a3fd0', 'f08a1c', 'c8203a'

def paper(seed, x=50, y=50):
    """Old paper: a few fibres, dark corners and spots of ink."""
    i = Icon(PAPER, PAPER2, seed); i.rays(x, y, 22, 40, width=6)
    for a, b in ((0, 0), (100, 0), (0, 100), (100, 100)): i.flat(curve([(a+math.cos(k*.9)*i.r.uniform(8, 17), b+math.sin(k*.9)*i.r.uniform(8, 17)) for k in range(7)], closed=True), 'b8965a')
    return i

def splash(i, x, y, reach, count=9, colour=BLACK):
    for _ in range(count):
        a, d = i.r.uniform(0, math.tau), reach*i.r.uniform(.8, 1.3); i.flat(ring(x+math.cos(a)*d, y+math.sin(a)*d, i.r.uniform(.8, 2.6), 10), colour)

def brush(i, points, w, colour=BLACK, steps=6):
    """A stroke of a dry brush: one body and hairs beside it."""
    i.stroke(points, [w*.7, w, w*.8, w*.2], colour, steps)
    for o in (-.62, .6): i.stroke([(x+w*o*.7, y+w*o*.7) for x, y in points[len(points)//3:]], [0, w*.16, w*.1, 0], colour, steps)

def disc(i, x, y, r, colour):
    """The one colour: a sun put down with a full brush."""
    i.flat([(x+math.cos(a/40*math.tau)*r*i.r.uniform(.96, 1.03), y+math.sin(a/40*math.tau)*r*i.r.uniform(.96, 1.03)) for a in range(40)], colour)

def standing():
    i = paper(121, 50, 40); disc(i, 50, 42, 39, BLUE)
    # he stands, whatever comes
    i.flat([(38, 24), (50, 20), (62, 24), (80, 34), (83, 56), (70, 58), (66, 62), (74, 78), (88, 96), (62, 97), (54, 76), (50, 70), (46, 76), (38, 97), (12, 96), (26, 78), (34, 62), (30, 58), (17, 56), (20, 34)], BLACK)
    i.flat(curve([(50, 4), (60, 9), (60, 21), (50, 28), (40, 21), (40, 9)], closed=True), BLACK); i.flat([(42, 13), (30, 4), (32, 14), (22, 12), (40, 21)], BLACK)
    i.flat([(42, 15), (49, 18), (43, 19)], PALE); i.flat([(58, 15), (51, 18), (57, 19)], PALE)
    i.stroke([(24, 48), (44, 42), (64, 50)], [2, 3, 0], PALE); i.stroke([(76, 48), (58, 43), (38, 52)], [2, 3, 0], PALE); i.stroke([(35, 60), (50, 63), (65, 60)], [1, 3.4, 1], BLUE)
    brush(i, [(-4, 97), (40, 95), (104, 98)], 7)
    for p in ([(20, 97), (12, 102), (10, 108)], [(80, 97), (90, 102), (92, 108)]): i.ink(p, [4, 3, 1])
    splash(i, 50, 60, 44, 8); return i

def empty():
    i = paper(122)
    pts = [(50+math.cos(math.radians(a))*39, 50+math.sin(math.radians(a))*39) for a in range(-60, 262, 14)]
    i.stroke(pts, [4, 15, 17, 14, 8, 2], TEALY, 3); i.stroke([(50+(x-50)*.86, 50+(y-50)*.86) for x, y in pts[4:]], [0, 1.6, 1.2, 0], TEALY, 3)
    # a runner with nothing where the heart was
    person(i, 46, 54, 52, [([(-.04, .16), (.08, -.12), (.2, -.36)], .36, .46), ([(-.04, .16), (.36, .28), (.32, .7), (.5, .74)], .25, .14), ([(-.04, .16), (-.3, .48), (-.84, .52)], .25, .13), ([(.1, -.44), (-.3, -.36), (-.6, -.62)], .17, .11), ([(.26, -.42), (.46, -.1), (.84, -.26)], .17, .11)], (.38, -.72, .19), BLACK, BLACK, 0)
    i.flat(ring(53, 38, 8, 20), PALE); i.flat(ring(54, 39, 5.6, 20), TEALY); i.flat(ring(55, 40, 4.4, 20), PALE)
    for y, a, b in ((30, 2, 26), (62, -2, 18), (88, 4, 30)): i.stroke([(b, y), ((a+b)/2, y+1), (a-6, y)], [3.4, 2.6, 0], BLACK)
    splash(i, 40, 60, 40, 7); return i

def open_vow():
    i = paper(123); i.rays(50, 50, 24, 46, VIOLET, 5)
    lid = curve([(-4, 54), (22, 26), (54, 18), (84, 32), (104, 52), (80, 76), (50, 84), (20, 76)], closed=True)
    i.flat(lid, PALE); i.c.save(); i.path(lid); i.c.clip(); disc(i, 50, 50, 27, VIOLET)
    for k in range(18):
        a = k*math.tau/18; i.ink([(50+math.cos(a)*26, 50+math.sin(a)*26), (50+math.cos(a)*17, 50+math.sin(a)*17)], [2, .4], 1)
    i.flat(ring(50, 50, 13, 24), BLACK); i.flat(ring(41, 40, 5.4, 14), 'ffffff'); i.flat(ring(58, 59, 2.6, 12), 'ffffff'); i.c.restore()
    i.stroke([(-6, 58), (20, 28), (54, 17), (86, 32), (106, 54)], [3, 11, 13, 10, 2], BLACK); i.stroke([(0, 58), (22, 77), (50, 85), (80, 77), (102, 54)], [2, 5, 6, 5, 1], BLACK)
    for a, b, c in (((16, 32), (8, 20), (6, 8)), ((36, 20), (32, 8), (32, -4)), ((58, 18), (62, 6), (70, -4)), ((78, 27), (88, 16), (96, 10))): i.stroke([a, b, c], [7, 4, 0], BLACK)
    brush(i, [(34, 86), (32, 94), (33, 104)], 5, VIOLET); splash(i, 50, 60, 48, 6); return i

def glass(i, level):
    """An hourglass: how much is still above, from 0 to 1."""
    for y in (8, 92): i.flat([(20, y-6), (80, y-7), (82, y+6), (18, y+6)], BLACK)
    up, low = [(26, 14), (74, 14), (72, 32), (54, 50), (46, 50), (28, 32)], [(46, 50), (54, 50), (72, 68), (74, 86), (26, 86), (28, 68)]
    for p in (up, low): i.flat(p, PALE); i.path(p); i.c.set_source_rgb(*INK); i.c.set_line_width(5); i.c.stroke()
    return up, low

def late():
    i = paper(124); glass(i, 1)
    i.flat([(29, 20), (71, 18), (69.6, 31), (53, 47), (47, 47), (30.4, 31)], ORANGE); i.flat([(29, 20), (44, 24), (60, 18), (71, 20), (71, 15), (29, 15)], PALE)
    i.stroke([(50, 46), (50, 64), (50, 78)], [4, 2.4, 2], ORANGE); i.flat([(34, 84), (50, 75), (66, 84)], ORANGE)
    i.stroke([(33, 60), (31, 72), (32, 80)], [0, 3, 0], 'ffffff'); splash(i, 50, 50, 44, 9)
    for s in (1, -1): brush(i, [(50+s*38, 24), (50+s*42, 50), (50+s*37, 78)], 5)
    return i

def late_kept():
    i = Icon(BLACK, ORANGE, 125); i.rays(50, 58, 30, 24, ORANGE, 12)
    i.star(50, 58, 64, ORANGE, 16, .7, 4, 0); i.star(50, 62, 50, 'ffd05a', 16, .7, 12, 0, 'fff6d6')
    # the same glass, run out, and all of it burns
    glass(i, 0)
    i.flat([(29, 20), (71, 18), (69.6, 31), (53, 47), (47, 47), (30.4, 31)], BLACK); i.flat([(46, 53), (54, 53), (69.4, 69), (71, 83), (29, 83), (30.6, 69)], ORANGE)
    i.flat([(50, 48), (56, 60), (64, 62), (62, 72), (70, 82), (30, 82), (38, 72), (36, 62), (44, 60)], 'fff6d6')
    return i

def blood():
    i = paper(126, 50, 50); disc(i, 50, 46, 40, 'd3bb85')
    # sworn with an open hand
    palm(i, 48, 56, 48, PALE, 'cdb37c', 8, 1, 9)
    i.flat([(20, 72), (34, 58), (56, 48), (78, 40), (62, 58), (40, 68)], BLOOD); i.flat([(34, 63), (52, 55), (66, 48), (54, 58)], BLACK)
    for x, y, b, w in ((36, 64, 88, 8), (50, 60, 100, 11), (62, 54, 78, 7)): i.stroke([(x, y), (x+.8, (y+b)/2), (x, b)], [w, w*.6, w*.9], BLOOD); i.flat(curve([(x, b-w), (x+w*.7, b+w*.3), (x, b+w), (x-w*.7, b+w*.3)], closed=True), BLOOD)
    i.stroke([(47, 92), (46, 98), (48, 102)], [0, 2.4, 0], PALE); splash(i, 50, 64, 38, 10, BLOOD); return i

def dampened():
    i = Icon('23272b', '3c444a', 127); i.lines(90, 20, width=5)
    h = move(curve([(0, -.42), (.4, -.8), (.9, -.55), (.86, 0), (.42, .52), (0, .98), (-.42, .52), (-.86, 0), (-.9, -.55), (-.4, -.8)], closed=True), 50, 47, 0, 42)
    i.solid(h, '8f979c', '555d63', 7, 7, 7, 'd5dbde', 2.6)
    inner = move(h, 50-50*.76, 47-47*.76, 0, .76); i.solid(inner, '14181b', '14181b', 4.5, 0, 0)
    # what is left of the life in it
    i.c.save(); i.path(inner); i.c.clip(); i.flat(curve([(0, 63), (30, 59), (50, 64), (72, 60), (100, 64)])+[(100, 110), (0, 110)], '58d878'); i.flat(curve([(0, 63), (30, 59), (50, 64), (72, 60), (100, 64)])+curve([(100, 67), (72, 64), (50, 68), (30, 63), (0, 67)]), 'd2ffd8'); i.c.restore()
    i.ink([(58, 6), (50, 22), (62, 34), (48, 50), (58, 66), (52, 94)], [3, 6, 5, 6, 4, 1], 1)
    for x, y, s in ((40, 95, 4.6), (62, 92, 5.4)): tear(i, x, y, s, '58d878', '23814a')
    return i

def awakening():
    i = Icon('1a1038', GOLD, 128); i.rays(50, 52, 40, 40, GOLD, 9)
    # an eye that is about to open
    whole = curve([(-6, 54), (18, 28), (50, 14), (82, 28), (106, 54), (82, 78), (50, 88), (18, 78)], closed=True)
    i.solid(whole, '5b46a0', '2a1d58', 8, 0, 6, '9a84e0', 2.4)
    slit = curve([(0, 55), (24, 46), (50, 41), (76, 46), (100, 55), (76, 64), (50, 68), (24, 64)], closed=True)
    i.solid(slit, 'ffffff', HOT, 7, 0, 0); i.c.save(); i.path(slit); i.c.clip()
    i.solid(ring(50, 52, 19, 30), GOLD, 'c98a2c', 4, 0, 0, 'fff6d6', 2); i.flat([(50, 32), (55, 53), (50, 76), (45, 53)], INKY); i.flat(ring(43, 48, 3.4, 12), 'ffffff'); i.c.restore()
    i.ink([(-6, 56), (24, 44), (50, 39), (76, 44), (106, 56)], [2, 8, 10, 8, 2])
    for a, b, c in (((16, 47), (10, 38), (10, 26)), ((33, 42), (28, 30), (30, 18)), ((50, 40), (50, 26), (50, 10)), ((67, 42), (72, 30), (70, 18)), ((84, 47), (90, 38), (90, 26))): i.ink([a, b, c], [8, 5, 0])
    # the light finds its way out
    for s in (1, -1): i.stroke([(50+s*20, 53), (50+s*40, 54), (50+s*64, 50)], [0, 5, 0], 'ffffff')
    i.star(50, 53, 15, 'ffffff', 4, .2, 0, 0); return i

ICONS = {
    'vow-standing': standing, 'vow-empty': empty, 'vow-open': open_vow, 'vow-late': late, 'vow-late-kept': late_kept, 'vow-blood': blood, 'dampened': dampened,
    'awakening': awakening,
}

if __name__ == '__main__':
    write(ICONS)
