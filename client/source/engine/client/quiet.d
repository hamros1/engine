/// Is this a moment at which nothing moves that anybody watches? Then the program may do what takes longer than a picture.
module engine.client.quiet;

import engine.client.play : Play;
import engine.game.rounds : isBreak, isPause;
import engine.game.unit : Unit;
import engine.game.world : World;

/// Between two rounds everybody stands, once all have been brought back. Elsewhere the player has to stand and do nothing, where nobody fights.
bool isQuiet(const Play play)
{
    const controls = &play.actions.controls;
    return isQuiet(play.world, play.world.unit(play.own), controls.directions.bits || controls.steers || controls.wantsMouse);
}

private bool isQuiet(const World world, const ref Unit own, bool moves)
{
    import engine.core.math : Vec3;

    if (moves)
        return false;
    if (world.mode)
        return isBreak(world) && !isPause(world);
    return !own.inCombat && !own.isCasting && own.body_.velocity == Vec3.init;
}
