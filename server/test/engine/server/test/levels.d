/// Experience from the last blow to the message, with guests who speak to a whole server. A match of a little over two minutes gives 400 and 320 on the real rows.
module engine.server.test.levels;

import engine.core.math : Vec3;
import engine.game.defs : Stat;
import engine.game.talks : MissionId;
import engine.game.world : World;
import engine.protocol;
import engine.server.characters : ClassLevel;
import engine.server.gate : GateRules;
import engine.server.levelrows : LevelRows;
import engine.server.stillness : Stillness;
import engine.server.test.honours : Shrine;
import engine.server.test.house;
import engine.server.test.late : Late;
import engine.server.test.levelrules : levelRows;
import engine.server.test.support;
import std.conv : text;

/// Two mages in the arena, who shoot at each other now and then, or do not.
private struct Match
{
    House house;
    Guest one, other;
    uint last;

    static Match open()
    {
        Match made;
        made.house = House.open(GateRules.init, true, levels: levelRows);
        made.house.chosen[2] = mage;
        made.one = made.house.login(1);
        made.other = made.house.login(2);
        made.house.run(1, &made.one, &made.other);
        return made;
    }

    World world() { return cast(World) house.matches.stateOf(1); }

    void begin()
    {
        one.send(SeekMatch(true));
        other.send(SeekMatch(true));
        house.run(1, &one, &other);
        assert(one.match.phase == MatchPhase.running && one.area.matchId == other.area.matchId);
    }

    void shoot(ref Guest from)
    {
        from.send(CastSpell(++last, spell("ice_lance"), cast(ushort)(3 - from.area.you), 0));
    }

    /// Ten seconds at a time. Nobody falls.
    void fight(uint seconds, bool first, bool second)
    {
        foreach (_; 0 .. seconds / 10)
        {
            if (first)
                shoot(one);
            if (second)
                shoot(other);
            foreach (i; 0 .. 10)
            {
                one.send(Ping(1, 0));
                other.send(Ping(1, 0));
                house.run(1, &one, &other);
                foreach (ref unit; world.units)
                    unit.health = cast(int) unit.stat(Stat.maxHealth);
            }
        }
    }

    /// The first one's shot is the last.
    void end()
    {
        world.unit(second).health = 1;
        shoot(one);
        house.run(1, &one, &other);
        assert(one.match.phase == MatchPhase.over);
    }

    void home()
    {
        foreach (_; 0 .. 11)
        {
            one.send(Ping(1, 0));
            other.send(Ping(1, 0));
            house.run(1, &one, &other);
        }
    }
}

unittest // Both hear at the beginning where they stand, then what the match gave, once, and where they stand now. No unit knows of it
{
    auto t = Match.open;
    assert(t.one.progress == Progress(mage.value, LevelRow(1, 0, 2000)) && t.one.got(Opcode.progress) == 1);
    t.begin();
    t.fight(120, true, true);
    assert(!t.one.gained.length);
    t.end();
    assert(t.one.gained == [ExperienceGained(mage.value, true, 400, Lessened.none, null, LevelRow(1, 0, 2000), LevelRow(1, 400, 2000))], text(t.one.gained));
    assert(t.other.gained == [ExperienceGained(mage.value, false, 320, Lessened.none, null, LevelRow(1, 0, 2000), LevelRow(1, 320, 2000))], text(t.other.gained));
    assert(t.one.progress == Progress(mage.value, LevelRow(1, 400, 2000)) && t.other.progress.now.into == 320);
    t.home();
    assert(t.one.gained.length == 1 && t.house.characters.of(1).levels == [ClassLevel(mage, 400)] && t.house.characters.of(1).level == 80);

    // Another class is at its beginning
    t.house.chosen[1] = rogue;
    t.one = t.house.login(1);
    t.house.run(1, &t.one, &t.other);
    assert(t.one.progress == Progress(rogue.value, LevelRow(1, 0, 2000)) && !t.one.gained.length);
}

unittest // Whoever only stands there gets nothing and is told why, also with one shot in two minutes. Whoever wins against them does
{
    foreach (shot; [false, true])
    {
        auto t = Match.open;
        t.begin();
        if (shot)
            t.shoot(t.other);
        t.fight(120, true, false);
        t.end();
        assert(t.other.gained == [ExperienceGained(mage.value, false, 0, Lessened.stoodStill, null, LevelRow(1, 0, 2000), LevelRow(1, 0, 2000))]);
        assert(t.one.gained[0].experience == 400 && !t.house.characters.of(2).levels.length);
    }
}

unittest // Lost at once on purpose: 200 for a minute at the most. After about 3 s of a match that is about 10
{
    auto t = Match.open;
    t.begin();
    t.shoot(t.other);
    t.house.run(2, &t.one, &t.other);
    t.end();
    assert(t.one.gained[0].experience > 0 && t.one.gained[0].experience <= 15 && t.other.gained[0].experience == t.one.gained[0].experience, text(t.one.gained));
}

unittest // A line that breaks before the end costs nothing, and they hear of it when they come back. Whoever has been gone for 30 s has left, and gets nothing
{
    foreach (away; [5, 31])
    {
        auto t = Match.open;
        t.begin();
        t.fight(120, true, true);
        t.other.send(Goodbye(GoodbyeReason.leaving));
        foreach (_; 0 .. away)
        {
            t.one.send(Ping(1, 0));
            t.house.run(1, &t.one);
        }
        t.world.unit(second).health = 1;
        t.shoot(t.one);
        t.house.run(1, &t.one);
        assert(t.one.gained[0].experience == 400);
        t.other = t.house.login(2);
        t.house.run(1, &t.one, &t.other);
        if (away == 5)
            assert(t.other.gained.length == 1 && t.other.gained[0].experience == 320 && t.other.progress.now.into == 320);
        else
            assert(!t.other.gained.length && !t.house.characters.of(2).levels.length);
    }
}

unittest // The database is away for a minute when it ends. Nobody hears of it before it is saved, and then once
{
    auto t = Match.open;
    t.begin();
    t.fight(120, true, true);
    auto records = cast(Late) t.house.records;
    records.gone = true;
    t.end();
    t.home();
    foreach (_; 0 .. 5)
        t.home();
    assert(!t.one.gained.length && t.one.progress.now.into == 0);
    records.gone = false;
    t.home();
    assert(t.one.gained.length == 1 && t.other.gained.length == 1 && t.one.progress.now.into == 400 && t.house.characters.of(1).levels == [ClassLevel(mage, 400)]);
}

/// The real rows of the oil cart and of Narai, for the small mission of that test: its number is 1, and it has two forms.
private LevelRows forShrine()
{
    LevelRows rows = levelRows;
    rows.sources = rows.sources.dup;
    rows.sources[4].mission = MissionId(3);
    foreach (ref row; rows.sources[5 .. $])
        row.mission = MissionId(1);
    return rows;
}

unittest // A mission in forms: the first gives 500, the second 600 or its share. Whoever goes home early keeps the marks and gets no experience. Nobody walks here, so one shot in 20 s has to do
{
    auto t = Shrine.open(forShrine);
    t.come(0);
    void shoot(uint request) { t.tell(0, CastSpell(request, spell("frost_nova"), 0, 0)); }
    t.go(0, 1);
    shoot(1);
    t.wound(0, 0);
    // the enemy is there from the beginning, and somebody new is beside nobody
    assert(t.guests[0].gained == [ExperienceGained(mage.value, true, 500, Lessened.none, null, LevelRow(1, 0, 2000), LevelRow(1, 500, 2000))], text(t.guests[0].gained));
    assert(t.guests[0].formsWon.length == 1);
    t.run(7);

    // One phase of three, and then the one who is alone falls: 600 / 3
    t.go(0, 2);
    shoot(2);
    t.wound(0, 50);
    auto world = cast(World) t.house.matches.stateOf(1);
    world.unit(first).health = 0;
    world.unit(first).alive = false;
    t.run(1);
    assert(t.guests[0].mission.outcome != MissionOutcome.won && t.guests[0].gained.length == 2, text(t.guests[0].mission));
    assert(t.guests[0].gained[1] == ExperienceGained(mage.value, false, 200, Lessened.none, null, LevelRow(1, 500, 2000), LevelRow(1, 700, 2000)), text(t.guests[0].gained));
    t.run(7);

    t.go(0, 2);
    shoot(3);
    t.wound(0, 50);
    t.tell(0, LeaveArea(t.guests[0].area.matchId));
    t.run(1);
    assert(!t.isOut(0) && t.guests[0].gained.length == 2 && t.row(0, 2).marks == 2);
}

unittest // Slices of 20 s. Whoever walks 10 yards in every second one and has used one ability is there. Without an ability nobody is, and being pushed about is no walk
{
    import engine.core.time : Tick, Ticks;
    import engine.game.rules : Rules;
    import engine.game.unit : Body;

    const rules = levelRows.rules[0];
    auto tables = baseline;
    bool still(bool acts, bool walks, uint slices, uint busy)
    {
        auto world = new World(new Rules(tables), flatGround, tables.matchModes[0].id, 1);
        world.spawn(mage, 80, 0, Body());
        Stillness watch;
        foreach (slice; 0 .. slices)
            foreach (i; 0 .. 1200)
            {
                auto unit = &world.unit(first);
                if (slice % busy == 0)
                    unit.body_.position.x += 0.01f;         // 12 yards in 20 s
                unit.body_.direction = walks && slice % busy == 0 ? Vec3(1, 0, 0) : Vec3.init;
                if (acts && !slice && i == 5)
                    unit.globalCooldownEnds = world.now + Ticks(90);
                watch.follow(world, rules);
            }
        assert(watch.aliveMs(first) == slices * 20_000);
        return watch.stoodStill(first, rules);
    }
    assert(!still(true, true, 6, 1) && !still(true, true, 6, 2) && still(true, true, 6, 3));
    assert(still(false, true, 6, 1) && still(true, false, 6, 1) && !still(true, false, 2, 1) && !still(true, false, 1, 1));
}
