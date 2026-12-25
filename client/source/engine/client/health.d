/// A bar of health that feels what happens to it. What is struck off flashes white and drains away in red, heavy blows crack it, and near death it is
/// red and beats.
/// Everything here is ours.
module engine.client.health;

import engine.client.ink;
import engine.client.lettering : chance;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import std.algorithm : any, filter, max, min;
import std.array : array;
import std.math : sin;

package struct Health
{
    private enum float heavy = 0.07f;           /// a blow of this share of all health cracks the bar
    private enum float low = 0.25f;             /// below this it is red
    private enum float falls = 0.55f, stays = 1.5f;    /// seconds: a piece that drains, and a crack

    private struct Piece
    {
        float from = 0, to = 0, age = 0;
        bool healed;
    }

    align(8) private struct Crack
    {
        float at = 0, age = 0;                  /// at: of what is left
        uint seed;
    }

    private uint whose, blows;
    private bool known;
    private float share = 1, clock = 0, jolt = 0;
    private Piece[] pieces;
    private Crack[] cracks;

    /// Somebody else, or the first look at them, is no blow.
    void feel(uint unit, float now, float seconds)
    {
        clock += seconds;
        jolt = max(0, jolt - seconds * 4);
        foreach (ref one; pieces)
            one.age += seconds;
        foreach (ref one; cracks)
            one.age += seconds;
        pieces = pieces.filter!(one => one.age < falls).array;
        cracks = cracks.filter!(one => one.age < stays).array;
        if (!known || unit != whose)
        {
            pieces = null;
            cracks = null;
            jolt = 0;
        }
        else if (now != share)
        {
            const lost = share - now;
            if (lost > 0.002f || lost < -0.01f)
                pieces ~= Piece(min(share, now), max(share, now), 0, lost < 0);
            if (lost >= heavy)
            {
                jolt = min(1, lost * 4);
                cracks ~= Crack(0.55f + 0.4f * chance(++blows * 31), 0, blows * 17);
            }
        }
        known = true;
        whose = unit;
        share = now;
    }

    /// Full begins at the middle of the screen, which is on the right for the player and on the left for everybody mirrored.
    void draw(ref FlatVertex[] paint, Vec4 box, bool mirrored, Vec4 colour, float unit, float unquiet, float doomed = 0) const
    {
        const beats = share > 0 && share < low && unquiet > 0 ? 0.15f + 0.15f * sin(clock * 9) : 0;
        const moment = drawing(5, clock, jolt > 0);
        const shake = Vec2(chance(moment + 1) - 0.5f, chance(moment + 2) - 0.5f) * (5 * unit * jolt * unquiet);
        const strip = Strip(Vec4(box.x + shake.x, box.y + shake.y, box.z + shake.x, box.w + shake.y), (mirrored ? -leans : leans) * (box.w - box.y));
        float side(float at) { return mirrored ? at : 1 - at; }
        void part(Vec4 colour, float from, float to, float high = 0, float below = 1)
        {
            strip.shade(paint, mixed(colour, paper, 0.18f), mixed(colour, black, 0.3f), min(side(from), side(to)), max(side(from), side(to)), high, below);
        }
        strip.draw(paint, black, 0, 1, 1.5f * unit);
        strip.draw(paint, Vec4(0.15f, 0.10f, 0.14f, 1));
        const edge = 1.5f * unit / strip.width;
        if (share > 0)
        {
            const body_ = mixed(share < low ? Vec4(0.86f, 0.10f, 0.12f, 1) : colour, paper, beats);
            part(body_, 0, share);
            if (doomed > 0)         // it is still there, and already lost
            {
                const left = max(0, share - doomed);
                part(Vec4(0.10f, 0.02f, 0.04f, 1), left, share);
                part(Vec4(0.93f, 0.07f, 0.10f, 1), left, share, 0.44f, 0.56f);
                part(paper, max(0, left - edge), left);
            }
            else if (share < 0.995f)
                part(mixed(body_, paper, 0.6f), max(0, share - edge), share);
            foreach (ref one; cracks)
                crack(paint, strip, side(one.at * share), 1.6f * unit * min(1, stays - one.age), one.seed);
        }
        foreach (ref one; pieces)
        {
            const gone = one.age / falls;
            if (one.healed)
                part(Vec4(paper.x, paper.y, paper.z, 0.7f * (1 - gone)), one.from, one.to);
            else                    // white for a moment, then it drains towards what is left. What was healed since is there again
            {
                const from = max(one.from, share);
                part(one.age < 0.09f ? paper : Vec4(0.80f, 0.10f, 0.12f, 1), from, max(from, one.to - (one.to - one.from) * gone * gone));
            }
        }
    }

    /// One that does not change with this.
    Health copy() const
    {
        Health other;
        static foreach (part; ["whose", "blows", "known", "share", "clock", "jolt"])
            mixin("other." ~ part ~ " = " ~ part ~ ";");
        other.pieces = pieces.dup;
        other.cracks = cracks.dup;
        return other;
    }

    /// How many pieces drain and how many cracks there are now.
    size_t[2] marks() const
    {
        return [pieces.length, cracks.length];
    }
}

unittest // 6% falls off without a crack and 11% with one. Another unit is no blow, and in the end both are gone
{
    Health bar;
    bar.feel(1, 1, 0);
    assert(bar.marks == [0, 0]);
    bar.feel(1, 0.94f, 0.01f);
    assert(bar.marks == [1, 0]);
    bar.feel(1, 0.8f, 0.01f);
    assert(bar.marks == [2, 1]);
    bar.feel(1, 0.8f, 0.6f);
    assert(bar.marks == [0, 1]);
    bar.feel(1, 0.8f, 1);
    assert(bar.marks == [0, 0]);
    bar.feel(1, 0.5f, 0.01f);
    bar.feel(2, 0.1f, 0.01f);
    assert(bar.marks == [0, 0]);
    FlatVertex[] plain, doomed;
    bar.draw(plain, Vec4(0, 0, 300, 30), true, paper, 1, 0);
    bar.draw(doomed, Vec4(0, 0, 300, 30), true, paper, 1, 0, 0.05f);
    assert(doomed.length > plain.length);
}

unittest // A blow that is healed at once is not drawn as lost
{
    Health struck, healed;
    foreach (bar; [&struck, &healed])
    {
        bar.feel(1, 1, 0);
        bar.feel(1, 0.95f, 0.01f);
    }
    healed.feel(1, 1, 0.01f);
    bool red(const ref Health bar)
    {
        FlatVertex[] paint;
        bar.draw(paint, Vec4(0, 0, 300, 30), true, Vec4(0, 0.6f, 0.4f, 1), 1, 0);
        return paint.any!(corner => corner.colour.x > 0.9f && corner.colour.w == 1);
    }
    assert(red(struck) && !red(healed));
}
