"""The things of Tomoshibi as somebody would have made them by hand: rows for data/look/thing_pieces.txt. Ours.

    python3 -B village.py ../../../data/look/thing_pieces.txt

writes the rows anew after the line that begins with "# By village.py"."""
import sys
from pathlib import Path

from gate import shrine_gate
from hand import write
from shrine import upper_terrace
from square import square
from street import street
from stream import stream, way_up
from training import training
from trees import trees

if __name__ == "__main__":
    shrine_gate()
    trees()
    street(way_up)
    stream()
    square(way_up)
    training()
    upper_terrace()
    write(Path(sys.argv[1]))
