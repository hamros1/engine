/// The player's own unit moves at once, and is put right when the server's answer comes.
module engine.client.predict.moving;

import engine.core.flags : Flags;
import engine.core.math : length, Vec3;
import engine.core.time : Tick;
import engine.game.collision : CollisionMap;
import engine.game.control : Button, MoveInput, OwnState, predict;
import engine.game.defs : MovementDef;
import std.algorithm : max, min;

struct Mover
{
    private enum float fading = 0.85f;      /// of a correction, what is left of it after each step
    private enum float jumps = 3;           /// yards: a greater correction is shown at once

    private const CollisionMap map;
    private const MovementDef rules;
    private MoveInput[128] inputs;          /// by number
    private OwnState now;
    private Tick answeredAt;
    private Vec3 slip;                      /// from where the unit is to where it is shown

@safe:

    this(const CollisionMap map, const MovementDef rules, OwnState start)
    {
        this.map = map;
        this.rules = rules;
        now = start;
        answeredAt = start.at;
    }

    /// One step with these buttons held. Send what recent gives.
    void step(Flags!Button buttons, float facing)
    {
        const input = MoveInput(now.lastInput + 1, buttons, facing);
        inputs[input.number % $] = input;
        predict(map, rules, now, input);
        slip *= fading;
    }

    /// The newest inputs, the oldest of them first. Each packet repeats some, in case the one before was lost.
    MoveInput[] recent(uint count) const
    {
        MoveInput[] result;
        // Only a continuous run of local inputs can be repeated. Guesses have no local entry.
        auto first = now.lastInput + 1;
        while (count && first > 1 && inputs[(first - 1) % $].number == first - 1)
        {
            --first;
            --count;
        }
        foreach (number; first .. now.lastInput + 1)
            result ~= inputs[number % $];
        return result;
    }

    /// Goes back to what the server says, and does again what it did not know yet. Returns how far off the guess was.
    float answer(const OwnState state)
    {
        if (state.at <= answeredAt)
            return 0;
        answeredAt = state.at;
        // During a client pause the server may have guessed past the last local input.
        const newest = max(now.lastInput, state.lastInput);
        const before = now.body_.position;
        now = state;
        const oldest = newest >= inputs.length ? newest - cast(uint) inputs.length + 1 : 1;
        foreach (number; max(state.lastInput + 1, oldest) .. newest + 1)
            predict(map, rules, now, inputs[number % $]);
        now.lastInput = newest;

        const off = before - now.body_.position;
        slip += off;
        if (length(slip) > jumps)
            slip = Vec3.init;
        return length(off);
    }

    /// Stop replaying inputs once the match result rules out any further movement.
    void reset(const OwnState state)
    {
        now = state;
        answeredAt = state.at;
        slip = Vec3.init;
    }

    /// Where to draw it.
    Vec3 shown() const
    {
        return now.body_.position + slip;
    }

    ref const(OwnState) state() const return
    {
        return now;
    }
}
