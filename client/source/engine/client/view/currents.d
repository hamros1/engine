/// The aura of whoever has a nature: a few lines of light round the body in the colour of its class. Only how they move says which nature it is. Ours.
module engine.client.view.currents;

import engine.client.view.attachments : Points;
import engine.client.view.drawn : ribbon;
import engine.client.view.kits : KitEffectDef;
import engine.client.view.matter : around, chance;
import engine.core.math : cross, normalized, Vec3;
import engine.scene.effects : EffectVertex;
import engine.scene.frame : Camera;
import std.algorithm : clamp;
import std.math : atan2, floor, PI, sin;

/// Of a row: count lines, speed lives a second, startSize and endSize yards from the middle at birth and at death, clearance the height where the lowest
/// begins and relief how much higher the highest does, travel yards up in one life, spread degrees round the body in one life, trailLength yards behind the
/// back in one life, length the share of a life that a line is long. Ragged ones flicker, each time somewhere else. Whoever goes all the way round never dies.
void current(ref EffectVertex[] to, const ref Camera camera, const ref KitEffectDef row, const ref Points body_, Vec3 colour, float fade, float clock)
{
    enum pieces = 8;
    const ahead = normalized(cross(Vec3(0, 0, 1), body_.shoulder - body_.leftShoulder), Vec3(1, 0, 0));
    const turned = atan2(ahead.y, ahead.x);
    foreach (i; 0 .. row.count)
    {
        const steady = row.spread >= 360;
        const life = clock * row.speed + (steady ? 0 : chance(i, 5)), share = life - floor(life);
        const seed = row.ragged ? i + 97 * cast(uint) floor(life) : i;
        if (row.ragged && sin(clock * 31 + i * 5) < -0.2f)
            continue;
        Vec3[pieces] at;
        float[pieces] wide;
        foreach (j; 0 .. pieces)
        {
            const along = share - row.length * (1 - j / float(pieces - 1)), when = steady ? along : clamp(along, 0f, 1f);
            at[j] = placeOf(row, i, seed, when, turned, ahead) + body_.feet;
            const living = steady ? 1 : sin(float(PI) * when);
            wide[j] = row.width * fade * living * sin(float(PI) * (j + 0.5f) / pieces);
        }
        ribbon(to, camera, at, wide, 1, colour);
    }
}

/// From the feet.
Vec3 placeOf(const ref KitEffectDef row, uint i, uint seed, float share, float turned, Vec3 ahead)
{
    const steady = row.spread >= 360;
    const angle = turned + 2 * float(PI) * (steady ? i / float(row.count) : chance(seed, 1)) + row.spread * float(PI) / 180 * share;
    const height = row.clearance + row.relief * (steady && row.count > 1 ? i / float(row.count - 1) : chance(seed, 2)) + row.travel * share;
    return around(angle) * (row.startSize + (row.endSize - row.startSize) * (steady ? 0 : share)) + Vec3(0, 0, height < 0.05f ? 0.05f : height) - ahead * (row.trailLength * share);
}

unittest // One second of a life of two: half the way down, out and back, and a line that goes all round is where it began
{
    import std.math : isClose;
    const KitEffectDef row = {count: 3, startSize: 1, endSize: 2, clearance: 2, travel: -1, trailLength: 2};
    const at = placeOf(row, 0, 0, 0.5f, 0, Vec3(1, 0, 0));
    const out_ = at + Vec3(1, 0, 0);                    // it streamed back by one yard
    assert(isClose(out_.x * out_.x + out_.y * out_.y, 2.25f, 1e-4) && isClose(at.z, 1.5f));
    const KitEffectDef round = {count: 3, startSize: 1, endSize: 1, clearance: 1, spread: 360};
    const first = placeOf(round, 1, 1, 0, 0, Vec3(1, 0, 0)), last = placeOf(round, 1, 1, 1, 0, Vec3(1, 0, 0));
    assert(isClose(first.x, -0.5f, 1e-4) && isClose(last.x, -0.5f, 1e-4) && isClose(first.z, 1));
}
