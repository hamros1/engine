/// Experience from the last blow to the message, with guests who speak to a whole server. A match of a little over four minutes gives 400 and 320 on the real rows.
module engine.server.test.levels;

import engine.core.math : Vec3;
import engine.core.time : Ticks;
import engine.game.defs : AuraKind, EffectId, SpellId, Stat;
import engine.game.rules : Rules;
import engine.game.talks : MissionId;
import engine.game.unit : Aura, AuraEffect, Body, UnitId;
import engine.game.world : World;
import engine.protocol;
import engine.server.characters : ClassLevel, Request;
import engine.server.gate : GateRules;
import engine.server.levelrows : LevelRows;
import engine.server.stillness : Stillness;
import engine.server.test.honours : Shrine;
import engine.server.test.house;
import engine.server.test.late : Late;
import engine.server.test.levelrules : levelRows, sourceNamed;
import engine.server.test.support;
import std.algorithm : find;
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

    World world() { return cast(World) house.matches.stateOf(cast(uint) house.matches.people[1].session); }

    void begin()
    {
        one.send(SeekMatch(true, 1, 1));
        other.send(SeekMatch(true, 1, 1));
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
    t.fight(240, true, true);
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

unittest // Whoever only stands there gets nothing and is told why, also with one shot in four minutes. Whoever wins against them does
{
    foreach (shot; [false, true])
    {
        auto t = Match.open;
        t.begin();
        if (shot)
            t.shoot(t.other);
        t.fight(240, true, false);
        t.end();
        assert(t.other.gained == [ExperienceGained(mage.value, false, 0, Lessened.stoodStill, null, LevelRow(1, 0, 2000), LevelRow(1, 0, 2000))]);
        assert(t.one.gained[0].experience == 400 && !t.house.characters.of(2).levels.length);
    }
}

unittest // Lost at once on purpose: 110 for a minute at the most. After about 3 s of a match that is about 5
{
    auto t = Match.open;
    t.begin();
    t.shoot(t.other);
    t.house.run(2, &t.one, &t.other);
    t.end();
    assert(t.one.gained[0].experience > 0 && t.one.gained[0].experience <= 8 && t.other.gained[0].experience == t.one.gained[0].experience, text(t.one.gained));
}

unittest // A line that breaks before the end costs nothing, and they hear of it when they come back. Whoever has been gone for 30 s has left, and gets nothing
{
    foreach (away; [5, 31])
    {
        auto t = Match.open;
        t.begin();
        t.fight(240, true, true);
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

unittest // Out of the match, and in again as far as the choice of character: that is not back. They get nothing, and yet the winner has met them
{
    foreach (chooses; [false, true])
    {
        auto t = Match.open;
        t.begin();
        t.fight(240, true, true);
        t.other.send(Goodbye(GoodbyeReason.leaving));
        t.one.send(Ping(1, 0));
        t.house.run(1, &t.one);
        Guest sits;
        if (chooses)
        {
            sits = t.house.connect();
            sits.send(Hello(protocolHash, 1, [cast(ubyte) 2]));
        }
        foreach (_; 0 .. 50)
        {
            t.one.send(Ping(1, 0));
            if (chooses)
            {
                sits.send(Ping(1, 0));
                t.house.run(1, &t.one, &sits);
            }
            else
                t.house.run(1, &t.one);
        }
        t.world.unit(second).health = 1;
        t.shoot(t.one);
        t.house.run(1, &t.one);
        assert(t.one.gained[0].experience == 400 && !t.house.memory.levels.levels(2).length);
        const met = t.house.memory.levels.met(1, [2], sourceNamed("arena").id, 24);
        assert(met.length == 1 && met[0].times == 1 && !met[0].beatMe, text(met));
    }
}

unittest // They rest in the village too, 50 for 8 hours: it is read when they come home, and every ten minutes from then on
{
    auto t = Match.open;
    t.house.memory.levels.keep(1, mage, 400, 0);
    t.house.memory.levels.keep(2, mage, 400, 0);
    t.begin();
    t.fight(40, false, false);
    t.house.memory.levels.hour += 80;           // neither is paid for this one, so their rest does not begin anew
    t.world.unit(second).health = 0;
    t.world.unit(second).alive = false;
    t.house.run(1, &t.one, &t.other);
    assert(t.one.gained[0].less == Lessened.stoodStill && t.one.gained[0].before.into == 400);
    t.home();
    t.house.run(1, &t.one, &t.other);
    assert(t.one.progress == Progress(mage.value, LevelRow(1, 400, 2000), 500) && t.other.progress.rested == 500, text(t.one.progress));

    t.house.memory.levels.hour += 16;
    foreach (_; 0 .. 60)
        t.home();                               // 660 s
    assert(t.one.progress.rested == 600 && t.other.progress.rested == 600, text(t.one.progress));
    size_t asked;
    foreach (ref request; t.house.records.asked)
        asked += request.kind == Request.Kind.levels;
    assert(asked == 4, text(asked));            // each of them once at home and once after that
}

unittest // Nothing is to be had at level 30, so nothing is said, whatever they did
{
    foreach (acts; [true, false])
    {
        auto t = Match.open;
        t.house.memory.levels.keep(1, mage, 150_000, 0);
        t.one = t.house.login(1);
        t.house.run(1, &t.one, &t.other);
        assert(t.one.progress.now == LevelRow(30));
        t.begin();
        t.fight(20, acts, true);
        t.world.unit(UnitId(t.one.area.you)).health = 1;       // logged in twice, so not always the first unit
        t.shoot(t.other);
        t.house.run(1, &t.one, &t.other);
        assert(t.one.match.phase == MatchPhase.over);
        assert(!t.one.gained.length && t.other.gained.length == 1, text(t.one.gained, t.other.gained));
    }
}

unittest // The database is away for a minute when it ends. Nobody hears of it before it is saved, and then once
{
    auto t = Match.open;
    t.begin();
    t.fight(240, true, true);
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

/// The real rows of the oil cart and of Narai, for the small mission of that test: its number is 1, and it has two forms. It takes a few seconds, so here the minute has no limit.
private LevelRows forShrine()
{
    LevelRows rows = levelRows;
    rows.sources = rows.sources.dup;
    rows.sources[4].mission = MissionId(3);
    foreach (ref row; rows.sources[5 .. $])
        row.mission = MissionId(1);
    foreach (ref row; rows.sources)
        row.mostMinute = 0;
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

/// In what way somebody spends a slice.
private enum Does { nothing, ability, walk, cast_, stunned }

private struct Spent
{
    World world;
    Stillness watch;
    EffectId stun;

    static Spent open()
    {
        auto tables = baseline;
        Spent one = {world: new World(new Rules(tables), flatGround, tables.matchModes[0].id, 1)};
        one.stun = tables.effects.find!((ref const row) => row.aura == AuraKind.stun)[0].id;
        one.world.spawn(mage, 80, 0, Body());
        return one;
    }

    /// An ability is used in the first of these steps.
    void go(Does what, uint steps)
    {
        auto unit = &world.unit(first);
        Aura held = {id: 1, caster: first, effects: [AuraEffect(stun)]};
        unit.auras = what == Does.stunned ? [held] : null;
        unit.cast_.spell = what == Does.cast_ ? SpellId(1) : SpellId.init;
        foreach (i; 0 .. steps)
        {
            world.now = world.now + Ticks(1);
            if (what == Does.ability && !i)
                unit.globalCooldownEnds = world.now + Ticks(90);
            if (what == Does.walk)
            {
                unit.body_.position.x += 0.1f;
                unit.body_.direction = Vec3(1, 0, 0);
            }
            watch.follow(world, levelRows.rules[0]);
        }
    }
}

unittest // Slices of 20 s, and an ability in a third of them. No walk counts, and no waiting before the fight
{
    enum slice = 1200;
    bool still(const Does[] each, uint steps = slice)
    {
        auto fight = Spent.open;
        foreach (what; each)
            fight.go(what, steps);
        assert(fight.watch.aliveMs(first) == each.length * steps * 1000 / 60);
        return fight.watch.stoodStill(first, levelRows.rules[0]);
    }
    with (Does)
    {
        assert(!still([ability, nothing, nothing]) && still([ability, nothing, nothing, nothing]) && !still([ability, nothing, nothing, nothing, ability, nothing]));
        assert(still([walk, walk, walk]) && still([ability, walk, walk, walk]));
        // A healer whose friends need little, and one who holds a long cast
        assert(!still([nothing, ability, nothing, nothing, ability, nothing, nothing, ability, nothing]) && !still([cast_, nothing, nothing]) && !still([nothing, cast_, cast_]));
        // Held for a minute and more: that time is not theirs
        assert(!still([ability, stunned, stunned, stunned, stunned, stunned]) && !still([stunned, stunned, stunned, ability, nothing, nothing]));
        assert(still([nothing, stunned, stunned, ability, nothing, nothing, nothing]));
        // Over in ten seconds: whoever did nothing stood still, unless they could do nothing
        assert(still([nothing], 600) && !still([ability], 600) && !still([stunned], 600) && !still([stunned, stunned, nothing], 200));
    }

    // Two minutes in which the others load the place, and nothing has moved
    auto fight = Spent.open;
    foreach (_; 0 .. 6 * slice)
        fight.watch.follow(fight.world, levelRows.rules[0]);
    fight.go(Does.ability, slice);
    assert(fight.watch.aliveMs(first) == 20_000 && !fight.watch.stoodStill(first, levelRows.rules[0]));
}
