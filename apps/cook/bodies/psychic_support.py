"""The psychic who lifts and shields her friends, ours, modelled wholly by these scripts: no picture, no model of others but the skeleton.

    blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P psychic_support.py -- --skeleton UAL1_Standard.glb --glb psychic_support.glb

To look at it: --pictures DIR [--more UAL2_Standard.glb] [--only NAME,...]"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import numpy as np

from head import EYE, Skull, eyes, mouth
from person import assemble, make
from psychic_head import Lifted, eye, ribbons
from psychic_parts import Support

COLOURS = {     # as light falls on them. The shadow is the renderer's
    "skin": "FFE6D8+", "skin shade": "DDA0B2+", "skin line": "8A4055", "line": "1C0E26", "white": "FFFFFF+", "white shade": "C6B8DE+", "brow": "A8607C",
    "iris dark": "3E1C7A", "iris": "8A55E0", "iris light": "FF9AD8*", "hair": "F4B9C6", "hair dark": "B4637F", "hair light": "FFE9EA",
    "coat": "F7F4FA", "lining": "E0648C", "sash": "D94F7E", "gold": "E2B04A", "dress": "43306E", "glove": "5B3F92", "boot": "F7F4FA", "sole": "5B3F92", "mark": "43306E",
    "light": "FF7CC4*", "lens": "FFD3EA"}
EYES = dict(EYE, x=.168, z=.408, half=.112, up=.076, down=.070, tilt=.018, iris=.066, tall=1.26, lash=.031, brow=.012, brow_z=.140, brow_tilt=.10)
WIDTH = [(0, .004), (.006, .034), (.02, .066), (.05, .122), (.10, .196), (.16, .254), (.24, .302), (.32, .330), (.40, .345), (.48, .358), (.56, .372)]
TRUNK = [(.872, .160, .088, .108, .006), (.92, .162, .088, .110, .006), (.97, .150, .082, .098, .008), (1.02, .127, .074, .082, .010), (1.07, .106, .068, .070, .012),
         (1.12, .099, .068, .066, .014), (1.18, .105, .076, .069, .016), (1.25, .120, .094, .075, .018), (1.31, .133, .105, .080, .022), (1.372, .141, .098, .084, .027),
         (1.432, .143, .082, .082, .036), (1.461, .132, .069, .074, .038), (1.490, .100, .054, .063, .036), (1.512, .064, .046, .052, .028), (1.535, .046, .043, .046, .020)]
LEG = [(.12, .088, .036, .028, .033), (.20, .088, .033, .031, .036), (.30, .088, .028, .038, .044), (.40, .088, .018, .044, .051), (.47, .088, .006, .042, .047), (.53, .088, .000, .044, .047),
       (.59, .088, -.001, .051, .055), (.68, .088, .001, .064, .069), (.78, .087, .004, .076, .081), (.84, .086, .006, .081, .090)]
ARM = [(.165, .054, .058), (.225, .047, .050), (.26, .042, .045), (.34, .034, .037), (.42, .030, .032), (.466, .029, .030), (.52, .033, .033), (.58, .031, .030), (.66, .025, .023),
       (.715, .022, .018), (.745, .022, .0165)]


def character():
    body, skull = Support(TRUNK, LEG, ARM), Skull(WIDTH, lambda p: np.array(p, float) * .256 + (0, -.012, 1.562))
    parts = (body.body, body.limbs, body.boots, body.petals, body.cape, body.shield, body.ring, body.neck)
    return assemble(body, parts, Lifted(body.f, skull, (47, 37)), ribbons, eyes(EYES, eye), lips=mouth(.050, .013))


make("psychic_support", COLOURS, character)
