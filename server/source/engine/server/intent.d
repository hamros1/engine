/// Puts the inputs of one player in order, and gives the simulation exactly one for each step.
module engine.server.intent;

import engine.core.flags : Flags;
import engine.game.control : Button, MoveInput;
import engine.protocol.messages : JumpResult;
import engine.server.jumps : JumpHistory;
import std.algorithm : max, min;

/// Nothing in here is trusted except the order in which take is called.
struct InputQueue
{
    private enum guessesMax = 6;            /// in a row, then the unit stands still
    private enum judgedEvery = 60;          /// steps
    private enum spareMax = 2;              /// waiting at the worst moment
    private enum lateMax = 15;              /// waiting, then the old ones are dropped: a quarter of a second, ours
    private enum stallMax = 660;            /// a number further ahead is nonsense: the 10 s of silence that are allowed, and one more

    private MoveInput[64] slots;            /// by number; a slot with another number is empty
    private uint next = 1;                  /// the number to use next
    private uint newest;
    private MoveInput last, press;
    private bool running;
    private JumpHistory!(slots.length) jumps;
    private uint guessesInRow;
    private uint steps, guesses;            /// since the store was last judged
    private uint least = uint.max;          /// waiting, at the worst moment since then

@safe pure nothrow:

    /// From one packet, the oldest first. Most are repeated, in case an earlier packet was lost.
    JumpResult[] receive(scope const MoveInput[] inputs, uint tick = 0)
    {
        foreach (input; inputs)
        {
            if (!(input.facing > -100 && input.facing < 100) || input.number == 0)
                continue;
            const before = next;
            if (!running && input.number >= next && input.number > newest)
                next = max(next, input.number < spareMax ? 1 : input.number - spareMax + 1);
            // After a stall of the server everything comes at once. Whoever used it all would walk behind their own keys from then on.
            if (running && input.number >= next + lateMax && input.number - next < stallMax)
                next = input.number - spareMax + 1;
            if (before != next)
                jumps.discard(before, next);
            if (input.number >= next + slots.length || input.number + slots.length < next || has(input.number)
                || !jumps.accept(input, input.buttons.has(Button.jump), next))
                continue;
            if (input.number < next)
                continue; // Receipt and any recovered press count, but its steering is past.
            slots[input.number % $] = input;
            newest = max(newest, input.number);
        }
        running |= newest >= next;
        return jumps.drain(tick);
    }

    JumpResult[] finish(uint tick, bool tookOff, bool remembers = false)
    {
        return jumps.finish(tick, next, tookOff, remembers);
    }

    uint jumpSerial() const { return jumps.serial; }
    uint jumpThrough() const { return jumps.through; }
    /// How far that is behind lastInput. A few more than the 64 slots at most, and beyond only for numbers that no client sends.
    ushort jumpsOpen() const { return cast(ushort) min(lastInput - jumps.through, ushort.max); }

    /// The input whose jump the last one taken makes up for. Its keys and facing give the way, and nothing else of it counts.
    MoveInput late() const { return press; }

    /// Once in every step.
    MoveInput take()
    {
        press = MoveInput.init;
        if (!running)
            return standing();
        const waiting = newest >= next ? newest - next + 1 : 0;
        least = min(least, waiting);
        bool holds;
        if (++steps >= judgedEvery)
        {
            if (guesses >= 2)
                holds = true;               // use nothing new in this step, so that one more is waiting from now on
            else if (least > spareMax)
                skip();
            steps = guesses = 0;
            least = uint.max;
        }
        if (holds)
            return lastAgain();

        MoveInput input;
        if (has(next))
        {
            input = slots[next % $];
            guessesInRow = 0;
        }
        else
        {
            guesses++;
            if (++guessesInRow > guessesMax)
            {
                running = false;
                guessesInRow = steps = guesses = 0;
                least = uint.max;
                return standing();
            }
            input = lastAgain();
            input.number = next;
        }
        if (jumps.attempt(next))
        {
            input.buttons.add(Button.jump);
            press = jumps.madeUp;
        }
        next++;
        last = input;
        return input;
    }

    /// The newest number that was used or guessed.
    uint lastInput() const
    {
        return next - 1;
    }

    /// Only accepted steering, never a guess or a late jump recovered on a different input.
    package MoveInput sample(uint number) const
    {
        return number && has(number) ? slots[number % $] : MoveInput.init;
    }

    private bool has(uint number) const
    {
        return slots[number % $].number == number;
    }

    private void skip()
    {
        if (has(next) && slots[next % $].buttons.has(Button.jump))
            jumps.carry(next);
        next++;
    }

    /// A jump is one press, so it is not repeated.
    private MoveInput lastAgain() const
    {
        MoveInput input = last;
        input.buttons.remove(Button.jump);
        return input;
    }

    private MoveInput standing() const
    {
        return MoveInput(next - 1, Flags!Button.init, last.facing);
    }
}

version (unittest)
{
    private enum ahead = Flags!Button(Button.forward), leap = Flags!Button(Button.forward, Button.jump);

    private MoveInput[] run(uint from, uint to) pure nothrow @safe
    {
        MoveInput[] inputs;
        foreach (number; from .. to + 1)
            inputs ~= MoveInput(number, ahead);
        return inputs;
    }
}

@safe unittest // in order, whatever the order of the packets, and never more than one in a step
{
    InputQueue queue;
    assert(queue.take() == MoveInput(0) && queue.lastInput == 0);
    queue.receive(run(1, 2));
    queue.receive(run(3, 6));
    queue.receive(run(1, 4));
    foreach (number; 1 .. 7)
        assert(queue.take().number == number && queue.lastInput == number);
}

@safe unittest // what is missing is guessed, and counts as used
{
    InputQueue queue;
    queue.receive(run(1, 2));
    queue.take();
    queue.take();
    const guess = queue.take();
    assert(guess.number == 3 && guess.buttons == ahead);
    queue.receive(run(1, 4));
    assert(queue.take().number == 4);
    foreach (number; 5 .. 11)
        assert(queue.take().buttons == ahead && queue.lastInput == number);
    assert(queue.take() == MoveInput(10) && queue.take() == MoveInput(10));     // after six it stands and waits
    queue.receive(run(295, 300));
    assert(queue.take().number == 299 && queue.take().number == 300);
}

@safe unittest // a jump is never lost and never doubled
{
    InputQueue queue;
    queue.receive(run(1, 2));
    queue.take();
    queue.take();
    queue.take();                                       // guesses 3, which was a jump
    foreach (_; 0 .. 2)
        queue.receive([MoveInput(3, leap), MoveInput(4, ahead), MoveInput(5, ahead)]);
    assert(queue.take().buttons == leap && queue.take().buttons == ahead);

    InputQueue held;
    held.receive([MoveInput(1, leap)]);
    assert(held.take().buttons == leap && held.take().buttons == ahead);        // a guess does not jump again
}

@safe unittest // sending faster gains nothing: there is still one step of movement in each step
{
    import engine.core.math : length, Vec3;
    import engine.game.collision : CollisionMap;
    import engine.game.control : OwnState, predict;
    import engine.game.defs : MovementDef;
    import engine.game.unit : Body, Medium;

    const empty = new CollisionMap(null, null);
    const MovementDef rules = {id: 1, swimSpeed: 7, runSpeed: 7, bodyRadius: 1, swimDepth: -1};
    InputQueue queue;
    OwnState state = {body_: Body(Vec3.init, 0, Vec3.init, false, Vec3.init, Medium.water)};
    uint sent;
    foreach (step; 0 .. 600)
    {
        queue.receive(run(sent + 1, sent + 2));
        sent += 2;
        predict(empty, rules, state, queue.take());
    }
    const went = length(state.body_.position);
    assert(went > 60 && went < 70.01);                  // 7 yards a second for ten seconds
}

@safe unittest // what came at once is worked off, and the store returns to its size
{
    InputQueue burst;
    burst.receive(run(1, 2));
    burst.receive(run(3, 10));
    foreach (number; 11 .. 11 + 60 * 12)
    {
        burst.receive(run(number, number));
        burst.take();
    }
    assert(burst.newest - burst.lastInput <= 2);
}

@safe unittest // a stall of five seconds: what is old is dropped, and the player goes on with what they press now
{
    InputQueue queue;
    queue.receive(run(1, 2));
    queue.take();
    foreach (number; 3 .. 303)
        queue.receive(run(number, number));
    const input = queue.take();
    assert(input.number <= 302 && input.number > 302 - InputQueue.lateMax);
    assert(queue.newest == 302 && queue.newest - queue.lastInput < InputQueue.lateMax);
}

@safe unittest // nonsense is ignored
{
    InputQueue queue;
    queue.receive([MoveInput(0, ahead), MoveInput(1, ahead, float.nan), MoveInput(1, ahead, float.infinity)]);
    assert(queue.take() == MoveInput(0));
    queue.receive(run(1, 1));
    queue.receive([MoveInput(uint.max, ahead), MoveInput(5000, ahead)]);
    assert(queue.take().number == 1 && queue.take().number == 2);
}

@safe unittest // Reordered late copies and a live press share one attempt, oldest first.
{
    import engine.protocol.messages : Kind = JumpResultKind;

    InputQueue queue;
    queue.receive([MoveInput(1)]);
    foreach (i; 1 .. 4)
    {
        assert(queue.take().number == i);
        queue.finish(i, false);
    }
    assert(queue.jumpThrough == 1);
    auto packet = [MoveInput(3, leap), MoveInput(2, leap), MoveInput(4, leap)];
    assert(queue.receive(packet, 3) == [JumpResult(3, 1, 3, 0, Kind.coalesced)]);
    assert(!queue.receive(packet, 3).length);
    assert(queue.take() == MoveInput(4, leap));
    assert(queue.finish(4, true) == [JumpResult(4, 2, 4, 0, Kind.coalesced), JumpResult(4, 3, 2, 4, Kind.started)]);
    assert(queue.jumpThrough == 4 && queue.take().buttons == ahead);
    assert(!queue.finish(5, false).length);
}

@safe unittest // Startup and catch-up drop old buffered presses. Unseen 4 remains open for 64 slots.
{
    import engine.protocol.messages : Kind = JumpResultKind;

    InputQueue queue;
    assert(queue.receive([MoveInput(1, leap), MoveInput(2, leap), MoveInput(3)], 1)
        == [JumpResult(1, 1, 1, 0, Kind.expired)]);
    assert(queue.take().number == 2);
    assert(queue.finish(2, false) == [JumpResult(2, 2, 2, 2, Kind.refused)]);
    queue.take();
    queue.finish(3, false);
    queue.take();
    queue.finish(4, false);
    assert(queue.jumpThrough == 3);
    foreach (uint i; 5 .. 69)
    {
        queue.receive([MoveInput(i)]);
        queue.take();
        queue.finish(i, false);
        assert(queue.jumpThrough == (i == 68 ? 68 : 3));
    }
    assert(!queue.receive([MoveInput(4, leap)]).length);
    queue.receive([MoveInput(69, leap)]);
    assert(queue.receive([MoveInput(90)], 70) == [JumpResult(70, 3, 69, 0, Kind.expired)]);
    assert(!queue.take().buttons.has(Button.jump));
}

@safe unittest // Slot reuse while 1 is still in the late window must not execute it again.
{
    InputQueue queue;
    queue.receive([MoveInput(1, leap)]);
    queue.take();
    queue.finish(1, true);
    foreach (uint i; 2 .. 55)
    {
        queue.receive([MoveInput(i)]);
        queue.take();
        queue.finish(i, false);
    }
    queue.receive([MoveInput(65)]);
    queue.receive([MoveInput(1, leap)]);
    assert(!queue.take().buttons.has(Button.jump) && !queue.finish(55, false).length);
}

@safe unittest // Buffer review carries a skipped press, and a hold consumes neither a press nor a number.
{
    import engine.protocol.messages : Kind = JumpResultKind;

    foreach (hold; [false, true])
    {
        InputQueue queue;
        queue.receive(run(1, 2));
        foreach (uint i; 1 .. 60)
        {
            if (!hold || i > 2)
                queue.receive([MoveInput(i + 2, i == 58 ? leap : ahead)]);
            queue.take();
            queue.finish(i, false);
        }
        queue.receive([MoveInput(62, ahead)]);
        auto input = queue.take();
        if (hold)
        {
            assert(input.number == 59 && !input.buttons.has(Button.jump));
            assert(!queue.finish(60, false).length);
            assert(queue.take() == MoveInput(60, leap));
            assert(queue.finish(61, true) == [JumpResult(61, 1, 60, 60, Kind.started)]);
        }
        else
        {
            assert(input == MoveInput(61, leap));
            assert(queue.finish(60, true) == [JumpResult(60, 1, 60, 61, Kind.started)]);
        }
    }
}

@safe unittest // A maximum-length bundle every step. Results cannot outnumber unique accepted presses.
{
    InputQueue queue;
    uint resolved;
    foreach (uint step; 1 .. 61)
    {
        MoveInput[] packet;
        foreach (uint number; 12 * step - 11 .. 12 * step + 1)
            packet ~= MoveInput(number, leap);
        foreach (result; queue.receive(packet, step))
            assert(result.serial == ++resolved);
        const input = queue.take();
        foreach (result; queue.finish(step, input.buttons.has(Button.jump)))
            assert(result.serial == ++resolved);
        assert(resolved <= step * 12);
    }
    foreach (uint step; 61 .. 80)
    {
        queue.take();
        foreach (result; queue.finish(step, false))
            assert(result.serial == ++resolved);
    }
    assert(resolved == 720);
}

@safe unittest // The late window overlaps live steering slots. Only the press can cross the boundary.
{
    import engine.protocol.messages : Kind = JumpResultKind;

    foreach (uint live; 67 .. 70)
    foreach (early; [false, true])
    foreach (lateJump; [false, true])
    foreach (lateFirst; [false, true])
    foreach (repeated; [false, true])
    {
        if (early && live != 68)
            continue;
        InputQueue queue;
        const next = early ? live - 1 : live;
        foreach (uint i; 1 .. next)
        {
            if (i != 4)
                queue.receive([MoveInput(i, ahead, 0.5f)]);
            assert(queue.take().number == i);
            assert(!queue.finish(i, false).length);
        }
        assert(queue.jumpThrough == (next > 68 ? next - 1 : 3));
        if (early)
            queue.receive([MoveInput(67, ahead, 0.25f)]);
        auto old = MoveInput(4, Flags!Button(Button.back), -1);
        if (lateJump)
            old.buttons.add(Button.jump);
        auto current = MoveInput(live, leap, 1);
        foreach (input; lateFirst ? [old, current] : [current, old])
            assert(!queue.receive([input]).length);
        if (repeated)
            assert(!queue.receive([current]).length);

        const recovered = lateJump && next <= 68;
        if (early)
        {
            assert(queue.take() == MoveInput(67, recovered ? leap : ahead, 0.25f));
            auto result = queue.finish(67, recovered);
            if (recovered)
                assert(result == [JumpResult(67, 1, 4, 67, Kind.started)]);
            else
                assert(!result.length);
        }
        assert(queue.take() == current);
        auto results = queue.finish(live, !(early && recovered));
        if (!recovered)
            assert(results == [JumpResult(live, 1, live, live, Kind.started)]);
        else if (early)
            assert(results == [JumpResult(68, 2, 68, 68, Kind.refused)]);
        else
            assert(results == [JumpResult(live, 1, live, 0, Kind.coalesced),
                JumpResult(live, 2, 4, live, Kind.started)]);
        assert(queue.jumpThrough == live);
        assert(!queue.receive([old, current]).length);
        assert(queue.take() == MoveInput(live + 1, ahead, 1));
        assert(!queue.finish(live + 1, false).length);
    }
}
