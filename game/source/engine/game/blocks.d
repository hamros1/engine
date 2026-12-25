/// Solid things that come and go while people walk about. They are kept in blocks, and a change makes only those anew that it touches.
module engine.game.blocks;

import engine.core.math : Vec3;
import engine.game.collision : highOf, lowOf, Triangle;
import std.algorithm : canFind, clamp, max, min;
import std.math : floor;

/// The cells in which solid things are looked up, and the blocks that are made of them. Whatever is outside belongs to the edge.
package struct Grid
{
    enum float blockSize = 16;                  /// yards, in each direction
    enum float cellSize = 4;                    /// a block has smaller cells to look things up in
    enum across = 4, cellsInBlock = across * across * across;

    static struct Range
    {
        int[3] low, high;

        /// How many cells it has.
        uint cells() const pure nothrow @nogc @safe
        {
            return (high[0] - low[0] + 1) * (high[1] - low[1] + 1) * (high[2] - low[2] + 1);
        }
    }

    int[3] first, count;                        /// the first cell, and how many blocks

@safe:

    /// Covers at least this space.
    this(Vec3 low, Vec3 high)
    in (low.x < high.x && low.y < high.y && low.z < high.z)
    {
        const float[3] from = [low.tupleof], to = [high.tupleof];
        foreach (i; 0 .. 3)
        {
            const block = cast(int) floor(from[i] / blockSize), last = cast(int) floor(to[i] / blockSize);
            first[i] = block * across;
            count[i] = last - block + 1;
        }
    }

    size_t blocks() const pure nothrow @nogc { return count[0] * count[1] * count[2]; }

    /// Cells counted from the first one.
    Range rangeOf(Vec3 low, Vec3 high) const pure nothrow @nogc
    {
        const float[3] from = [low.tupleof], to = [high.tupleof];
        Range range;
        foreach (i; 0 .. 3)
        {
            const last = count[i] * across - 1;
            range.low[i] = clamp(cast(int) floor(clamp(from[i], -1e6f, 1e6f) / cellSize) - first[i], 0, last);
            range.high[i] = clamp(cast(int) floor(clamp(to[i], -1e6f, 1e6f) / cellSize) - first[i], 0, last);
        }
        return range;
    }

    Range rangeOf(const ref Triangle t) const pure nothrow @nogc
    {
        return rangeOf(lowOf(t), highOf(t));
    }
}

/// What stands in a block depends only on what is there now, in the order of the numbers, and not on how it came there. So whoever has the same pieces has the
/// same blocks, to the last bit.
final class Blocks
{
    private enum across = Grid.across, cellsInBlock = Grid.cellsInBlock;
    private alias Range = Grid.Range;

    private static struct Box
    {
        Vec3 low, high;
        short[3] first;                         /// cell of the triangle, counted in the whole
    }

    private static struct Block
    {
        uint[] members;                         /// numbers of the pieces whose box touches it, in order
        Triangle[] triangles;
        Box[] boxes;                            /// round each
        uint[] owners;                          /// the number of each triangle's piece
        uint[] starts;                          /// where each cell's part of items begins, and one more
        uint[] items;                           /// triangles by cell
        bool isTouched;
    }

    /// The corners stand first: dmd 2.114 reads 16 bytes to pass on a Vec3 of 12, and behind the last field there may be no memory.
    private static struct Solid
    {
        Vec3 low, high;
        const(Triangle)[] triangles;
        const(Range)[] ranges;                  /// the cells of each
    }

    private Block[] all;
    private Solid[uint] solids;                 /// by number. Only looked up, never gone through
    private Grid grid;
    private alias grid this;
    private uint[] touched;                     /// indices of blocks
    private size_t made_;

@safe:

    /// Covers at least this space. What reaches beyond it belongs to the blocks at the edge.
    this(Vec3 low, Vec3 high)
    {
        grid = Grid(low, high);
        all = new Block[grid.blocks];
    }

    /// From now on this is what is solid of the piece. Without triangles nothing is. Seen after the next commit.
    void put(uint number, const(Triangle)[] triangles)
    {
        if (const old = number in solids)
        {
            foreachBlock(rangeOf(old.low, old.high), (uint i) { leave(all[i], number); touch(i); });
            solids.remove(number);
        }
        if (!triangles.length)
            return;
        auto ranges = new Range[triangles.length];
        auto solid = Solid(lowOf(triangles[0]), highOf(triangles[0]), triangles);
        foreach (i, ref t; triangles)
        {
            const low = lowOf(t), high = highOf(t);
            ranges[i] = rangeOf(low, high);
            solid.low = least(solid.low, low);
            solid.high = most(solid.high, high);
        }
        solid.ranges = ranges;
        solids[number] = solid;
        foreachBlock(rangeOf(solid.low, solid.high), (uint i) { join(all[i], number); touch(i); });
    }

    /// What the last commit has made: triangles, each counted in every cell where it is.
    size_t made() const { return made_; }

    /// Makes the touched blocks anew. Gives how many they were.
    size_t commit()
    {
        made_ = 0;
        foreach (i; touched)
        {
            fill(i);
            made_ += all[i].items.length;
        }
        const done = touched.length;
        touched.length = 0;
        (() @trusted => touched.assumeSafeAppend)();
        return done;
    }

    /// The pieces whose box holds this point, in order.
    int around(Vec3 point, scope int delegate(uint) @safe visit) const
    {
        const at = rangeOf(point, point).low;
        foreach (number; all[(at[2] / across * count[1] + at[1] / across) * count[0] + at[0] / across].members)
        {
            const solid = &solids[number];
            if (point.x >= solid.low.x && point.x <= solid.high.x && point.y >= solid.low.y && point.y <= solid.high.y && point.z >= solid.low.z && point.z <= solid.high.z)
                if (const stop = visit(number))
                    return stop;
        }
        return 0;
    }

    /// The same blocks with the same contents in the same order.
    bool isSameAs(const Blocks other) const
    {
        if (grid != other.grid)
            return false;
        foreach (i, ref block; all)
            if (block.members != other.all[i].members || block.triangles != other.all[i].triangles || block.owners != other.all[i].owners || block.starts != other.all[i].starts
                || block.items != other.all[i].items)
                return false;
        return true;
    }

    /// Every triangle whose box touches this one, once, with the number of its piece.
    int each(Vec3 low, Vec3 high, scope int delegate(ref const Triangle, uint) pure nothrow @nogc @safe visit) const pure nothrow @nogc @safe
    {
        const near = rangeOf(low, high);
        foreach (z; near.low[2] / across .. near.high[2] / across + 1)
            foreach (y; near.low[1] / across .. near.high[1] / across + 1)
                foreach (x; near.low[0] / across .. near.high[0] / across + 1)
                {
                    const block = &all[(z * count[1] + y) * count[0] + x];
                    if (!block.triangles.length)
                        continue;
                    const int[3] corner = [x * across, y * across, z * across];
                    Range here;                 // the cells of this block that are asked for
                    foreach (i; 0 .. 3)
                    {
                        here.low[i] = max(near.low[i], corner[i]);
                        here.high[i] = min(near.high[i], corner[i] + across - 1);
                    }
                    foreach (cz; here.low[2] .. here.high[2] + 1)
                        foreach (cy; here.low[1] .. here.high[1] + 1)
                            foreach (cx; here.low[0] .. here.high[0] + 1)
                            {
                                const cell = cellIn(cx - corner[0], cy - corner[1], cz - corner[2]);
                                foreach (item; block.items[block.starts[cell] .. block.starts[cell + 1]])
                                {
                                    const box = &block.boxes[item];
                                    if (box.low.x > high.x || box.high.x < low.x || box.low.y > high.y || box.high.y < low.y || box.low.z > high.z || box.high.z < low.z)
                                        continue;
                                    // it is in several cells: take it in the first that is asked for
                                    if (cx != max(box.first[0], near.low[0]) || cy != max(box.first[1], near.low[1]) || cz != max(box.first[2], near.low[2]))
                                        continue;
                                    if (const stop = visit(block.triangles[item], block.owners[item]))
                                        return stop;
                                }
                            }
                }
        return 0;
    }

    private void fill(uint index)
    {
        auto block = &all[index];
        block.isTouched = false;
        const int[3] corner = [index % count[0] * across, index / count[0] % count[1] * across, cast(int)(index / count[0] / count[1]) * across];
        /// The cells of this block among these, counted from its corner, or none.
        bool within(const Range whole, out Range range)
        {
            foreach (i; 0 .. 3)
            {
                range.low[i] = max(whole.low[i] - corner[i], 0);
                range.high[i] = min(whole.high[i] - corner[i], across - 1);
                if (range.low[i] > range.high[i])
                    return false;
            }
            return true;
        }
        uint[cellsInBlock + 1] sums;
        Range[] ranges;                         // of those that are here
        size_t atMost;
        foreach (number; block.members)
            atMost += solids[number].triangles.length;
        ranges = new Range[atMost];
        block.triangles.length = block.boxes.length = block.owners.length = atMost;
        size_t many;
        foreach (number; block.members)
        {
            const solid = &solids[number];
            foreach (i, ref whole; solid.ranges)
                if (within(whole, ranges[many]))
                {
                    block.triangles[many] = solid.triangles[i];
                    block.boxes[many] = Box(lowOf(solid.triangles[i]), highOf(solid.triangles[i]), [cast(short) whole.low[0], cast(short) whole.low[1], cast(short) whole.low[2]]);
                    block.owners[many] = number;
                    foreachCell(ranges[many++], (uint cell) { sums[cell + 1]++; });
                }
        }
        block.triangles.length = block.boxes.length = block.owners.length = many;
        if (!many)
        {
            block.starts = block.items = null;      // as if nothing had ever been there
            return;
        }
        (() @trusted { block.triangles.assumeSafeAppend; block.boxes.assumeSafeAppend; block.owners.assumeSafeAppend; })();
        foreach (cell; 0 .. cellsInBlock)
            sums[cell + 1] += sums[cell];
        block.starts.length = sums.length;
        block.starts[] = sums[];
        block.items.length = sums[$ - 1];
        foreach (i, ref range; ranges[0 .. many])
            foreachCell(range, (uint cell) { block.items[sums[cell]++] = cast(uint) i; });
    }

    private void touch(uint index)
    {
        if (all[index].isTouched)
            return;
        all[index].isTouched = true;
        touched ~= index;
    }

    private static void join(ref Block block, uint number)
    {
        size_t at = block.members.length;
        while (at && block.members[at - 1] > number)
            at--;
        block.members ~= number;
        foreach_reverse (i; at + 1 .. block.members.length)
            block.members[i] = block.members[i - 1];
        block.members[at] = number;
    }

    private static void leave(ref Block block, uint number)
    {
        import std.algorithm : countUntil, remove;

        block.members = block.members.remove(block.members.countUntil(number));
    }

    private void foreachBlock(const Range range, scope void delegate(uint) @safe visit)
    {
        foreach (z; range.low[2] / across .. range.high[2] / across + 1)
            foreach (y; range.low[1] / across .. range.high[1] / across + 1)
                foreach (x; range.low[0] / across .. range.high[0] / across + 1)
                    visit((z * count[1] + y) * count[0] + x);
    }

    private static void foreachCell(const Range range, scope void delegate(uint) @safe visit)
    {
        foreach (z; range.low[2] .. range.high[2] + 1)
            foreach (y; range.low[1] .. range.high[1] + 1)
                foreach (x; range.low[0] .. range.high[0] + 1)
                    visit(cellIn(x, y, z));
    }

pure nothrow @nogc:

    private static uint cellIn(int x, int y, int z)
    {
        return (z * across + y) * across + x;
    }
}

private Vec3 least(Vec3 a, Vec3 b) pure nothrow @nogc @safe
{
    return Vec3(min(a.x, b.x), min(a.y, b.y), min(a.z, b.z));
}

private Vec3 most(Vec3 a, Vec3 b) pure nothrow @nogc @safe
{
    return Vec3(max(a.x, b.x), max(a.y, b.y), max(a.z, b.z));
}

@safe unittest // a triangle over two blocks is met once, is gone after it was taken away, and only its two blocks were made anew
{
    auto blocks = new Blocks(Vec3(-32, -32, -16), Vec3(31, 31, 15));
    const one = Triangle(Vec3(14, 1, 1), Vec3(18, 1, 1), Vec3(14, 3, 1)), far = Triangle(Vec3(-30, -30, 0), Vec3(-29, -30, 0), Vec3(-30, -29, 0));
    uint[] met(float x0, float x1)
    {
        uint[8] found;
        size_t n;
        blocks.each(Vec3(x0, 0, 0), Vec3(x1, 5, 5), (ref const Triangle t, uint number) { found[n++] = number; return 0; });
        return found[0 .. n].dup;
    }
    blocks.put(7, [one]);
    assert(met(0, 31) == []);
    assert(blocks.commit == 2 && met(0, 31) == [7] && met(17, 31) == [7] && met(19, 31) == []);
    blocks.put(3, [far]);
    assert(blocks.commit == 1 && met(0, 31) == [7]);
    blocks.put(7, null);
    assert(blocks.commit == 2 && met(0, 31) == []);
    // beyond the edge it belongs to the last block
    blocks.put(9, [Triangle(Vec3(100, 1, 1), Vec3(101, 1, 1), Vec3(100, 2, 1))]);
    assert(blocks.commit == 1 && met(90, 200) == [9] && met(0, 31) == []);
}
