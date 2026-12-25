"""The signs of the small buttons in the corner, ours, drawn by code in the manner of book_signs.py: one light tone in ink on nothing. The door is red, as it is in the village.
Use: python3 apps/cook/icons/button_signs.py data/free/files"""
from book_signs import *

RED, DARK = 'd8352b', '2a2230'

def character():
    i = Sign()      # head and shoulders
    i.shape(ring(50, 28, 20), curve([(10, 92), (13, 60), (38, 55)], 8) + curve([(38, 55), (50, 63), (62, 55)], 6) + curve([(62, 55), (87, 60), (90, 92)], 8), ink=13); return i

def bags():
    i = Sign()      # a bundle, tied at the neck
    i.shape(curve([(36, 36), (4, 60), (18, 90)], 8) + curve([(18, 90), (50, 97), (82, 90)], 8) + curve([(82, 90), (96, 60), (64, 36)], 8), [(35, 28), (18, 8), (50, 17), (82, 8), (65, 28)], ink=13)
    i.path(box(31, 26, 69, 37)); i.c.set_source_rgb(*INK); i.c.fill(); return i

def spellbook():
    i = Sign()      # open, seen from above
    left = curve([(47, 26), (28, 12), (6, 19)], 8) + [(6, 78)] + curve([(6, 78), (28, 72), (47, 86)], 8)
    i.shape(left, [(100-x, y) for x, y in left], ink=13)
    for y in (36, 50):
        for side in (0, 1): i.stroke([(abs(100*side-x), y+d) for x, d in ((16, 0), (27, 0), (38, 6))], [5, 5, 5], '1a1420')
    return i

def talents():
    i = Sign()      # one stem, three ends
    for w, col in ((24, INK), (11, hexc(LIGHT))):
        for line in ([(50, 90), (50, 26)], [(50, 70), (18, 48), (18, 36)], [(50, 70), (82, 48), (82, 36)]):
            i.c.new_path()
            for k, q in enumerate(line): (i.c.move_to if k == 0 else i.c.line_to)(*q)
            i.c.set_line_width(w); i.c.set_source_rgb(*col); i.c.stroke()
    i.shape(ring(50, 19, 14), ring(18, 33, 13), ring(82, 33, 13), box(38, 82, 62, 94), ink=11)
    i.path(box(45, 60, 55, 86)); i.c.set_source_rgb(*hexc(LIGHT)); i.c.fill(); return i

def people():
    i = Sign()      # one behind the other
    one = lambda x, y, k: (ring(x, y, 16*k), curve([(x-30*k, y+62*k), (x-28*k, y+27*k), (x, y+25*k)], 8) + curve([(x, y+25*k), (x+28*k, y+27*k), (x+30*k, y+62*k)], 8))
    i.shape(*one(67, 25, .86), ink=12)
    for p in one(67, 25, .86): i.flat(p, SHADE)
    i.shape(*one(35, 33, .98), ink=13); return i

def shows():
    i = Sign()      # a banner on its pole
    i.shape(box(10, 6, 20, 96), [(20, 12), (92, 12), (76, 36), (92, 60), (20, 60)], ink=13)
    i.path([(47+math.cos((k-.5)/10*math.tau)*(15 if k % 2 else 6.5), 36+math.sin((k-.5)/10*math.tau)*(15 if k % 2 else 6.5)) for k in range(10)]); i.c.set_source_rgb(*INK); i.c.fill(); return i

def door():
    i = Sign()      # the posts and beams of the red door, and what is dark behind it
    i.shape(box(20, 22, 80, 96), ink=10); i.flat(box(20, 22, 80, 96), DARK)
    parts = [box(15, 24, 29, 96), box(71, 24, 85, 96), [(2, 6), (98, 6), (93, 23), (7, 23)], box(12, 33, 88, 43)]
    i.shape(*parts, ink=9)
    for p in parts: i.flat(p, RED)
    return i

def build():
    i = Sign()      # a hammer
    turn = lambda p: move(p, 48, 52, 40, .9)
    i.shape(turn(box(-6, -20, 7, 54)), turn([(-33, -44), (22, -44), (36, -30), (22, -16), (-33, -16)]), ink=13); return i

ICONS = {'character': character, 'bags': bags, 'spellbook': spellbook, 'talents': talents, 'people': people, 'shows': shows, 'door': door, 'build': build}

if __name__ == '__main__':
    for name, draw in ICONS.items():
        with open(f'{sys.argv[1]}/sign-{name}.rgba', 'wb') as out: out.write(draw().image().resize((128, 128), Image.LANCZOS).tobytes())
