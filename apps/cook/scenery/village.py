"""The things of Tomoshibi as somebody would have made them by hand: rows for data/look/thing_pieces.txt. Ours.

    python3 -B village.py ../../../data/look/thing_pieces.txt

writes the rows anew after the line that begins with "# By village.py"."""
import sys
from pathlib import Path

from gate import shrine_gate
from hand import write
from street import street
from trees import trees

if __name__ == "__main__":
    shrine_gate()
    trees()
    street()
    write(Path(sys.argv[1]))
