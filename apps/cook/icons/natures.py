"""The icons of the six natures and of whoever has none, ours, drawn by code: a bowl of water with a leaf on it, seen from above. See living_weapon_melee.py for the use."""
import math
from ink import *

RIM, RIM2, DARK, WATER, WATER2, LIGHT, LEAF, LEAF2 = '6b6472', '2f2a38', '14202b', '2b5168', '173242', '9fc8d4', '8fae6a', '4d6b3c'

def bowl(seed, water=WATER, water2=WATER2, y=50):
    i = Icon(DARK, '25384a', seed)
    i.solid(ring(50, y, 45, 40), RIM, RIM2, 5, 4, 4, 'a59db0', 2)
    i.solid(ring(50, y, 35, 40), water, water2, 4, 5, 3); return i

def circle(x, y, r, n=36): return [(x+math.cos(k*math.tau/n)*r, y+math.sin(k*math.tau/n)*r) for k in range(n+1)]

def leaf(i, x, y, size, angle):
    a = math.radians(angle); c, s = math.cos(a), math.sin(a); at = lambda u, v: (x+(u*c-v*s)*size, y+(u*s+v*c)*size)
    i.solid(curve([at(-1, 0), at(-.35, -.46), at(.4, -.38), at(1.05, 0), at(.4, .38), at(-.35, .46)], closed=True), LEAF, LEAF2, 4.5, 3, 2, 'd3e2b0', 1.6)
    i.ink([at(-1.45, .06), at(-.6, 0), at(.8, 0)], [3, 2.4, 0], 1)

def unshaped():
    i = bowl(151); leaf(i, 50, 50, 15, -30); return i

def heavy():
    # it runs over, down the front of the bowl
    i = bowl(152, y=40)
    for x, w, d in ((22, 13, 88), (50, 20, 112), (77, 12, 96)): i.solid(ribbon([(x, 58), (x+1, 74), (x, d)], [w, w*.8, w*.5]), WATER, WATER2, 4.5, 3, 3, LIGHT, 1.6)
    i.stroke(circle(50, 40, 27), [3]*37, LIGHT, 1); leaf(i, 50, 45, 15, 80); return i

def swift():
    # the leaf spins
    i = bowl(153)
    for a0, r, w in ((10, 29, 6), (190, 29, 6), (100, 21, 4), (280, 21, 4)): i.stroke([(50+math.cos(math.radians(a0+k*13))*r, 50+math.sin(math.radians(a0+k*13))*r) for k in range(9)], [0, .3*w, .5*w, .7*w, .9*w, w, w, .8*w, 0], LIGHT, 1)
    leaf(i, 50, 50, 14, 35); return i

def near():
    # it comes to whoever looks
    i = bowl(154)
    for k, r in enumerate((9, 17, 25)): i.stroke(circle(50, 78, r)[19:36], [2.4]*17, LIGHT, 1)
    leaf(i, 50, 70, 19, 90); return i

def far():
    # it drifts away
    i = bowl(155)
    for x in (42, 50, 58): i.stroke([(x, 80), (50+(x-50)*.7, 58), (50+(x-50)*.4, 40)], [0, 3.4, 0], LIGHT, 1)
    leaf(i, 50, 25, 9.5, -90); return i

def certain():
    # still as glass: rings that nothing disturbs
    i = bowl(156)
    for r in (13, 20, 27): i.stroke(circle(50, 50, r), [2]*37, LIGHT, 1)
    leaf(i, 50, 50, 11, 0); return i

def fate():
    # the water changes colour
    i = bowl(157)
    i.c.save(); i.path(ring(50, 50, 32, 40)); i.c.clip()
    i.solid(curve([(12, 60), (30, 44), (48, 56), (66, 40), (92, 50), (92, 98), (12, 98)], closed=True), 'a4502f', '6b2c2a', 4, 3, 3, 'f0b27a', 2)
    i.c.restore(); leaf(i, 50, 46, 14, 20); return i

ICONS = {'nature-unshaped': unshaped, 'nature-heavy': heavy, 'nature-near': near, 'nature-certain': certain, 'nature-swift': swift, 'nature-far': far, 'nature-fate': fate}

if __name__ == '__main__':
    write(ICONS)
