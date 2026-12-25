/// With many on a side somebody casts a great power every few seconds. What fills the whole screen then does so only for whom it concerns: whoever casts
/// it, whoever it hits, and whoever stands in it, and one of them at a time. For everybody else it stays at its place. Only a picture. Between a few
/// nothing changes: how many are a crowd is a row.
module engine.client.view.crowd;

import engine.client.view.realms : Realms;
import engine.core.math : lerp;
import engine.core.table : Key, Table;
import engine.game.world : World;
import engine.scene.frame : ArtStyle, Frame;

/// All ours.
@Table("crowds") struct CrowdDef
{
    @Key uint id;
    uint above;                 /// so many on one side are still no crowd
    float realmYards = 0;       /// so far a realm reaches for whom it does not concern, and whoever is as near stands in it
    float calm = 0;             /// 0 to 1: so much of its own drawing a realm loses, so that opponents stand out from it
}

/// Null when there is no crowd. Whoever only looks on is not counted.
const(CrowdDef)* crowdOf(const CrowdDef[] rows, const World world) pure nothrow @nogc @safe
{
    uint[ubyte.max + 1] sides;
    uint most;
    foreach (ref unit; world.units)
        if (!unit.apart && ++sides[unit.side] > most)
            most = sides[unit.side];
    foreach (i; 0 .. rows.length)
        if (most > rows[i].above)
            return &rows[i];
    return null;
}

/// Lines and light come nearer to the ground on which they lie.
package ArtStyle calmed(ArtStyle style, float calm) pure nothrow @nogc @safe
{
    static foreach (part; ["ground", "line", "glow"])
        mixin("style." ~ part) = lerp(mixin("style." ~ part), style.groundShade, calm);
    style.wall = lerp(style.wall, style.wallShade, calm);
    return style;
}

/// One great effect at a time: no speed lines over a black frame, a cut, a dark sky or a realm, and none for the dead.
package void oneAtATime(ref Frame frame, const ref Realms realms, bool alive) pure nothrow @nogc @safe
{
    if (realms.covers)
        frame.sky.eclipse = 0;
    if (!alive || realms.covers || frame.black || frame.cut.open > 0 || frame.sky.eclipse > 0)
        frame.lines = 0;
}

@safe unittest // Half of the way from a line of 70, 255, 150 to a ground of 0, 6, 4 is 35, 130.5, 77. The shade and the sky stay
{
    import engine.core.math : length, Vec3;

    const ArtStyle style = {groundShade: Vec3(0, 6, 4), line: Vec3(70, 255, 150), wall: Vec3(4, 26, 16), wallShade: Vec3(0, 12, 8), skyLow: Vec3(0, 20, 12)};
    const calm = calmed(style, 0.5f);
    assert(length(calm.line - Vec3(35, 130.5f, 77)) < 1e-3 && length(calm.wall - Vec3(2, 19, 12)) < 1e-3);
    assert(calm.groundShade == style.groundShade && calm.wallShade == style.wallShade && calm.skyLow == style.skyLow && calmed(style, 0) == style);
}
