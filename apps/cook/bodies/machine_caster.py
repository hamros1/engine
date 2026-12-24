"""The machine (caster), ours: a woman who works through cables.

    blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P machine_caster.py -- --skeleton UAL1_Standard.glb --glb machine_caster.glb

To look at it: --pictures DIR [--more UAL2_Standard.glb] [--only NAME,...]"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from head import Skull
from machine_heads import TwoTone, bob, look
from machine_wear import Hacker
from person import assemble, make

COLOURS = {     # as light falls on them. The shadow is the renderer's
    "skin": "FFE2D0+", "skin shade": "D59DAC+", "skin line": "7A3B4C", "line": "120C1C", "white": "FFFFFF+", "sclera": "FFFFFF+", "sclera shade": "BDB0D6+", "brow": "7A4A40",
    "iris dark": "0E4A5C", "iris": "1FB4C8", "iris light": "9DF4F0*", "hair": "F3EADD", "hair dark": "E4600F", "hair light": "FFFFFF",
    "suit": "23212E", "trousers": "23212E", "frame": "23212E", "steel": "71809C", "steel dark": "465069", "glow": "FF7414*", "core": "FFC45A*", "strip": "52E6F0*",
    "coat": "D9560F", "pale": "EFE6D8", "lining": "3A2A38", "trim": "D9560F", "strap": "71809C"}
# slender, with a narrow waist
TRUNK = [(.872, .160, .086, .106, .006), (.92, .160, .086, .108, .006), (.97, .146, .080, .098, .008), (1.02, .124, .073, .082, .010), (1.07, .106, .068, .070, .012),
         (1.12, .100, .068, .066, .014), (1.18, .105, .075, .068, .016), (1.25, .120, .092, .074, .018), (1.32, .134, .106, .080, .022), (1.372, .144, .100, .084, .027),
         (1.432, .147, .083, .082, .036), (1.461, .135, .068, .074, .038), (1.490, .102, .054, .063, .036), (1.512, .064, .045, .051, .028), (1.535, .040, .037, .041, .020)]
EYES = dict(x=.168, z=.408, half=.112, up=.075, down=.062, tilt=.022, iris=.066, tall=1.28, lash=.034, brow=.0125, brow_z=.138, brow_tilt=.16)


def character():
    body = Hacker(TRUNK)
    seams = [("skin line", [(.262, .315), (.236, .250), (.252, .185), (.205, .120)], .0065), ("glow", [(.240, .262), (.244, .222)], .014)]
    parts = (body.trunk, body.arms, body.legs, body.hands, body.boots, body.clothes, body.growths, body.neck)
    return assemble(body, parts, TwoTone(body.f, Skull(), (47, 37)), bob, look(EYES, seams), (body.visor,), ears=())


make("machine_caster", COLOURS, character)
