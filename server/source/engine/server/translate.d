/// From the words of game to those of protocol. Each has its own, so that a change of one is not a change of the other.
module engine.server.translate;

import engine.core.flags : Flags;
import engine.core.time : fromMs, Tick, toMs;
import engine.game.control : Button, GameInput = MoveInput;
import engine.game.defs : Power, SpellEffectDef;
import engine.game.events : AuraEnd, CastFailure, Outcome;
import engine.game.movement : MoveLimits;
import engine.game.rules : isSteered;
import engine.game.unit : Body, Medium, place, UnitId;
import engine.protocol.messages;
import engine.protocol.units : decodeFacing;
import std.algorithm : clamp;
import std.conv : to;

@safe:

ushort idOf(UnitId id) pure nothrow @nogc
{
    return id.place;
}

CastResult resultOf(CastFailure reason) pure
{
    final switch (reason)
    {
    case CastFailure.none: return CastResult.done;
    static foreach (name; __traits(allMembers, CastFailure))
        static if (name != "none")
    case __traits(getMember, CastFailure, name): return __traits(getMember, CastResult, name);
    }
}

HitOutcome outcomeOf(Outcome outcome) pure
{
    final switch (outcome)
    {
    static foreach (name; __traits(allMembers, Outcome))
    case __traits(getMember, Outcome, name): return __traits(getMember, HitOutcome, name);
    }
}

AuraChange changeOf(AuraEnd reason) pure
{
    final switch (reason)
    {
    static foreach (name; __traits(allMembers, AuraEnd))
    case __traits(getMember, AuraEnd, name): return __traits(getMember, AuraChange, name);
    }
}

PowerKind kindOf(Power power) pure
{
    return power.to!string.to!PowerKind;
}

Flags!MoverFlag flagsOf(const ref Body body_, bool alive, bool mayTurn, bool held) pure nothrow @nogc
{
    Flags!MoverFlag flags;
    if (body_.medium == Medium.air)
        flags.add(MoverFlag.inAir);
    if (body_.medium == Medium.water)
        flags.add(MoverFlag.inWater);
    if (alive)
        flags.add(MoverFlag.alive);
    if (mayTurn)
        flags.add(MoverFlag.mayTurn);
    if (held)
        flags.add(MoverFlag.held);
    if (body_.airJumped)
        flags.add(MoverFlag.airJumped);
    if (body_.airTravelled)
        flags.add(MoverFlag.airTravelled);
    return flags;
}

/// Only walking gives an input a number. A cast carries a direction, never a step.
GameInput inputOf(const Input input, uint number = 0) pure
{
    Flags!Button buttons;
    static foreach (name; __traits(allMembers, MoveButton))
        if (input.flags.has(__traits(getMember, MoveButton, name)))
            buttons.add(__traits(getMember, Button, name));
    return GameInput(number, buttons, cast(float) decodeFacing(input.facing));
}

/// Only directional casts carry an input. It cannot change steering or enqueue a jump.
bool travelInputOf(const CastSpell message, const(SpellEffectDef)* effect, bool either, out GameInput intent) pure
{
    if (!either && !isSteered(effect))
        return !message.travelInput.length;
    if (message.travelInput.length != 1 || message.target && !either || message.stopInput)
        return false;
    const input = message.travelInput[0];
    if (input.pitch || input.flags.has(MoveButton.jump) || input.flags.has(MoveButton.rise) || input.flags.has(MoveButton.sink))
        return false;
    intent = inputOf(input);
    return true;
}

/// A packet names only its newest input; the others are the ones just before it.
GameInput[] inputsOf(const MoveInput packet) pure
{
    GameInput[] inputs;
    foreach (i, ref input; packet.inputs)
    {
        const back = packet.inputs.length - 1 - i;
        if (packet.newest <= back)
            continue;                       // numbers begin at 1
        inputs ~= inputOf(input, packet.newest - cast(uint) back);
    }
    return inputs;
}

/// What is left until then.
uint msUntil(Tick end, Tick now) pure nothrow @nogc
{
    return toMs(end - now);
}

/// Cut off, not wrapped around: a number too large for its field is still large.
T fitting(T)(long value) pure nothrow @nogc
{
    return cast(T) clamp(value, 0, T.max);
}

unittest // every word of game has one in protocol, or this does not compile; and the numbers of the inputs
{
    assert(resultOf(CastFailure.none) == CastResult.done && resultOf(CastFailure.needsComboPoints) == CastResult.needsComboPoints);
    assert(outcomeOf(Outcome.immune) == HitOutcome.immune && changeOf(AuraEnd.died) == AuraChange.died);
    foreach (power; __traits(allMembers, Power))
        assert(kindOf(__traits(getMember, Power, power)).to!string == power);

    const jump = Flags!MoveButton(MoveButton.forward, MoveButton.jump);
    const inputs = inputsOf(MoveInput(2, 0, [Input(jump), Input(jump), Input(jump, 0x4000)]));
    assert(inputs.length == 2 && inputs[0].number == 1 && inputs[1].number == 2);       // there is no number 0
    assert(inputs[1].buttons == Flags!Button(Button.forward, Button.jump) && inputs[1].facing > 1.5707 && inputs[1].facing < 1.5709);
    assert(fitting!ushort(70_000) == 65_535 && fitting!ubyte(-1) == 0);
}
