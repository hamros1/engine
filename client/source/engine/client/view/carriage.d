/// All that bends the body of one unit: its own efforts, the blows that meet it, and how its class carries its weight.
module engine.client.view.carriage;

import engine.client.view.bearing : Bearing;
import engine.client.view.bentpose : Bend;
import engine.client.view.bodystrain : BodyStrain;
import engine.client.view.reaction : From, fromWhere, Reaction;
import engine.client.view.showing : Showing;
import engine.core.math : Vec3;
import std.math : atan2;

struct Carriage
{
    BodyStrain strain;
    Bearing bearing;
    Reaction reaction;

    /// Strikes: of what the body shows and of what waits. Carried: by something else than its feet. Paused: a blow stops both for a moment, and then they give way.
    void advance(const Showing unit, const uint[2] strikes, bool carried, bool paused, float seconds)
    {
        const step = paused ? 0 : seconds;
        strain.advance(unit, strikes, step);
        reaction.advance(unit, strikes[0], step, carried);
        bearing.advance(unit, carried, step);
    }

    Bend bend(float hips) const
    {
        auto all = strain.bend.plus(reaction.now);
        bearing.add(all, hips);
        return all;
    }

    /// From where a blow came that went this way.
    static From side(Vec3 way, float hips) @safe { return way.x || way.y ? fromWhere(atan2(-way.y, -way.x) - hips) : From.front; }
}
