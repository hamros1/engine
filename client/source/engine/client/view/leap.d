/// The low leap over a path along the ground. Only a picture: for the rules the body stays below.
module engine.client.view.leap;

import engine.client.view.motions : Motion;
import engine.client.view.showing : Showing;
import engine.client.view.stage : Stage;
import engine.core.math : length, Vec3;
import engine.game.defs : SpellId;
import engine.game.unit : Medium, Unit, UnitId;
import engine.game.world : World;
import std.algorithm : max;

struct Leap
{
    private enum float patience = 1;        /// ours, seconds until a path that never began is forgotten
    private enum float falls = 10;          /// ours, yards a second down when a path ends early

    private enum float runs = 1.5f;         /// ours, yards that somebody shown late may still run before the path

    float height = 0;                       /// at the middle of the way. 0 when nobody leaps
    SpellId spell;
    uint request;                           /// of the player's own prediction
    private Vec3 from;
    private float distance = 0, age = 0;
    private bool gone;
    float lift = 0;                         /// over the ground now
    bool flies;

@safe:

    this(float height, SpellId spell, Vec3 from, float distance, uint request)
    {
        this.height = height;
        this.spell = spell;
        this.from = from;
        this.distance = distance;
        this.request = request;
    }

    /// The owner's path is known exactly. Of others only the places are, so the way that they have come decides.
    void advance(const ref Unit unit, Vec3 at, float seconds)
    {
        if (!height)
            return;
        age += seconds;
        const path = unit.body_.travel;
        float share = 0;
        if (path.remaining && path.length)
        {
            share = path.wait ? 0 : 1 - path.remaining / path.length;
            gone |= share > 0;
        }
        else if (path.serial)
            share = gone;                   // not begun, or over
        else
        {
            const way = Vec3(at.x - from.x, at.y - from.y, 0), speed = Vec3(unit.body_.velocity.x, unit.body_.velocity.y, 0);
            gone |= length(way) > runs;
            if (gone)
                share = length(speed) < 1 ? 1 : length(way) / distance;
        }
        flies = unit.alive && gone && share < 1;
        if (flies)
            lift = height * 4 * share * (1 - share);
        else
        {
            lift = max(0, lift - falls * seconds);
            if (gone && !lift || age > patience)
                this = Leap.init;
        }
    }
}

/// With the places of this picture. Before the bodies move.
package void carry(Leap[] leaps, Stage stage, const World world, const Vec3[] feet, ref Showing[] units, float seconds)
{
    foreach (i, ref one; leaps)
    {
        const flew = one.flies, spell = one.spell;
        one.advance(world.units[i], feet[i], seconds);
        if (one.flies != flew)
            pose(stage, UnitId(cast(uint) i + 1), spell, one.flies);
        if (one.flies && !units[i].stunned)
        {
            units[i].medium = Medium.air;
            units[i].velocity.z = 1;    // up into the jump
        }
    }
}

package void refuse(ref Leap one, Stage stage, UnitId id, uint request)
{
    if (!request || one.request != request)
        return;
    pose(stage, id, one.spell, false);
    one = Leap.init;
}

/// Drawn back for the strike on the way, and let go at the landing.
private void pose(Stage stage, UnitId id, SpellId spell, bool flies)
{
    const motion = stage.motionsOf(spell).flight;
    if (motion == Motion.idle)
        return;
    if (flies)
        stage.animation(id).poise(motion);
    else
        stage.animation(id).unpoise();
}

@safe unittest // The owner's path in ticks. It waits on the ground, is highest in the middle and lands.
{
    import std.math : abs;

    Unit unit;
    auto leap = Leap(1.2f, SpellId(1), Vec3.init, 7, 0);
    unit.body_.travel.serial = 1;
    unit.body_.travel.length = unit.body_.travel.remaining = 10;
    unit.body_.travel.wait = 9;
    leap.advance(unit, Vec3.init, 1 / 60f);
    assert(!leap.flies && !leap.lift);
    unit.body_.travel.wait = 0;
    unit.body_.travel.remaining = 5;
    leap.advance(unit, Vec3(3, 0, 0), 1 / 60f);
    assert(leap.flies && abs(leap.lift - 1.2f) < 0.0001f);
    unit.body_.travel.remaining = 0;
    leap.advance(unit, Vec3(7, 0, 0), 1);
    assert(!leap.flies && !leap.lift && !leap.height);
}

@safe unittest // Of others only the places are known. Stopped early, it comes down at once.
{
    Unit unit;
    auto leap = Leap(1.2f, SpellId(1), Vec3.init, 8, 0);
    unit.body_.velocity = Vec3(42, 0, 0);
    leap.advance(unit, Vec3(1, 0, 0), 0.1f);
    assert(!leap.flies);                // may still be a step of its run
    leap.advance(unit, Vec3(4, 0, 0), 0.1f);
    assert(leap.flies && leap.lift == 1.2f);
    unit.body_.velocity = Vec3.init;
    leap.advance(unit, Vec3(4, 0, 0), 0.05f);
    assert(!leap.flies && leap.lift < 0.71f && leap.lift > 0.69f);
}
