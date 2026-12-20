/// Identity and finality for one player's sampled presses. The queue alone chooses when to move.
module engine.server.jumps;

import engine.protocol.messages : JumpResult, JumpResultKind;
import std.algorithm : max, min;

/// Both halves of the input acceptance window matter. An older sample may still be recoverable
/// after the slot holding its original direction has been reused by a newer one.
struct JumpHistory(size_t window)
{
    private uint[2 * window] received;
    private uint[window] pending;
    private uint carried;
    private uint jumpInput, usedInput;
    private JumpResult[] results;
    uint serial, through;

@safe pure nothrow:

    /// Remember even a sample without a press. It closes a gap in finality.
    bool accept(uint number, bool jump, uint next)
    {
        if (number <= through || received[number % $] == number)
            return false;
        received[number % $] = number;
        // A late sample can displace an as-yet unused slot at the opposite end of the ring.
        if (pending[number % $])
        {
            resolve(pending[number % $], 0, JumpResultKind.expired);
            pending[number % $] = 0;
        }
        if (jump)
        {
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
    }

    bool attempt(uint number)
    {
        if (pending[number % $] == number)
            carry(number);
        jumpInput = carried;
        usedInput = number;
        carried = 0;
        return jumpInput != 0;
    }

    /// An unseen number remains open while the queue could still accept a late copy.
    JumpResult[] finish(uint tick, uint next, bool tookOff)
    {
        if (jumpInput)
        {
            resolve(jumpInput, usedInput, tookOff ? JumpResultKind.started : JumpResultKind.refused);
            jumpInput = 0;
        }
        const limit = carried ? carried - 1 : next - 1;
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
