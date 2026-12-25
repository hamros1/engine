/// Identity and finality for one player's sampled presses. The queue alone chooses when to move.
module engine.server.jumps;

import engine.game.control : MoveInput;
import engine.protocol.messages : JumpResult, JumpResultKind;
import std.algorithm : max, min;

/// Both halves of the input acceptance window matter. An older sample may still be recoverable
/// after the slot holding its original direction has been reused by a newer one.
struct JumpHistory(size_t window)
{
    private uint[2 * window] received;
    private uint[window] pending;
    private MoveInput[2 * window] presses;
    private uint carried;
    private MoveInput way;                  /// the newest press of those that wait to be made up for
    private uint jumpInput, usedInput;
    private uint kept;                      /// a press that the body still remembers
    private JumpResult[] results;
    MoveInput madeUp;                       /// whose jump the last attempt was, or 0 for its own
    uint serial, through;

@safe pure nothrow:

    /// Remember even a sample without a press. It closes a gap in finality.
    bool accept(const MoveInput input, bool jump, uint next)
    {
        const number = input.number;
        if (number <= through || received[number % $] == number)
            return false;
        received[number % $] = number;
        if (jump)
        {
            presses[number % $] = input;
            if (number < next)
                carry(number);
            else
                pending[number % $] = number;
        }
        return true;
    }

    /// Startup and large catch-ups discard queued presses. Only an ordinary skip carries one.
    void discard(uint first, uint next)
    {
        foreach (number; first .. min(next, first + cast(uint) window))
            if (pending[number % $] == number)
            {
                pending[number % $] = 0;
                resolve(number, 0, JumpResultKind.expired);
            }
    }

    void carry(uint number)
    {
        if (pending[number % $] == number)
            pending[number % $] = 0;
        if (carried)
            resolve(max(carried, number), 0, JumpResultKind.coalesced);
        carried = carried ? min(carried, number) : number;
        if (number > way.number)
            way = presses[number % $];
    }

    bool attempt(uint number)
    {
        if (pending[number % $] == number)
            carry(number);
        jumpInput = carried;
        usedInput = number;
        madeUp = way.number == number ? MoveInput.init : way;
        way = MoveInput.init;
        carried = 0;
        return jumpInput != 0;
    }

    /// An unseen number remains open while the queue could still accept a late copy.
    /// A press that the body remembers stays open until it runs or is forgotten.
    JumpResult[] finish(uint tick, uint next, bool tookOff, bool remembers = false)
    {
        if (jumpInput && kept)
        {
            resolve(kept, 0, JumpResultKind.coalesced);
            kept = 0;
        }
        if (jumpInput && remembers)
            kept = jumpInput;
        else if (jumpInput || kept && !remembers)
        {
            resolve(jumpInput ? jumpInput : kept, jumpInput ? usedInput : next - 1, tookOff ? JumpResultKind.started : JumpResultKind.refused);
            kept = 0;
        }
        jumpInput = 0;
        const limit = min(carried ? carried : next, kept ? kept : next) - 1;
        if (next > window)
            through = max(through, min(limit, next - cast(uint) window - 1));
        while (through < limit && received[(through + 1) % $] == through + 1)
            through++;
        return drain(tick);
    }

    private void resolve(uint input, uint used, JumpResultKind result)
    {
        results ~= JumpResult(0, ++serial, input, used, result);
    }

    /// Drain after each packet as well as each step, even while the match awaits a player.
    JumpResult[] drain(uint tick)
    {
        foreach (ref result; results)
            result.tick = tick;
        auto batch = results;
        results = null;
        return batch;
    }
}
