"""Our own ink style for icons: shapes of numbers, heavy outlines, two flat tones, speed lines. Unit square of 100."""
import cairo, math, random, sys
from PIL import Image

BONE, BSH, WHITE = 'efe9d2', 'a79a8c', 'ffffff'
MINT, MSH, GLOW = '43e0b5', '178a7d', 'c8ffe9'
FLESH, FSH = '7a3f86', '46235c'
GOLD = 'ffd35a'
INKY = '0b0913'
NIGHT, PET = '14142b', '27345a'
TEAL, TEAL2 = '0b3440', '14606a'
PLUM, PLUM2 = '2a1440', '55267a'

S = 512
INK = (0.045, 0.035, 0.075)

def hexc(h):
    return tuple(int(h[i:i+2], 16) / 255 for i in (0, 2, 4))

def curve(points, steps=14, closed=False):
    """Catmull-Rom through the points."""
    n = len(points); out = []
    rng = range(n) if closed else range(n - 1)
    for i in rng:
        p = [points[(i + k) % n] if closed else points[min(max(i + k, 0), n - 1)] for k in (-1, 0, 1, 2)]
        for s in range(steps):
            t = s / steps
            out.append(tuple(0.5 * (2*p[1][a] + (p[2][a]-p[0][a])*t + (2*p[0][a]-5*p[1][a]+4*p[2][a]-p[3][a])*t*t
                + (3*p[1][a]-p[0][a]-3*p[2][a]+p[3][a])*t**3) for a in (0, 1)))
    if not closed: out.append(points[-1])
    return out

def ribbon(points, widths, steps=14):
    """A stroke whose width follows the list: a brush, a horn, a tendril."""
    line = curve(points, steps); n = len(line); left = []; right = []
    for i, (x, y) in enumerate(line):
        a = line[max(i-1, 0)]; b = line[min(i+1, n-1)]
        dx, dy = b[0]-a[0], b[1]-a[1]; l = math.hypot(dx, dy) or 1
        f = i / (n-1) * (len(widths)-1); k = min(int(f), len(widths)-2); w = widths[k] + (widths[k+1]-widths[k]) * (f-k)
        left.append((x - dy/l*w/2, y + dx/l*w/2)); right.append((x + dy/l*w/2, y - dx/l*w/2))
    return left + right[::-1]

def move(poly, x=0, y=0, turn=0, size=1, sy=None):
    c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn)); sy = size if sy is None else sy
    return [(x + px*size*c - py*sy*s, y + px*size*s + py*sy*c) for px, py in poly]

class Icon:
    def __init__(self, dark, mid, seed=1):
        self.surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, S, S)
        self.c = cairo.Context(self.surface); self.c.scale(S/100, S/100)
        self.c.set_line_join(cairo.LINE_JOIN_MITER); self.c.set_miter_limit(4)
        self.r = random.Random(seed); self.dark, self.mid = hexc(dark), hexc(mid)
        self.c.set_source_rgb(*self.dark); self.c.paint()

    def path(self, poly):
        self.c.new_path()
        for i, p in enumerate(poly): (self.c.move_to if i == 0 else self.c.line_to)(*p)
        self.c.close_path()

    def flat(self, poly, colour, alpha=1):
        self.path(poly); self.c.set_source_rgba(*hexc(colour), alpha); self.c.fill()

    def rays(self, x, y, count=26, near=26, colour=None, width=5.5, alpha=1):
        """Speed lines towards a point."""
        for i in range(count):
            a = (i + self.r.uniform(-.35, .35)) / count * math.tau; w = self.r.uniform(.25, 1) * width / 100
            n = near * self.r.uniform(.8, 1.7)
            self.path([(x+math.cos(a)*n, y+math.sin(a)*n), (x+math.cos(a-w)*150, y+math.sin(a-w)*150), (x+math.cos(a+w)*150, y+math.sin(a+w)*150)])
            self.c.set_source_rgba(*(hexc(colour) if colour else self.mid), alpha); self.c.fill()

    def lines(self, angle, count=16, colour=None, alpha=1, width=3):
        """Speed lines in one direction."""
        d = math.radians(angle); ux, uy = math.cos(d), math.sin(d)
        for _ in range(count):
            o = self.r.uniform(-70, 70); s = self.r.uniform(-80, 20); l = self.r.uniform(40, 110); w = self.r.uniform(.3, 1) * width
            x, y = 50 - uy*o + ux*s, 50 + ux*o + uy*s
            self.path([(x, y), (x+ux*l*.6 - uy*w/2, y+uy*l*.6 + ux*w/2), (x+ux*l, y+uy*l), (x+ux*l*.6 + uy*w/2, y+uy*l*.6 - ux*w/2)])
            self.c.set_source_rgba(*(hexc(colour) if colour else self.mid), alpha); self.c.fill()

    def dots(self, x, y, reach, colour=None, step=5.2, size=2.3):
        """Screentone that thins out from a point."""
        for i in range(-4, 24):
            for j in range(-4, 24):
                px, py = (i + (j % 2)/2)*step, j*step*.87; d = math.hypot(px-x, py-y)
                if d < reach:
                    self.c.new_path(); self.c.arc(px, py, size*(1-d/reach), 0, math.tau)
                    self.c.set_source_rgb(*(hexc(colour) if colour else self.mid)); self.c.fill()

    def solid(self, poly, light, shade, ink=5, dx=5, dy=5, shine=None, sx=2.4):
        """Outline, a light tone, a shade on the lower right, and a thin shine on the upper left."""
        c = self.c
        if ink:
            self.path(poly); c.set_source_rgb(*INK); c.set_line_width(ink); c.stroke()
        c.save(); self.path(poly); c.clip()
        c.set_source_rgb(*hexc(shade)); c.paint()
        self.path([(x-dx, y-dy) for x, y in poly]); c.set_source_rgb(*hexc(light)); c.fill()
        if shine:
            c.push_group(); c.set_source_rgb(*hexc(shine)); c.paint()
            c.set_operator(cairo.OPERATOR_DEST_OUT); self.path([(x+sx, y+sx) for x, y in poly]); c.fill()
            c.pop_group_to_source(); c.paint()
        c.restore()

    def stroke(self, points, widths, colour, steps=14):
        self.flat(ribbon(points, widths, steps), colour)

    def ink(self, points, widths, steps=14):
        self.path(ribbon(points, widths, steps)); self.c.set_source_rgb(*INK); self.c.fill()

    def star(self, x, y, size, colour, points=8, inner=.32, turn=0, ink=4, core=None):
        def poly(k):
            return [(x + math.cos(math.radians(turn)+i*math.pi/points)*size*k*(self_r[i] if i % 2 == 0 else inner),
                     y + math.sin(math.radians(turn)+i*math.pi/points)*size*k*(self_r[i] if i % 2 == 0 else inner)) for i in range(points*2)]
        self_r = [self.r.uniform(.72, 1.12) for _ in range(points*2)]
        if ink: self.path(poly(1)); self.c.set_source_rgb(*INK); self.c.set_line_width(ink); self.c.stroke()
        self.flat(poly(1), colour)
        if core: self.flat(poly(.55), core)

    def shard(self, x, y, size, turn, light, shade, ink=3):
        self.solid(move([(-1, -.25), (.1, -.5), (1, 0), (-.2, .45)], x, y, turn, size), light, shade, ink, 1.2, 1.2)

    def frame(self):
        """A torn inner edge, so that the picture sits in ink."""
        c = self.c; c.set_source_rgb(*INK); c.set_line_width(5); c.rectangle(0, 0, 100, 100); c.stroke()

    def image(self):
        self.frame(); self.surface.flush()
        return Image.frombuffer('RGBA', (S, S), bytes(self.surface.get_data()), 'raw', 'BGRA', 0, 1).copy()

# Shapes that several specs use.

def lance(i, x0, y0, x1, y1, w):
    d = math.degrees(math.atan2(y1-y0, x1-x0)); l = math.hypot(x1-x0, y1-y0)
    body = [(0, -.36), (.55, -.42), (.62, -.95), (.7, -.5), (1, 0), (.7, .5), (.62, .95), (.55, .42), (0, .36)]
    i.solid(move(body, x0, y0, d, l, w), BONE, BSH, 6, 2.5, 5, WHITE, 1.6)
    i.ink([(x0+(x1-x0)*t, y0+(y1-y0)*t) for t in (.05, .4, .86)], [2.4, 2.4, 0])

def spike(i, x, base, h, w, lean, light=BONE, shade=BSH, ink=5):
    i.solid([(x-w/2, base), (x-w*.36+lean*.3, base-h*.45), (x+lean, base-h), (x+w*.3+lean*.42, base-h*.42), (x+w/2, base)], light, shade, ink, w*.34, 0)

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

def tear(i, x, y, s, colour='e34fd0', shade='8a2a94'):
    i.solid(curve([(x, y-s*2), (x+s*.9, y+s*.2), (x, y+s), (x-s*.9, y+s*.2)], closed=True), colour, shade, 3.4, 1.3, 1.3)

def saw(x, y, r, teeth, turn=0, lean=14, deep=.72):
    out = []
    for k in range(teeth):
        a = math.radians(turn + 360*k/teeth); b = a + math.radians(lean); out += [(x+math.cos(a)*r*deep, y+math.sin(a)*r*deep), (x+math.cos(b)*r, y+math.sin(b)*r)]
    return out

def ring(x, y, r, n=24): return [(x+math.cos(a/n*math.tau)*r, y+math.sin(a/n*math.tau)*r) for a in range(n)]

def crystal(i, x, y, l, w, turn, light='7fd4ff', shade='2a62c9', shine='e6f8ff', ink=5.5):
    """A splinter of crystal that grows from a point: widest near its root, a dark side, a light one and a lit edge."""
    at = lambda poly: move([(a*l, b*w) for a, b in poly], x, y, turn)
    i.solid(at([(0, -.2), (.3, -.56), (1, 0), (.4, .5), (.06, .3)]), light, shade, ink, 0, 0)
    i.flat(at([(.03, .06), (.36, .12), (1, 0), (.4, .5), (.06, .3)]), shade); i.flat(at([(.02, -.14), (.3, -.56), (.62, -.29), (.34, -.2)]), shine)

def write(icons):
    """Writes every picture, and with a second argument a sheet of all of them."""
    images = {name: draw().image().convert('RGBA').resize((128, 128), Image.LANCZOS) for name, draw in icons.items()}
    for name, image in images.items():
        with open(f'{sys.argv[1]}/ink-{name}.rgba', 'wb') as out:
            out.write(image.tobytes())
    if len(sys.argv) > 2:
        sheet = Image.new('RGB', (7 * 140 + 12, -(-len(images) // 7) * 140 + 12), (30, 29, 40))
        for k, image in enumerate(images.values()):
            sheet.paste(image.convert('RGB'), (12 + k % 7 * 140, 12 + k // 7 * 140))
        sheet.save(sys.argv[2])
