/// Evidence for the owner's sampled jumps. Only Mover advances a body.
module engine.client.predict.jumps;

import engine.core.time : Tick;
import engine.game.control : OwnState;
import engine.game.unit : Medium;
import engine.protocol.messages : JumpResult, JumpResultKind;

package struct Report
{
    OwnState state;
    uint serial, through;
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
    bool tookOff;
    JumpResult outcome;
    Tick dispute;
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
        return outcome.serial <= report.serial && outcome.tick <= report.state.at.number;
    }

    bool disagrees() const
    {
        if (!outcome.serial)
            return false;
        if (outcome.result == JumpResultKind.started)
            return !tookOff || input != outcome.usedInput;
        return tookOff;
    }
}

package struct JumpPrediction
{
    PendingJump[] pending;
    uint received;
    private Flight confirmed;
    Report waitingSnapshot, latestSnapshot;

@safe:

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

    /// A guess cannot anchor replay in the middle of a still-plausible local flight.
    bool canRestore(ref const Report report, uint flight) const
    {
        foreach (ref jump; pending)
            if (jump.input == flight && !jump.covered(report))
                return false;
        return true;
    }

    Flight settle(ref const Report report)
    {
        // A report may come after a provisional landing, or cover several completed
        // jumps. Only the latest actual start can own its airborne continuation.
        size_t keep;
        uint latest;
        foreach (ref jump; pending)
            if (jump.covered(report))
            {
                if (jump.outcome.result == JumpResultKind.started && jump.outcome.serial > latest)
                {
                    latest = jump.outcome.serial;
                    confirmed = jump.identity();
                }
            }
            else
            {
                // A restored grounded continuation can settle a landing disagreement
                // while the press itself is still eligible for late recovery.
                if (jump.input <= report.state.lastInput && report.state.at >= jump.dispute)
                    jump.dispute = Tick.init;
                pending[keep++] = jump;
            }
        pending = pending[0 .. keep];
        if (report.state.body_.medium != Medium.air)
            confirmed = null;
        return confirmed;
    }

    bool disputed() const
    {
        foreach (ref jump; pending)
            if (jump.dispute.number || jump.disagrees())
                return true;
        return false;
    }
}
