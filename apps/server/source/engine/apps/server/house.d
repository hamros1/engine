/// The gate and the areas behind one address.
module engine.apps.server.house;

import engine.assets.content : Content;
import engine.auth.tickets : TicketChecker, TicketFault;
import engine.core.log : Log;
import engine.core.random : Random;
import engine.game.defs : ClassDef, ClassId, DiminishingGroupDef, PowerDef, SpellDef, SpellTagDef, Tables;
import engine.game.forging : ForgeTables;
import engine.game.itemdefs : ItemTables;
import engine.game.mapdata : buildCollision, MapTables, standingAt;
import engine.game.mission : MissionPlan, MissionTables;
import engine.game.objects : ObjectsPlan;
import engine.game.encounter : EncounterMoveDef, EncounterPhaseDef, EncounterRageDef;
import engine.game.helpers : EncounterHelperDef;
import engine.game.minds : mindOf;
import engine.game.practice : PracticeDef, PracticeMoveDef;
import engine.game.rules : Rules;
import engine.game.worldrows : WorldTables;
import engine.net : Endpoint, gateAlpn, TlsIdentity, TlsListener;
import engine.platform.clock : Clock, unixMs;
import engine.protocol.messages : RefusedReason;
import engine.server.areamaker : AreaMaker;
import engine.server.arearows : AreaEntry, AreaPlan, AreaTables, GatePlan;
import engine.server.characters : Characters, lossOf, RatingTables, Records, SavingDef, SavingTables;
import engine.server.computers : Opponent;
import engine.server.duelrows : duelPlaceOf;
import engine.server.entrants : Entrants, EntrantTables;
import engine.server.gate : Admission, Gate, GateRules, LinesState;
import engine.server.honourrows : HonourRows;
import engine.server.items.bags : ItemRules;
import engine.server.items.forging : ForgeRules;
import engine.server.levelrows : LevelRows;
import engine.server.parties : PartyTables;
import engine.server.people : PeopleTables;
import engine.server.sharedrows : SharedRows;
import engine.server.whereabouts : Whereabouts;
import engine.store : StoreException;
import std.algorithm : any, countUntil, filter, find, map;
import std.array : array, empty;

/// Every area of the rows, with its own map.
AreaPlan[] plansOf(const Content content)
{
    auto rows = content.load!AreaTables;
    const names = content.namesIn("maps");
    auto lives = content.load!PeopleTables;
    const missions = content.load!MissionTables;
    AreaPlan[] plans;
    foreach (ref area; rows.areas)
    {
        const kind = rows.kinds.find!(row => row.id == area.kind)[0];
        if (!area.map)                      // it lies where somebody stands
        {
            plans ~= AreaPlan(area, kind);
            plans[$ - 1].duel = duelPlaceOf(rows.duelPlaces, area.id, null);
            continue;
        }
        const map = names[rows.maps.countUntil!(row => row.id == area.map)];
        const places = content.at(map).load!MapTables;
        plans ~= AreaPlan(area, kind, buildCollision(places), area.starts.map!(name => standingAt(places, name)).array,
            kind.entry == AreaEntry.queue || kind.entry == AreaEntry.challenge ? null : lives.on(area.map, places), area.mission ? new const MissionPlan(missions, area.mission, places) : null,
            kind.entry == AreaEntry.queue || kind.entry == AreaEntry.challenge ? ObjectsPlan.init : lives.thingsOn(area.map, places));
        foreach (ref row; rows.objectives)
            if (area.mode && row.mode == area.mode)
                plans[$ - 1].held = standingAt(places, row.place).position;
        plans[$ - 1].duel = duelPlaceOf(rows.duelPlaces, area.id, name => standingAt(places, name));
    }
    return plans;
}

/// Every gate, with the places of its markers.
GatePlan[] gatesOf(const Content content)
{
    const rows = content.load!AreaTables;
    const names = content.namesIn("maps");
    return rows.gates.map!((ref const gate) {
        const places = content.at(names[rows.maps.countUntil!(row => row.id == gate.map)]).load!MapTables;
        return GatePlan(gate, standingAt(places, gate.place), standingAt(places, gate.back));
    }).array;
}

/// How the computer plays each class, and each creature.
package struct MindTables
{
    PracticeDef[] practice;
    PracticeMoveDef[] practiceMoves;
    EncounterPhaseDef[] encounterPhases;
    EncounterMoveDef[] encounterMoves;
    EncounterRageDef[] encounterRages;
    EncounterHelperDef[] encounterHelpers;
    // only because the others name their rows
    ClassDef[] classes;
    PowerDef[] powers;
    SpellDef[] spells;
    SpellTagDef[] tags;
    DiminishingGroupDef[] diminishingGroups;
}

/// Nobody plays a creature's class but the computer.
private bool mayBeChosen(const Tables tables, ClassId class_)
{
    return !tables.creatures.any!((ref const row) => row.class_ == class_);
}

/// Who practises, for the seats that nobody takes, and every creature. Rows that do not fit the rules are refused here.
package Opponent[] opponentsOf(const MindTables rows, const Rules rules)
{
    Opponent one(ClassId class_)
    {
        return Opponent(class_, random => mindOf(rows, class_, rules, random));
    }
    foreach (ref row; rows.classes)
        mindOf(rows, row.id, rules, Random.init);
    Opponent[] all;
    foreach (ref row; rows.practice)
        if (mayBeChosen(rules.tables, row.class_))
        {
            all ~= one(row.class_);
            all[$ - 1].heals = row.heals;
        }
    foreach (ref row; rules.tables.creatures)
        all ~= Opponent(row.class_, one(row.class_).made, true);
    return all;
}

final class House
{
    private enum ubyte highest = 80;
    private enum lastWords = 0.2;           /// seconds at the end in which everybody can still be told

    const uint build;                       /// what a client must say in its Hello
    private TlsListener listener;
    private Gate gate;
    private Whereabouts everybody;
    private TicketChecker tickets;
    private Characters characters;
    private const SavingDef saving;
    private const Log log;
    private double now = 0, closedAt;       /// closedAt is not a number until then
    private bool over, failed;

    /// The tickets are those that auth signed for this gate.
    this(Endpoint at, TlsIdentity identity, ulong seed, const Content content, Records records, TicketChecker tickets, const Log log = Log.init)
    {
        this.log = log;
        this.tickets = tickets;
        saving = content.load!SavingTables.saving[0];
        auto rows = content.load!Tables;
        const plans = plansOf(content), worldRows = content.load!WorldTables;
        if (const wrong = worldRows.problem)
            throw new Exception(wrong);
        const names = content.load!EntrantTables;
        const classes = rows.classes.filter!((ref const row) => mayBeChosen(rows, row.id)).map!((ref const row) => row.id).array;
        listener = new TlsListener(at, identity, gateAlpn);
        build = content.numberOf!(MapTables, SharedRows);
        GateRules gateRules = {build: build};
        const clock = Clock.started;
        gate = new Gate(gateRules, &check, () => clock.seconds);
        characters = new Characters(records, highest, saving, log, content.load!RatingTables.ratingRules[0]);
        everybody = new Whereabouts(new AreaMaker(new Rules(rows), build, plans, seed, opponentsOf(content.load!MindTables, new Rules(rows)), gatesOf(content), new const ItemRules(content.load!ItemTables, new const ForgeRules(content.load!ForgeTables)),
            content.load!HonourRows, content.load!LevelRows), characters, Entrants(classes, names.reservedNames, names.itemLooks), content.load!PartyTables.partyRules[0], worldRows);
    }

    ushort port() const
    {
        return listener.port;
    }

    size_t connections() const
    {
        return gate.count;
    }

    LinesState lines() const
    {
        return gate.lines;
    }

    size_t running() const
    {
        return everybody.count;
    }

    /// Call it 60 times a second.
    void step(double now)
    {
        this.now = now;
        uint came;
        foreach (_; 0 .. gate.rules.askingAtOnce)
        {
            auto link = came < gate.rules.comingAtOnce ? listener.receive() : null;
            if (!link)
                break;
            came += gate.connected(link);
        }
        const events = gate.poll(now, &everybody.tickOf);
        if (!failed)
            try
                everybody.step(gate, events, now);
            catch (StoreException problem)      // nothing can be saved any more, so nobody plays on
            {
                log.error!"the server ends: %s"(problem.msg);
                failed = true;
                close();
            }
        gate.flush();
        if (!over && mayEnd)
        {
            over = true;
            foreach (request; characters.open)
                if (const loss = lossOf(request))
                    log.error!"not known to be saved: %s"(loss);
        }
    }

    /// The server ends: everybody is told, and nobody new comes. Go on calling step until it is over.
    void close()
    {
        gate.close();
        listener.close();
        if (!(closedAt <= now))
            closedAt = now;
    }

    /// After close: everything is saved, or stopMs have passed. Each change without an answer is in the log: it may be saved or not.
    bool isOver() const
    {
        return over;
    }

    /// It ends by itself, since nothing can be saved any more.
    bool hasFailed() const
    {
        return failed;
    }

    private bool mayEnd() const
    {
        const since = now - closedAt;       // before close it compares as false
        return since >= lastWords && (failed || characters.open.empty || since * 1000 >= saving.stopMs);
    }

    private Admission check(const(ubyte)[] ticket)
    {
        ulong account;
        final switch (tickets.use(ticket, unixMs, account))
        {
        case TicketFault.none:
            return Admission(true, account);
        case TicketFault.bad:
            return Admission(false, 0, RefusedReason.badTicket);
        case TicketFault.old:
            return Admission(false, 0, RefusedReason.oldTicket);
        }
    }
}
