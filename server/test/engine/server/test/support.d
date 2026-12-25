/// The real data, and a player who knows only what the messages say.
module engine.server.test.support;

import engine.core.math : Vec3;
import engine.core.table : Table;
import engine.core.tabletext : loadTables, rowNames;
import engine.core.time : fromMs;
import engine.game.collision : CollisionMap;
import engine.game.defs;
import engine.game.forging : ForgeTables;
import engine.game.itemdefs : ItemDef, ItemId, ItemLookDef, ItemTables, QualityDef;
import engine.game.looks : LookDef;
import engine.game.mapdata : buildCollision, MapSolidDef, MapTables, SolidKind;
import engine.game.rules : Rules;
import engine.game.unit : Body, UnitId;
import engine.game.worldrows : WorldTables;
import engine.protocol;
import engine.protocol.schema : Direction, State;
import engine.server.area : Area, Seat;
import engine.server.arearows : AreaTables;
import engine.server.characters : RatingRulesDef, RatingTables, SavingDef, SavingTables;
import engine.server.parties : PartyRulesDef, PartyTables;
import engine.server.test.pieces : withPieces;
import std.algorithm : countUntil, filter, map;
import std.array : array;
import std.conv : to;
import std.string : indexOf, lineSplitter, startsWith, strip;
import std.traits : getUDAs;

enum mage = ClassId(1), rogue = ClassId(2);
enum first = UnitId(1), second = UnitId(2);

private T load(T)()
{
    string[string] files;
    static foreach (i; 0 .. T.tupleof.length)
    {{
        enum name = getUDAs!(typeof(T.tupleof[i][0]), Table)[0].name;
        files[name] = import(name ~ ".txt");
    }}
    return loadTables!T(files);
}

Tables baseline()
{
    return load!Tables;
}

/// Nothing misses and nothing is critical.
Tables withoutLuck()
{
    auto tables = baseline;
    tables.combatRules[0].meleeMiss = tables.combatRules[0].spellMiss = -1000;
    foreach (ref row; tables.classStats)
        if (row.stat == Stat.meleeCrit || row.stat == Stat.spellCrit || row.stat == Stat.dodge || row.stat == Stat.parry)
            row.value = -1000;
    return tables;
}

uint spell(string name)
{
    string row;
    foreach (line; import("spells.txt").lineSplitter)
    {
        if (line.startsWith("["))
            row = line[1 .. line.indexOf(']')];
        else if (row == name && line.startsWith("id = "))
            return line[5 .. $].strip.to!uint;
    }
    throw new Exception("there is no spell " ~ name);
}

/// Worlds that players build, on the real rows.
WorldTables worldRows()
{
    return load!WorldTables;
}

AreaTables areaRows()
{
    return load!AreaTables;
}

SavingDef savingRow()
{
    return load!SavingTables.saving[0];
}

RatingRulesDef ratingRow()
{
    return load!RatingTables.ratingRules[0];
}

/// The test pieces of data/items.
ItemTables itemRows()
{
    return withPieces(load!ItemTables);
}

/// What the things of the game are called.
const(ItemLookDef)[] itemTitles()
{
    static struct Titles
    {
        ItemLookDef[] itemLooks;
        // only because the others name their rows
        ItemDef[] items;
        QualityDef[] qualities;
        LookDef[] looks;
    }
    return load!Titles.itemLooks;
}

/// What Tetsu can forge.
ForgeTables forgeRows()
{
    return load!ForgeTables;
}

/// By its name in the table.
ItemId item(string name)
{
    const at = rowNames("items", import("items.txt")).countUntil(name);
    assert(at >= 0, name);
    return itemRows.items[at].id;
}

PartyRulesDef partyRow()
{
    return load!PartyTables.partyRules[0];
}

CollisionMap flatGround()
{
    MapTables flat;
    flat.solids = [MapSolidDef(1, SolidKind.box, Vec3(0, 0, -1), Vec3(400, 400, 1))];
    return buildCollision(flat);
}

/// On level ground. The first looks at the second, who looks back or away.
Area duel(Tables tables, ClassId a, ClassId b, float yards, bool away = false, ulong seed = 1)
{
    import std.math : PI;

    const seats = [Seat("Erna", a, 80, 0, Body(Vec3(0, 0, 0), 0)), Seat("Bo", b, 80, 1, Body(Vec3(yards, 0, 0), away ? 0 : PI))];
    auto kind = areaRows.kinds[0];
    kind.startMs = 0;                       // it begins at once
    return new Area(kind, new Rules(tables), flatGround, tables.matchModes[0].id, 7, 8, seats, seed);
}

/// Everything that a client knows of one unit.
struct Seen
{
    SpawnUnit spawned;
    Vitals vitals;
    AuraState[ubyte] auras;
    ushort[3] position;
    uint[] looks;
    ushort after;
    Deeds shown;
}

/// Reads the bytes like a client, and checks that they make sense to somebody who knows nothing else.
struct Client
{
    EnterArea area;
    Seen[ushort] units;
    string[] log;                   /// the names of the messages, in order
    CastStarted[] started;
    CastDelayed[] delayed;
    CastEnded[] ended, procs;       /// a proc ends no cast
    CastAnswer[] answers;
    CombatHit[] hits;
    RemoveUnit[] removed;
    uint[uint] cooldowns;
    JumpResult[] jumps;
    ZoneAppeared[] zones;
    ZoneGone[] zonesGone;
    Talents[] talents;
    ControlState[] controls;
    OpenCooldowns[] opened;
    Snapshot snapshot;
    MatchState match;
    MissionState mission;
    PointState point;
    Returning returning;
    size_t bytes;

    private alias Reader = Dispatcher!(Direction.toClient, Client);

    void read(Area area, UnitId who)
    {
        foreach (message; area.take(who))
        {
            assert(message.to == who);
            bytes += message.body_.length + 4;
            Reader.dispatch(this, message.op == Opcode.enterArea ? State.loggedIn : State.inArea, message.op, message.body_);
        }
    }

    void forget()
    {
        log = null;
        started = null;
        delayed = null;
        ended = null;
        answers = null;
        hits = null;
        removed = null;
    }

    private void mustKnow(ushort unit) const
    {
        assert(unit == 0 || unit in units, "a message about a unit that this player was never shown");
    }

    @Handles(messageInfoFor!Refused.states) void on(in Refused m) { assert(0); }
    @Handles(messageInfoFor!Welcome.states) void on(in Welcome m) { assert(0); }
    @Handles(messageInfoFor!Characters.states) void on(in Characters m) { assert(0); }
    @Handles(messageInfoFor!Spoken.states) void on(in Spoken m) { assert(0); }
    @Handles(messageInfoFor!Relations.states) void on(in Relations m) { assert(0); }
    @Handles(messageInfoFor!RelationChanged.states) void on(in RelationChanged m) { assert(0); }
    @Handles(messageInfoFor!WholeKept.states) void on(in WholeKept m) { assert(0); }
    @Handles(messageInfoFor!LuckCount.states) void on(in LuckCount m) { assert(0); }      // nobody here counts
    @Handles(messageInfoFor!SocialNotice.states) void on(in SocialNotice m) { assert(0); }
    @Handles(messageInfoFor!Question.states) void on(in Question m) { assert(0); }
    @Handles(messageInfoFor!QuestionGone.states) void on(in QuestionGone m) { assert(0); }
    @Handles(messageInfoFor!PartyState.states) void on(in PartyState m) { assert(0); }
    @Handles(messageInfoFor!PartyNews.states) void on(in PartyNews m) { assert(0); }
    @Handles(messageInfoFor!SeekState.states) void on(in SeekState m) { assert(0); }
    @Handles(messageInfoFor!Ratings.states) void on(in Ratings m) { assert(0); }
    @Handles(messageInfoFor!SeatNews.states) void on(in SeatNews m) { assert(0); }
    @Handles(messageInfoFor!PlaceList.states) void on(in PlaceList m) { assert(0); }
    @Handles(messageInfoFor!Belongings.states) void on(in Belongings m) { assert(0); }
    @Handles(messageInfoFor!KnownLooks.states) void on(in KnownLooks m) { assert(0); }
    @Handles(messageInfoFor!EquipmentSets.states) void on(in EquipmentSets m) { assert(0); }
    @Handles(messageInfoFor!ItemAnswer.states) void on(in ItemAnswer m) { assert(0); }
    @Handles(messageInfoFor!ForgeKnown.states) void on(in ForgeKnown m) { assert(0); }
    @Handles(messageInfoFor!ForgeOffer.states) void on(in ForgeOffer m) { assert(0); }
    @Handles(messageInfoFor!Rewarded.states) void on(in Rewarded m) { assert(0); }
    @Handles(messageInfoFor!FormsKnown.states) void on(in FormsKnown m) { assert(0); }
    @Handles(messageInfoFor!FormWon.states) void on(in FormWon m) { assert(0); }
    @Handles(messageInfoFor!FirstWins.states) void on(in FirstWins m) { assert(0); }
    @Handles(messageInfoFor!Progress.states) void on(in Progress m) { assert(0); }
    @Handles(messageInfoFor!ExperienceGained.states) void on(in ExperienceGained m) { assert(0); }

    @Handles(messageInfoFor!Deeds.states) void on(in Deeds m)
    {
        mustKnow(m.unit);
        units[m.unit].shown = m;
        log ~= "Deeds";
    }

    @Handles(messageInfoFor!CharacterAnswer.states) void on(in CharacterAnswer m) { assert(0); }
    @Handles(messageInfoFor!Pong.states) void on(in Pong m) { assert(0); }
    @Handles(messageInfoFor!Goodbye.states) void on(in Goodbye m) { assert(0); }

    @Handles(messageInfoFor!EnterArea.states) void on(in EnterArea m)
    {
        units = null;
        area = m;
        log ~= "EnterArea";
    }

    @Handles(messageInfoFor!SpawnUnit.states) void on(in SpawnUnit m)
    {
        assert(m.unit !in units || m.unit != area.you);         // of one that is known: it is another now
        Seen seen = {vitals: Vitals(m.tick, m.unit, m.health, m.power, 0, m.secondary)};
        seen.spawned = SpawnUnit(m.tupleof[0 .. $ - 4], null, m.secondary);
        seen.looks = m.looks.dup;
        foreach (aura; m.auras)
            seen.auras[aura.slot] = aura;
        units[m.unit] = seen;
        log ~= "SpawnUnit";
    }

    @Handles(messageInfoFor!Renamed.states) void on(in Renamed m)
    {
        mustKnow(m.unit);
        units[m.unit].spawned.name = m.name.idup;
        log ~= "Renamed";
    }

    @Handles(messageInfoFor!RemoveUnit.states) void on(in RemoveUnit m)
    {
        mustKnow(m.unit);
        units.remove(m.unit);
        removed ~= m;
        log ~= "RemoveUnit";
    }

    @Handles(messageInfoFor!JumpResult.states) void on(in JumpResult m)
    {
        jumps ~= m;
    }

    @Handles(messageInfoFor!ZoneAppeared.states) void on(in ZoneAppeared m)
    {
        zones ~= m;
    }

    @Handles(messageInfoFor!ControlState.states) void on(in ControlState m)
    {
        mustKnow(m.unit);
        controls ~= ControlState(m.tick, m.unit, m.groups.dup, m.lockedBy, m.lockedSchools, m.lockedMs);
    }

    @Handles(messageInfoFor!TalkPage.states) void on(in TalkPage m)
    {
        mustKnow(m.unit);
        log ~= "TalkPage";
    }

    @Handles(messageInfoFor!PersonActs.states) void on(in PersonActs m) { log ~= "PersonActs"; }
    @Handles(messageInfoFor!MissionBook.states) void on(in MissionBook m) { log ~= "MissionBook"; }
    @Handles(messageInfoFor!ObjectState.states) void on(in ObjectState m) { log ~= "ObjectState"; }
    @Handles(messageInfoFor!Marks.states) void on(in Marks m) { log ~= "Marks"; }

    @Handles(messageInfoFor!MissionState.states) void on(in MissionState m)
    {
        mission = MissionState(m.tick, m.mission, m.stage, m.outcome, m.why, m.broken, m.goals.dup, m.form);
        log ~= "MissionState";
    }

    @Handles(messageInfoFor!UnitLooks.states) void on(in UnitLooks m)
    {
        mustKnow(m.unit);
        units[m.unit].looks = m.looks.dup;
        log ~= "UnitLooks";
    }

    @Handles(messageInfoFor!WatchedMoves.states) void on(in WatchedMoves m) { assert(0); }      // only for whoever looks on from another area
    @Handles(messageInfoFor!DuelFlag.states) void on(in DuelFlag m) { assert(0); }              // no area sends these
    @Handles(messageInfoFor!DuelBorder.states) void on(in DuelBorder m) { assert(0); }
    @Handles(messageInfoFor!WorldBegins.states) void on(in WorldBegins m) { assert(0); }          // the area knows nothing of what is built in it
    @Handles(messageInfoFor!WorldPieces.states) void on(in WorldPieces m) { assert(0); }
    @Handles(messageInfoFor!PiecesChanged.states) void on(in PiecesChanged m) { assert(0); }
    @Handles(messageInfoFor!WorldRights.states) void on(in WorldRights m) { assert(0); }
    @Handles(messageInfoFor!BuildRefused.states) void on(in BuildRefused m) { assert(0); }
    @Handles(messageInfoFor!Blueprints.states) void on(in Blueprints m) { assert(0); }
    @Handles(messageInfoFor!SetMood.states) void on(in SetMood m) { assert(0); }
    @Handles(messageInfoFor!Attention.states) void on(in Attention m)
    {
        mustKnow(m.unit);
        if (m.target)
            mustKnow(m.target);
        assert(units[m.unit].after != m.target);
        units[m.unit].after = m.target;
        log ~= "Attention";
    }

    @Handles(messageInfoFor!PointState.states) void on(in PointState m)
    {
        point = PointState(m.tick, m.at, m.holder, m.taker, m.bar, m.percent.dup);
        log ~= "PointState";
    }

    @Handles(messageInfoFor!Returning.states) void on(in Returning m)
    {
        returning = m;
        log ~= "Returning";
    }

    @Handles(messageInfoFor!OpenCooldowns.states) void on(in OpenCooldowns m)
    {
        mustKnow(m.unit);
        opened ~= OpenCooldowns(m.tick, m.unit, m.list.dup);
    }

    @Handles(messageInfoFor!Talents.states) void on(in Talents m)
    {
        mustKnow(m.unit);
        talents ~= Talents(m.tick, m.unit, m.active.dup, m.planned.dup, m.later.dup);
    }

    @Handles(messageInfoFor!ZoneGone.states) void on(in ZoneGone m)
    {
        zonesGone ~= m;
    }

    @Handles(messageInfoFor!ForcedOwner.states) void on(in ForcedOwner m)
    {
        mustKnow(area.you);
        assert(m.travelSerial);
    }

    @Handles(messageInfoFor!TravelPoint.states) void on(in TravelPoint m)
    {
        mustKnow(m.mover.unit);
        assert(!m.owner.length || m.mover.unit == area.you);
    }

    @Handles(messageInfoFor!Snapshot.states) void on(in Snapshot m)
    {
        auto own = Self(m.self.tupleof[0 .. $ - 3], m.self.travel.dup, m.self.tupleof[$ - 2 .. $]);
        snapshot = Snapshot(m.tick, m.lastInput, own, m.movers.dup, m.jumpSerial, m.jumpsOpen);
        foreach (mover; m.movers)
        {
            mustKnow(mover.unit);
            units[mover.unit].position = mover.position;
        }
    }

    @Handles(messageInfoFor!Vitals.states) void on(in Vitals m)
    {
        mustKnow(m.unit);
        units[m.unit].vitals = m;
    }

    @Handles(messageInfoFor!CastStarted.states) void on(in CastStarted m)
    {
        mustKnow(m.caster);
        mustKnow(m.target);
        started ~= m;
        log ~= "CastStarted";
    }

    @Handles(messageInfoFor!CastDelayed.states) void on(in CastDelayed m)
    {
        mustKnow(m.caster);
        delayed ~= m;
        log ~= "CastDelayed";
    }

    @Handles(messageInfoFor!CastEnded.states) void on(in CastEnded m)
    {
        mustKnow(m.caster);
        mustKnow(m.target);
        mustKnow(m.by);
        (m.how == CastEnd.triggered ? procs : ended) ~= m;
        log ~= "CastEnded";
    }

    @Handles(messageInfoFor!CastAnswer.states) void on(in CastAnswer m)
    {
        answers ~= m;
        cooldowns[m.spell] = m.cooldownMs;
        log ~= "CastAnswer";
    }

    @Handles(messageInfoFor!Cooldowns.states) void on(in Cooldowns m)
    {
        foreach (one; m.list)
            cooldowns[one.spell] = one.ms;
        log ~= "Cooldowns";
    }

    @Handles(messageInfoFor!CombatHit.states) void on(in CombatHit m)
    {
        mustKnow(m.source);
        mustKnow(m.target);
        assert(m.target);
        hits ~= m;
        log ~= "CombatHit";
    }

    @Handles(messageInfoFor!AuraChanged.states) void on(in AuraChanged m)
    {
        mustKnow(m.unit);
        mustKnow(m.caster);
        auto auras = &units[m.unit].auras;
        if (m.change == AuraChange.applied)
            (*auras)[m.slot] = AuraState(m.slot, m.spell, m.caster, m.stacks, m.remainingMs, m.durationMs, m.tickDamage, m.slow);
        else
        {
            assert(m.slot in *auras && (*auras)[m.slot].spell == m.spell);
            (*auras).remove(m.slot);
        }
        log ~= "AuraChanged";
    }

    @Handles(messageInfoFor!MatchState.states) void on(in MatchState m)
    {
        match = MatchState(m.tick, m.phase, m.secondsLeft, m.winner, m.deaths.dup, m.startsInMs, m.round, m.won.dup, m.begins);
        log ~= "MatchState";
    }
}

/// Runs the area for so long, and lets both players read.
void run(Area area, ref Client one, ref Client other, uint ms)
{
    foreach (i; 0 .. fromMs(ms).count)
    {
        area.advance();
        one.read(area, first);
        other.read(area, second);
    }
}
