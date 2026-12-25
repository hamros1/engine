"""The pictures of what one owns: a frame and a seal for each of the seven qualities, an empty socket, what nobody knows, the pieces that were won from Narai, and the test pieces. Ours, drawn by code.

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

# The four from Narai: one great shape each, dark plates with an edge of bone, his red cloth and his eyes
PLATE, PLATE2, CLOTH, CLOTH2, FIRE = '4a4486', '221c4a', 'd8283c', '7c1024', 'ffa32e'

def glare(i, x, y, w, h, turn):
    """One of the eyes that his things keep open."""
    lid = move([(-1, .1), (-.2, -.8), (1, -.2), (.3, .8)], x, y, turn, w, h)
    i.solid(lid, FIRE, 'e8541e', 4.5, 1.5, 1.5); i.ink([(x, y-h*.7), (x, y), (x, y+h*.7)], [0, w*.42, 0])

def shrine_collar():
    """A rope of straw that hangs in a bow, and three folded papers on it."""
    i = Icon('0c2230', '1f5560', 151); i.rays(50, 30, 28, 34, width=8)
    for x, y, s in ((24, 48, .92), (76, 48, .92), (50, 60, 1.05)):
        i.solid(move([(-9, -4), (9, -4), (9, 8), (2, 12), (13, 12), (13, 25), (5, 29), (16, 29), (13, 45), (-3, 42), (-6, 27), (1, 24), (-9, 24), (-10, 9), (-2, 7), (-9, 7)], x, y, 0, s), WHITE, 'b9b4c6', 5.5, 3, 3)
    line = curve([(2, 18), (18, 41), (50, 53), (82, 41), (98, 18)], 12)
    i.solid(ribbon(line, [17, 23, 26, 23, 17], 2), 'e8c878', 'a8752e', 6, 0, 6)
    for k in range(3, len(line)-3, 6):
        (a, b), (c, d) = line[k-1], line[k+1]; t = math.degrees(math.atan2(d-b, c-a))
        i.ink(move([(-5, -12), (0, -2), (5, 11)], *line[k], t), [2, 5, 2], 4)
    for x, y, t in ((2, 16, 60), (98, 16, 120)): i.solid(move([(-11, -7), (11, -7), (11, 7), (-11, 7)], x, y, t+90), CLOTH, CLOTH2, 5, 3, 3)
    return i

def shed_shell():
    """An empty breastplate: two great shoulders with eyes, three plates, and nobody in it."""
    i = Icon('3a0c1c', '9c2036', 152); i.rays(50, 46, 30, 30, width=9)
    for p in both([(47, 74), (22, 72), (10, 98), (24, 93), (28, 104), (38, 94), (47, 102)]): i.solid(p, BONE, BSH, 5, 3, 3)
    i.solid([(28, 20), (40, 12), (60, 12), (72, 20), (76, 50), (68, 80), (32, 80), (24, 50)], PLATE, PLATE2, 7, 5, 4)
    i.solid([(37, 8), (63, 8), (58, 24), (50, 29), (42, 24)], INKY, INKY, 4, 0, 0)
    for y, w in ((40, 23), (56, 20), (71, 17)): i.ink([(50-w-3, y-7), (50, y+5), (50+w+3, y-7)], [6, 10, 6]); i.stroke([(50-w-2, y-7), (50, y+5), (50+w+2, y-7)], [2.5, 5.5, 2.5], BONE)
    for k, p in enumerate(both([(36, 10), (14, 14), (-2, 40), (6, 58), (24, 50), (36, 34)])):
        i.solid(p, BONE, BSH, 7, 0, 0); i.flat(move([(x-18, y-33) for x, y in (p if k == 0 else [(100-a, b) for a, b in p])], 18 if k == 0 else 82, 33, 0, .74 if k == 0 else -.74, .74), PLATE)
    glare(i, 18, 34, 10, 7, 18); glare(i, 82, 34, -10, 7, -18)
    return i

def coat_that_learned():
    """The coat from behind: it falls wide, its hem is torn, and it looks back."""
    i = Icon('1d3346', '4d7f92', 153); i.rays(50, 40, 28, 34, width=8)
    hem = [(96, 92), (86, 86), (80, 101), (70, 89), (61, 103), (50, 90), (39, 103), (30, 89), (20, 101), (14, 86), (4, 92)]
    i.solid([(38, 6), (62, 6), (78, 18), (80, 50)]+hem+[(20, 50), (22, 18)], CLOTH, CLOTH2, 7, 3, 3)
    i.solid([(39, 5), (61, 5), (74, 18), (72, 52), (82, 82), (71, 77), (64, 90), (57, 78), (50, 90), (43, 78), (36, 90), (29, 77), (18, 82), (28, 52), (26, 18)], PLATE, PLATE2, 5, 4, 3)
    for p in both([(34, 8), (22, 14), (8, 46), (20, 52), (31, 28)]): i.solid(p, PLATE, PLATE2, 6, 4, 3); 
    for x, t in ((12, 24), (88, -24)): i.solid(move([(-8, -3.5), (8, -3.5), (8, 3.5), (-8, 3.5)], x, 49, t), CLOTH, CLOTH2, 4, 1, 1)
    i.ink([(27, 18), (50, 34), (73, 18)], [5, 10, 5]); i.stroke([(28, 18), (50, 34), (72, 18)], [2.5, 5.5, 2.5], BONE)
    glare(i, 38, 56, 11, 8, 12); glare(i, 62, 56, -11, 8, -12)
    return i

def horned_mask():
    """A skull with two great horns, and teeth from ear to ear."""
    i = Icon('24103e', '6a2c8c', 154); i.rays(50, 56, 30, 30, width=9)
    for p in both(ribbon([(32, 46), (15, 39), (10, 21), (25, 4)], [20, 18, 12, 0])): i.solid(p, BONE, BSH, 7, 3, 3, WHITE, 2)
    for a, b in (((22, 50), (20, 32)), ((6, 34), (18, 27))): [i.ink([(x, y) for x, y in q], [2, 5, 2], 4) for q in both([a, ((a[0]+b[0])/2, (a[1]+b[1])/2), b])]
    i.solid([(50, 22), (70, 28), (80, 48), (74, 70), (64, 92), (50, 98), (36, 92), (26, 70), (20, 48), (30, 28)], BONE, BSH, 7, 5, 4, WHITE, 2)
    for p in both([(28, 48), (45, 58), (43, 67), (30, 64)]): i.flat(p, INKY)
    for p in both([(31, 53), (43, 60), (40, 65), (32, 62)]): i.flat(p, FIRE)
    i.ink([(45, 72), (50, 65), (55, 72)], [1, 5, 1], 4)
    i.flat([(30, 73), (50, 80), (70, 73), (63, 88), (50, 93), (37, 88)], INKY)
    for x, y in ((36, 77), (45, 80), (55, 80), (64, 77)): i.flat([(x-4.2, y-2.5), (x+4.2, y-2.5), (x, y+9)], WHITE)
    for p in both(ribbon([(33, 27), (39, 38), (37, 50)], [1, 6, 0])): i.flat(p, CLOTH)
    return i

won = {'piece-shrine-collar': shrine_collar, 'piece-shed-shell': shed_shell, 'piece-coat-that-learned': coat_that_learned, 'piece-horned-mask': horned_mask}

if __name__ == '__main__':
    icons = {'frame-' + n: f for n, f in frames.items()}
    icons.update({'seal-' + n: (lambda n=n: seal(n)) for n in frames}); icons['socket'] = socket; icons['unknown'] = unknown; icons.update(pieces); icons.update(won)
    write(icons)
