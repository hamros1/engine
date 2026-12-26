/// Terrain and selection geometry for the ground pass.
module engine.render.ground;

import engine.assets.terrain : alphaSide, cellTriangles, Chunk;
import engine.core.math : length, Vec2, Vec3, Vec4;
import engine.gpu.gpu : Texture;
import engine.scene.frame : GroundMark;

package struct GroundVertex
{
    Vec3 position, normal;
    Vec2 cell;
    float chunk;
}

package struct MarkVertex
{
    Vec3 position, where;
    Vec4 colour;
}

package struct GroundPiece
{
    Vec3 centre;
    float radius;
    uint firstIndex, indexCount;
    Texture[5] textures;
}

/// The corners of all marks one after the other, in the memory of the last picture.
package void fill(ref MarkVertex[] to, const GroundMark[] marks, Vec3 eye) pure
{
    to.length = 0;
    to.assumeSafeAppend();
    foreach (ref one; marks)
        addVertices(to, one, eye);
}

/// Where each corner lies in the picture: right and down as the camera sees it, and how high.
private void addVertices(ref MarkVertex[] to, const ref GroundMark mark, Vec3 eye) pure @safe
{
    import engine.core.math : normalized;

    const way = mark.centre - eye;
    const away = way.x == 0 && way.y == 0 ? Vec3(1, 0, 0) : normalized(Vec3(way.x, way.y, 0)), right = Vec3(away.y, -away.x, 0);
    const size = 2 * mark.radius;
    foreach (corner; mark.corners)
    {
        const from = corner - mark.centre;
        to ~= MarkVertex(corner, Vec3(0.5f + (from.x * right.x + from.y * right.y) / size, 0.5f - (from.x * away.x + from.y * away.y) / size,
            0.5f + from.z / size), mark.colour);
    }
}

@safe unittest // seen from the south: east is right in the picture, north is up, and the ground lies at half the height
{
    import std.math : abs;

    const GroundMark mark = {corners: [Vec3(2, 0, 5), Vec3(0, 2, 5), Vec3(0, 0, 6)], centre: Vec3(0, 0, 5), radius: 2};
    MarkVertex[] found;
    addVertices(found, mark, Vec3(0, -10, 8));
    static bool near(Vec3 a, Vec3 b) @safe
    {
        return abs(a.x - b.x) < 1e-6 && abs(a.y - b.y) < 1e-6 && abs(a.z - b.z) < 1e-6;
    }
    assert(near(found[0].where, Vec3(1, 0.5, 0.5)) && near(found[1].where, Vec3(0.5, 0, 0.5)) && near(found[2].where, Vec3(0.5, 0.5, 0.75)));
}

package GroundPiece addChunk(const ref Chunk chunk, uint number, ref GroundVertex[] vertices, ref uint[] indices)
{
    const base = cast(uint) vertices.length;
    GroundPiece piece;
    piece.firstIndex = cast(uint) indices.length;
    Vec3 low = chunk.point(0), high = low;
    foreach (i, normal; chunk.normals)
    {
        const row = i / 17, rest = i % 17, inner = rest >= 9;
        const cell = Vec2(inner ? rest - 9 + 0.5f : rest, row + (inner ? 0.5f : 0));
        const point = chunk.point(cast(int) i);
        low = least(low, point);
        high = most(high, point);
        vertices ~= GroundVertex(point, normal, cell, number);
    }
    foreach (row; 0 .. 8)
        foreach (column; 0 .. 8)
            if (!chunk.isHole(row, column))
                foreach (point; cellTriangles(row, column))
                    indices ~= base + point;
    piece.indexCount = cast(uint) indices.length - piece.firstIndex;
    piece.centre = (low + high) / 2;
    piece.radius = length(high - low) / 2;
    return piece;
}

/// The amounts of the second, third and fourth layer as red, green and blue.
package ubyte[] mixed(const ref Chunk chunk) pure @safe
{
    auto pixels = new ubyte[alphaSide * alphaSide * 4];
    foreach (i, layer; chunk.layers)
        foreach (at, amount; layer.alpha)
            if (i > 0)
                pixels[at * 4 + i - 1] = amount;
    return pixels;
}

package Vec3 least(Vec3 a, Vec3 b) pure nothrow @nogc @safe
{
    import std.algorithm : min;

    return Vec3(min(a.x, b.x), min(a.y, b.y), min(a.z, b.z));
}

package Vec3 most(Vec3 a, Vec3 b) pure nothrow @nogc @safe
{
    import std.algorithm : max;

    return Vec3(max(a.x, b.x), max(a.y, b.y), max(a.z, b.z));
}

unittest // a chunk becomes 256 triangles less its holes, and its box is known
{
    import std.math : isClose;

    Chunk chunk;
    chunk.corner = Vec3(100, 50, 10);
    chunk.heights[] = 0;
    chunk.heights[0] = 4;
    chunk.holes = 1;
    GroundVertex[] vertices;
    uint[] indices;
    const piece = addChunk(chunk, 7, vertices, indices);
    assert(vertices.length == 145 && piece.indexCount == (256 - 16) * 3);
    assert(vertices[144].cell == Vec2(8, 8) && vertices[9].cell == Vec2(0.5, 0.5) && vertices[3].chunk == 7);
    assert(isClose(piece.centre.x, 100 - 50.0 / 3) && piece.centre.z == 12);
}
