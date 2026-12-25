/// What the wind carries through a place: petals, or embers. Only pictures. Where each piece is follows from its number and the time alone.
module engine.client.view.drift;

import engine.core.math : cross, dot, length, normalized, Vec3, Vec4;
import engine.core.table : Key, Numbered, Table;
import engine.scene.effects : EffectVertex;
import engine.scene.frame : Camera;
import std.algorithm : clamp, max, min;
import std.math : cos, floor, sin;

/// Ours. The pieces fill a box around whomever the camera follows, however far away it is, but they move past it: whatever leaves on one side comes in on the other.
@Table("drift") struct DriftDef
{
    @Key @Numbered uint id;
    Vec3 colour, edgeColour;    /// of the two halves of a piece
    uint count;                 /// in the whole box
    float size = 0, width = 0;  /// of a piece, in yards
    Vec3 wind;                  /// yards a second
    float sway = 0;             /// yards to each side
    float spin = 0;             /// how fast it tumbles
}

private enum Vec3 box = Vec3(40, 40, 16);
private enum float nearest = 1.5f;      /// closer to the camera there is none: it would hide the fight

/// Into the same memory for each picture.
void drawDrift(ref EffectVertex[] vertices, const DriftDef[] rows, const ref Camera camera, float follows, double seconds)
{
    const middle = camera.position + camera.forward * follows;
    vertices.length = 0;
    (() @trusted => vertices.assumeSafeAppend)();       // nobody keeps a picture that has been drawn
    foreach (ref row; rows)
        foreach (i; 0 .. row.count)
        {
            const at = pieceAt(row, i, middle, seconds);
            const away = at - camera.position, off = at - middle;
            // It grows and shrinks at the sides of the box, so that nothing pops up.
            const inside = min(1 - abs(off.x) * 2 / box.x, 1 - abs(off.y) * 2 / box.y, 1 - abs(off.z) * 2 / box.z);
            const size = row.size * clamp(inside * 6, 0.0f, 1.0f);
            if (size <= 0.002f || length(away) < nearest || dot(away, camera.forward) < 0)
                continue;
            const turned = cast(float)(seconds * row.spin * (0.7 + 0.6 * chance(i, 3)) + i);
            const along = Vec3(cos(turned), sin(turned) * cos(turned * 0.6f), sin(turned * 0.6f)) * size;
            const side = normalized(cross(along, Vec3(sin(turned * 0.8f), cos(turned), 0.4f)), camera.right) * (row.width / 2);
            const light = Vec4(row.colour.x / 255, row.colour.y / 255, row.colour.z / 255, 1);
            const dark = Vec4(row.edgeColour.x / 255, row.edgeColour.y / 255, row.edgeColour.z / 255, 1);
            // Two halves, folded a little along the middle.
            vertices ~= [EffectVertex(at - along / 2, light), EffectVertex(at + side, light), EffectVertex(at + along / 2, light),
                EffectVertex(at - along / 2, dark), EffectVertex(at - side, dark), EffectVertex(at + along / 2, dark)];
        }
}

private Vec3 pieceAt(const ref DriftDef row, uint i, Vec3 middle, double seconds)
{
    const swing = seconds * 1.3 + i * 1.7;
    const own = 0.7 + 0.6 * chance(i, 4);           // none is as fast as the next
    return Vec3(
        wrapped(chance(i, 0) * box.x + row.wind.x * own * seconds + sin(swing) * row.sway, middle.x, box.x),
        wrapped(chance(i, 1) * box.y + row.wind.y * own * seconds + cos(swing * 0.8) * row.sway, middle.y, box.y),
        wrapped(chance(i, 2) * box.z + row.wind.z * own * seconds, middle.z, box.z));
}

/// The place nearest to the middle that is a whole number of boxes away.
private float wrapped(double place, float middle, float wide)
{
    const off = (place - middle) / wide;
    return cast(float)(middle + (off - floor(off + 0.5)) * wide);
}

/// From 0 to 1, always the same for the same two numbers.
private float chance(uint number, uint which) pure
{
    uint x = (number * 4 + which) * 0x9E3779B1u;
    x = (x ^ x >> 15) * 0x85EBCA77u;
    x ^= x >> 13;
    return (x & 0xFFFF) / 65536.0f;
}

private float abs(float value) pure => value < 0 ? -value : value;

unittest // Pieces stay around the camera, stand still in the world when it walks, and go with the wind.
{
    DriftDef row = {count: 40, size: 0.2f, width: 0.1f, wind: Vec3(1, 0, 0)};
    foreach (i; 0 .. row.count)
    {
        const here = pieceAt(row, i, Vec3(0, 0, 0), 10), there = pieceAt(row, i, Vec3(3, 0, 0), 10), later = pieceAt(row, i, Vec3(0, 0, 0), 10.5);
        assert(abs(here.x) <= 20 && abs(here.y) <= 20 && abs(here.z) <= 8);
        assert(abs(there.x - here.x) < 0.01f || abs(abs(there.x - here.x) - 40) < 0.01f);
        const gone = later.x - here.x;
        assert(gone > 0.34f && gone < 0.66f || gone < -39);
    }
    auto camera = Camera(Vec3(0, 0, 0));
    EffectVertex[] all;
    drawDrift(all, [row], camera, 0, 10);
    assert(all.length % 6 == 0 && all.length > 8 * 6 && all.length <= 40 * 6);
    const first = all.ptr;
    drawDrift(all, [row], camera, 0, 10);
    assert(all.ptr is first);
    foreach (ref vertex; all)
        assert(length(vertex.position) > nearest - 0.2f && vertex.position.x > -0.2f);
    // From 50 yards away they are where the body is, 30 to 70 yards ahead, and none is just before the camera
    drawDrift(all, [row], camera, 50, 10);
    assert(all.length > 20 * 6);
    foreach (ref vertex; all)
        assert(vertex.position.x > 29.8f && vertex.position.x < 70.2f);
}
