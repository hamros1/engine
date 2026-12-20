/// The player's own unit moves at once, and is put right when the server's answer comes.
module engine.client.predict.moving;

import engine.core.flags : Flags;
import engine.core.math : length, Vec3;
import engine.core.time : Tick;
import engine.game.collision : CollisionMap;
import engine.game.control : Button, MoveInput, OwnState, predict;
import engine.game.defs : MovementDef;
import std.algorithm : max;

struct Mover
{
    private enum float fading = 0.85f;      /// of a correction, what is left of it after each step
    private enum float jumps = 3;           /// yards: a greater correction is shown at once

    private const CollisionMap map;
    private const MovementDef rules;
    private MoveInput[] inputs;            /// by number
    private uint acknowledged;
    private OwnState now;
    bool movementUncertain;                /// Explicit dispute only. Ordinary inputs in flight stay responsive.
    private Tick answeredAt;
    private Vec3 slip;                      /// from where the unit is to where it is shown

@safe:

    this(const CollisionMap map, const MovementDef rules, OwnState start)
    {
        this.map = map;
        this.rules = rules;
        inputs = new MoveInput[128];       // our initial capacity
        reset(start);
    }

    /// One step with these buttons held. Send what recent gives.
    void step(Flags!Button buttons, float facing)
    {
        const input = MoveInput(now.lastInput + 1, buttons, facing);
        if (input.number - acknowledged > inputs.length)
        {
            // A backlog of snapshots must not overwrite inputs needed for replay.
            auto larger = new MoveInput[inputs.length * 2];
            foreach (ref saved; inputs)
                larger[saved.number % $] = saved;
            inputs = larger;
        }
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
        acknowledged = state.lastInput;
        // During a client pause the server may have guessed past the last local input.
        const newest = max(now.lastInput, state.lastInput);
        const before = now.body_.position;
        now = state;
        foreach (number; acknowledged + 1 .. newest + 1)
            predict(map, rules, now, inputs[number % $]);

        const off = before - now.body_.position;
        slip += off;
        if (!state.alive || length(slip) > jumps)
            slip = Vec3.init;
        return length(off);
    }

    /// Vitals can arrive before the death snapshot. A fall continues without steering.
    void died()
    {
        movementUncertain = false;
        now.alive = now.mayTurn = false;
        now.body_.direction = Vec3.init;
        now.body_.jump = false;
        slip = Vec3.init;
    }

    /// Stop replaying inputs once the match result rules out any further movement.
    void reset(const OwnState state)
    {
        movementUncertain = false;
        now = state;
        answeredAt = state.at;
        acknowledged = state.lastInput;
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
