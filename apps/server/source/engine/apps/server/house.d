/// The gate and the areas behind one address, with development tickets.
module engine.apps.server.house;

import engine.assets.content : Content;
import engine.core.hash : stableHash;
import engine.core.random : Random;
import engine.game.defs : ClassDef, ClassId, DiminishingGroupDef, PowerDef, SpellDef, SpellTagDef, Tables;
import engine.game.mapdata : buildCollision, MapTables, standingAt;
import engine.game.encounter : EncounterMoveDef, EncounterPhaseDef, EncounterRageDef;
import engine.game.minds : mindOf;
import engine.game.practice : PracticeDef, PracticeMoveDef;
import engine.game.rules : Rules;
import engine.net : Endpoint, gateAlpn, TlsIdentity, TlsListener;
import engine.protocol.messages : RefusedReason;
import engine.server.areamaker : AreaMaker;
import engine.server.arearows : AreaEntry, AreaPlan, AreaTables;
import engine.server.characters : Characters;
import engine.server.characters.memory : Memory;
import engine.server.computers : Opponent;
import engine.server.gate : Admission, Gate, GateRules;
import engine.server.people : PeopleTables;
import engine.server.whereabouts : Whereabouts;
import std.algorithm : all, any, countUntil, find, findSplit, map;
import std.array : array;
import std.ascii : isAlpha;

/// Every area of the rows, with its own map. Adds the text of all tables that it read.
AreaPlan[] plansOf(const Content content, ref string all)
{
    auto rows = content.load!AreaTables(all);
    const names = content.namesIn("maps");
    auto lives = content.load!PeopleTables(all);
    AreaPlan[] plans;
    foreach (ref area; rows.areas)
    {
        const map = names[rows.maps.countUntil!(row => row.id == area.map)];
        const places = content.at(map).load!MapTables(all);
        const kind = rows.kinds.find!(row => row.id == area.kind)[0];
        plans ~= AreaPlan(area, kind, buildCollision(places), area.starts.map!(name => standingAt(places, name)).array,
            kind.entry == AreaEntry.queue ? null : lives.on(area.map, places));
    }
    return plans;
}

/// How the computer plays each class, and each creature.
package struct MindTables
{
    PracticeDef[] practice;
    PracticeMoveDef[] practiceMoves;
    EncounterPhaseDef[] encounterPhases;
    EncounterMoveDef[] encounterMoves;
    EncounterRageDef[] encounterRages;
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

/// Who practises, for the seats that nobody takes. Rows that do not fit the rules are refused here, also those of the bosses.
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
            all ~= one(row.class_);
    return all;
}

final class House
{
    private enum ubyte highest = 80;

    private TlsListener listener;
    private Gate gate;
    private Whereabouts everybody;
    private string[] classes;
    private const Tables tables;
    private Characters characters;

    /// Only this machine can connect, since the tickets prove nothing.
    this(ushort port, TlsIdentity identity, ulong seed, const Content content)
    {
        string all;
        auto rows = content.load!Tables(all);
        const plans = plansOf(content, all);
        classes = content.namesIn("classes");
        tables = rows;
        listener = new TlsListener(Endpoint("127.0.0.1", port), identity, gateAlpn);
        gate = new Gate(GateRules.init, &check);
        characters = new Characters(new Memory, highest);
        everybody = new Whereabouts(new AreaMaker(new Rules(rows), cast(uint) stableHash(all), plans, seed, opponentsOf(content.load!MindTables, new Rules(rows))), characters);
    }

    ushort port() const
    {
        return listener.port;
    }

    size_t connections() const
    {
        return gate.count;
    }

    size_t running() const
    {
        return everybody.count;
    }

    /// Call it 60 times a second.
    void step(double now)
    {
        while (auto link = listener.receive())
            gate.connected(link);
        everybody.step(gate, gate.poll(now, &everybody.tickOf), now);
        gate.flush();
    }

    /// Tells everybody. Go on calling step for a second.
    void close()
    {
        gate.close();
        listener.close();
    }

    /// NAME/CLASS, such as Erna/mage, with a class from classes.txt. Whoever gives the same name is the same account.
    private Admission check(const(ubyte)[] ticket)
    {
        const parts = (cast(const(char)[]) ticket).findSplit("/");
        const class_ = classes.countUntil(parts[2]);
        if (parts[0].length < 2 || parts[0].length > 12 || !(cast(const(ubyte)[]) parts[0]).all!(letter => isAlpha(letter)) || class_ < 0
            || !mayBeChosen(tables, tables.classes[class_].id))
            return Admission(false, 0, RefusedReason.badTicket);
        const account = characters.accountOf(parts[0]);
        if (!account)
        {
            Admission later = {later: true};
            return later;
        }
        characters.plays(account, tables.classes[class_].id);
        return Admission(true, account);
    }
}
