/// One unit as this player last heard of it.
module engine.client.seen;

import engine.client.view.track : Pose, Track;
import engine.core.flags : Flags;
import engine.core.time : fromMs, Tick, toMs;
import engine.protocol;

struct SeenAura
{
    AuraState data;
    Tick at;

    uint remaining(Tick now) const
    {
        return toMs(at + fromMs(data.remainingMs) - now);
    }
}

struct SeenCast
{
    uint spell;
    ushort target;
    Tick start, end;
    Tick began;                        /// as it was first told. A blow that delays the cast moves only the two above
}

struct SeenUnit
{
    UnitKind kind;
    uint definition;
    ushort owner;
    ubyte side, level;
    string name;
    uint maxHealth;
    PowerKind powerKind;
    ushort maxPower;
    Vitals vitals;
    SeenAura[ubyte] auras;             /// by the server's slot
    SeenCast casting;
    Pose pose;                         /// last received, before interpolation
    Flags!MoverFlag flags;
    Track track;
    Tick appeared;                     /// as what it is now
    Tick since;                        /// and since when it is the same one, whatever it has become
    ControlState controls;
    Tick[uint] cooldowns;              /// if it lets everybody see them
    uint[] talents, planned;           /// in force, and for one's own unit what waits for its row
    uint[] later;                      /// of those in force, what has become what it is later
    uint[] looks;                      /// what they wear and bring
    uint[] colours;                    /// of some of it, each with its place
    ubyte rising;                      /// the place whose clothes took their colours last while the player saw it, or 0
    Tick risen;                        /// and when that was
    ushort after;                      /// whom it goes for, if a computer plays it
    Deeds shown;                       /// what its player shows of what they have done
}
