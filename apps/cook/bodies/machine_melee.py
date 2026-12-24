"""The machine (melee), ours: a man whose body is steel, who fights with bare fists and overheats.

    blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P machine_melee.py -- --skeleton UAL1_Standard.glb --glb machine_melee.glb

To look at it: --pictures DIR [--more UAL2_Standard.glb] [--only NAME,...]"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from head import Skull
from machine_heads import TwoTone, look, mane
from machine_wear import Fighter
from person import assemble, make

COLOURS = {     # as light falls on them. The shadow is the renderer's
    "skin": "F7DFD0+", "skin shade": "C396AC+", "skin line": "6A3A4C", "line": "120C1C", "white": "FFFFFF+", "sclera": "2B1D30+", "sclera shade": "1A1020+", "brow": "2B1E2A",
    "iris dark": "B23C08", "iris": "FF7E1A*", "iris light": "FFD070*", "hair": "2B2632", "hair dark": "1B1722", "hair light": "4A4254", "shaved": "4B4552",
    "ember": "FF7A1C*", "ember dark": "B5350E",
    "suit": "23212E", "frame": "23212E", "steel": "71809C", "steel dark": "465069", "glow": "FF7414*", "core": "FFC45A*",
    "jacket": "2C2A3A", "lining": "D4560F", "trim": "F0660F", "trousers": "3B3C50", "strap": "8A4A2C"}
# broader than the common body, above all across the breast
TRUNK = [(.872, .160, .090, .104, .006), (.92, .160, .090, .106, .006), (.97, .148, .084, .096, .008), (1.02, .134, .078, .084, .010), (1.07, .122, .076, .076, .012),
         (1.12, .120, .078, .072, .014), (1.18, .126, .085, .076, .016), (1.25, .140, .096, .082, .018), (1.32, .153, .106, .088, .022), (1.372, .160, .105, .092, .027),
         (1.432, .158, .090, .090, .036), (1.461, .143, .073, .080, .038), (1.490, .106, .057, .066, .036), (1.512, .068, .048, .054, .028), (1.535, .044, .040, .044, .020)]
LEG = [(.12, .088, .036, .030, .035), (.20, .088, .033, .036, .041), (.30, .088, .028, .045, .050), (.40, .088, .018, .052, .058), (.47, .088, .006, .051, .056),
       (.53, .088, .000, .053, .056), (.59, .088, -.001, .060, .063), (.68, .088, .001, .071, .076), (.78, .087, .004, .080, .087), (.84, .086, .006, .084, .092)]
EYES = dict(x=.166, z=.424, half=.104, up=.050, down=.040, tilt=.026, iris=.050, tall=1.06, lash=.020, brow=.030, brow_z=.094, brow_tilt=.36)
JAW = [(0, .010), (.006, .052), (.02, .094), (.05, .156), (.10, .228), (.16, .280), (.24, .318), (.32, .340), (.40, .351), (.48, .361), (.56, .372)]


def character():
    body = Fighter(TRUNK, LEG)
    parts = (body.trunk, body.arms, body.legs, body.hands, body.boots, body.clothes, body.growths, body.neck)
    return assemble(body, parts, TwoTone(body.f, Skull(JAW), (50, 43)), mane, look(EYES, jaw=True))


make("machine_melee", COLOURS, character)
