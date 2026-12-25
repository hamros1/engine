/// The forms of whoever waits at a place, on the sheet at a gate: a row of wax seals under its mark, with one, two or three strokes. One that is shut is only
/// pressed into the paper. One that was won has a tooth in it. All ours.
module engine.client.seals;

import engine.client.ink;
import engine.client.lettering : chance;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.uimodel.views : SealView;
import std.math : cos, sin;

package enum float sealWide = 34, sealLow = 60;         /// units: from one to the next, and how far they lie under the middle of their place

private enum Vec4 wax = Vec4(0.66f, 0.07f, 0.09f, 1), lit = Vec4(0.86f, 0.13f, 0.12f, 1), dent = Vec4(0.72f, 0.65f, 0.55f, 1), worn = Vec4(0.45f, 0.40f, 0.36f, 1),
    gold = Vec4(0.98f, 0.80f, 0.38f, 1);

/// Of so many, the middle of this one, from the middle of the place.
package Vec2 sealAt(size_t i, size_t count) pure nothrow @nogc @safe
{
    return Vec2((i - (count - 1) / 2.0f) * sealWide, sealLow);
}

package void drawSeal(ref FlatVertex[] paint, Vec2 middle, const ref SealView seal, float one, bool under)
{
    const seed = 40 + seal.form * 17;
    void disc(float reach, Vec4 colour, float uneven)
    {
        enum corners = 18;
        Vec2 rim(int i)
        {
            const turn = i % corners * (6.2831853f / corners);
            return middle + Vec2(cos(turn), sin(turn)) * (reach * (1 + uneven * (chance(seed + i % corners) - 0.5f)) * one);
        }
        foreach (i; 0 .. corners)
            triangle(paint, middle, rim(i), rim(i + 1), colour);
    }
    if (seal.open)
    {
        disc(under ? 17.5f : 15.5f, black, 0.12f);
        disc(under ? 15.5f : 13.5f, under ? lit : wax, 0.14f);
        disc(9.5f, seal.won ? Vec4(0.42f, 0.03f, 0.06f, 1) : under ? wax : Vec4(0.54f, 0.05f, 0.07f, 1), 0);
    }
    else
    {
        disc(13.5f, worn, 0.06f);
        disc(12, dent, 0.06f);
    }
    const ink = !seal.open ? worn : seal.won ? gold : paper;
    foreach (i; 0 .. seal.form)
    {
        const x = (i - (seal.form - 1) / 2.0f) * 4.6f;
        if (seal.won)           // teeth and not strokes
            triangle(paint, middle + Vec2(x - 2.1f, -6) * one, middle + Vec2(x + 2.1f, -6) * one, middle + Vec2(x + 0.3f, 7) * one, ink);
        else
            stroke(paint, middle + Vec2(x + 0.5f, -6) * one, middle + Vec2(x - 0.5f, 6) * one, 2.6f * one, ink, 0.7f);
    }
}

unittest // three lie beside each other with the second under the middle, and two on both sides of it
{
    assert(sealAt(0, 3) == Vec2(-34, 60) && sealAt(1, 3) == Vec2(0, 60) && sealAt(2, 3) == Vec2(34, 60));
    assert(sealAt(0, 2) == Vec2(-17, 60) && sealAt(1, 2) == Vec2(17, 60));
}
