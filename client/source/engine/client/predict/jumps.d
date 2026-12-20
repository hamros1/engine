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

package struct PendingJump
{
    uint input;
    OwnState before;
    bool tookOff;
    JumpResult outcome;
    Tick dispute;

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

    void settle(ref const Report report)
    {
        size_t keep;
        foreach (ref jump; pending)
            if (!jump.covered(report))
            {
                // A restored grounded continuation can settle a landing disagreement
                // while the press itself is still eligible for late recovery.
                if (jump.input <= report.state.lastInput && report.state.at >= jump.dispute)
                    jump.dispute = Tick.init;
                pending[keep++] = jump;
            }
        pending = pending[0 .. keep];
    }

    bool disputed() const
    {
        foreach (ref jump; pending)
            if (jump.dispute.number || jump.disagrees())
                return true;
        return false;
    }
}
