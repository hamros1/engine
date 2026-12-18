/// The ground of a map: square tiles of 16 x 16 chunks, each 8 x 8 cells.
module engine.assets.terrain;

import engine.assets.model : Placement;
import engine.core.math : Vec3;

enum float chunkSize = 100.0f / 3;
enum float cellSize = chunkSize / 8;
/// 9 rows of 9 corners, with 8 rows of 8 cell centres between them.
enum pointsPerChunk = 145;
enum alphaSide = 64;

struct GroundLayer
{
    ushort texture;                 /// number in TerrainTile.textures
    const(ubyte)[] alpha;           /// alphaSide x alphaSide, row by row; empty for the lowest layer
}

struct Chunk
{
    Vec3 corner;                    /// highest x and y; rows go towards -x, columns towards -y
    float[pointsPerChunk] heights;  /// above corner.z
    Vec3[pointsPerChunk] normals;
    ushort holes;                   /// 4 x 4 blocks of 2 x 2 cells without ground
    GroundLayer[] layers;

pure nothrow @nogc @safe:

    /// Corner points: row and column 0 to 8.
    static int cornerAt(int row, int column)
    {
        return row * 17 + column;
    }

    /// Centres of cells: row and column 0 to 7.
    static int centreAt(int row, int column)
    {
        return row * 17 + 9 + column;
    }

    Vec3 point(int number) const
    {
        const row = number / 17, rest = number % 17;
        const inner = rest >= 9;
        const r = row + (inner ? 0.5f : 0), c = inner ? rest - 9 + 0.5f : rest;
        return Vec3(corner.x - r * cellSize, corner.y - c * cellSize, corner.z + heights[number]);
    }

    bool isHole(int row, int column) const
    {
        return (holes >> (row / 2 * 4 + column / 2) & 1) != 0;
    }
}

struct TerrainTile
{
    string[] textures;
    Chunk[] chunks;
    Placement[] props;
    Placement[] buildings;
}

/// Point numbers of the four triangles of a cell, counter-clockwise from above.
int[12] cellTriangles(int row, int column) pure nothrow @nogc @safe
{
    const c = Chunk.centreAt(row, column);
    const topLeft = Chunk.cornerAt(row, column), topRight = topLeft + 1;
    const lowLeft = Chunk.cornerAt(row + 1, column), lowRight = lowLeft + 1;
    return [c, topLeft, lowLeft, c, topRight, topLeft, c, lowRight, topRight, c, lowLeft, lowRight];
}

@safe pure unittest // points, holes, and every triangle facing up
{
    import engine.core.math : cross;
    import std.math : isClose;

    Chunk chunk;
    chunk.corner = Vec3(100, 50, 10);
    chunk.heights[] = 0;
    chunk.heights[17] = 2;
    assert(chunk.point(0) == Vec3(100, 50, 10));
    assert(chunk.point(17).z == 12 && isClose(chunk.point(17).x, 100 - 25.0 / 6) && chunk.point(17).y == 50);
    assert(isClose(chunk.point(9).x, 100 - 25.0 / 12) && isClose(chunk.point(9).y, 50 - 25.0 / 12));
    assert(isClose(chunk.point(144).x, 100 - 100.0 / 3) && isClose(chunk.point(144).y, 50 - 100.0 / 3));

    chunk.holes = 1 << 5;       // the second block of the second row
    assert(chunk.isHole(2, 2) && chunk.isHole(3, 3) && !chunk.isHole(1, 2) && !chunk.isHole(2, 4));

    foreach (row; 0 .. 8)
        foreach (column; 0 .. 8)
        {
            const t = cellTriangles(row, column);
            foreach (i; 0 .. 4)
            {
                const a = chunk.point(t[i * 3]), b = chunk.point(t[i * 3 + 1]), c = chunk.point(t[i * 3 + 2]);
                assert(cross(b - a, c - a).z > 0);
            }
        }
}
