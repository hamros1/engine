"""The icons of the spirits and of the vows that pay for them, ours, drawn by code. A spirit is pale ink on a moon at night, and the moon has the colour of its kind:
attack red, defence blue, control violet, movement green, borrowed gold. The vows lie on the old paper of the other vows. See living_weapon_melee.py for the use."""
import math
from ink import *
from psychic_caster import person
from psychic_support import palm
from vows import brush, disc, paper, splash, BLACK, PALE, BLOOD

ATTACK, DEFENCE, CONTROL, MOVE = 'b8283c', '2f6fb8', '7a3fb0', '2a9468'
SKY, SKY2, PALEINK, SHADOW = '15131f', '231f33', 'efe9d2', '8d8494'

def moon(seed, colour, x=50, y=48, r=37):
    i = Icon(SKY, SKY2, seed); i.rays(x, y, 20, 42, width=6)
    disc(i, x, y, r, colour); return i

def bone(i, poly, ink=5): i.solid(poly, PALEINK, SHADOW, ink, 3, 3)
def line(i, points, widths, colour=PALEINK): i.stroke(points, [w+4.4 if w else 0 for w in widths], BLACK, 8); i.stroke(points, widths, colour, 8)
def arc(x, y, r, a, b, n=14, s=1): return [(x+math.cos(math.radians(a+(b-a)*k/n))*r, y+math.sin(math.radians(a+(b-a)*k/n))*r*s) for k in range(n+1)]
RUN = [([(-.04, .16), (.08, -.12), (.2, -.36)], .36, .46), ([(-.04, .16), (.36, .28), (.32, .7), (.5, .74)], .25, .14), ([(-.04, .16), (-.3, .48), (-.84, .52)], .25, .13), ([(.1, -.44), (-.3, -.36), (-.6, -.62)], .17, .11), ([(.26, -.42), (.46, -.1), (.84, -.26)], .17, .11)]
STAND = [([(0, .1), (0, -.2), (0, -.42)], .4, .5), ([(-.08, .1), (-.2, .5), (-.26, .95)], .26, .16), ([(.08, .1), (.2, .5), (.26, .95)], .26, .16), ([(-.18, -.42), (-.4, -.1), (-.36, .22)], .17, .11), ([(.18, -.42), (.4, -.1), (.36, .22)], .17, .11)]
def runner(i, x, y, s, colour=PALEINK, shade=SHADOW, ink=4): person(i, x, y, s, RUN, (.38, -.72, .19), colour, shade, ink)
def stander(i, x, y, s, colour=PALEINK, shade=SHADOW, ink=4): person(i, x, y, s, STAND, (0, -.74, .2), colour, shade, ink)
def fist(i, x, y, s, colour=PALEINK, shade=SHADOW, ink=5):
    at = lambda poly: [(x+a*s, y+b*s) for a, b in poly]
    i.solid(at([(-1.6, -.42), (-.6, -.5), (-.5, -.72), (.5, -.8), (.8, -.5), (.86, .3), (.6, .7), (-.4, .74), (-.62, .5), (-1.6, .46)]), colour, shade, ink, 3, 4)
    for k in (-.38, -.02, .32): i.ink(at([(.84, k), (.3, k+.02), (.12, k-.02)]), [2.6, 2.4, 0], 1)
    i.ink(at([(-.3, .1), (.1, .3), (.5, .28)]), [0, 3, 0], 4)

def echo():
    i = moon(301, ATTACK); fist(i, 34, 46, 21, 'e87a80', 'a83a48', 0); fist(i, 60, 52, 24)
    for r in (30, 38): line(i, arc(60, 52, r, -38, 38), [0, 2.4, 3, 2.4, 0])
    return i

def swarm():
    i = moon(302, ATTACK)
    for x, y, s in ((24, 60, 27), (78, 58, 27)): runner(i, x, y, s, 'e87a80', 'a83a48', 0)
    runner(i, 49, 50, 38); return i

def long_arm():
    i = moon(303, ATTACK); line(i, [(-6, 86), (12, 62), (30, 72), (46, 46), (62, 48)], [15, 13, 12, 11, 11]); fist(i, 74, 42, 17)
    for y, a, b in ((22, 6, 40), (34, -4, 26), (92, 40, 70)): i.stroke([(b, y), ((a+b)/2, y), (a, y)], [2.6, 2, 0], PALEINK)
    return i

def patience():
    i = moon(304, ATTACK)
    # a blade that is still sheathed, and six beads that wait
    i.solid(ribbon([(16, 88), (48, 58), (84, 20)], [9, 9, 7]), '3a3450', '1d1930', 6, 3, 2, '7a7096', 2); line(i, [(50, 46), (62, 60)], [5, 5]); line(i, [(62, 44), (86, 18)], [6, 6], 'f0c060')
    for k in range(6):
        a = math.radians(150+k*26); i.solid(ring(50+math.cos(a)*36, 50+math.sin(a)*36, 5, 14), PALEINK, SHADOW, 4, 1.4, 1.4)
    return i

def hunger():
    i = moon(305, ATTACK)
    i.solid(curve([(6, 40), (30, 10), (70, 10), (94, 40), (88, 74), (50, 94), (12, 74)], closed=True), '3a1b2c', '1f0e1a', 6, 0, 5)
    for k in range(6):
        x = 17+k*13.2; bone(i, [(x-7, 26+abs(k-2.5)*2.4), (x+7, 26+abs(k-2.5)*2.4), (x, 48)], 3.6); bone(i, [(x-7, 80-abs(k-2.5)*3), (x+7, 80-abs(k-2.5)*3), (x, 58)], 3.6)
    i.star(50, 53, 13, 'ffd27a', 4, .3, 0, 3, WHITE); return i

def cracked_mask():
    i = moon(306, ATTACK)
    face = curve([(50, 8), (76, 14), (86, 38), (78, 66), (62, 88), (50, 96), (38, 88), (22, 66), (14, 38), (24, 14)], closed=True)
    i.c.save(); i.path([(50, 0), (100, 0), (100, 100), (47, 100), (54, 78), (46, 60), (54, 40), (47, 22)]); i.c.clip(); bone(i, face, 7)
    for p in ([(72, 8), (66, 26), (74, 44)], [(84, 24), (74, 32), (70, 46)]): i.stroke(p, [6, 5, 0], ATTACK)
    i.flat([(56, 74), (80, 64), (74, 80), (58, 86)], BLACK); [i.flat([(x-3, 74-(x-60)*.42), (x+3, 71-(x-60)*.42), (x, 82-(x-60)*.4)], PALEINK) for x in (61, 68, 75)]
    i.c.restore(); i.ink([(48, 8), (47, 22), (54, 40), (46, 60), (54, 78), (49, 97)], [2, 5, 5, 5, 4, 1], 1)
    i.flat([(56, 44), (80, 32), (77, 50), (62, 55)], BLACK); i.flat(ring(69, 45, 4.6, 14), 'ffcf4a'); return i

def substitute():
    i = moon(307, DEFENCE)
    # where somebody stood there is a log, and somebody is gone
    runner(i, 72, 34, 25, '7fb4ea', '3f7ab8', 0); i.solid([(26, 34), (56, 28), (62, 88), (32, 94)], 'a8794a', '6b472a', 6, 6, 3, 'd8ab74', 2); i.solid(move(ring(0, 0, 1, 20), 41, 31, -10, 15.5, 6.5), 'e8cf9a', 'c8a468', 4, 0, 0); i.ink(move(ring(0, 0, 1, 16), 41, 31, -10, 8, 3), [1.6]*16, 1)
    for p in ([(36, 46), (39, 62), (38, 78)], [(48, 42), (50, 54), (53, 72)]): i.ink(p, [0, 2.6, 0], 4)
    for x, y, r in ((18, 88, 9), (74, 90, 11), (10, 74, 6), (86, 80, 7)): i.solid(ring(x, y, r, 16), PALEINK, SHADOW, 4, 2, 2)
    return i

def stored_pain():
    i = moon(308, DEFENCE); fist(i, 58, 60, 20); i.star(52, 40, 30, 'ff8a5a', 9, .45, 5, 4, 'ffe0a0')
    for a in (200, 240, 285, 330): line(i, [(52+math.cos(math.radians(a))*50, 40+math.sin(math.radians(a))*50), (52+math.cos(math.radians(a))*33, 40+math.sin(math.radians(a))*33)], [0, 4])
    return i

def clinging_sand():
    i = moon(309, DEFENCE); SAND, SAND2 = 'dcb878', '98713c'
    i.solid([(38, 0), (62, 0), (60, 60), (76, 70), (80, 80), (36, 82)], '3a3450', '1d1930', 6, 5, 2)
    i.solid(curve([(-6, 70), (14, 66), (26, 74), (34, 50), (30, 36), (42, 46), (50, 58), (62, 40), (72, 48), (70, 64), (88, 68), (108, 62), (106, 108), (-6, 108)], closed=True), SAND, SAND2, 5.5, 4, 7, 'f6e2b4', 2)
    for x, y in ((20, 88), (44, 84), (62, 92), (84, 82), (34, 96), (76, 96)): i.flat(ring(x, y, 1.8, 8), SAND2)
    return i

def last_candle():
    i = moon(310, DEFENCE)
    i.solid([(32, 66), (68, 66), (72, 98), (28, 98)], PALEINK, SHADOW, 6, 6, 2); i.solid(curve([(30, 66), (42, 60), (60, 60), (70, 66), (62, 72), (60, 84), (54, 74), (42, 72)], closed=True), WHITE, 'd6ccb8', 4, 1, 2)
    i.solid(curve([(50, 4), (66, 30), (62, 50), (50, 58), (38, 50), (34, 32), (44, 26)], closed=True), 'ff9a3c', 'd0501e', 5.5, 3, 3); i.flat(curve([(50, 24), (58, 40), (50, 54), (42, 42)], closed=True), 'fff0b0'); return i

def shared_shield():
    i = moon(311, DEFENCE); shape = lambda x, y, s: [(x+a*s, y+b*s) for a, b in curve([(0, -1), (.8, -.7), (.76, .2), (0, 1), (-.76, .2), (-.8, -.7)], closed=True)]
    i.solid(shape(66, 60, 26), 'f0c060', 'a87420', 5, 3, 3); bone(i, shape(40, 44, 34), 6); i.flat([(40, 14), (44, 44), (40, 74), (36, 44)], DEFENCE); i.flat([(16, 38), (40, 34), (64, 38), (40, 42)], DEFENCE); return i

def evil_eye():
    i = moon(312, CONTROL); eye(i, 50, 50, 44, 34, 'd42a48')
    for a in (30, 150, 270):
        c = (50+math.cos(math.radians(a))*13, 50+math.sin(math.radians(a))*13); i.flat(ring(*c, 3.6, 12), BLACK); i.ink([c, (c[0]+math.cos(math.radians(a+70))*5, c[1]+math.sin(math.radians(a+70))*5), (c[0]+math.cos(math.radians(a+110))*9, c[1]+math.sin(math.radians(a+110))*9)], [5, 3, 0], 4)
    return i

def shadow_bind():
    i = moon(313, CONTROL); i.flat(curve([(20, 96), (34, 84), (50, 78), (70, 84), (100, 70), (108, 108), (-6, 108)], closed=True), BLACK)
    stander(i, 58, 42, 36)
    for p in ([(8, 100), (26, 78), (44, 72), (46, 52), (56, 46)], [(96, 98), (86, 78), (72, 70), (72, 54), (62, 50)], [(50, 100), (56, 84), (66, 74), (54, 66)]): i.stroke(p, [14, 10, 8, 6, 0], BLACK, 8)
    return i

def feint():
    i = moon(314, CONTROL)
    # two hands that clap, and nothing comes of it
    for s in (1, -1): bone(i, [(50+s*x, y) for x, y in ((3, 22), (13, 18), (20, 30), (22, 56), (34, 74), (44, 98), (24, 104), (12, 82), (3, 70))])
    for a in (-150, -120, -90, -60, -30): line(i, [(50+math.cos(math.radians(a))*22, 28+math.sin(math.radians(a))*20), (50+math.cos(math.radians(a))*40, 28+math.sin(math.radians(a))*34)], [3.4, 0], 'e6b8ff')
    return i

def link(i, x, y, turn, colour=PALEINK, shade=SHADOW, s=1):
    o, n = [move(ring(0, 0, 1, 24), x, y, turn, a*s, b*s) for a, b in ((14, 9), (7.6, 3.6))]
    i.path(o); i.c.set_source_rgb(*INK); i.c.set_line_width(4.6); i.c.stroke()
    i.flat(o, shade); i.flat([(a-1.2, b-1.2) for a, b in move(ring(0, 0, 1, 24), x, y, turn, 12*s, 7.4*s)], colour); i.flat(n, BLACK)

def second_chain():
    i = moon(315, CONTROL)
    for k in range(6): link(i, 4+k*18.4, 72-k*12, -33 if k % 2 else -12)
    for k in range(4): link(i, 50+k*15, 62+k*11, 36 if k % 2 else 18, 'e6b8ff', '8a56b0', .9)
    return i

def red_thread():
    i = moon(316, CONTROL); bone(i, [(20, 104), (24, 60), (32, 30), (38, 8), (48, 8), (49, 34), (46, 62), (50, 104)]); i.ink([(38, 34), (43, 33)], [2, 2], 1)
    for y in (40, 46): line(i, [(29, y+3), (39, y+5), (50, y)], [4, 4.6, 4], 'e02a40')
    line(i, [(49, 44), (64, 60), (78, 34), (104, 48)], [3.4, 3.4, 3.4, 3.4], 'e02a40'); line(i, [(40, 44), (34, 28), (26, 40), (38, 46)], [3, 3, 3, 3], 'e02a40'); return i

def afterimage():
    i = moon(317, MOVE)
    for k, c in ((0, '1f6b50'), (1, '4fb48c')): runner(i, 24+k*16, 54, 38, c, c, 0)
    runner(i, 64, 50, 40); return i

def flash_step():
    i = moon(318, MOVE); stander(i, 34, 46, 34, '4fb48c', '1f6b50', 0); runner(i, 72, 50, 34)
    line(i, [(4, 88), (30, 80), (56, 78), (96, 88)], [0, 4, 4, 0], 'b8ffdc'); i.star(54, 36, 12, WHITE, 4, .2, 0, 3); return i

def two_steps():
    i = moon(319, MOVE)
    for x, y, t, c, s in ((30, 66, -20, '7fd4ae', '2f8460'), (66, 34, -20, PALEINK, SHADOW)):
        i.solid(move(curve([(-.5, .1), (-.42, -.7), (.1, -1), (.5, -.6), (.42, .1), (.36, .8), (0, 1), (-.34, .8)], closed=True), x, y, t+40, 22), c, s, 5.5, 3, 3)
        i.ink(move([(-.44, .22), (0, .3), (.42, .16)], x, y, t+40, 22), [4, 4, 4], 1)
    for p in ([(6, 92), (14, 84), (18, 78)], [(48, 58), (54, 52), (56, 48)]): line(i, p, [0, 3, 0], 'b8ffdc')
    return i

def hook():
    i = moon(320, MOVE); i.solid([(76, -6), (106, -6), (106, 106), (80, 106), (84, 70), (74, 48), (82, 24)], '6b6480', '3a3450', 6, 4, 0, '9a92b0', 2)
    line(i, [(20, 96), (42, 66), (64, 36)], [3.6, 3.6, 3.6], 'd8c090'); bone(i, ribbon([(58, 42), (76, 22), (90, 30), (86, 44)], [8, 8, 7, 0])); bone(i, ribbon([(64, 34), (60, 18), (72, 8)], [7, 6, 0])); runner(i, 20, 74, 24); return i

    for r, w in ((40, 6), (30, 2.6)): i.stroke([(50+(x-50), 62+(y-50)*.46) for x, y in arc(50, 50, r, 0, 360, 36)], [w]*37, BLACK, 1); i.stroke([(50+(x-50), 61+(y-50)*.46) for x, y in arc(50, 50, r, 0, 360, 36)], [w*.5]*37, PALEINK, 1)
    stander(i, 50, 40, 34); return i

# The vows that pay

def bare():
    i = paper(331, 50, 44); disc(i, 50, 44, 36, 'c8602a'); stander(i, 50, 48, 46, BLACK, BLACK, 0)
    for p in ([(34, 26), (52, 40), (68, 58)], [(66, 30), (54, 44), (40, 52)]): i.stroke(p, [0, 4.4, 0], BLOOD)
    splash(i, 50, 60, 42, 8, BLOOD); return i
def spoken():
    i = paper(332, 34, 50); disc(i, 32, 48, 28, '2f8a8a'); i.flat(curve([(-8, 6), (24, 6), (36, 26), (46, 44), (36, 50), (38, 58), (30, 74), (10, 84), (-8, 88)], closed=True), BLACK); i.flat([(37, 52), (22, 56), (36, 60)], PALE)
    for k, (y, w) in enumerate(((30, 34), (52, 44), (74, 32))): brush(i, [(54, y), (54+w*.5, y-5), (54+w, y)], 6)
    splash(i, 74, 54, 30, 6); return i
def one_form():
    i = paper(333, 50, 50); disc(i, 50, 50, 35, 'e0b02a'); i.flat([(-6, 92), (46, 44), (108, -6), (58, 52)], BLACK); i.flat([(10, 78), (48, 45), (96, 6), (56, 50)], PALE)
    i.stroke([(24, 60), (32, 72), (44, 78)], [0, 7, 0], BLACK); splash(i, 50, 50, 40, 6); return i
def lone():
    i = paper(334, 50, 40); disc(i, 62, 36, 28, '6a7a9a'); stander(i, 40, 60, 34, BLACK, BLACK, 0); i.flat([(30, 44), (52, 44), (66, 96), (14, 98)], BLACK); i.stroke([(66, 26), (58, 62), (52, 98)], [7, 8, 6], BLACK); brush(i, [(-4, 98), (40, 95), (104, 98)], 6)
    for x, y in ((16, 20), (84, 66), (12, 48)): i.flat(ring(x, y, 2.2, 8), BLACK)
    return i
def overtime():
    i = paper(335); disc(i, 50, 50, 38, 'd8a050'); i.stroke(arc(50, 50, 37, -80, 270, 30), [7]*30+[3], BLACK, 1)
    for a in range(0, 360, 30): i.stroke([(50+math.cos(math.radians(a))*r, 50+math.sin(math.radians(a))*r) for r in (31, 25)], [3.6, 2], BLACK, 1)
    i.stroke([(50, 54), (50, 24)], [6, 3], BLACK, 1); i.stroke([(46, 50), (72, 62)], [7, 4], BLACK, 1); i.flat(ring(50, 50, 4.4, 14), BLOOD); return i
def short_life():
    i = paper(336); disc(i, 50, 34, 26, BLOOD); i.flat([(38, 62), (62, 62), (64, 78), (36, 78)], BLACK); i.flat([(26, 78), (74, 78), (70, 90), (30, 90)], BLACK); i.stroke([(50, 64), (50, 54)], [3, 2], BLACK, 1)
    i.flat(curve([(50, 10), (62, 34), (58, 50), (50, 56), (42, 50), (39, 36), (46, 30)], closed=True), 'ffe0a0'); i.stroke([(66, 24), (74, 12), (70, 0)], [0, 5, 0], BLACK); splash(i, 50, 70, 38, 7, BLOOD); return i

ICONS = {'spirit-echo': echo, 'spirit-swarm': swarm, 'spirit-long-arm': long_arm, 'spirit-patience': patience, 'spirit-hunger': hunger, 'spirit-cracked-mask': cracked_mask,
    'spirit-substitute': substitute, 'spirit-stored-pain': stored_pain, 'spirit-clinging-sand': clinging_sand, 'spirit-last-candle': last_candle, 'spirit-shared-shield': shared_shield,
    'spirit-evil-eye': evil_eye, 'spirit-shadow-bind': shadow_bind, 'spirit-feint': feint, 'spirit-second-chain': second_chain, 'spirit-red-thread': red_thread,
    'spirit-afterimage': afterimage, 'spirit-flash-step': flash_step, 'spirit-two-steps': two_steps, 'spirit-hook': hook,
    'vow-bare': bare, 'vow-spoken': spoken, 'vow-one-form': one_form, 'vow-lone': lone, 'vow-overtime': overtime, 'vow-short-life': short_life}

if __name__ == '__main__':
    write(ICONS)
