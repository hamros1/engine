"""The icon of whoever an enemy has just moved and who now stands, ours, drawn by code: two feet and the stone that holds them. See living_weapon_melee.py for the use."""
from ink import *

STONE, SHADE, PALE, DARK = 'd6ccba', '6b5f52', 'f7ecd0', '17121c'

def firm_stand():
    i = Icon('3a4a63', '6f87a8', 701); i.rays(50, 70, 22, 34, width=6)
    # what would push them breaks on both sides
    for s in (-1, 1):
        for y, w in ((14, 5), (30, 7), (46, 5)): i.stroke([(50+s*62, y), (50+s*40, y+2), (50+s*27, y+1)], [w, w*.7, 0], PALE)
    for s in (-1, 1):
        i.flat([(50+s*4, -6), (50+s*25, -6), (50+s*22, 34), (50+s*21, 62), (50+s*36, 76), (50+s*34, 86), (50+s*5, 86), (50+s*8, 40)], DARK)
        i.stroke([(50+s*21, 0), (50+s*18, 34), (50+s*17, 60)], [2, 3, 0], PALE)
    i.solid([(-4, 78), (22, 82), (50, 79), (78, 82), (104, 78), (104, 106), (-4, 106)], STONE, SHADE, 5, 0, 6)
    for x, y, lean in ((8, 46, 9), (30, 62, 4), (50, 50, 0), (70, 62, -4), (92, 46, -9)):
        i.solid([(x-11, 92), (x-5+lean*.5, (y+92)/2), (x+lean, y), (x+7+lean*.4, (y+96)/2), (x+11, 92)], STONE, SHADE, 5, 5, 3)
    i.ink([(4, 98), (30, 94), (52, 99), (78, 94), (98, 99)], [0, 3, 2, 3, 0], 1)
    return i

ICONS = {'firm-stand': firm_stand}

if __name__ == '__main__':
    write(ICONS)
