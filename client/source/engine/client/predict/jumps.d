/// Evidence for the owner's sampled jumps. Only Mover advances a body.
module engine.client.predict.jumps;

import engine.core.time : Tick;
import engine.game.control : OwnState;
import engine.game.unit : Medium, Travel;
import engine.protocol.messages : JumpResult, JumpResultKind;

package struct Report
{
    OwnState state;
    uint serial, through, handledRequest;
}

/// What the reliable end of a path says before a report does.
package struct TravelEnd
{
    Tick at;
    uint serial, request, afterInput;
    bool held, mayTurn;

    bool matches(const ref Travel path) const @safe
    {
        // Speculative serials can repeat after idle snapshots. Only an
        // inherited path (request zero) needs its authoritative serial.
        return serial && path.remaining && path.request == request && (request || path.serial == serial);
    }
}

/// Shared by the speculative and confirmed continuation of one press. Only the view
/// records which transitions it has shown. This carries no position, velocity or clock.
final class Flight
{
    immutable uint input;
    bool takeoffShown, landingShown;

    this(uint input) @safe { this.input = input; }
}

package struct PendingJump
{
    uint input;
    OwnState before;
    uint used;              /// on this input it took off here, or 0. Later than the press if the body remembered it
    JumpResult outcome;
    Tick dispute;
    Tick grounded;
    uint throughInput;
    private Flight flight;

    Flight identity() @safe
    {
        if (!flight)
            flight = new Flight(input);
        return flight;
    }

@safe:

    bool covered(ref const Report report) const
    {
        if (!outcome.serial)
            return input <= report.through;
        return outcome.serial <= report.serial && outcome.tick <= report.state.at.number
            && outcome.usedInput <= report.state.lastInput;
    }

    bool travelCovered(ref const Report report) const
    {
        return grounded.number && report.state.at >= grounded && report.state.lastInput >= throughInput;
    }

    bool disagrees() const
    {
        if (!outcome.serial)
            return false;
        if (outcome.result == JumpResultKind.started)
            return used != outcome.usedInput;
        return used != 0;
    }
}

package struct JumpPrediction
{
    PendingJump[] pending;
    uint received;
    private Flight confirmed;
    Report waitingSnapshot, latestSnapshot;

@safe:

    /// The newest presses before this input that the server may still wait for. It closes each number 64 inputs later.
    uint[] unanswered(uint before, uint count) const
    {
        uint[] found;
        foreach (ref jump; pending)
            if (!jump.outcome.serial && jump.input < before && jump.input > latestSnapshot.through)
                found ~= jump.input;
        return found[$ > count ? $ - count : 0 .. $];
    }

    void result(in JumpResult m)
    {
        // Reliable, in order, within one EnterArea. A retired press still advances receipt.
        if (m.serial != received + 1)
            return;
        received = m.serial;
        foreach (ref jump; pending)
            if (jump.input == m.input)
            {
                jump.outcome = m;
                break;
            }
    }

    void hear(Report report, uint flight, Medium predicted)
    {
        latestSnapshot = report;
        if (!waitingSnapshot.state.at.number)
            waitingSnapshot = report;
        // Compare at the reported input, never at the current local time.
        if (predicted != report.state.body_.medium)
            foreach (ref jump; pending)
                if (jump.input <= report.state.lastInput && (!flight || jump.input == flight))
                    jump.dispute = report.state.at;
    }

    /// The first dependency stays fixed even if the latest snapshot keeps moving ahead.
    bool ready(out Report report)
    {
        if (!waitingSnapshot.state.at.number || waitingSnapshot.serial > received)
            return false;
        if (latestSnapshot.serial <= received)
        {
            report = latestSnapshot;
            waitingSnapshot = Report.init;
        }
        else
        {
            report = waitingSnapshot;
            waitingSnapshot = latestSnapshot;
        }
        return true;
    }

    void retire(uint through)
    {
        while (pending.length && pending[0].input <= through)
            pending = pending[1 .. $];
        if (waitingSnapshot.state.lastInput < through)
            waitingSnapshot = latestSnapshot.state.lastInput >= through ? latestSnapshot : Report.init;
    }

    /// The start establishes ground only at its execution input. A reliable
    /// start can arrive after a snapshot that was rejected by settle.
    void groundedStart(Tick at, uint throughInput, uint flight)
    {
        foreach (ref jump; pending)
            if (jump.input == flight && flight <= throughInput)
            {
                jump.grounded = at;
                jump.throughInput = throughInput;
                if (!waitingSnapshot.state.at.number && latestSnapshot.state.at >= at)
                    waitingSnapshot = latestSnapshot;
                break;
            }
    }

    /// One attempt per consumed input. Late recovery can reverse the order of the presses.
    bool settle(ref const Report report, uint flight, scope uint delegate(uint) @safe flightAt, out Flight restored)
    {
        foreach (ref jump; pending)
            if (jump.travelCovered(report))
                supersede(jump.input, report.state.at);

        bool blocked;
        size_t latest;
        uint used;
        foreach (i, ref jump; pending)
        {
            if (!jump.covered(report))
                blocked |= jump.input == flight && !jump.travelCovered(report);
            else if (jump.outcome.result == JumpResultKind.started && jump.outcome.usedInput > used)
            {
                latest = i;
                used = jump.outcome.usedInput;
            }
        }
        // An unresolved local flight survives guesses, but not a proven subsequent takeoff.
        if (blocked && used <= flight)
            return false;

        if (report.state.body_.medium != Medium.air)
            confirmed = null;
        else if (used)
            confirmed = pending[latest].identity();
        restored = confirmed;

        // A report may come after landing or cover several starts. Each start
        // displaces only the prediction running at its execution input.
        foreach (ref start; pending)
            if (start.covered(report) && start.outcome.result == JumpResultKind.started)
            {
                const number = start.outcome.usedInput;
                auto displaced = blocked && number > flight ? flight : flightAt(number);
                if (displaced == number)        // a second jump in the air ended the flight before it here too
                    displaced = flightAt(number - 1);
                if (displaced && displaced < number)
                    supersede(displaced, report.state.at);
            }

        size_t keep;
        foreach (ref jump; pending)
            if (!jump.covered(report))
                pending[keep++] = jump;
        pending = pending[0 .. keep];
        return true;
    }

    /// The press that a body remembers is always the newest one before this input.
    PendingJump* remembered(uint input) return
    {
        foreach_reverse (i, ref jump; pending)
            if (jump.input < input)
                return jump.used ? null : &pending[i];
        return null;
    }

    /// What is taken off after this input will be decided again.
    void replay(uint after)
    {
        foreach (ref jump; pending)
            if (jump.used > after)
                jump.used = 0;
    }

    /// The press itself remains eligible for late recovery.
    private void supersede(uint input, Tick at)
    {
        foreach (ref jump; pending)
            if (jump.input == input)
            {
                jump.used = 0;
                if (at >= jump.dispute)
                    jump.dispute = Tick.init;
                return;
            }
    }

    bool disputed() const
    {
        foreach (ref jump; pending)
            if (jump.dispute.number || jump.disagrees())
                return true;
        return false;
    }
}
