"""The signs of the spellbook's categories and the two lights of a combo, ours, drawn by code. One light tone in ink on nothing, to be read at 14 pixels.
See living_weapon_melee.py for the use; the files are called sign-NAME.rgba."""
import math
from ink import *

LIGHT, SHADE = 'f7efd9', 'cdbf9f'

class Sign(Icon):
    def __init__(self):
        super().__init__(INKY, INKY); self.c.save(); self.c.set_operator(cairo.OPERATOR_CLEAR); self.c.paint(); self.c.restore()
        self.c.set_line_join(cairo.LINE_JOIN_ROUND)

    def shape(self, *polys, ink=16):
        """All outlines first, so that the parts of one sign grow together."""
        for p in polys: self.path(p); self.c.set_source_rgb(*INK); self.c.set_line_width(ink); self.c.stroke()
        for p in polys: self.flat(p, LIGHT)

    def image(self):
        """Colour that is not multiplied by how solid it is, as the renderer wants it."""
        self.surface.flush()
        return Image.frombuffer('RGBa', (S, S), bytes(self.surface.get_data()), 'raw', 'BGRa', 0, 1).convert('RGBA')

def box(x0, y0, x1, y1): return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]

def attack():
    i = Sign()      # one blade, point up
    i.shape([(88, 10), (84, 34), (44, 74), (28, 58), (68, 16)], [(14, 52), (24, 44), (58, 78), (48, 88)], [(22, 68), (34, 80), (20, 94), (8, 82)]); return i

def burst():
    i = Sign()
    i.shape([(50+math.cos((k-.5)/16*math.tau+.2)*(44 if k % 2 else 21), 50+math.sin((k-.5)/16*math.tau+.2)*(44 if k % 2 else 21)) for k in range(16)]); return i

def control():
    i = Sign()      # no way through
    i.shape(ring(50, 50, 41, 40)); i.path(box(24, 39, 76, 61)); i.c.set_source_rgb(*INK); i.c.fill(); return i

def defence():
    i = Sign()
    i.shape(curve([(50, 8), (67, 17), (86, 19)], 8) + curve([(86, 19), (84, 56), (50, 92)], 8) + curve([(50, 92), (16, 56), (14, 19)], 8) + curve([(14, 19), (33, 17), (50, 8)], 8)); return i

def movement():
    i = Sign()
    arrow = lambda x: [(x, 14), (x+17, 14), (x+45, 50), (x+17, 86), (x, 86), (x+25, 50)]
    i.shape(arrow(7), arrow(45), ink=13); return i

def healing():
    i = Sign()
    i.shape([(36, 10), (64, 10), (64, 36), (90, 36), (90, 64), (64, 64), (64, 90), (36, 90), (36, 64), (10, 64), (10, 36), (36, 36)]); return i

def always():
    i = Sign(); c = i.c     # a ring that closes in itself
    for w, col in ((32, INK), (17, hexc(LIGHT))):
        c.new_path(); c.move_to(50, 50)
        c.curve_to(64, 26, 90, 22, 90, 50); c.curve_to(90, 78, 64, 74, 50, 50); c.curve_to(36, 26, 10, 22, 10, 50); c.curve_to(10, 78, 36, 74, 50, 50)
        c.set_line_width(w); c.set_source_rgb(*col); c.stroke()
    return i

def edge(i, parts):
    """Lines round a picture: all in ink, then in light."""
    for w, col in ((15, INK), (8, hexc('ffffff'))):
        for p in parts:
            i.c.new_path()
            for k, q in enumerate(p): (i.c.move_to if k == 0 else i.c.line_to)(*q)
            i.c.set_line_width(w); i.c.set_line_cap(cairo.LINE_CAP_SQUARE); i.c.set_source_rgb(*col); i.c.stroke()

def first():
    i = Sign(); c = i.c     # a whole frame, and an arrow that leads out of it
    edge(i, [[(8, 8), (92, 8), (92, 92), (8, 92), (8, 8)]]); i.shape([(66, 28), (98, 50), (66, 72)], ink=11); return i

def then():
    i = Sign()              # only the corners, and an arrow that leads into it
    edge(i, [[(8, 26), (8, 8), (26, 8)], [(74, 8), (92, 8), (92, 26)], [(92, 74), (92, 92), (74, 92)], [(26, 92), (8, 92), (8, 74)]]); i.shape([(2, 28), (34, 50), (2, 72)], ink=11); return i

ICONS = {'attack': attack, 'burst': burst, 'control': control, 'defence': defence, 'movement': movement, 'healing': healing, 'always': always, 'first': first, 'then': then}

if __name__ == '__main__':
    small = []
    for name, draw in ICONS.items():
        picture = draw().image().resize((128, 128), Image.LANCZOS); small.append(picture)
        with open(f'{sys.argv[1]}/sign-{name}.rgba', 'wb') as out: out.write(picture.tobytes())
    if len(sys.argv) > 2:       # as large as they are seen, and four times that
        sheet = Image.new('RGB', (len(small) * 80 + 10, 120), (30, 29, 40))
        for k, picture in enumerate(small):
            tiny = picture.resize((16, 16), Image.BOX); sheet.paste(tiny, (12 + k * 80, 8), tiny); large = tiny.resize((64, 64), Image.NEAREST); sheet.paste(large, (12 + k * 80, 40), large)
        sheet.save(sys.argv[2])
