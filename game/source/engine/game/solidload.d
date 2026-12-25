/// How much solid there is in a world that players build. Whatever they build, a step may cost only so much: for whoever walks there, that is what is solid round
/// about them, and for whoever builds, all of it. So both have a limit, and a change that would go beyond is refused before it is made.
module engine.game.solidload;

import engine.core.placing : Piece;
import engine.game.blocks : Grid;
import engine.game.worldrows : WorldRulesDef, WorldTables;
import engine.game.worldshapes : WorldShapes;

enum LoadFault { none, tooMuch, tooCrowded }

/// Counted in triangles by cell, as the blocks keep them.
struct SolidLoad
{
    private WorldShapes shapes;
    private Grid grid;
    private uint most, mostInCell;
    private uint[] cells;                   /// triangles in each
    private ulong all;                      /// of them together
    private ulong work_;

@safe:

    this(const WorldTables rows)
    {
        shapes = WorldShapes(rows);
        grid = Grid(rows.rules[0].low, rows.rules[0].high);
        most = rows.rules[0].solid;
        mostInCell = rows.rules[0].solidInCell;
        cells = new uint[grid.blocks * Grid.cellsInBlock];
    }

    /// Instead of those before there are those after. Refused: it is as it was.
    LoadFault change(const Piece[] before, const Piece[] after)
    {
        foreach (ref piece; before)
            add(piece, -1);
        LoadFault fault;
        size_t done;
        foreach (ref piece; after)
        {
            done++;
            if (all + sizeOf(piece) > most)
            {
                done--;                     // not even begun, so that nothing costs more than what fits
                fault = LoadFault.tooMuch;
                break;
            }
            if (!add(piece, 1))
            {
                fault = LoadFault.tooCrowded;
                break;
            }
        }
        if (fault)
        {
            foreach (ref piece; after[0 .. done])
                add(piece, -1);
            foreach (ref piece; before)
                add(piece, 1);
        }
        return fault;
    }

    ulong total() const { return all; }

    /// What the changes since the last taking have cost, in the same measure. Refused ones too.
    ulong work() const { return work_; }

    ulong takeWork()
    {
        const done = work_;
        work_ = 0;
        return done;
    }

    private ulong sizeOf(const Piece piece) const
    {
        ulong size;
        foreach (ref t; shapes.solidOf(piece))
            size += grid.rangeOf(t).cells;
        return size;
    }

    /// Whether no cell has too many then.
    private bool add(const Piece piece, int sign)
    {
        bool fits = true;
        const row = grid.count[0] * Grid.across, slice = grid.count[1] * Grid.across;
        foreach (ref t; shapes.solidOf(piece))
        {
            const range = grid.rangeOf(t), size = range.cells;
            all += sign * long(size);
            work_ += size;
            foreach (z; range.low[2] .. range.high[2] + 1)
                foreach (y; range.low[1] .. range.high[1] + 1)
                {
                    const at = (z * slice + y) * row;
                    foreach (ref cell; cells[at + range.low[0] .. at + range.high[0] + 1])
                    {
                        cell += sign;
                        fits &= cell <= mostInCell;
                    }
                }
        }
        return fits;
    }
}
