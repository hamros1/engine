"""The psychic who throws rubble by thought, ours, modelled wholly by these scripts: no picture, no model of others but the skeleton.

    blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P psychic_caster.py -- --skeleton UAL1_Standard.glb --glb psychic_caster.glb

To look at it: --pictures DIR [--more UAL2_Standard.glb] [--only NAME,...]"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import numpy as np

from head import EYE, Skull, eyes, mouth
from kit import stroke
from person import assemble, make
from psychic_head import Lifted, eye, weightless
from psychic_parts import Caster

COLOURS = {     # as light falls on them. The shadow is the renderer's
    "skin": "F6E2E4+", "skin shade": "B99AC0+", "skin line": "6B3A5C", "line": "140A22", "white": "FFFFFF+", "white shade": "B9AEDA+", "brow": "2B1247", "tired": "C9A3BE", "blood": "C4163F",
    "iris dark": "6A0F55", "iris": "FF3FA0*", "iris light": "FF9AD0*", "hair": "4A2388", "hair dark": "241046", "hair light": "6636B0", "hair tip": "FF4FAE*",
    "suit": "221A33", "trousers": "3A2F52", "strap": "C9C6D8", "jacket": "8E84AE", "jacket edge": "B4ABCF", "lining": "4B3C6E", "mark": "F1EEFA",
    "light": "FF2E93*", "metal": "AEB4C6", "wrap": "E4E0EC", "wrap dark": "9C93B4", "shoe": "CFCBDD", "sole": "4B3C6E"}
EYES = dict(EYE, x=.166, z=.414, half=.106, up=.050, down=.050, tilt=.010, iris=.056, tall=1.22, lash=.025, brow=.022, brow_z=.088, brow_tilt=.17)
WIDTH = [(0, .004), (.006, .046), (.02, .084), (.05, .136), (.10, .200), (.16, .254), (.24, .300), (.32, .326), (.40, .344), (.48, .358), (.56, .372)]
TRUNK = [(.872, .150, .086, .102, .006), (.92, .152, .086, .104, .006), (.97, .143, .080, .095, .008), (1.02, .132, .076, .084, .010), (1.07, .122, .074, .076, .012),
         (1.12, .119, .074, .073, .014), (1.18, .123, .079, .074, .016), (1.25, .134, .089, .079, .018), (1.32, .148, .098, .086, .022), (1.372, .156, .098, .090, .027),
         (1.432, .156, .086, .087, .036), (1.461, .143, .072, .078, .038), (1.490, .108, .057, .066, .036), (1.512, .068, .048, .053, .028), (1.535, .050, .046, .048, .020)]
LEG = [(.12, .088, .036, .030, .035), (.20, .088, .033, .036, .041), (.25, .088, .031, .040, .046), (.27, .088, .030, .054, .060), (.34, .088, .024, .060, .068), (.42, .088, .014, .058, .066),
       (.53, .088, .002, .055, .059), (.68, .088, .001, .067, .073), (.78, .087, .004, .074, .081), (.84, .086, .006, .079, .088)]
ARM = [(.165, .058, .062), (.26, .046, .049), (.34, .039, .042), (.42, .034, .036), (.466, .033, .034), (.52, .037, .037), (.58, .035, .034), (.66, .028, .026),
       (.715, .024, .020), (.745, .024, .018)]


def extra():
    """Shadows under the eyes, and a thin line of blood from the nose."""
    shapes = [("tired", stroke([(s * x, z) for x, z in ((.085, .350), (.125, .334), (.175, .330), (.225, .342))], lambda t: .013 * (1 - abs(2 * t - 1)) + .001)) for s in (1, -1)]
    return shapes + [("blood", stroke([(.016, .212), (.021, .185), (.019, .160), (.026, .132), (.032, .098)], lambda t: .011 * (1 - .6 * t)))]


def character():
    body, skull = Caster(TRUNK, LEG, ARM), Skull(WIDTH, lambda p: np.array(p, float) * .262 + (0, -.012, 1.562))
    parts = (body.body, body.jacket, body.limbs, body.irons, body.throat)
    return assemble(body, parts, Lifted(body.f, skull, (47, 37)), weightless, extra() + eyes(EYES, eye), lips=mouth(.040, -.002, slant=-.004))


make("psychic_caster", COLOURS, character)
