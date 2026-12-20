module engine.client.view.showing;

import engine.client.view.motions : Motion;
import engine.core.math : Vec3;
import engine.game.unit : Medium;

/// What the animation needs to know of a unit. Nothing here is decided by it.
struct Showing
{
    Vec3 velocity;
    float facing = 0;
    Medium medium;
    bool alive = true;
    bool stunned;
    Motion atEase = Motion.idle;        /// or a ready stance while it attacks
    bool steered;                       /// the player turns it right now, so its feet wait
    int turning;                        /// by the keys: 1 to the left, -1 to the right
}
