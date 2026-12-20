/// The player's own unit moves at once, and is put right when the server's answer comes.
module engine.client.predict.moving;

import engine.client.predict.jumps : Flight, JumpPrediction, PendingJump, Report;
import engine.core.time : Tick;
import engine.core.flags : Flags;
import engine.core.math : length, Vec3;
import engine.game.collision : CollisionMap;
import engine.game.control : Button, MoveInput, OwnState, predict;
import engine.game.defs : MovementDef;
import engine.game.movement : MoveLimits;
import engine.game.unit : Medium, Travel;
import engine.protocol.messages : JumpResult;
import std.algorithm : max;

struct Mover
{
    private enum float fading = 0.85f;      /// of a correction, what is left of it after each step
    private enum float jumps = 3;           /// yards: a greater correction is shown at once
    private enum uint historyLimit = 660;   /// ours, the server's maximum input lead

    private struct Sample
    {
        MoveInput input;
        MoveLimits limits;
        bool mayTurn;
        Medium after;
        uint flight;
        Travel start;
    }

    private const CollisionMap map;
    private const MovementDef rules;
    private Sample[] inputs;
    private uint acknowledged, retiredThrough;
    private JumpPrediction evidence;
    private Flight flight;
    private OwnState now;
    private Report anchorReport;
    private Travel pendingStart;
    private uint latestTravel, lastPrediction;
    private Vec3 slip;                      /// from where the unit is to where it is shown

@safe:

    this(const CollisionMap map, const MovementDef rules, OwnState start)
    {
        this.map = map;
        this.rules = rules;
        inputs = new Sample[historyLimit];
        reset(start);
    }

    /// The next fresh input owns this launch. Replays never move its boundary.
    void submit(Travel start)
    {
        if (!pendingStart.remaining)
        {
            pendingStart = start;
            lastPrediction = start.request;
        }
    }

    void refused(uint request)
    {
        if (!request || request > lastPrediction || !now.alive)
            return;
        if (request == pendingStart.request)
            pendingStart = Travel.init;
        foreach (ref sample; inputs)
            if (sample.start.request == request)
            {
                sample.start = Travel.init;
                if (sample.input.number > acknowledged && acknowledged >= retiredThrough)
                {
                    const before = now.body_.position;
                    restore(anchorReport);
                    now.limits = evidence.latestSnapshot.state.limits;
                    now.mayTurn = evidence.latestSnapshot.state.mayTurn;
                    correct(before);
                }
                break;
            }
    }

    void groundedStart(Tick at, uint serial, uint throughInput)
    {
        if (!now.alive || serial <= latestTravel)
            return;
        latestTravel = serial;
        const sample = &inputs[throughInput % $];
        const displaced = sample.input.number == throughInput ? sample.flight :
            (throughInput >= acknowledged && jumpInput <= throughInput ? jumpInput : 0);
        evidence.groundedStart(at, throughInput, displaced);
        reconcile();
    }

    /// One step with these buttons held. Send what recent gives.
    void step(Flags!Button buttons, float facing)
    {
        const input = MoveInput(now.lastInput + 1, buttons, facing);
        retain(input.number);
        auto sample = &inputs[input.number % $];
        *sample = Sample(input, now.limits, now.mayTurn);
        sample.start = pendingStart;
        pendingStart = Travel.init;
        if (now.alive && buttons.has(Button.jump))
        {
            evidence.pending ~= PendingJump(input.number);
            advance(*sample, &evidence.pending[$ - 1]);
        }
        else
            advance(*sample, null);
        slip *= fading;
    }

    private void retain(uint newest)
    {
        if (newest <= historyLimit || newest - historyLimit <= retiredThrough)
            return;
        retiredThrough = newest - historyLimit;
        evidence.retire(retiredThrough);
    }

    /// Only relevant to a grounded launch. A confirmed ordinary jump needs
    /// no conditional submission while waiting for the next snapshot.
    bool provisionalFlight() const
    {
        if (flight)
            foreach (ref jump; evidence.pending)
                if (jump.input == flight.input && !jump.outcome.serial)
                    return true;
        return false;
    }

    /// Explicit disputes only. A matching outcome needs no confirmation delay.
    bool movementUncertain() const
    {
        return now.alive && (acknowledged < retiredThrough || evidence.disputed());
    }

    private void advance(ref Sample sample, PendingJump* jump)
    {
        if (jump)
            jump.before = now;
        if (sample.start.request > anchorReport.handledRequest && now.alive &&
            !now.limits.held && now.body_.medium == Medium.ground && !now.body_.travel.remaining)
            now.body_.travel = sample.start;
        const tookOff = predict(map, rules, now, sample.input);
        if (jump)
            jump.tookOff = tookOff;
        if (tookOff && jump)
            flight = jump.identity();
        if (now.body_.medium != Medium.air)
            flight = null;
        sample.after = now.body_.medium;
        sample.flight = jumpInput;
    }

    private uint jumpInput() const { return flight ? flight.input : 0; }

    Flight currentFlight() { return flight; }

    /// The newest inputs, the oldest of them first. Each packet repeats some, in case the one before was lost.
    MoveInput[] recent(uint count) const
    {
        MoveInput[] result;
        // Only a continuous run of local inputs can be repeated. Guesses have no local entry.
        auto first = now.lastInput + 1;
        while (count && first > 1 && inputs[(first - 1) % $].input.number == first - 1)
        {
            --first;
            --count;
        }
        foreach (number; first .. now.lastInput + 1)
            result ~= inputs[number % $].input;
        return result;
    }

    /// Number the next sample after even a guess whose reliable outcome is still in transit.
    float answer(const OwnState state, uint jumpSerial = 0, uint jumpThrough = 0, uint handledRequest = 0)
    {
        if (state.at <= evidence.latestSnapshot.state.at || !now.alive && state.alive)
            return 0;
        if (!state.alive)
            died();
        now.lastInput = max(now.lastInput, state.lastInput);
        retain(now.lastInput);
        // The report covers N. Its permissions govern N+1, even if its body is still blocked.
        // Ticks arrive here in increasing order, including holds that repeat the same N.
        if (state.limits != now.limits || state.mayTurn != now.mayTurn)
            foreach (number; max(retiredThrough, state.lastInput) + 1 .. now.lastInput + 1)
            {
                auto later = &inputs[number % $];
                if (later.input.number == number)
                {
                    later.limits = state.limits;
                    later.mayTurn = state.mayTurn;
                }
            }
        const sample = &inputs[state.lastInput % $];
        const comparable = state.lastInput != 0 && sample.input.number == state.lastInput;
        evidence.hear(Report(state, jumpSerial, jumpThrough, handledRequest), comparable ? sample.flight : jumpInput,
            comparable ? sample.after : now.body_.medium);
        if (!state.alive)
            evidence.received = jumpSerial;
        return reconcile();
    }

    float result(in JumpResult message)
    {
        if (!now.alive)
            return 0;
        evidence.result(message);
        return reconcile();
    }

    private float reconcile()
    {
        const before = now.body_.position;
        Report report;
        if (evidence.ready(report) && report.state.lastInput >= retiredThrough)
            restore(report);
        // A delayed anchor must not bring old turning or movement permissions back.
        now.limits = evidence.latestSnapshot.state.limits;
        now.mayTurn = evidence.latestSnapshot.state.mayTurn;
        return correct(before);
    }

    private float correct(Vec3 before)
    {
        const off = before - now.body_.position;
        slip += off;
        if (!now.alive || length(slip) > jumps)
            slip = Vec3.init;
        return length(off);
    }

    private uint flightAt(uint number) const
    {
        const sample = &inputs[number % $];
        return sample.input.number == number ? sample.flight : 0;
    }

    private void restore(ref const Report report)
    {
        auto anchor = &inputs[report.state.lastInput % $];
        const sampled = anchor.input.number == report.state.lastInput;
        Flight restored;
        if (!evidence.settle(report, sampled ? anchor.flight : jumpInput, &flightAt, restored))
            return;

        anchorReport = report;
        const newest = now.lastInput;
        now = report.state;
        acknowledged = now.lastInput;
        flight = restored;
        // A hold can report this input again after the result has left the pending list.
        if (sampled)
        {
            anchor.flight = jumpInput;
            anchor.after = now.body_.medium;
        }
        size_t next;
        foreach (number; acknowledged + 1 .. newest + 1)
        {
            auto sample = &inputs[number % $];
            if (sample.input.number != number)
                continue; // Server guesses during a stall have no corresponding local step.
            while (next < evidence.pending.length && evidence.pending[next].input < number)
                ++next;
            auto jump = next < evidence.pending.length && evidence.pending[next].input == number
                ? &evidence.pending[next] : null;
            now.limits = sample.limits;
            now.mayTurn = sample.mayTurn;
            advance(*sample, jump);
        }
        now.lastInput = newest;
    }

    /// Vitals can arrive before the death snapshot. A fall continues without steering.
    void died()
    {
        evidence = JumpPrediction.init;
        flight = null;
        now.alive = now.mayTurn = false;
        pendingStart = Travel.init;
        if (now.body_.travel.remaining)
        {
            import engine.game.travel : endTravel;
            endTravel(now.body_);
        }
        now.body_.direction = Vec3.init;
        now.body_.jump = false;
        slip = Vec3.init;
    }

    /// Stop replaying inputs once the match result rules out any further movement.
    void reset(const OwnState state)
    {
        evidence = JumpPrediction.init;
        evidence.latestSnapshot.state = state;
        anchorReport = evidence.latestSnapshot;
        latestTravel = lastPrediction = 0;
        pendingStart = Travel.init;
        inputs[] = Sample.init;
        retiredThrough = 0;
        flight = null;
        now = state;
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
