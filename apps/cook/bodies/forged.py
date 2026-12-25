"""The pieces that are forged with Tetsu, on the skeleton of every body: three shapes in three materials. --piece says which of them, such as coat_road. Shapes and materials are those of the agreed page. Metres."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.dont_write_bytecode = True

from figure import TRUNK
from forged_coats import Coats
from forged_mantles import Mantles
from forged_masks import Masks
from forged_kit import COLOURS
from person import make, option

shape, material = option("--piece").split("_")


def character():
    maker = {"coat": Coats, "mantle": Mantles, "mask": Masks}[shape](TRUNK)
    getattr(maker, material + "_" + shape)()
    return maker.f


make("forged_" + shape + "_" + material, COLOURS[material], character)
