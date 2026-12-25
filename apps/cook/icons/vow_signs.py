"""The signs of the six vows of limits, ours, drawn by code: what stands beside a title in gold. Gold put down with a brush, a black edge, and nothing behind it, so
that each is told by its shape alone at 14 pixels. See living_weapon_melee.py for the use."""
import math
import cairo
from ink import *

LIGHT, DEEP = 'ffd45a', 'b87a1c'

class Sign:
    """Strokes are kept, so that the black edge of all of them lies under the gold of all of them."""
    def __init__(self):
        self.parts = []

    def stroke(self, points, widths, steps=10): self.parts.append(ribbon(points, widths, steps))

    def blot(self, x, y, r): self.parts.append(ring(x, y, r, 28))

    def shape(self, poly): self.parts.append(poly)

    def arc(self, x, y, r, a, b, widths, n=16):
        self.stroke([(x+math.cos(math.radians(a+(b-a)*k/n))*r, y+math.sin(math.radians(a+(b-a)*k/n))*r) for k in range(n+1)], widths, 3)

    def image(self):
        surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, S, S); c = cairo.Context(surface); c.scale(S/100, S/100); c.set_line_join(cairo.LINE_JOIN_ROUND)
        def path(poly):
            c.new_path()
            for p in poly: c.line_to(*p)
            c.close_path()
        for p in self.parts: path(p); c.set_source_rgb(*INK); c.set_line_width(11); c.stroke_preserve(); c.fill()
        tone = cairo.LinearGradient(0, 8, 0, 94); tone.add_color_stop_rgb(0, *hexc('fff0b0')); tone.add_color_stop_rgb(.35, *hexc(LIGHT)); tone.add_color_stop_rgb(1, *hexc(DEEP))
        for p in self.parts: path(p); c.set_source(tone); c.fill()
        surface.flush()
        return Image.frombuffer('RGBa', (S, S), bytes(surface.get_data()), 'raw', 'BGRa', 0, 1).convert('RGBA')

def bare():
    """A shield, struck through."""
    i = Sign()
    i.stroke([(24, 20), (22, 48), (32, 70), (50, 86)], [9, 12, 11, 4]); i.stroke([(76, 20), (78, 48), (68, 70), (50, 86)], [9, 12, 11, 4]); i.stroke([(20, 20), (50, 14), (80, 20)], [7, 11, 7])
    i.stroke([(92, 6), (52, 46), (8, 92)], [16, 13, 1]); return i

def spoken():
    """A mouth, and what goes out of it."""
    i = Sign()
    i.stroke([(8, 34), (28, 28), (50, 50), (28, 72), (8, 66)], [2, 15, 12, 15, 2])
    for r, w in ((26, 9), (46, 12)): i.arc(44, 50, r, -48, 48, [1, w, w, 1])
    return i

def one_form():
    """One stroke and no other."""
    i = Sign(); i.stroke([(88, 6), (60, 34), (36, 64), (10, 94)], [8, 30, 24, 0]); return i

def lone():
    """One within a ring that nobody closes."""
    i = Sign(); i.arc(50, 50, 38, -50, 236, [3, 12, 15, 11, 1], 24); i.blot(50, 34, 12); i.stroke([(50, 48), (50, 62), (50, 78)], [30, 20, 2]); return i

def overtime():
    """An hourglass whose sand has not begun to run."""
    i = Sign(); i.stroke([(14, 12), (50, 9), (86, 12)], [8, 13, 8]); i.stroke([(14, 88), (50, 91), (86, 88)], [8, 13, 8])
    i.stroke([(24, 16), (30, 34), (50, 50), (70, 66), (76, 84)], [7, 8, 9, 8, 7]); i.stroke([(76, 16), (70, 34), (50, 50), (30, 66), (24, 84)], [7, 8, 9, 8, 7])
    i.shape([(34, 22), (66, 22), (62, 32), (50, 42), (38, 32)]); return i

def short_life():
    """A candle that is nearly down."""
    i = Sign(); i.shape(curve([(50, 4), (66, 30), (62, 50), (50, 56), (38, 50), (34, 30)], closed=True)); i.stroke([(50, 54), (50, 66)], [4, 4])
    i.shape([(32, 68), (68, 66), (70, 86), (30, 86)]); i.stroke([(8, 90), (50, 88), (92, 91)], [3, 11, 2]); return i

ICONS = {'sign-bare': bare, 'sign-spoken': spoken, 'sign-one-form': one_form, 'sign-lone': lone, 'sign-overtime': overtime, 'sign-short-life': short_life}

if __name__ == '__main__':
    write(ICONS)
