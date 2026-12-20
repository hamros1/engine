/// Evidence for the single input on which a player can have stopped travelling.
module engine.server.stops;

import engine.game.control : Button, MoveInput, moveOf;
import engine.game.step : ResolveStop;
import engine.game.unit : WaitingStop;
import engine.server.intent : InputQueue;

private enum Travel { unknown, moving, stopped }

private Travel travel(const MoveInput input) pure nothrow @safe
{
    if (!input.number || input.buttons.has(Button.jump))
        return Travel.unknown;
    if (!input.buttons.bits)
        return Travel.stopped;
    const d = moveOf(input).direction;
    return d.x || d.y ? Travel.moving : Travel.unknown;
}

package struct StopEvidence
{
    private uint cursor;
    private Travel current;

@safe pure nothrow:

    /// Compare actual takes. Receive can skip ahead before take, and a hold
    /// keeps the previous cursor without consuming a second input.
    void observe(const ref InputQueue queue, const MoveInput step)
    {
        const used = queue.lastInput;
        if (used == cursor && step.number == used && travel(step) == current)
            return;
        current = used == cursor + 1 && step.number == used && queue.sample(used).number
            ? travel(step) : Travel.unknown;
        cursor = used;
    }

    /// The caller has already taken this turn's movement. Only the neutral
    /// successor of a real moving N may still be missing from the buffer.
    uint boundary(const ref InputQueue queue, uint n) const
    {
        if (!n || n < cursor || n == uint.max || current != Travel.moving)
            return 0;
        const named = travel(queue.sample(n));
        if (named == Travel.unknown)
            return 0;
        const stop = named == Travel.moving ? n + 1 : n;
        for (uint i = cursor + 1; i < stop; ++i)
            if (travel(queue.sample(i)) != Travel.moving)
                return 0;
        const last = queue.sample(stop);
        return !last.number || travel(last) == Travel.stopped ? stop : 0;
    }

    ResolveStop decision(const WaitingStop old) const
    {
        if (!old.request || (cursor < old.input && current == Travel.moving))
            return ResolveStop.init;
        return ResolveStop(old.request, cursor == old.input && current == Travel.stopped);
    }
}
