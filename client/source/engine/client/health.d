/// A bar of health that feels what happens to it. What is struck off falls, heavy blows crack it, and near death it is red and the hand that draws it trembles.
/// Everything here is ours.
module engine.client.health;

import engine.client.ink;
import engine.client.lettering : chance;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import std.algorithm : filter, max, min;
import std.array : array;

package struct Health
{
    private enum float heavy = 0.07f;           /// a blow of this share of all health cracks the bar
    private enum float low = 0.25f;             /// below this it trembles
    private enum float falls = 0.55f, stays = 3;    /// seconds: a piece, and a crack

    private struct Piece
    {
        float from = 0, to = 0, age = 0;
        bool healed;
    }

    private struct Crack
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
        const trembles = share > 0 && share < low && unquiet > 0;
        const moment = drawing(5, clock, jolt > 0 || trembles);
        const shake = Vec2(chance(moment + 1) - 0.5f, chance(moment + 2) - 0.5f) * (10 * unit * jolt * unquiet);
        const lean = (mirrored ? -0.5f : 0.5f) * (box.w - box.y);
        const strip = Strip(Vec4(box.x + shake.x, box.y + shake.y, box.z + shake.x, box.w + shake.y), lean,
            unit * (0.8f + 3 * (1 - share)), trembles ? moment : 5);
        float side(float at) { return mirrored ? at : 1 - at; }
        void part(Vec4 colour, float from, float to, float high = 0, float below = 1)
        {
            strip.draw(paint, colour, min(side(from), side(to)), max(side(from), side(to)), 0, high, below);
        }
        strip.draw(paint, black, 0, 1, 3.5f * unit);
        strip.draw(paint, paper, 0, 1, 1.4f * unit);
        strip.draw(paint, Vec4(0.17f, 0.09f, 0.13f, 1));
        if (share > 0)
        {
            const beats = trembles ? 0.25f + 0.25f * chance(moment + 3) : 0;
            const body_ = mixed(share < low ? Vec4(0.86f, 0.10f, 0.12f, 1) : colour, paper, beats);
            part(mixed(body_, black, 0.35f), 0, share);
            part(body_, 0, share, 0, 0.62f);
            part(mixed(body_, paper, 0.45f), 0, share, 0.1f, 0.24f);
            if (doomed > 0)         // it is still there, and already lost
            {
                const left = max(0, share - doomed);
                part(black, left, share);
                part(mixed(Vec4(0.93f, 0.07f, 0.10f, 1), black, 0.55f + 0.25f * chance(drawing(9, clock, unquiet > 0))), left, share, 0.42f, 0.56f);
                if (left > 0)
                    strip.tear(paint, paper, side(left), (mirrored ? 9 : -9) * unit);
            }
            if (share < 0.995f)
                strip.tear(paint, body_, side(share), (mirrored ? 9 : -9) * unit);
            foreach (ref one; cracks)
                crack(paint, strip, side(one.at * share), 2.6f * unit * min(1, stays - one.age), one.seed);
            if (share < low)
                foreach (i; 0 .. 2)
                    crack(paint, strip, side(share * (0.35f + 0.4f * i)), 2 * unit, 40 + i * 13);
        }
        foreach (ref one; pieces)
        {
            const gone = one.age / falls;
            if (one.healed)
            {
                part(Vec4(paper.x, paper.y, paper.z, 1 - gone), one.from, one.to);
                continue;
            }
            // White for a moment, then it falls out of the bar and shrinks.
            const drop = 70 * unit * gone * gone, thin = (box.w - box.y) * 0.45f * gone;
            const away = (mirrored ? 1 : -1) * 16 * unit * gone;
            const loose = Strip(Vec4(strip.box.x + away, strip.box.y + drop + thin, strip.box.z + away, strip.box.w + drop - thin), lean, unit * 3, 23);
            const from = min(side(one.from), side(one.to)), to = max(side(one.from), side(one.to));
            loose.draw(paint, black, from, to, 2 * unit * (1 - gone));
            loose.draw(paint, one.age < 0.09f ? paper : mixed(Vec4(0.93f, 0.07f, 0.10f, 1), black, gone * 0.5f), from, to);
        }
    }

    /// How many pieces fall and how many cracks there are now.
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
    bar.feel(1, 0.8f, 2.5f);
    assert(bar.marks == [0, 0]);
    bar.feel(1, 0.5f, 0.01f);
    bar.feel(2, 0.1f, 0.01f);
    assert(bar.marks == [0, 0]);
    FlatVertex[] plain, doomed;
    bar.draw(plain, Vec4(0, 0, 300, 30), true, paper, 1, 0);
    bar.draw(doomed, Vec4(0, 0, 300, 30), true, paper, 1, 0, 0.05f);
    assert(doomed.length > plain.length);
}
