"""The living weapon who casts, ours: the host of something that breaks out of her as crystal. Modelled wholly by these scripts.

    blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P living_weapon_caster.py -- --skeleton UAL1_Standard.glb --glb living_weapon_caster.glb

To look at it: --pictures DIR [--more UAL2_Standard.glb] [--only NAME,...]"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from head import EYE, Skull, eyes
from living_caster import Caster, tied
from living_parts import Strands, smile, two_eyes
from person import assemble, make

COLOURS = {     # as light falls on them. The shadow is the renderer's
    "skin": "FBE6E0+", "skin shade": "C7A0BE+", "skin line": "6E3450", "line": "0E1420", "white": "FFFFFF+", "white shade": "B4BCDC+", "brow": "33455E",
    "iris dark": "123A66", "iris": "3FA0E0", "iris light": "B4F0FF*", "sclera": "16101E+", "changed dark": "7FB4D0", "changed": "DDF6FF", "changed light": "FFFFFF*",
    "hair": "D6E6F4", "hair dark": "42567C", "hair shade": "A3B8DA", "hair light": "FFFFFF",
    "suit": "22304A", "trousers": "34506A", "strap": "9A1C30", "boot": "17414C", "glove": "17414C", "cloth": "1B5560", "cloth dark": "0F2F3A",
    "flesh": "9A1C30", "flesh light": "E0455F", "flesh dark": "5E162C", "petal": "E0E6C7",
    "crystal": "8FD6F2", "crystal light": "E2FAFF*", "crystal dark": "4A98D0", "outfit": "E0E6C7"}
EYES = {**EYE, "half": .112, "up": .084, "down": .074, "tilt": .026, "iris": .066, "brow_tilt": .22, "brow_z": .134, "changed": -1}

TRUNK = [(.872, .160, .086, .108, .006), (.92, .162, .086, .110, .006), (.97, .150, .080, .098, .008), (1.02, .128, .073, .080, .010), (1.07, .108, .068, .069, .012),
         (1.12, .100, .067, .065, .014), (1.18, .105, .073, .067, .016), (1.25, .120, .089, .074, .018), (1.32, .135, .102, .081, .022), (1.372, .146, .099, .085, .027),
         (1.432, .148, .084, .084, .036), (1.461, .136, .069, .076, .038), (1.490, .102, .054, .064, .036), (1.512, .066, .046, .052, .028), (1.535, .042, .038, .042, .020)]


def character():
    body = Caster(TRUNK)
    parts = (body.trunk, body.arms, body.legs, body.hands, body.boots, body.clothes, body.crest, body.shards, body.temple, body.neck)
    return assemble(body, parts, Strands(body.f, Skull(), (52, 42)), tied, eyes(EYES, two_eyes), **smile(.001, .032))


make("living_weapon_caster", COLOURS, character)
