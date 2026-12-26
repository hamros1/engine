/// Power from health lost, when the maximums of those who are hit have no common measure. Whole points of ordinary fights are in strain.d.
module engine.apps.studio.test.powercounting;

import engine.apps.studio.test.livingweapon : duel;
import engine.assets.content : Content;
import engine.core.math : Vec3;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.missionrows : MissionTables;
import engine.game.rules : Rules;
import engine.game.talks : MissionId;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : canFind, countUntil, filter, map;
import std.array : array;
import std.conv : text;
import std.numeric : gcd;

private enum melee = ClassId(3), caster = ClassId(4), narai = ClassId(13), shell = ClassId(15);
private enum one = UnitId(1);

private long together(const long[] healths)
{
    long all = 1;
    foreach (health; healths)
        all *= health / gcd(all, health);
    return all;
}

unittest // Every maximum of today, from the real rows. The worst that one fight can bring together still fits, so that today no fraction is ever dropped.
{
    const content = Content.named("../..", "free");
    const rules = new Rules(content.load!Tables);
    auto world = new World(rules, buildCollision(content.at.load!MapTables), rules.tables.matchModes[0].id, 1);
    long healthOf(ClassId class_, const SpellId[] given)
    {
        return cast(int) world.unit(world.spawn(class_, 80, 1, Body(Vec3(0, -3, 0)), given)).stat(Stat.maxHealth);
    }

    // Body 6, 5, 4 and 3, and each of them with Short Life
    const vow = rules.tables.spells[content.namesIn("spells").countUntil("short_life_vow")].id;
    long[] players;
    foreach (id; 3 .. 13)
        foreach (given; [null, [vow]])
        {
            const health = healthOf(ClassId(id), given);
            if (!players.canFind(health))
                players ~= health;
        }
    foreach (health; [480_000, 450_000, 420_000, 390_000, 432_000, 405_000, 378_000, 351_000])
        assert(players.canFind(health), text(players));
    assert(players.length == 8 && together(players) == 5_896_800_000);        // 2^8 x 3^4 x 5^5 x 7 x 13

    // The robbers of the oil cart, for one, for two and for three: 450,000 and 480,000, times 0.6, 0.6 and 1.4. They all divide the same number
    const missions = content.load!MissionTables;
    long[] robbers;
    foreach (ref size; missions.sizes)
        foreach (ref row; missions.units)
            if (row.mission == size.mission && row.side)
            {
                const class_ = missions.people[missions.people.countUntil!(person => person.id == row.person)].class_;
                if (class_ != narai)
                    robbers ~= healthOf(class_, [size.spell]);
            }
    assert(robbers == [270_000, 288_000, 270_000, 288_000, 630_000, 672_000], text(robbers));
    assert(together(players ~ robbers) == 5_896_800_000);

    // Narai with one, two or three against him, in each form, and his shell, which gets only what the number gives
    const book = missions.units.filter!(row => missions.people.canFind!(person => person.id == row.person && person.class_ == narai)).map!(row => row.mission).array[0];
    const(SpellId)[][] sizes = [null], forms = [null];
    foreach (ref row; missions.sizes)
        if (row.mission == book)
            sizes ~= [row.spell];
    foreach (ref row; missions.forms)
        if (row.mission == book && row.spell)
            forms ~= [row.spell];
    assert(sizes.length == 3 && forms.length == 3);
    long worst;
    foreach (size; sizes)
        foreach (form; forms)
        {
            const all = together(players ~ healthOf(narai, size ~ form) ~ healthOf(shell, size));
            if (all > worst)
                worst = all;
        }
    // Three against his True Form: 1,800,000 x 1.15 x 2.9 is a hair under 6,003,000, so 6,002,999 = 67 x 89,597. The shell has 200,000 x 2.9 = 580,000 = 2^5 x 5^4 x 29.
    // 5,896,800,000 x 29 x 6,002,999. The most that fits is half of a long, 4.6 x 10^18
    assert(worst == 1_026_556_050_592_800_000, text(worst));
    assert(worst < long.max / 2);
}

unittest // Six opponents, each with a prime for a maximum: three of them already make 10^18. It counts on, and nobody can see the difference.
{
    auto world = duel(melee, 1, caster);
    foreach (_; 0 .. 5)
        world.spawn(caster, 80, 1, world.unit(UnitId(2)).body_);
    static immutable int[6] healths = [1_000_003, 999_983, 999_979, 999_961, 999_959, 999_953];
    auto pool = &world.unit(one).powers[Power.strain];
    *pool = PowerPool.init;
    uint dropped;
    double exact = 0;
    // 1,000 x 94 / 1,000,000 is 0.094 of a point with a Spirit of 4. 1,020 blows, 170 for each of the six, are 95.88
    foreach (i; 0 .. 1020)
    {
        auto victim = &world.units[1 + i % 6];
        victim.stats[Stat.maxHealth] = healths[i % 6];
        victim.health = 400_000;
        const before = pool.divisor;
        Hit hit = {source: one, target: victim.id, amount: 1000, schools: Schools(School.nature)};
        apply(world, hit);
        victim.auras = null;
        exact += 94_000.0 * powerUnit / healths[i % 6];
        dropped += pool.divisor < before;
        assert(pool.divisor > 0 && pool.remainder >= 0 && pool.remainder < pool.divisor);
        assert(exact - pool.parts < dropped + 1.01 && exact - pool.parts > -0.01, text(i, " ", exact, " ", pool.parts, " ", dropped));
    }
    // Three primes fit and the fourth does not, so after every third blow what is left goes: 339 times, and never a whole part
    assert(dropped == 339, text(dropped));
    assert(pool.whole == 95);
    assert(exact - pool.parts < 340);          // of 180,000 for one point
}

unittest // The totals of today count as they always have: the fraction is kept through all eight, and comes out even.
{
    auto world = duel(melee, 1, caster);
    foreach (_; 0 .. 7)
        world.spawn(caster, 80, 1, world.unit(UnitId(2)).body_);
    static immutable int[8] healths = [480_000, 450_000, 420_000, 390_000, 432_000, 405_000, 378_000, 351_000];
    auto pool = &world.unit(one).powers[Power.strain];
    *pool = PowerPool.init;
    // Each loses a hundredth ten times, 0.94 of a point each time: 80 x 0.94 = 75.2 points, without a rest
    foreach (i; 0 .. 80)
    {
        auto victim = &world.units[1 + i % 8];
        victim.stats[Stat.maxHealth] = healths[i % 8];
        victim.health = 300_000;
        Hit hit = {source: one, target: victim.id, amount: healths[i % 8] / 100, schools: Schools(School.nature)};
        apply(world, hit);
    }
    assert(pool.parts == 752 * powerUnit / 10 && pool.remainder == 0, text(pool.parts, " ", pool.remainder));
    // One point of damage to each in turn: 94 x 180,000 / health parts, 35.25 for the first. Together 330.43
    foreach (i; 0 .. 8)
    {
        auto victim = &world.units[1 + i];
        Hit hit = {source: one, target: victim.id, amount: 1, schools: Schools(School.nature)};
        apply(world, hit);
    }
    assert(pool.parts == 752 * powerUnit / 10 + 330, text(pool.parts));
    assert(pool.divisor > 1);
}
