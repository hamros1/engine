"""The post in the village that one practises on. Ours: modelled wholly by this script. It has the skeleton of a person, so that it can be a unit, but hangs on one joint that never moves.

    blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P training_post.py -- --skeleton UAL1_Standard.glb --glb training_post.glb

To look at it: --pictures DIR"""
import math
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import Figure
from person import make

COLOURS = {"wood": "8A5A34", "wood dark": "5E3A22", "wood light": "A87446", "heart": "D3A870", "ring": "A87446",
    "straw": "D8AE62", "straw dark": "A97C3A", "rope": "EADFC4", "rope dark": "B9A47C", "red": "B3261E", "paper": "F4EEDC", "seal": "FF5A3C*"}
SIDES = 20
STILL = {"root": 1}


def on(angle, r, z):
    """0 is in front, 90 at the left."""
    a = math.radians(angle)
    return (r * math.sin(a), -r * math.cos(a), z)


def turned(f, rows, colours):
    """Closed, from its foot to its top. rows: height and radius. colours: one for each band, and for the foot and the top."""
    k = SIDES
    v = [on(360 * i / k, r, z) for z, r in rows for i in range(k)]
    faces = [(a * k + i, a * k + (i + 1) % k, (a + 1) * k + (i + 1) % k, (a + 1) * k + i) for a in range(len(rows) - 1) for i in range(k)]
    paint = [colours[a + 1] for a in range(len(rows) - 1) for _ in range(k)]
    last = (len(rows) - 1) * k
    f.add(v, faces + [tuple(range(k)), tuple(last + i for i in range(k))], paint + [colours[0], colours[-1]], STILL)


def coil(f, z, r, thick, colours):
    """A rope around the post, its strands in turn light and dark."""
    n, k = SIDES * 2, 6
    v = []
    for i in range(n):
        for j in range(k):
            t = 2 * math.pi * j / k
            v.append(on(360 * i / n, r + thick * math.cos(t), z + thick * math.sin(t)))
    faces = [(i * k + j, i * k + (j + 1) % k, (i + 1) % n * k + (j + 1) % k, (i + 1) % n * k + j) for i in range(n) for j in range(k)]
    f.add(v, faces, [colours[i // 2 % 2] for i in range(n) for _ in range(k)], STILL)


def patch(f, r, rows, colour):
    """Lies on the post. rows: height and the angles where it begins and ends there."""
    n = 6
    v = [on(a + (b - a) * i / n, r, z) for z, a, b in rows for i in range(n + 1)]
    faces = [(q * (n + 1) + i, q * (n + 1) + i + 1, (q + 1) * (n + 1) + i + 1, (q + 1) * (n + 1) + i) for q in range(len(rows) - 1) for i in range(n)]
    f.add(v, faces, colour, STILL, lambda p: (p[0], p[1], 0))


def disc(f, r, z, tall, wide, colour):
    patch(f, r, [(z + tall * math.sin(t), -wide * math.cos(t), wide * math.cos(t)) for t in (math.pi * (i / 10 - .5) for i in range(11))], colour)


def character():
    f = Figure()
    turned(f, [(0, .185), (.05, .178), (.60, .166), (.90, .164), (1.40, .163), (1.86, .165), (1.92, .150), (1.921, .105), (1.922, .060)],
           ["wood dark", "wood dark", "wood", "wood", "wood", "wood", "wood light", "heart", "ring", "heart"])
    turned(f, [(.86, .172), (.88, .196), (.98, .200), (1.08, .196), (1.18, .200), (1.28, .196), (1.30, .172)],
           ["straw dark", "straw dark", "straw", "straw dark", "straw", "straw dark", "straw dark", "straw dark"])
    for z in (.86, 1.30):
        for up in (-.022, .022):
            coil(f, z + up, .186, .021, ("rope", "rope dark"))
    coil(f, 1.74, .172, .018, ("rope", "rope dark"))
    # what they aim at
    disc(f, .2035, 1.08, .085, 25, "red")
    disc(f, .2060, 1.08, .050, 14, "paper")
    disc(f, .2085, 1.08, .022, 6, "red")
    # what blades have left
    for a, z, tall, lean in ((-38, .42, .16, 16), (22, .56, .12, -12), (64, .34, .18, 10), (-96, .60, .14, -14), (140, .45, .20, 12), (-150, 1.52, .14, -10), (48, 1.50, .13, 14), (110, 1.60, .12, -12)):
        patch(f, .1795 if z < .5 else .1705, [(z - tall / 2, a - lean, a - lean + .5), (z, a - 2.5, a + 2.5), (z + tall / 2, a + lean - .5, a + lean)], "wood dark")
    # strips of paper under the upper rope
    for a in (-24, 100, 215):
        patch(f, .1745, [(1.41, a - 13, a + 13), (1.735, a - 13, a + 13)], "paper")
        patch(f, .1765, [(1.44, a - 2, a + 2), (1.69, a - 2, a + 2)], "seal")
        for z, wide in ((1.65, 9), (1.58, 6), (1.50, 9)):
            patch(f, .1770, [(z - .012, a - wide, a + wide), (z + .012, a - wide, a + wide)], "seal")
    return f


make("training_post", COLOURS, character)
