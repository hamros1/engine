"""Lines in plain numbers, without Blender and numpy, so that the pictures of icons/ can use them too."""
import math

FLAME = [(.02, 1.0), (.20, .62), (.30, .40), (.40, .62), (.62, .18), (.66, -.25), (.42, -.68), (0, -.85), (-.42, -.70), (-.68, -.28), (-.56, .14), (-.34, .40), (-.16, .66)]


def through(points, ts):
    """Catmull-Rom through the points, at shares ts of the way."""
    p = [tuple(map(float, q)) for q in points]
    p = [tuple(2 * a - b for a, b in zip(p[0], p[1]))] + p + [tuple(2 * a - b for a, b in zip(p[-1], p[-2]))]
    k = len(p) - 3
    out = []
    for share in ts:
        t = share * k
        j = min(int(t), k - 1)
        t -= j
        out.append(tuple(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3) for a, b, c, d in zip(*p[j:j + 4])))
    return out


def stroke(points, width):
    """The outline of a line of changing width. width: of 0 to 1."""
    p = [tuple(map(float, q)) for q in points]
    left, right = [], []
    for i, (x, y) in enumerate(p):
        (a, b), (c, d) = p[max(i - 1, 0)], p[min(i + 1, len(p) - 1)]
        long_ = max(math.hypot(c - a, d - b), 1e-9)
        across, w = (-(d - b) / long_, (c - a) / long_), width(i / (len(p) - 1)) / 2
        left.append((x + w * across[0], y + w * across[1]))
        right.append((x - w * across[0], y - w * across[1]))
    return left + right[::-1]
