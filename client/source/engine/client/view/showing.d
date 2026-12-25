module engine.client.view.showing;

import engine.client.predict.jumps : Flight;
import engine.client.view.motions : Motion;
import engine.core.math : Vec3;
import engine.game.helpless : isHelpless;
import engine.game.unit : Medium, Unit;
import engine.game.world : World;

/// What the animation needs to know of a unit. Nothing here is decided by it.
struct Showing
{
    Vec3 velocity;
    float facing = 0;
    Medium medium;
    bool alive = true;
    bool kneels;                        /// beaten in a fight that nobody dies of
    bool stunned;
    bool still;                         /// the picture of it stands still
    Motion atEase = Motion.idle;        /// or a ready stance while it attacks
    bool steered;                       /// the player turns it right now, so its feet wait
    int turning;                        /// by the keys: 1 to the left, -1 to the right
    private bool takeoffShown, landingShown;
    bool takesOff;

    /// Called once per displayed owner frame. Replaying inputs never calls this.
    void follow(Flight current, ref Flight previous) @safe
    {
        if (alive && !stunned)
        {
            if (current)
            {
                takeoffShown = current.takeoffShown;
                takesOff = !takeoffShown && velocity.z > 0;
                landingShown = current.landingShown;
                current.takeoffShown = true;
            }
            else if (previous && medium == Medium.ground)
            {
                landingShown = previous.landingShown;
                previous.landingShown = true;
            }
        }
        previous = current;
    }

    Motion airborne(bool inAir, Motion playing, bool ended) const @safe
    {
        // If a correction extends a flight during its landing, finish that same
        // landing clip and its foot markers. Never restart it on the next contact.
        if (takesOff)
            return Motion.jumpUp;
        if (landingShown && !ended && (playing == Motion.landStanding || playing == Motion.landRunning))
            return playing;
        if (!inAir || landingShown)
            return takeoffShown ? Motion.jumpOn : velocity.z > 0 ? Motion.jumpUp : Motion.fall;
        return playing == Motion.jumpUp && ended ? Motion.jumpOn : playing;
    }

    bool lands(bool inAir, Motion playing) const @safe
    {
        return inAir && !landingShown &&
            (playing == Motion.jumpUp || playing == Motion.jumpOn || playing == Motion.fall);
    }
}

/// What the rules say about a unit, as far as it can be seen.
Showing showingOf(const World world, const ref Unit unit, Motion ready, Motion stance = Motion.idle) @safe
{
    Showing showing = {velocity: unit.body_.velocity, facing: unit.body_.facing, medium: unit.body_.medium, alive: unit.alive};
    showing.kneels = unit.yielded != 0;
    showing.stunned = isHelpless(world, unit);
    showing.atEase = stance != Motion.idle ? stance : unit.attacking ? ready : Motion.idle;
    return showing;
}
