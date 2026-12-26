/// The player's own unit moves at once, and is put right when the server's answer comes.
module engine.client.predict.moving;

import engine.client.predict.gliding : Climbing, Gliding;
import engine.client.predict.jumps : Flight, JumpPrediction, PendingJump, Report, TravelEnd;
import engine.core.time : Tick, ticksPerSecond;
import engine.core.flags : Flags;
import engine.core.math : length, Vec3;
import engine.game.collision : CollisionMap;
import engine.game.control : Button, MoveInput, OwnState, predict;
import engine.game.defs : MovementDef;
import engine.game.movement : MoveLimits;
import engine.game.travel : begin, endTravel, mayBegin;
import engine.game.unit : Airborne, Body, Medium, Travel;
import engine.protocol.messages : JumpResult;
import std.algorithm : max;
import std.math : isNaN;

struct Mover
{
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
        Airborne airborne;                  /// that start
        float carried = 0;                  /// yards along a path of our own in this step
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
    private Airborne pendingAirborne;
    private uint latestTravel, travelRequest, lastPrediction;
    private Tick startedAt, interruptedAt;
    private TravelEnd ended;
    private Vec3 slip;                      /// from where the unit is to where it is shown
    private Gliding gliding;                /// on through the step that has begun
    private Climbing climbing;              /// up a rim, which the unit itself takes in one step
    private float turned;                   /// as drawn during that step, or no number
    private float leeway = 0;               /// more slip than usual, for a path that the server began or ended
    private uint shownTravel;               /// the last such path, by its serial

@safe:

    this(const CollisionMap map, const MovementDef rules, OwnState start)
    {
        this.map = map;
        this.rules = rules;
        inputs = new Sample[historyLimit];
        reset(start);
    }

    /// The next fresh input owns this launch. Replays never move its boundary.
    void submit(Travel start, Airborne airborne = Airborne.never)
    {
        if (!pendingStart.remaining)
        {
            pendingStart = start;
            pendingAirborne = airborne;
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
                    const carried = carriedAhead();
                    restore(anchorReport);
                    permissions();
                    correct(before, carried);
                }
                break;
            }
    }

    /// Only a start on the ground says that a flight before it is over.
    void groundedStart(Tick at, uint serial, uint throughInput, uint request, bool grounded = true)
    {
        if (!now.alive || serial <= latestTravel)
            return;
        latestTravel = serial;
        startedAt = at;
        travelRequest = request;
        const sample = &inputs[throughInput % $];
        const displaced = sample.input.number == throughInput ? sample.flight :
            (throughInput >= acknowledged && jumpInput <= throughInput ? jumpInput : 0);
        if (grounded)
            evidence.groundedStart(at, throughInput, displaced);
        reconcile();
    }

    /// Both boundaries are on the same ordered stream. A reconnect
    /// learns the inherited serial from its first full snapshot instead.
    void travelEnded(Tick at, uint serial, bool held, bool mayTurn)
    {
        if (!now.alive || !serial || serial != latestTravel || serial == ended.serial ||
            at < startedAt || at <= anchorReport.state.at)
            return;
        ended = TravelEnd(at, serial, travelRequest, now.lastInput, held, mayTurn);
        if (ended.matches(pendingStart))
        {
            pendingStart = Travel.init;
            interruptedAt = at;
        }
        stopEnded();
        permissions();
    }

    /// The end has no acknowledged input. Reapply it at receipt, between
    /// the last sampled input and the first one still to be taken.
    private void stopEnded()
    {
        if (now.lastInput >= ended.afterInput && ended.matches(now.body_.travel))
        {
            endTravel(now.body_);
            interruptedAt = ended.at;
        }
    }

    private void permissions()
    {
        const latest = &evidence.latestSnapshot.state;
        now.limits = latest.limits;
        now.mayTurn = latest.mayTurn;
        if (ended.at > latest.at)
        {
            now.limits.held = ended.held;
            now.mayTurn = ended.mayTurn;
        }
    }

    /// One step with these buttons held. Send what recent gives.
    void step(Flags!Button buttons, float facing)
    {
        const input = MoveInput(now.lastInput + 1, buttons, facing);
        retain(input.number);
        auto sample = &inputs[input.number % $];
        *sample = Sample(input, now.limits, now.mayTurn);
        sample.start = pendingStart;
        sample.airborne = pendingAirborne;
        pendingStart = Travel.init;
        const from = now.body_;
        if (now.alive && buttons.has(Button.jump))
        {
            evidence.pending ~= PendingJump(input.number);
            advance(*sample, &evidence.pending[$ - 1]);
        }
        else
            advance(*sample, null);
        gliding.aim(climbing.step(from, now.body_, stride, rules.bodyRadius));
        end();
    }

    /// A step in which nobody may move, between two rounds. What was shown wrong still fades.
    void rest()
    {
        gliding.aim(climbing.step(now.body_, now.body_, stride, rules.bodyRadius));
        end();
    }

    private float stride() const { return rules.runSpeed * now.limits.forward / ticksPerSecond; }

    private void end()
    {
        slip *= gliding.over();
        leeway *= Gliding.fading;
        turned = float.nan;
    }

    /// For a picture between two steps: where these buttons will have brought it at the end of the step, shown so far as time has gone.
    /// Nothing here is kept or sent. Gives the body at that end.
    Body glide(float part, Flags!Button buttons, bool jumps, float facing)
    {
        if (jumps)
            buttons.add(Button.jump);
        OwnState next = now;
        if (pendingStart.request > anchorReport.handledRequest && mayStart(next, pendingAirborne))
            begin(next.body_, pendingStart, pendingAirborne);
        predict(map, rules, next, MoveInput(now.lastInput + 1, buttons, facing));
        gliding.stride = stride;
        Climbing one = climbing;            // a copy: nothing of it is kept
        gliding.aim(one.step(now.body_, next.body_, stride, rules.bodyRadius));
        slip *= gliding.to(part);
        turned = next.body_.facing;
        return next.body_;
    }

    private static bool mayStart(const ref OwnState state, Airborne airborne)
    {
        return state.alive && !state.limits.held && mayBegin(state.body_, airborne);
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

    /// A real launch ahead of the restored owner position. A reservation
    /// alone, an inherited path and a move predicted at press do not qualify.
    bool awaitingTravel() const
    {
        return now.alive && travelRequest > lastPrediction && latestTravel != ended.serial &&
            startedAt > anchorReport.state.at;
    }

    /// Explicit disputes only. A matching outcome needs no confirmation delay.
    bool movementUncertain() const
    {
        return now.alive && (acknowledged < retiredThrough || evidence.disputed() || interruptedAt > anchorReport.state.at);
    }

    private void advance(ref Sample sample, PendingJump* jump)
    {
        if (jump)
            jump.before = now;
        if (sample.start.request > anchorReport.handledRequest && mayStart(now, sample.airborne))
            begin(now.body_, sample.start, sample.airborne);
        const carried = now.body_.travel.remaining > 0 && !now.body_.travel.forced, from = now.body_.position;
        const tookOff = predict(map, rules, now, sample.input);
        sample.carried = carried ? length(now.body_.position - from) : 0;
        if (tookOff && !jump)
            jump = evidence.remembered(sample.input.number);
        if (tookOff && jump)
        {
            jump.used = sample.input.number;
            flight = jump.identity();
        }
        if (now.body_.medium != Medium.air)
            flight = null;
        sample.after = now.body_.medium;
        sample.flight = jumpInput;
    }

    private uint jumpInput() const { return flight ? flight.input : 0; }

    Flight currentFlight() { return flight; }

    /// The newest inputs, the oldest of them first. Each packet repeats some, in case the one before was lost.
    /// Before them go up to so many older jump presses that have no answer yet: a press that is lost for good would leave both ends apart.
    MoveInput[] recent(uint count, uint presses = 0) const
    {
        // Only a continuous run of local inputs can be repeated. Guesses have no local entry.
        auto first = now.lastInput + 1;
        while (count && first > 1 && inputs[(first - 1) % $].input.number == first - 1)
        {
            --first;
            --count;
        }
        MoveInput[] result;
        foreach (number; evidence.unanswered(first, presses))
            if (inputs[number % $].input.number == number)
                result ~= inputs[number % $].input;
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
        // An end can already have set these permissions locally. Its snapshot
        // can still move their effective boundary back to an earlier input.
        if (ended.at.number || state.limits != now.limits || state.mayTurn != now.mayTurn)
            foreach (number; max(retiredThrough, state.lastInput) + 1 .. now.lastInput + 1)
            {
                auto later = &inputs[number % $];
                if (later.input.number == number)
                {
                    later.limits = state.limits;
                    later.mayTurn = state.mayTurn;
                    if (state.at < ended.at && number > ended.afterInput)
                    {
                        later.limits.held = ended.held;
                        later.mayTurn = ended.mayTurn;
                    }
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
        const carried = carriedAhead();
        Report report;
        if (evidence.ready(report) && report.state.lastInput >= retiredThrough)
            restore(report);
        // A delayed anchor must not bring old turning or movement permissions back.
        permissions();
        return correct(before, carried);
    }

    /// How far paths of our own have carried the unit since the newest report. A stun that ends such a path is heard of only when the unit is that much too far.
    private float carriedAhead() const
    {
        float yards = 0;
        foreach (number; acknowledged + 1 .. now.lastInput + 1)
            if (inputs[number % $].input.number == number)
                yards += inputs[number % $].carried;
        return yards;
    }

    private float correct(Vec3 before, float carried)
    {
        const off = before - now.body_.position;
        slip += off;
        // A throw, or a queued Dash, reaches us with most of its way already gone. That is a path
        // and no mistake: let the picture catch up along it instead of jumping to its end.
        const path = &anchorReport.state.body_.travel;
        if (path.remaining && path.serial != shownTravel)
        {
            shownTravel = path.serial;
            leeway = length(off);
        }
        // The other way round: what a path of our own had carried us too far is glided back as well.
        if (length(off) > jumps && length(off) <= jumps + carried)
            leeway = max(leeway, length(off));
        if (!now.alive || length(slip) > jumps + leeway)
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

        postpone(report);
        anchorReport = report;
        if (ended.at <= report.state.at)
            ended = TravelEnd.init;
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
        evidence.replay(acknowledged);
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
            stopEnded();
            now.limits = sample.limits;
            now.mayTurn = sample.mayTurn;
            advance(*sample, jump);
        }
        now.lastInput = newest;
        stopEnded();
    }

    /// The server can guess past the input that a path of our own began on, when that one and the press are both late. It begins the path when it hears of it.
    private void postpone(ref const Report report)
    {
        const after = report.state.lastInput + 1;
        foreach (number; acknowledged + 1 .. after)
        {
            auto sample = &inputs[number % $], next = &inputs[after % $];
            if (sample.input.number != number || sample.start.request <= report.handledRequest)
                continue;
            const over = after > ended.afterInput && ended.matches(sample.start);      // there already, and this report is only older
            if (!over && next.input.number != after)
                submit(sample.start, sample.airborne);
            else if (!over && !next.start.request)
                next.start = sample.start, next.airborne = sample.airborne;
            sample.start = Travel.init;
        }
    }

    /// Vitals can arrive before the death snapshot. A fall continues without steering.
    void died()
    {
        evidence = JumpPrediction.init;
        flight = null;
        now.alive = now.mayTurn = false;
        pendingStart = Travel.init;
        if (now.body_.travel.remaining)
            endTravel(now.body_);
        now.body_.direction = Vec3.init;
        now.body_.jump = false;
        now.body_.remembers = 0;
        slip = Vec3.init;
        gliding = Gliding.init;
    }

    /// Stop replaying inputs once the match result rules out any further movement.
    void reset(const OwnState state)
    {
        evidence = JumpPrediction.init;
        evidence.latestSnapshot.state = state;
        anchorReport = evidence.latestSnapshot;
        latestTravel = state.body_.travel.serial;
        travelRequest = state.body_.travel.request;
        startedAt = state.at;
        interruptedAt = Tick.init;
        ended = TravelEnd.init;
        lastPrediction = 0;
        pendingStart = Travel.init;
        inputs[] = Sample.init;
        retiredThrough = 0;
        flight = null;
        now = state;
        acknowledged = state.lastInput;
        slip = Vec3.init;
        gliding = Gliding.init;
        climbing = Climbing.init;
        turned = float.nan;
        leeway = 0;
        shownTravel = state.body_.travel.serial;
    }

    /// Where to draw it.
    Vec3 shown() const
    {
        return now.body_.position + slip + gliding.ahead - Vec3(0, 0, climbing.below);
    }

    float shownFacing() const { return isNaN(turned) ? now.body_.facing : turned; }

    ref const(OwnState) state() const return { return now; }
}
