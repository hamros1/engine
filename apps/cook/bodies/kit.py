"""Shapes, drawing on a surface and the mesh that all parts end in. Metres, z up, facing -Y; the character's left is +X."""
import math

import bpy
import numpy as np
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt


def smooth(a, b, x):
    t = min(max((x - a) / (b - a), 0), 1)
    return t * t * (3 - 2 * t)


def unit(v):
    v = np.asarray(v, float)
    return v / max(np.linalg.norm(v), 1e-9)


def curve(rows):
    """Smooth monotone interpolation. Each row is x and one or more values."""
    xs = np.array([r[0] for r in rows], float)
    ys = np.array([r[1:] for r in rows], float)
    h = np.diff(xs)
    d = np.diff(ys, axis=0) / h[:, None]
    m = np.zeros_like(ys)
    m[0], m[-1] = d[0], d[-1]
    for i in range(1, len(xs) - 1):
        a, b = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
        for k in range(ys.shape[1]):
            if d[i - 1, k] * d[i, k] > 0:
                m[i, k] = (a + b) / (a / d[i - 1, k] + b / d[i, k])

    def at(x):
        x = min(max(x, xs[0]), xs[-1])
        i = min(int(np.searchsorted(xs, x, side="right")) - 1, len(h) - 1)
        t = (x - xs[i]) / h[i]
        y = ((1 + 2 * t) * (1 - t) ** 2 * ys[i] + t * (1 - t) ** 2 * h[i] * m[i]
             + t * t * (3 - 2 * t) * ys[i + 1] + t * t * (t - 1) * h[i] * m[i + 1])
        return y if len(y) > 1 else float(y[0])
    return at


def through(points, ts):
    """Catmull-Rom through the points, at shares ts of the way."""
    p = [np.array(q, float) for q in points]
    p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    k = len(p) - 3
    out = []
    for share in ts:
        t = share * k
        j = min(int(t), k - 1)
        t -= j
        a, b, c, d = p[j:j + 4]
        out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out


def stroke(points, width):
    """The outline of a line of changing width in the plane. width: of 0 to 1."""
    p = np.array(points, float)
    left, right = [], []
    for i in range(len(p)):
        t = unit(p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)])
        w = width(i / (len(p) - 1)) / 2
        left.append(p[i] + w * np.array((-t[1], t[0])))
        right.append(p[i] - w * np.array((-t[1], t[0])))
    return left + right[::-1]


def fine(rows, wide=16, tall=.05):
    """An outline in degrees and metres. Long edges get corners on the way, or they would cut through the body instead of going round it."""
    line = []
    for (a, z), (b, y) in zip(rows, rows[1:] + rows[:1]):
        n = max(math.ceil(abs(a - b) / wide - 1e-6), math.ceil(abs(z - y) / tall - 1e-6), 1)
        line += [(a + (b - a) * i / n, z + (y - z) * i / n) for i in range(n)]
    return line


class Figure:
    """One mesh for everything. Corners of one group at the same place become one."""
    def __init__(self):
        self.v, self.f, self.w, self.n, self.group = [], [], [], [], []

    def add(self, v, faces, colour, weights, out=None, normals=None, group=None):
        """colour: a name, or one for each face. weights: joint names to shares, one for each corner, or a function of the place.
        out: which way outwards is, for each face or as a function of the place. Without it the piece is closed."""
        v = np.asarray(v, float)
        first = len(self.v)
        if out is None:
            volume = sum(np.dot(v[f[0]], np.cross(v[f[i]], v[f[i + 1]])) for f in faces for i in range(1, len(f) - 1))
            faces = [f[::-1] for f in faces] if volume < 0 else faces
        else:
            turned = []
            for k, f in enumerate(faces):
                p = v[list(f)]
                n = sum(np.cross(p[i] - p[0], p[i + 1] - p[0]) for i in range(1, len(f) - 1))
                turned.append(f if np.dot(n, out(p.mean(0)) if callable(out) else out[k]) >= 0 else f[::-1])
            faces = turned
        for i, p in enumerate(v):
            self.v.append(tuple(p))
            self.w.append(weights(p) if callable(weights) else weights[i] if isinstance(weights, list) else weights)
            self.n.append(None if normals is None else tuple(normals[i]))
            self.group.append(group if group else ("own", first))
        for i, f in enumerate(faces):
            self.f.append((tuple(j + first for j in f), colour if isinstance(colour, str) else colour[i]))

    def joined(self):
        known, new = {}, []
        v, w, own = [], [], []
        for p, weight, n, group in zip(self.v, self.w, self.n, self.group):
            key = (group, *(round(x * 20000) for x in p))
            if key not in known:
                known[key] = len(v)
                v.append(p)
                w.append(weight)
                own.append(n)
            elif own[known[key]] is None:
                own[known[key]] = n
            new.append(known[key])
        v = np.array(v)
        f, sums = [], np.zeros_like(v)
        for face, colour in self.f:
            face = [new[i] for i in face]
            face = [i for k, i in enumerate(face) if i != face[k - 1]]
            if len(set(face)) < 3:
                continue
            f.append((face, colour))
            p = v[face]
            n = sum(np.cross(p[i] - p[0], p[i + 1] - p[0]) for i in range(1, len(face) - 1))
            for i in face:
                sums[i] += n
        n = np.array([unit(a) if a is not None else unit(b) for a, b in zip(own, sums)])
        return v, f, w, n

    def build(self, name, rig, materials, colours):
        v, f, w, n = self.joined()
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([tuple(p) for p in v], [], [q for q, _ in f])
        names = sorted({c for _, c in f})
        for c in names:
            mesh.materials.append(materials[c])
        mesh.polygons.foreach_set("material_index", [names.index(c) for _, c in f])
        mesh.polygons.foreach_set("use_smooth", [True] * len(f))
        paint = mesh.color_attributes.new("Color", "BYTE_COLOR", "CORNER")
        mesh.color_attributes.active_color = paint
        paint.data.foreach_set("color", [x for q, c in f for _ in q for x in colours[c]])
        mesh.update()
        mesh.normals_split_custom_set_from_vertices([tuple(p) for p in n])
        body = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(body)
        groups = {}
        for i, weight in enumerate(w):
            top = sorted(((s, j) for j, s in weight.items() if s > .01), reverse=True)[:4]
            total = sum(s for s, _ in top)
            for s, j in top:
                if j not in groups:
                    if j not in rig.data.bones:
                        raise ValueError("no joint " + j)
                    groups[j] = body.vertex_groups.new(name=j)
                groups[j].add([i], s / total, "REPLACE")
        body.parent = rig
        body.modifiers.new("Armature", "ARMATURE").object = rig
        return body, v, f, n


def draw(points, edge, shapes, place, near):
    """Draws shapes on a surface: one layer of triangles whose edges are the outlines, so nothing can flicker or stick out.
    points: of the ground (u, v), and which of them must stay. shapes: (colour or None for a hole, outline), later ones on top.
    place: from (u, v) to the surface. Gives corners, faces, colours (None: the ground) and normals."""
    outlines = []
    for _, s in shapes:         # against the clock, or the triangulation takes everything else for its inside
        s = np.array(s, float)
        turn = np.dot(s[:, 0], np.roll(s[:, 1], -1)) - np.dot(s[:, 1], np.roll(s[:, 0], -1))
        outlines.append(s if turn > 0 else s[::-1])

    def close(p):
        for s in outlines:
            a, b = s, np.roll(s, -1, 0)
            d = b - a
            t = np.clip(((p - a) * d).sum(1) / np.maximum((d * d).sum(1), 1e-12), 0, 1)
            if np.min(np.linalg.norm(a + d * t[:, None] - p, axis=1)) < near:
                return True
        return False
    flat = [np.array(p, float) for p, stays in zip(points, edge) if stays or not close(np.array(p, float))]
    faces = []
    for s in outlines:
        faces.append(list(range(len(flat), len(flat) + len(s))))
        flat += list(s)
    v, _, f, _, _, origin = delaunay_2d_cdt([Vector(p) for p in flat], [], faces, 0, 1e-6, True)
    kept, colours = [], []
    for face, inside in zip(f, origin):
        colour = shapes[max(inside)][0] if inside else "ground"
        if colour is not None:
            kept.append(tuple(face))
            colours.append(colour)
    e = 1e-4
    where = [np.array(place(p[0], p[1])) for p in v]
    normals = [unit(np.cross(np.array(place(p[0] + e, p[1])) - place(p[0] - e, p[1]), np.array(place(p[0], p[1] + e)) - place(p[0], p[1] - e)))
               for p in v]
    return where, kept, colours, normals


def without_ground(v, faces, colours):
    """Only what is drawn, and the corners it needs."""
    faces, colours = [f for f, c in zip(faces, colours) if c != "ground"], [c for c in colours if c != "ground"]
    used = sorted({i for f in faces for i in f})
    new = {i: k for k, i in enumerate(used)}
    return [v[i] for i in used], [tuple(new[i] for i in f) for f in faces], colours


def rings(n, k):
    """The quads of n rings of k faces, between n + 1 circles of k corners."""
    return [(r * k + i, r * k + (i + 1) % k, r * k + k + (i + 1) % k, r * k + k + i) for r in range(n) for i in range(k)]


def bands(colours, k):
    """One colour for each ring of k faces."""
    return [c for c in colours for _ in range(k)]


def tube(rows, sides, power=2.0, phase=0.0, closed=False):
    """Rings of points and the quads between them. Each row: centre, one axis, the other axis. closed: with a face at each end, the last two."""
    v = []
    for c, a, b in rows:
        for i in range(sides):
            t = 2 * math.pi * i / sides + phase
            s, k = math.sin(t), math.cos(t)
            s, k = (math.copysign(abs(q) ** (2 / power), q) for q in (s, k))
            v.append(np.array(c, float) + np.array(a, float) * k + np.array(b, float) * s)
    return v, rings(len(rows) - 1, sides) + ([tuple(range(sides)), tuple(range(len(v) - sides, len(v)))] if closed else [])


def folded(v, faces, outer, way):
    """Outwards for a tube that folds back into itself: its first faces look out, those after the first outer ones look in."""
    return [way(np.mean([v[i] for i in f], 0)) * (1 if n < outer else -1) for n, f in enumerate(faces)]


def lock(points, width, thick, out, ts, peak=.4, root=.5, tip=.95, flat=.0, dent=.35):
    """A tapering strand: four corners around (edge, ridge, edge, underside), one point at its end.
    out: which way its ridge looks at a place."""
    c = through(points, ts)
    v = []
    for i, p in enumerate(c[:-1]):
        t = ts[i]
        along = unit(c[min(i + 1, len(c) - 1)] - c[max(i - 1, 0)])
        up = np.asarray(out(p), float)
        up = unit(up - along * np.dot(up, along))
        side = np.cross(along, up)
        w = root + (1 - root) * smooth(0, peak, t)
        if t > peak:
            w *= (1 - (t - peak) / (1 - peak)) ** tip
        h = thick * w ** .7
        w *= width
        drop = w * w * flat
        v += [p - side * w - up * drop, p + up * h, p + side * w - up * drop, p - up * (h * dent + drop * .5)]
    v.append(c[-1])
    o = (len(c) - 2) * 4
    return v, rings(len(c) - 2, 4) + [(o + j, o + (j + 1) % 4, len(v) - 1) for j in range(4)] + [(3, 2, 1, 0)]


def lined(top, normals, k, thick):
    """Cloth of even thickness. top: rows of k places on its outer side. Gives corners and faces: outer, inner, rim."""
    rows, m = len(top) // k, len(top)
    # cut the same way on both sides, or the lining comes through when it bends
    outer = [t for r in range(rows - 1) for c in range(k - 1) for a in (r * k + c,) for t in ((a, a + 1, a + k + 1), (a, a + k + 1, a + k))]
    ring = [c for c in range(k)] + [r * k + k - 1 for r in range(1, rows)] + [(rows - 1) * k + c for c in range(k - 2, -1, -1)] + [r * k for r in range(rows - 2, 0, -1)]
    rim = [(ring[i], ring[i - 1], ring[i - 1] + m, ring[i] + m) for i in range(len(ring))]
    return list(top) + [p - n * thick for p, n in zip(top, normals)], outer, [tuple(i + m for i in reversed(q)) for q in outer], rim


def sheet(grid, thick, out):
    """Lined cloth from rows of places, from its root to its end."""
    g = np.array(grid, float)
    n = np.cross(np.gradient(g, axis=1), np.gradient(g, axis=0))
    n = np.array([[unit(q) for q in r] for r in n])
    if sum(np.dot(a, out(p)) for a, p in zip(n.reshape(-1, 3), g.reshape(-1, 3))) < 0:
        n = -n
    return lined(list(g.reshape(-1, 3)), n.reshape(-1, 3), g.shape[1], thick)


def hoop(middle, a, b, deep, high, n, start=0, end=360, broken=0):
    """A ring of metal with four edges. a and b: its radii. broken: how far in degrees its ends are torn."""
    middle, a, b = (np.array(p, float) for p in (middle, a, b))
    axis, whole = unit(np.cross(a, b)), end - start >= 360
    v, f = [], []
    for i in range(n if whole else n + 1):
        for c, (d, h) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))):
            t = start + (end - start) * i / n + (broken * (1, -.6, .9, -.2)[c] * (1 if i == 0 else -1 if i == n else 0))
            t = math.radians(t)
            r = a * math.cos(t) + b * math.sin(t)
            v.append(middle + r + unit(r) * d * deep + axis * h * high)
    for i in range(n):
        j = (i + 1) % n if whole else i + 1
        f += [(i * 4 + c, i * 4 + (c + 1) % 4, j * 4 + (c + 1) % 4, j * 4 + c) for c in range(4)]
    return v, f + ([] if whole else [(3, 2, 1, 0), tuple(n * 4 + c for c in range(4))])
