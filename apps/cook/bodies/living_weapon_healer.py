"""The living weapon who heals, ours: the host of something that has flowered, and who gives away pieces of it. Modelled wholly by these scripts.

    blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P living_weapon_healer.py -- --skeleton UAL1_Standard.glb --glb living_weapon_healer.glb

To look at it: --pictures DIR [--more UAL2_Standard.glb] [--only NAME,...]"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from head import EYE, Skull, eyes
from living_healer import Healer, wavy
from living_parts import Strands, smile
from person import assemble, make

COLOURS = {     # as light falls on them. The shadow is the renderer's
    "skin": "F6DCC6+", "skin shade": "CC9AA0+", "skin line": "74384A", "line": "1A1420", "white": "FFFFFF+", "white shade": "BFB6CC+", "brow": "5E6A38",
    "iris dark": "4A4A10", "iris": "B8A82A", "iris light": "D8F07A*",
    "hair": "F0DFA6", "hair dark": "7E9160", "hair shade": "A9B57C", "hair tone": "D3D492", "hair light": "FFFCEC",
    "suit": "3A4632", "trousers": "4E5C3E", "strap": "6E7F45", "boot": "B9AE90", "wrap": "D8CDB4", "glove": "F6DCC6", "cloth": "E8DDC6", "cloth dark": "7E6A62",
    "flesh": "9A1C30", "flesh light": "E0455F", "flesh dark": "5E162C", "petal": "FBF6E6", "outfit": "E0E6C7"}
EYES = {**EYE, "half": .104, "up": .054, "down": .054, "tilt": .004, "iris": .052, "tall": 1.22, "lash": .018, "brow": .028, "brow_z": .106, "brow_tilt": -.02}
WIDTH = [(0, .010), (.006, .050), (.02, .090), (.05, .166), (.10, .240), (.16, .288), (.24, .320), (.32, .342), (.40, .351), (.48, .361), (.56, .372)]

TRUNK = [(.872, .156, .088, .102, .006), (.92, .157, .088, .102, .006), (.97, .147, .083, .094, .008), (1.02, .134, .078, .084, .010), (1.07, .122, .075, .076, .012),
         (1.12, .118, .075, .073, .014), (1.18, .123, .079, .075, .016), (1.25, .136, .088, .080, .018), (1.32, .149, .096, .086, .022), (1.372, .156, .096, .089, .027),
         (1.432, .156, .084, .086, .036), (1.461, .144, .071, .078, .038), (1.490, .108, .056, .066, .036), (1.512, .068, .046, .052, .028), (1.535, .042, .038, .042, .020)]


def character():
    body = Healer(TRUNK)
    parts = (body.trunk, body.arms, body.legs, body.hands, body.boots, body.clothes, body.vines, body.flowers, body.neck)
    return assemble(body, parts, Strands(body.f, Skull(WIDTH), (50, 40)), wavy, eyes(EYES), **smile(.016, .054))


make("living_weapon_healer", COLOURS, character)
