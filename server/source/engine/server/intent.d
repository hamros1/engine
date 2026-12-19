/// Puts the inputs of one player in order, and gives the simulation exactly one for each step.
module engine.server.intent;

import engine.core.flags : Flags;
import engine.game.control : Button, MoveInput;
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
    private MoveInput last;
    private bool running;
    private bool lateJump;
    private uint guessesInRow;
    private uint steps, guesses;            /// since the store was last judged
    private uint least = uint.max;          /// waiting, at the worst moment since then

@safe pure nothrow @nogc:

    /// From one packet, the oldest first. Most are repeated, in case an earlier packet was lost.
    void receive(scope const MoveInput[] inputs)
    {
        foreach (input; inputs)
        {
            if (!(input.facing > -100 && input.facing < 100) || input.number == 0)
                continue;
            if (!running && input.number >= next && input.number > newest)
                next = max(next, input.number < spareMax ? 1 : input.number - spareMax + 1);
            // After a stall of the server everything comes at once. Whoever used it all would walk behind their own keys from then on.
            if (running && input.number >= next + lateMax && input.number - next < stallMax)
                next = input.number - spareMax + 1;
            if (input.number >= next + slots.length || input.number + slots.length < next || has(input.number))
                continue;
            slots[input.number % $] = input;
            newest = max(newest, input.number);
            if (input.number < next)
                lateJump |= input.buttons.has(Button.jump);
        }
        running |= newest >= next;
    }

    /// Once in every step.
    MoveInput take()
    {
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
        if (lateJump)
            input.buttons.add(Button.jump);
        lateJump = false;
        next++;
        last = input;
        return input;
    }

    /// The newest number that was used or guessed.
    uint lastInput() const
    {
        return next - 1;
    }

    private bool has(uint number) const
    {
        return slots[number % $].number == number;
    }

    private void skip()
    {
        lateJump |= has(next) && slots[next % $].buttons.has(Button.jump);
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
