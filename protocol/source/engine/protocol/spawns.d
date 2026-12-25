/// Who is there: a unit that comes into sight or goes, what it has left, and its talents.
module engine.protocol.spawns;

import engine.core.flags : Flags;
import engine.core.table : MaxLength;
import engine.protocol.combat : AuraState;
import engine.protocol.movement : MoverFlag;
import engine.protocol.items : wornPlaces;
import engine.protocol.schema : AllowedIn, Channel, OnChannel, Opcode, Rate, State, ToClient, ToServer;

enum UnitKind : ubyte { player = 1, creature = 2, pet = 3 }
enum PowerKind : ubyte { mana = 1, energy = 2, rage = 3, strain = 4, growths = 5, heat = 6, spite = 7, pressure = 8, rubble = 9 }
enum RemoveReason : ubyte { outOfRange = 1, hidden = 2, gone = 3 }

/// Of a unit that is known already: it is the same one, and of another class or back to life. Everything else that was known of it is gone.
@ToClient(Opcode.spawnUnit) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct SpawnUnit
{
    uint tick;
    ushort unit;
    UnitKind kind;
    uint definition;
    ushort owner;
    ubyte side, level;
    @MaxLength(24) string name;
    float[3] position;
    ushort facing;
    uint health, maxHealth;
    PowerKind powerKind;
    ushort power, maxPower;
    Flags!MoverFlag flags;
    @MaxLength(64) AuraState[] auras;
    ubyte secondary;
    @MaxLength(16) uint[] looks;             /// what it wears and brings, and whose body it has if that is not its class's
    @MaxLength(wornPlaces) uint[] colours;   /// of those clothes that have their own, each with its place: engine.game.colouring
}

@ToClient(Opcode.removeUnit) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct RemoveUnit
{
    uint tick;
    ushort unit;
    RemoveReason why;
}

@ToClient(Opcode.vitals) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct Vitals
{
    uint tick;
    ushort unit;
    uint health;
    ushort power;
    ubyte comboPoints, secondary;
    ushort nextPowerMs;        /// owner only, until the next whole point. 0 at the maximum and for other powers
}

/// Also for a row that is still closed. Then it waits. A vow is saved with the character, and can be sworn before one goes into the world.
@ToServer(Opcode.chooseTalent) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin) @Rate(10)
struct ChooseTalent
{
    uint talent;
}

/// All that this unit has now. Sent when that changes.
@ToClient(Opcode.talents) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct Talents
{
    uint tick;
    ushort unit;
    @MaxLength(16) uint[] active;
    @MaxLength(16) uint[] planned;      /// for the player's own unit only
    @MaxLength(16) uint[] later;        /// of the active ones: those that have become what they are later
}
