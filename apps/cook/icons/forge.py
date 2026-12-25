"""The pictures in the window of the forge: the eight signs and the three materials. Ours, drawn by code.

    python3 apps/cook/icons/forge.py data/free/files [sheet.png]

writes ink-sign-NAME.rgba and ink-material-NAME.rgba of 128 by 128. The signs have the same outlines as the meshes (bodies/forged_outlines.py)."""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.append(str(Path(__file__).resolve().parent.parent / 'bodies'))
from forged_outlines import SIGNS
from goods import Bare
from ink import *


def sign(name):
    def draw():
        b = Bare()
        for outline, *holes in SIGNS[name]:
            place = lambda o: [(64 + x * 46, 64 - y * 46) for x, y in o]
            b.fill(place(outline)); [b.fill(place(h), True) for h in holes]
        return b
    return draw


def road_cloth():
    """A folded length of cloth: broad folds, a hem that has frayed, and a patch with four stitches."""
    i = Icon('2a2233', '4a3d55', 201); i.lines(-35, 9, width=6)
    i.solid([(12, 26), (70, 12), (90, 24), (90, 74), (34, 90), (12, 74)], 'a88f78', '6c5648', 6, 5, 4)
    i.solid([(12, 26), (70, 12), (90, 24), (34, 40)], 'cdb597', 'a08468', 5, 3, 3)
    for y in (54, 68): i.ink([(35, y), (62, y - 8), (89, y - 16)], [2, 5, 2])
    for x in range(38, 88, 8): i.ink([(x, 89 - (x - 34) * .28), (x + 1, 97 - (x - 34) * .28)], [4, 1])
    i.solid([(46, 52), (62, 47), (64, 62), (48, 67)], 'b8432f', '7c2a20', 4, 2, 2)
    for x, y in ((48, 50), (60, 46), (50, 69), (62, 65)): i.stroke([(x - 3, y - 3), (x + 3, y + 3)], [2, 2], WHITE)
    return i


def lantern_paper():
    """A sheet folded like the skin of a lantern, with light behind it."""
    i = Icon('3a1420', '7a2a24', 202); i.rays(50, 50, 28, 34, width=8)
    for k in range(5):
        y = 14 + k * 15
        i.solid([(16 + 4 * (k % 2), y), (84 - 4 * (k % 2), y), (84 - 4 * ((k + 1) % 2), y + 15), (16 + 4 * ((k + 1) % 2), y + 15)], 'ffe7b0' if k % 2 else 'ffc766', 'e8963a', 4.5, 3, 3)
    i.solid([(30, 6), (70, 6), (70, 14), (30, 14)], '2c2026', '1b1418', 4, 2, 2); i.solid([(30, 89), (70, 89), (70, 96), (30, 96)], '2c2026', '1b1418', 4, 2, 2)
    return i


def learned_shell():
    """Three plates that lie over each other like those of a beetle, with an edge of bone."""
    i = Icon('0c2230', '1f5560', 203); i.rays(50, 40, 28, 34, width=8)
    for y, w in ((58, 26), (36, 34), (14, 40)):
        i.solid([(50 - w, y + 4), (50, y - 6), (50 + w, y + 4), (50 + w - 6, y + 24), (50, y + 38), (50 - w + 6, y + 24)], 'eadfc0', 'a59a80', 6, 3, 3)
        i.solid([(50 - w + 6, y + 6), (50, y - 1), (50 + w - 6, y + 6), (50 + w - 11, y + 20), (50, y + 31), (50 - w + 11, y + 20)], '4a4486', '221c4a', 3, 4, 3)
        i.stroke([(50, y + 2), (50, y + 26)], [1.5, 3.5], '8f88d6')
    return i


if __name__ == '__main__':
    icons = {'sign-' + n: sign(n) for n in SIGNS}
    icons.update({'material-road-cloth': road_cloth, 'material-lantern-paper': lantern_paper, 'material-learned-shell': learned_shell})
    write(icons)
