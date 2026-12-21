/// What passes between a player's keys and their unit. Client and server turn the same keys into the same motion.
module engine.game.control;

import engine.core.flags : Flags;
import engine.core.math : Vec3;
import engine.core.time : Tick;
import engine.game.collision : CollisionMap;
import engine.game.defs : MovementDef;
import engine.game.movement : Move, MoveLimits, steer, stepBody;
import engine.game.space : limitsOf, mayTurn;
import engine.game.unit : Body, UnitId;
import engine.game.world : World;
import std.math : cos, sin;

/// Rise and sink count only in water.
enum Button : ubyte { forward, back, left, right, rise, sink, jump }

/// What a player held down during one step. The numbers go up by one, from 1.
struct MoveInput
{
    uint number;
    Flags!Button buttons;
    float facing = 0;
}

bool travels(Flags!Button buttons) pure nothrow @nogc @safe
{
    return buttons.has(Button.forward) != buttons.has(Button.back) || buttons.has(Button.left) != buttons.has(Button.right);
}

Move moveOf(const MoveInput input) pure nothrow @nogc @safe
{
    float along(Button plus, Button minus)
    {
        return input.buttons.has(plus) - input.buttons.has(minus);
    }

    const ahead = along(Button.forward, Button.back), aside = along(Button.left, Button.right);
    const x = cos(input.facing), y = sin(input.facing);
    const direction = Vec3(x * ahead - y * aside, y * ahead + x * aside, along(Button.rise, Button.sink));
    return Move(direction, input.facing, input.buttons.has(Button.jump));
}

/// All that the owner of a unit must know to go on moving it without asking.
struct OwnState
{
    Tick at;
    uint lastInput;         /// the newest input that this state contains
    Body body_;
    MoveLimits limits;
    bool mayTurn = true;
    bool alive = true;
}

OwnState ownState(const World world, UnitId id, uint lastInput) @safe
{
    const unit = world.unit(id);
    return OwnState(world.now, lastInput, unit.body_, limitsOf(world, unit), mayTurn(world, unit), unit.alive);
}

/// One step of one's own unit, as the server will do it if nothing else happens to it.
bool predict(const CollisionMap map, const ref MovementDef rules, ref OwnState state, const MoveInput input)
    pure nothrow @nogc @safe
{
    if (state.alive)
        steer(state.body_, moveOf(input), state.mayTurn);
    state.lastInput = input.number;
    return stepBody(map, rules, state.body_, state.limits);
}
