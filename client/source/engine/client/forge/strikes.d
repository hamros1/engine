/// The three strikes: the smith holds the piece and one hits it with the mouse. It cannot fail, and whoever does nothing sees them fall by themselves.
/// Only a picture: the server has made the piece already. Drawn with ink, and every number is ours.
module engine.client.forge.strikes;

import engine.client.ink;
import engine.client.lettering : chance;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import std.algorithm : clamp, max, min;

package struct Strikes
{
    enum ubyte most = 3;
    enum float patience = 3.2f, falls = 0.3f, rests = 1.5f;     /// seconds: until a strike falls by itself, how long it takes, and how long the finished piece is seen

    ubyte landed;
    private bool on, down;                  /// it goes on, and the hammer is on its way down
    private float since = 0;                /// that this began

    bool isOn() const { return on; }

    /// Nothing more is to be hit.
    bool isDone() const { return on && landed == most; }

    void begin()
    {
        this = Strikes.init;
        on = true;
    }

    void skip()
    {
        on = false;
    }

    /// The mouse. While the hammer falls it does nothing.
    void hit()
    {
        if (on && !down && landed < most)
        {
            down = true;
            since = 0;
        }
    }

    void step(float seconds)
    {
        if (!on)
            return;
        since += seconds;
        if (down && since >= falls)
        {
            down = false;
            landed++;
            since = 0;
        }
        else if (landed == most && since >= rests)
            on = false;
        else if (!down && landed < most && since >= patience)
            hit();
    }

    /// In this part of the window, in pixels.
    void draw(ref FlatVertex[] paint, Vec4 place, float one, const(char)[] says) const
    {
        const wide = place.z - place.x, tall = place.w - place.y, middle = Vec2((place.x + place.z) / 2, place.y + tall * 0.62f);
        Strip(place, 0, 0, 1).draw(paint, mixed(black, Vec4(0.45f, 0.10f, 0.06f, 1), 0.35f * (1 - landed / (most + 1.0f))));
        const unit = wide / 300;            // what follows is measured for a picture of this width
        Vec2 at(float x, float y) { return middle + Vec2(x, y) * unit; }
        void block(float left, float top, float right, float foot, float slant, Vec4 colour)
        {
            const a = at(left, top), b = at(right, foot);
            Strip(Vec4(a.x, a.y, b.x, b.y), slant * unit, 1.5f * unit, 77).draw(paint, colour);
        }
        enum iron = Vec4(0.30f, 0.29f, 0.36f, 1), wood = Vec4(0.29f, 0.17f, 0.11f, 1), light = Vec4(0.52f, 0.51f, 0.60f, 1);
        // the block of wood, and the anvil with its horn
        block(-52, 84, 52, 190, -4, black);
        block(-46, 90, 46, 186, -4, wood);
        block(-40, 40, 40, 92, 0, black);
        block(-34, 44, 34, 88, 0, iron);
        triangle(paint, at(60, 2), at(60, 42), at(138, 8), black);
        triangle(paint, at(60, 8), at(60, 34), at(124, 11), iron);
        block(-90, 2, 72, 46, 6, black);
        block(-84, 8, 68, 40, 6, iron);
        block(-84, 8, 68, 15, 6, light);
        // the piece grows flatter and darker with each strike, and lies there black at the end
        const heat = 1 - landed / float(most), flash = landed && !down ? max(0.0f, 1 - since / 0.35f) : 0.0f;
        const high = 22 - 5.0f * landed, long_ = 38 + 9.0f * landed;
        const hot = mixed(mixed(black, Vec4(0.75f, 0.12f, 0.05f, 1), min(1.0f, heat * 2)), Vec4(1, 0.72f, 0.22f, 1), clamp(heat * 1.4f - 0.5f + flash * 0.6f, 0, 1));
        block(-long_ - 4, 4 - high - 4, long_ + 4, 8, 5, isDone ? paper : black);
        block(-long_, 4 - high, long_, 5, 5, hot);
        // sparks from where it was hit
        if (flash > 0)
        {
            foreach (i; 0 .. 11)
            {
                const x = (chance(landed * 97 + i) - 0.5f) * 2, out_ = 1 - flash;
                const from = at(x * (40 + 110 * out_), -high - (30 + 90 * chance(landed * 53 + i)) * out_ * (1 - 0.5f * out_));
                stroke(paint, from, from + Vec2(x * 16, -9) * (unit * flash), 4 * unit * flash, Vec4(1, 0.80f, 0.30f, 1));
            }
            star(paint, at(0, -high), Vec2(70, 46) * (unit * flash), 9, 11 + landed, paper);
        }
        // the hammer waits above and swings a little, so that one sees that it waits
        if (!isDone)
        {
            const gone = down ? min(1.0f, since / falls) : 0.0f, back = flash;
            const lift = down ? 118 * (1 - gone * gone) : 118 * (1 - back);
            const y = -high - lift;
            stroke(paint, at(8, y - 20), at(118, y - 74), 17 * unit, black, 0.9f);
            stroke(paint, at(8, y - 20), at(114, y - 72), 10 * unit, wood, 0.9f);
            block(-26, y - 46, 26, y + 1, 0, black);
            block(-21, y - 41, 21, y - 3, 0, iron);
            block(-21, y - 41, 21, y - 35, 0, light);
        }
        if (isDone || !down)
            write(paint, says, Vec2(middle.x, place.y + 44 * one), 26 * one, 0, paper, 41 + landed);
        foreach (i; 0 .. most)
            star(paint, at((i - 1) * 34, -tall / unit * 0.62f + 88), Vec2(13, 13) * unit, 7, 5 + i, i < landed ? Vec4(1, 0.72f, 0.22f, 1) : mixed(black, paper, 0.25f));
    }
}

unittest // Nobody does anything: three times 3.2 and 0.3 seconds, and 1.5 at the end, are the 12 that the page allows. Whoever hits at once needs 3 * 0.3 + 1.5
{
    import std.math : isClose;

    static float lasts(bool hits)
    {
        Strikes one;
        assert(!one.isOn);
        one.begin();
        uint steps;
        for (; one.isOn; steps++)
        {
            if (hits)
                one.hit();
            one.step(1 / 64f);
        }
        assert(one.landed == 3);
        return steps / 64f;
    }
    assert(isClose(lasts(false), 12, 0.02) && isClose(lasts(true), 2.4, 0.05), "the pace");
    Strikes one;
    one.begin();
    one.hit();
    one.step(0.1f);
    one.hit();                              // the hammer is still falling
    one.step(0.21f);
    assert(one.landed == 1 && one.isOn);
    one.skip();
    assert(!one.isOn);
}
