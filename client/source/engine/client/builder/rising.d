/// Things that come several at once rise out of the ground, one after the other. Only a picture: what is solid is solid at once. All ours.
module engine.client.builder.rising;

import engine.core.math : Mat4, Quat, Vec3;
import std.algorithm : max, min;

struct Rising
{
    float each = 0.4f, all = 0.8f;          /// seconds, as the rows say
    private float[uint] since;              /// by number, below 0 while it waits

    /// In the order in which they stand.
    void begin(const uint[] numbers)
    {
        foreach (i, number; numbers)
            if (number !in since)
                since[number] = numbers.length > 1 ? -(all - each) * i / (numbers.length - 1) : 0;
    }

    void rename(uint old, uint now)
    {
        if (const one = old in since)
        {
            since[now] = *one;
            since.remove(old);
        }
    }

    void advance(float seconds)
    {
        foreach (number; since.keys)
            if ((since[number] += seconds) >= each)
                since.remove(number);
    }

    bool isOver() const { return since.length == 0; }

    bool rises(uint number) const { return (number in since) !is null; }

    /// How it stands now: from nothing, a little higher than it is, and back.
    Mat4 of(uint number, Mat4 place) const
    {
        const one = number in since;
        if (!one)
            return place;
        const share = max(0, min(1, *one / each)), left = share - 1;
        const up = max(0.001f, 1 + 2.7f * left * left * left + 1.7f * left * left), wide = 0.7f + 0.3f * min(1, share * 2);
        return place * Mat4.transform(Vec3(0, 0, 0), Quat.init, Vec3(wide, wide, up));
    }
}

unittest // Three in 0.8 s, 0.4 each: they begin at 0, 0.2 and 0.4. After 0.41 s the first stands, and the third is almost nothing
{
    Rising one;
    one.begin([4, 5, 6]);
    one.advance(0.2f);
    // Half of its time: 1 + 2.7 * -0.125 + 1.7 * 0.25 = 1.0875 as high, and as wide as it is
    const half = one.of(4, Mat4.init).transformPoint(Vec3(1, 1, 1));
    assert(half.z > 1.087f && half.z < 1.088f && half.x > 0.999f && half.x < 1.001f);
    one.rename(6, 9);
    one.advance(0.21f);
    assert(!one.rises(4) && one.rises(5) && !one.rises(6) && one.rises(9));
    assert(one.of(9, Mat4.init).transformPoint(Vec3(0, 0, 1)).z < 0.2f && one.of(4, Mat4.init) == Mat4.init);
    one.advance(0.4f);
    assert(!one.rises(5) && !one.rises(9));
}
