"""The pictures of what one owns: a frame and a seal for each of the seven qualities, an empty socket, what nobody knows, and the test pieces. Ours, drawn by code.

    python3 apps/cook/icons/goods.py data/free/files [sheet.png]

writes ink-frame-NAME, ink-seal-NAME, ink-socket, ink-unknown and ink-piece-NAME.rgba of 128 by 128. Frames and seals are white and take the colour of their quality,
so what tells them apart is their shape alone. Needs pycairo and Pillow."""
import cairo, math, random, sys
from PIL import Image
from ink import *

class Bare:
    """White on nothing."""
    def __init__(self):
        self.surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, S, S); self.c = cairo.Context(self.surface); self.c.scale(S/128, S/128)
        self.c.set_source_rgb(1, 1, 1); self.c.set_line_join(cairo.LINE_JOIN_MITER)
    def fill(self, poly, clear=False):
        self.c.new_path(); [self.c.line_to(*p) for p in poly]; self.c.close_path()
        self.c.set_operator(cairo.OPERATOR_CLEAR if clear else cairo.OPERATOR_OVER); self.c.fill(); self.c.set_operator(cairo.OPERATOR_OVER)
    def box(self, inset, wide):
        self.c.set_line_width(wide); d = inset + wide/2; self.c.rectangle(d, d, 128-2*d, 128-2*d); self.c.stroke()
    def line(self, points, widths): self.fill(ribbon(points, widths))
    def image(self):
        self.surface.flush(); return Image.frombuffer('RGBa', (S, S), bytes(self.surface.get_data()), 'raw', 'BGRa', 0, 1).convert('RGBA')

def corners(f):
    """The same thing in all four corners: f draws it into the upper left one."""
    def of(b):
        for k in range(4): f(lambda p, k=k: [(lambda x, y: (x, y) if k == 0 else (128-y, x) if k == 1 else (128-x, 128-y) if k == 2 else (y, 128-x))(*q) for q in p])
    return of

# A frame may have its signs only in the quarters at its corners: between them the tooltip pulls it long.
def plain():
    b = Bare(); b.box(2, 4); return b

def corps():          # a uniform: two exact lines and a square stud in each corner
    b = Bare(); b.box(0, 6); b.box(12, 4)
    corners(lambda t: b.fill(t([(6, 6), (30, 6), (30, 30), (6, 30)])))(b); corners(lambda t: b.fill(t([(13, 13), (23, 13), (23, 23), (13, 23)]), True))(b); return b

def named():          # one brush stroke that begins thick and ends dry, and does not meet itself
    b = Bare(); b.box(3, 3)
    b.fill([(0, 128), (0, 110), (30, 114), (98, 116), (128, 120), (128, 124), (98, 126), (30, 128)])
    b.fill([(0, 128), (0, 6), (5, 0), (14, 4), (13, 30), (10, 98), (16, 120)]); return b

def awakened():       # flames grow out of the corners
    b = Bare(); b.box(3, 6)
    corners(lambda t: (b.fill(t([(0, 0), (31, 0), (18, 7), (24, 15), (13, 13), (15, 24), (7, 18), (0, 31)]))))(b); return b

def cursed():         # a line that has cracked
    b = Bare(); b.box(2, 9)
    def crack(t):
        b.fill(t([(0, 26), (15, 20), (9, 15), (24, 8), (18, 4), (31, 0), (27, 0), (12, 4), (17, 8), (3, 14), (8, 19), (0, 22)]), True)
        b.fill(t([(11, 11), (30, 22), (22, 24), (27, 31), (14, 24)]))
    corners(crack)(b); return b

def living():         # black flesh with a white edge, and teeth at the corners
    b = Bare(); b.box(0, 4); b.box(13, 3)
    corners(lambda t: [b.fill(t(p)) for p in ([(14, 14), (32, 14), (24, 27)], [(14, 14), (14, 32), (27, 24)], [(4, 4), (14, 4), (4, 14)])])(b); return b

def sole():           # heavy and closed, with a jewel in each corner
    b = Bare(); b.box(3, 11); b.box(18, 2)
    corners(lambda t: (b.fill(t([(9, -8), (30, 13), (13, 30), (-8, 9)])), b.fill(t([(11, 3), (20, 11), (11, 20), (3, 11)]), True), b.fill(t([(11, 7), (16, 11), (11, 16), (7, 11)]))))(b); return b

frames = {'plain': plain, 'corps': corps, 'named': named, 'awakened': awakened, 'cursed': cursed, 'living': living, 'sole': sole}

def stamp(rough):
    r = random.Random(rough); n = 9; p = []
    for side in range(4):
        for i in range(n):
            q = (6 + 116*i/n, 6 + r.uniform(-3, 3)); q = q if side == 0 else (128-q[1], q[0]) if side == 1 else (128-q[0], 128-q[1]) if side == 2 else (q[1], 128-q[0]); p.append(q)
    return p

def seal(name):
    b = Bare(); cut = lambda p: b.fill(p, True); at = lambda a, l: (64+math.cos(math.radians(a))*l, 64+math.sin(math.radians(a))*l)
    if name != 'plain': b.fill(stamp(sum(map(ord, name))))
    if name == 'plain':                         # nothing in it: only its edge
        b.fill(stamp(3)); cut(move([(-1, -1), (1, -1), (1, 1), (-1, 1)], 64, 64, 0, 47))
        b.fill(move([(-1, -.16), (1, -.16), (1, .16), (-1, .16)], 64, 64, 0, 26))
    elif name == 'corps':                       # a crest: a shield under two chevrons
        cut([(28, 24), (100, 24), (100, 70), (64, 108), (28, 70)]); [b.fill([(36, y), (64, y+22), (92, y), (92, y+13), (64, y+35), (36, y+13)]) for y in (34, 56)]
    elif name == 'named':                       # a name as the brush writes it
        cut(ribbon([(34, 34), (62, 30), (98, 28)], [13, 9, 4])); cut(ribbon([(66, 22), (62, 60), (30, 102)], [12, 11, 2])); cut(ribbon([(62, 56), (80, 80), (102, 98)], [6, 11, 15]))
    elif name == 'awakened':                    # a flame
        cut(curve([(64, 14), (88, 46), (98, 78), (64, 112), (30, 78), (42, 56), (52, 62)], closed=True)); b.fill(curve([(66, 58), (80, 84), (64, 102), (49, 84)], closed=True))
    elif name == 'cursed':                      # a crack through a ring
        cut(ring(64, 64, 42)); b.fill(ring(64, 64, 27)); cut([(76, 8), (54, 52), (72, 60), (44, 120), (56, 120), (90, 54), (70, 46), (90, 8)])
    elif name == 'living':                      # an open eye
        cut(curve([(14, 66), (38, 38), (72, 32), (114, 60), (84, 92), (44, 92)], closed=True)); b.fill(ring(64, 63, 25)); cut([(64, 40), (71, 63), (64, 86), (57, 63)])
    elif name == 'sole':                        # a crown
        cut([(24, 92), (18, 38), (42, 60), (64, 24), (86, 60), (110, 38), (104, 92)]); cut([(24, 98), (104, 98), (104, 108), (24, 108)])
    return b

def socket():
    b = Bare(); b.fill(ring(64, 64, 62, 48)); b.fill(ring(64, 64, 46, 48), True); return b

def unknown():        # what no row knows any more
    i = Icon('4a4850', '3c3a42', 3); i.lines(-35, 9, width=6)
    for p in (ribbon([(30, 32), (42, 16), (62, 18), (68, 36), (52, 50), (50, 66)], [9, 11, 12, 12, 11, 8]), curve(ring(50, 82, 7), closed=True)): i.solid(p, 'b8b6be', '8c8a94', 5, 5, 4)
    return i

# The test pieces: plain shapes in one grey
LIGHT, DARK = 'b9b4c6', '77718a'
def piece(*polys, wash=None):
    def draw():
        i = Icon('1b1825', '2c2738', 3); i.lines(-35, 9, width=6)
        for p in polys: i.solid(p, wash or LIGHT, DARK, 5, 5, 4)
        return i
    return draw
both = lambda p: (p, [(100-x, y) for x, y in reversed(p)])
pieces = {
    'piece-hood': piece(curve([(50, 10), (82, 34), (84, 84), (64, 88), (62, 52), (50, 38), (38, 52), (36, 88), (16, 84), (18, 34)], closed=True)),
    'piece-hat': piece([(50, 18), (72, 60), (28, 60)], [(8, 68), (30, 56), (70, 56), (92, 68), (50, 80)]),
    'piece-veil': piece([(18, 32), (82, 32), (76, 62), (50, 84), (24, 62)], ribbon([(18, 36), (8, 58)], [5, 2]), ribbon([(82, 36), (92, 58)], [5, 2])),
    'piece-coat': piece([(36, 14), (64, 14), (90, 30), (84, 62), (73, 58), (74, 86), (26, 86), (27, 58), (16, 62), (10, 30)]),
    'piece-long-coat': piece([(38, 8), (62, 8), (84, 20), (82, 52), (71, 48), (82, 94), (54, 94), (50, 60), (46, 94), (18, 94), (29, 48), (18, 52), (16, 20)]),
    'piece-gloves': piece(*both([(14, 88), (12, 52), (20, 24), (27, 24), (28, 40), (34, 22), (40, 26), (38, 48), (46, 44), (44, 60), (36, 70), (36, 88)])),
    'piece-sash': piece(ribbon([(6, 40), (50, 52), (94, 40)], [18, 20, 18]), [(54, 52), (68, 56), (80, 92), (64, 88)], [(50, 54), (60, 58), (56, 94), (44, 84)]),
    'piece-trousers': piece([(26, 12), (74, 12), (82, 90), (58, 90), (50, 44), (42, 90), (18, 90)]),
    'piece-boots': piece(*both([(18, 16), (42, 16), (42, 88), (6, 88), (8, 76), (20, 66)])),
    'piece-cloak': piece(curve([(38, 12), (62, 12), (80, 56), (92, 92), (50, 84), (8, 92), (20, 56)], closed=True)),
    'piece-bag': piece(ribbon([(32, 38), (50, 8), (68, 38)], [6, 6, 6]), curve([(24, 38), (76, 38), (88, 78), (50, 92), (12, 78)], closed=True)),
    'piece-oil': piece([(40, 10), (60, 10), (60, 28), (78, 44), (78, 90), (22, 90), (22, 44), (40, 28)]),
}

if __name__ == '__main__':
    icons = {'frame-' + n: f for n, f in frames.items()}
    icons.update({'seal-' + n: (lambda n=n: seal(n)) for n in frames}); icons['socket'] = socket; icons['unknown'] = unknown; icons.update(pieces)
    write(icons)
