/// The gate and the areas behind one address, with development tickets.
module engine.apps.server.house;

import engine.assets.content : Content;
import engine.core.hash : stableHash;
import engine.game.defs : ClassDef, ClassId, DiminishingGroupDef, PowerDef, SpellDef, SpellTagDef, Tables;
import engine.game.mapdata : buildCollision, MapTables, standingAt;
import engine.game.practice : Practice, PracticeDef, PracticeMoveDef;
import engine.game.rules : Rules;
import engine.net : Endpoint, gateAlpn, TlsIdentity, TlsListener;
import engine.protocol.messages : RefusedReason;
import engine.server.areamaker : AreaMaker;
import engine.server.arearows : AreaPlan, AreaTables;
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
            kind.ends ? null : lives.on(area.map, places));
    }
    return plans;
}

/// Who practises, for the seats that nobody takes. No creature is among them.
private struct OpponentTables
{
    PracticeDef[] practice;
    PracticeMoveDef[] practiceMoves;
    // only because the others name their rows
    ClassDef[] classes;
    PowerDef[] powers;
    SpellDef[] spells;
    SpellTagDef[] tags;
    DiminishingGroupDef[] diminishingGroups;
}

private Opponent[] opponentsOf(const Content content, const Rules rules)
{
    const rows = content.load!OpponentTables;
    Opponent one(PracticeDef row)
    {
        return Opponent(row.class_, random => new Practice(row, rows.practiceMoves, rules, random));
    }
    Opponent[] all;
    foreach (ref row; rows.practice)
        all ~= one(row);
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
        everybody = new Whereabouts(new AreaMaker(new Rules(rows), cast(uint) stableHash(all), plans, seed, opponentsOf(content, new Rules(rows))), characters);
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
        if (parts[0].length < 2 || parts[0].length > 12 || !parts[0].all!isAlpha || class_ < 0
            || tables.creatures.any!((ref const row) => row.class_ == tables.classes[class_].id))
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
