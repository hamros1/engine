/// The three forms of Narai. The numbers are worked out by hand from the real rows: docs/PLANS.md, section 56.
module engine.apps.studio.test.narai;

import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.creature : around;
import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.rows : even;
import engine.assets.content : Content;
import engine.core.hash : stableHash;
import engine.core.math : length, Vec3;
import engine.core.random : Random;
import engine.game.auras : hasAura;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.creaturedefs;
import engine.game.defs;
import engine.game.encounter : Encounter;
import engine.game.events;
import engine.game.forms : buttonsOf;
import engine.game.helpers : EncounterHelperDef, Helpers;
import engine.game.launch : trigger;
import engine.game.lessons : learntBy, lessonOf, teethOf;
import engine.game.minds : mindOf;
import engine.game.mission : Mission;
import engine.game.missionrows : MissionTables;
import engine.game.missionforms;
import engine.game.partner : Aim, Partner;
import engine.game.perils : kindsOf;
import engine.game.rules : Rules;
import engine.game.step;
import engine.game.talks : MissionId;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, canFind, filter, map, sum;
import std.array : array;
import std.conv : text;
import std.math : PI, round;
import std.sumtype : match;

private enum narai = ClassId(13), shell = ClassId(15), weapon = ClassId(3), machine = ClassId(5), healer = ClassId(6);
private enum player = UnitId(1), boss = UnitId(2);
private enum uint slash = 53, strike = 94;                      // blades and fist
private enum uint cross = 323, crossHit = 324, taughtBlades = 603, echoed = 613, eclipse = 614, lesson = 615;
private enum uint shard = 65, pin = 61, learntBurst = 312;
private enum uint spears = 322, arms = 320, change = 329, rage = 331;

/// The hunt as an area runs it, where it takes place, with everybody played by the computer. The players come first and Narai after them.
package struct Hunt
{
    World world;
    UnitId boss;
    Encounter mind;
    Helpers helpers;
    Partner[] partners;             /// by unit
    LookTables rows;
    const(MissionFormDef) form;

    this(const ClassId[] who, ubyte order, ulong seed = 1, ushort reactMs = 0, bool played = true)
    {
        const content = Content.named("../..", "free");
        rows = content.load!LookTables;
        if (reactMs)
            foreach (ref row; rows.practice)
                row.reactMs = reactMs;
        const missions = content.load!MissionTables;
        form = formAt(formsOf(missions.forms, MissionId(2)), order);
        const rules = new Rules(even(content.load!Tables));
        world = new World(rules, buildCollision(content.at("empty_shrine").load!MapTables), rules.tables.matchModes[0].id, seed);
        foreach (i, class_; who)
        {
            world.spawn(class_, 80, 0, Body(Vec3(-3, -3 + 3.0f * i, 0), 0));
            partners ~= Partner(played, played ? mindOf(rows, class_, rules, Random(seed * 2 + 1, i)) : null);
        }
        SpellId[] given;
        foreach (ref size; missions.sizes)
            if (size.mission == MissionId(2) && size.players == who.length)
                given ~= size.spell;
        if (form.spell)
            given ~= form.spell;
        boss = world.spawn(narai, 80, 1, Body(Vec3(played ? 10 : 0, -3, 0), PI), given);
        mind = cast(Encounter) mindOf(rows, narai, rules, Random(seed));
        mind.showForm(form);
        partners ~= Partner(played, mind, Aim.turns);
    }

    void step(const Command[] more...)
    {
        helpers.update(world, boss, mind, (const EncounterHelperDef row, Body place) {
            auto who = world.spawn(row.class_, 80, 1, place, partners.length > 2 ? world.unit(boss).given[0 .. $ - (form.spell ? 1 : 0)] : null);
            partners ~= Partner(true, bringMind(row.class_));
            return who;
        }, (who) => world.leave(who));
        auto commands = more.dup;
        foreach (i, ref partner; partners)
            if (partner.fights && world.exists(UnitId(cast(uint) i + 1)))
                commands ~= partner.think(world, UnitId(cast(uint) i + 1));
        .step(world, commands);
    }

    private auto bringMind(ClassId class_) @trusted
    {
        return mindOf(rows, class_, world.rules, Random(1));
    }
}

unittest // First Form is as it was before there were others: every event and every place of two minutes against somebody who runs round it, in both phases, and not a step otherwise
{
    const rows = Content.named("../..", "free").load!LookTables;
    foreach (n, was; [4548928936067627292UL, 16441952747719401487UL])
    {
        const who = ClassId(n ? 5 : 3);
        auto w = duel(who, 1, narai);
        w.unit(player).body_.position = Vec3(-5.5f, -3, 0);
        auto partner = Partner(true, mindOf(rows, narai, w.rules, Random(1)));
        ulong all;
        foreach (now; 0 .. 60 * 120)
        {
            if (now == 60 * 50)
                w.unit(boss).health = 900_000;
            w.unit(player).health = 450_000;
            auto commands = partner.think(w, boss, player).dup ~ around(w, player, boss, 5.5f, now / 400 % 2 ? 1 : -1);
            if (now % 30 == 0)
                commands ~= order(player, StartAttack(boss));
            if (now % 6 == 0)
                commands ~= use(player, n ? 94 : 53);
            step(w, commands);
            const at = w.unit(boss).body_.position;
            all = stableHash(text(all, w.events, round(at.x * 100), round(at.y * 100), w.unit(boss).health));
        }
        assert(all == was, text("form 1 is played otherwise: ", who, " ", all));
    }
}

unittest // Health and blows: 1,800,000, 15% more, which is counted a point too low, and 30% more. Two are as hard again and strike a quarter more: 1,800,000 x 2 x 1.3. He rages after 5, 6 and 7 minutes.
{
    foreach (i, health; [1_800_000, 2_069_999, 2_340_000])
    {
        auto one = Hunt([weapon], cast(ubyte)(i + 1), 1, 0, false);
        assert(one.world.unit(boss).health == health, text(i, one.world.unit(boss).health));
        assert(one.form.rageMs == [0, 360_000, 420_000][i]);
        trigger(one.world, one.world.unit(boss), SpellId(spears), player);
        assert(480_000 - one.world.unit(player).health == [45_000, 56_250, 67_500][i]);
    }
    auto two = Hunt([weapon, weapon], 3, 1, 0, false);
    assert(two.world.unit(two.boss).health == 4_680_000);
    trigger(two.world, two.world.unit(two.boss), SpellId(spears), player);
    assert(480_000 - two.world.unit(player).health == 84_375);          // 45,000 x 1.25 x 1.5
}

private int[] blowsOn(World w, UnitId who, uint steps, uint spell, Command[] commands...)
{
    return play(w, steps, commands).filter!(hit => hit.target == who && hit.spell == SpellId(spell)).map!((ref const hit) => int(hit.amount + hit.absorbed + hit.overkill)).array;
}

/// So many blows of one kind, 45 steps apart, which is more than the 0.7 s for a tooth.
private void teach(World w, UnitId whom, int times, uint spell = slash)
{
    foreach (i; 0 .. times)
    {
        trigger(w, w.unit(player), SpellId(spell), whom);
        play(w, i + 1 < times ? 45 : 0);
    }
}

unittest // Taught Blow: four teeth in the second form and three in the third. 4 s after the last one, 240 steps, a circle of 6 yards lies under whoever taught it, and strikes after 1.5 s: 50,000 x 1.25, and x 1.5.
{
    foreach (order; [ubyte(1), ubyte(2), ubyte(3)])
        foreach (goes; [false, true])
        {
            auto hunt = Hunt([weapon], order, 1, 0, false);
            auto w = hunt.world;
            const most = order == 3 ? 3 : 4;
            assert(teethOf(w, *lessonOf(w, w.unit(boss)), SpellId(304)) == most);
            teach(w, boss, most);
            assert(learntBy(w, w.unit(boss)).stacks == most);
            play(w, 239);
            assert(!w.zones.length && learntBy(w, w.unit(boss)));
            play(w, 1);
            if (order == 1)
            {
                assert(!w.zones.length && learntBy(w, w.unit(boss)));       // the first form only knows it
                continue;
            }
            assert(w.zones.length == 1 && w.zones[0].at == w.unit(player).body_.position && !learntBy(w, w.unit(boss)));
            assert(w.rules.zone(w.zones[0].def).spell == SpellId(taughtBlades) && (w.zones[0].ends - w.now).count == 90);
            if (goes)
                w.unit(player).body_.position = w.unit(player).body_.position + Vec3(-6.1f, 0, 0);
            const hits = blowsOn(w, player, 95, taughtBlades);
            assert(hits == (goes ? [] : [order == 2 ? 62_500 : 75_000]), text(order, goes, hits));
        }
}

unittest // Another kind before the time is up breaks the ring, and nothing comes. The same kind adds no fourth tooth in the third form, nor any time.
{
    auto hunt = Hunt([weapon], 3, 1, 0, false);
    auto w = hunt.world;
    teach(w, boss, 3);
    play(w, 60);
    trigger(w, w.unit(player), SpellId(slash), boss);
    assert(learntBy(w, w.unit(boss)).stacks == 3);
    play(w, 100);
    trigger(w, w.unit(player), SpellId(strike), boss);
    assert(!learntBy(w, w.unit(boss)) && hasAura(w, w.unit(boss), AuraKind.stun));
    foreach (_; 0 .. 300)
    {
        play(w, 1);
        assert(!w.zones.length);
    }
}

unittest // Echoed Cross: 1.4 s after its cast two lines of 4 yards, and 2 s later two more between them. In the middle all four strike: 45,000 x 1.25 each. 7 yards out on the first line one does, on the second one does, and between them none.
{
    foreach (i, degrees; [-1, 0, 45, 22])
    {
        auto hunt = Hunt([weapon], 2, 1, 0, false);
        auto w = hunt.world;
        const middle = w.unit(player).body_.position;
        play(w, 151, use(boss, echoed));            // 2.5 s
        assert(w.zones.length == 4, text(w.zones.length));
        if (degrees >= 0)
        {
            import std.math : cos, sin;
            const angle = degrees * PI / 180;
            w.unit(player).body_.position = middle + Vec3(cos(angle), sin(angle), 0) * 7;
        }
        const first = blowsOn(w, player, 90, crossHit), then = blowsOn(w, player, 120, crossHit);
        assert(first == [[56_250, 56_250], [56_250], [], []][i] && then == [[56_250, 56_250], [], [56_250], []][i], text(degrees, first, then));
    }
}

unittest // Red Eclipse: a cast of 3 s, and then 400,000 x 1.5 on everybody further from him than 6 yards.
{
    foreach (yards; [5.9f, 6.1f, 20f])
    {
        auto hunt = Hunt([weapon], 3, 1, 0, false);
        auto w = hunt.world;
        w.unit(player).body_.position = w.unit(boss).body_.position + Vec3(-yards, 0, 0);
        assert(!blowsOn(w, player, 180, eclipse, use(boss, eclipse)).length && w.unit(boss).isCasting);
        const hits = blowsOn(w, player, 5, eclipse);
        assert(hits == (yards < 6 ? [] : [600_000]) && w.unit(player).alive == (yards < 6), text(yards, hits));
    }
}

unittest // Last Lesson: a cast of 6 s that everybody falls to. The same kind of attack twice does not stop it, and a second kind does.
{
    foreach (with_; [[], [slash, slash], [slash, strike]])
    {
        auto hunt = Hunt([weapon, weapon], 3, 1, 0, false);
        auto w = hunt.world;
        play(w, 60, order(hunt.boss, UseSpell(SpellId(lesson), hunt.boss)));
        assert(w.unit(hunt.boss).isCasting);
        foreach (spell; with_)
        {
            trigger(w, w.unit(player), SpellId(spell), hunt.boss);
            play(w, 50);
        }
        const stopped = with_ == [slash, strike];
        assert(w.unit(hunt.boss).isCasting == !stopped);
        play(w, 310);
        assert(w.unit(player).alive == stopped && w.unit(UnitId(2)).alive == stopped, text(with_));
    }
}

unittest // Last Lesson asks for two kinds of attack, and every spec has them among its buttons and the forms of these
{
    const content = Content.named("../..", "free");
    const rules = new Rules(content.load!Tables);
    const rows = content.load!LookTables;
    assert(rows.practice.length == 10);
    foreach (ref row; rows.practice)
    {
        SpellId[] kinds;
        const buttons = buttonsOf(rules, row.class_, 80);
        foreach (button; buttons ~ rules.tables.spells.filter!((ref const spell) => buttons.canFind(spell.formOf)).map!((ref const spell) => spell.id).array)
            foreach (kind; kindsOf(rules, button))
                if (!kinds.canFind(kind))
                    kinds ~= kind;
        assert(kinds.length >= 2, text(row.class_, kinds));
    }
}

unittest // The living weapon that heals stops Last Lesson alone, with its own buttons: Shard is a shot, and Pin, which does no damage, a burst. Neither does it by itself.
{
    foreach (with_; [[shard, pin], [pin, shard], [shard, shard], [pin]])
    {
        auto hunt = Hunt([healer], 3, 1, 0, false);
        auto w = hunt.world;
        play(w, 60, order(boss, UseSpell(SpellId(lesson), boss)));
        const health = w.unit(boss).health;
        foreach (spell; with_)
        {
            w.unit(player).powers[Power.growths].parts = 4 * powerUnit;
            const hits = play(w, 90, use(player, spell));
            assert(hits.any!(hit => hit.spell == SpellId(shard)) == (spell == shard), text(with_, hits));
        }
        assert((w.unit(boss).health == health) == !with_.canFind(shard));
        const stopped = with_.canFind(shard) && with_.canFind(pin);
        assert(w.unit(boss).isCasting == !stopped, text(with_));
        play(w, 310);
        assert(w.unit(player).alive == stopped, text(with_));
    }
}

unittest // Pin gives a tooth of burst, breaks a full ring of shots in every form, and does not stun him while the ring is not full
{
    foreach (order; [ubyte(1), ubyte(2), ubyte(3)])
    {
        auto hunt = Hunt([healer], order, 1, 0, false);
        auto w = hunt.world;
        teach(w, boss, 1, pin);
        assert(learntBy(w, w.unit(boss)).spell == SpellId(learntBurst) && learntBy(w, w.unit(boss)).stacks == 1 && !hasAura(w, w.unit(boss), AuraKind.stun));
        play(w, 60);
        teach(w, boss, 5, shard);
        play(w, 60);
        assert(learntBy(w, w.unit(boss)).stacks == (order == 3 ? 3 : 4) && !hasAura(w, w.unit(boss), AuraKind.stun), text(order));
        trigger(w, w.unit(player), SpellId(pin), boss);
        assert(!learntBy(w, w.unit(boss)) && hasAura(w, w.unit(boss), AuraKind.stun));
    }
}

unittest // The computer that heals breaks his ring with Pin, but below a tenth of his health it keeps Pin for Last Lesson, and stops that
{
    foreach (percent; [30, 9])
    {
        auto hunt = Hunt([healer], 3, 1);
        assert(pinned(hunt, percent, 60 * 30) == (percent == 30), text(percent));
    }
    foreach (seed; 1 .. 5)
    {
        auto hunt = Hunt([healer], 3, seed);
        auto w = hunt.world;
        pinned(hunt, 9, 60 * 5);
        bool began, over;
        foreach (_; 0 .. 60 * 30)
        {
            w.unit(player).health = cast(int) w.unit(player).stat(Stat.maxHealth);
            w.unit(boss).health = 90_000;
            hunt.step();
            const now = w.unit(boss).cast_.spell == SpellId(lesson);
            began |= now;
            over |= began && !now;
            assert(w.unit(player).alive, text(seed));
        }
        assert(over, text(seed));
    }
}

/// Both fight, with so much of his health in every step and the player at full health. Does it use Pin?
private bool pinned(ref Hunt hunt, int percent, uint steps)
{
    auto w = hunt.world;
    bool used;
    foreach (_; 0 .. steps)
    {
        w.unit(player).health = cast(int) w.unit(player).stat(Stat.maxHealth);
        w.unit(boss).health = cast(int) w.unit(boss).stat(Stat.maxHealth) / 100 * percent;
        hunt.step();
        foreach (ref event; w.events)
            event.match!((const CastLaunched go) { used |= go.spell == SpellId(pin); }, (const _) {});
    }
    return used;
}

/// He fights and the player only stands there, with full health in every step.
private SpellId[] usedBy(ref Hunt hunt, uint steps)
{
    SpellId[] used;
    hunt.partners[1].fights = true;
    foreach (_; 0 .. steps)
    {
        hunt.world.unit(player).health = 480_000;
        hunt.step();
        foreach (ref event; hunt.world.events)
            event.match!((const CastLaunched go) { if (go.caster == boss) used ~= go.spell; }, (const _) {});
    }
    return used;
}

unittest // At half of his health his armour gets up beside him, with 200,000 health. After 30 s, 1,800 steps, he goes back into it and gets a tenth of 2,069,999 back. In the first form it stays where it is.
{
    foreach (order; [ubyte(1), ubyte(2)])
        foreach (felled; [false, true])
        {
            auto hunt = Hunt([weapon], order, 1, 0, false);
            auto w = hunt.world;
            usedBy(hunt, 10);
            w.unit(boss).health = 800_000;
            usedBy(hunt, 200);                     // 3 s of change, and out of it
            if (order == 1)
            {
                assert(w.units.length == 2);
                break;
            }
            assert(w.units.length == 3);
            const helper = UnitId(3);
            assert(w.unit(helper).class_ == shell && w.unit(helper).side == 1 && w.unit(helper).health == 200_000 && w.unit(helper).helps == boss);
            assert(!lessonOf(w, w.unit(helper)));
            if (felled)
            {
                w.unit(helper).health = 1;
                trigger(w, w.unit(player), SpellId(slash), helper);
                w.unit(player).body_.position = w.unit(helper).body_.position + Vec3(-2, 0, 0);
                trigger(w, w.unit(player), SpellId(slash), helper);
                assert(!w.unit(helper).alive);
            }
            const before = w.unit(boss).health;
            const used = usedBy(hunt, 1900);
            assert(used.canFind(SpellId(change)) == !felled);
            assert(w.unit(boss).health - before == (felled ? 0 : 206_999), text(felled, w.unit(boss).health - before));
            assert(w.exists(helper) == felled);
        }
}

unittest // Below a quarter the second form crosses twice, and the third does from a fifth on. Only the third has Red Eclipse and Last Lesson, and that once.
{
    foreach (order; [ubyte(1), ubyte(2), ubyte(3)])
        foreach (percent; [24, 19, 4])
        {
            auto hunt = Hunt([weapon], order, 1, 0, false);
            auto w = hunt.world;
            usedBy(hunt, 5);
            const most = cast(int) w.unit(boss).stat(Stat.maxHealth);
            w.unit(boss).health = most / 100 * percent;
            hunt.partners[0].fights = false;
            const used = usedBy(hunt, 60 * 45);
            bool has(uint spell) { return used.canFind(SpellId(spell)); }
            if (order == 3 && percent == 4)        // it is the first that he does, and nobody stops it
            {
                assert(used == [SpellId(lesson)] && !w.unit(player).alive, text(used));
                continue;
            }
            const echoes = order == 2 || order == 3 && percent < 20;
            assert(has(echoed) == echoes && has(cross) == !echoes, text(order, percent, used));
            assert(has(eclipse) == (order == 3 && percent < 20) && !has(rage));
            assert(!has(lesson));
        }
}

unittest // He is not at it again when his Last Lesson was stopped
{
    auto hunt = Hunt([weapon], 3, 1, 0, false);
    auto w = hunt.world;
    usedBy(hunt, 5);
    w.unit(boss).health = 90_000;
    int began;
    bool casts;
    hunt.partners[1].fights = true;
    foreach (i; 0 .. 60 * 30)
    {
        w.unit(player).health = 480_000;
        w.unit(boss).health = 90_000;
        hunt.step();
        const now = w.unit(boss).cast_.spell == SpellId(lesson);
        began += now && !casts;
        casts = now;
        if (now && i % 50 == 0)
        {
            w.unit(player).body_.position = w.unit(boss).body_.position + Vec3(-3, 0, 0);
            trigger(w, w.unit(player), SpellId(slash), boss);
            trigger(w, w.unit(player), SpellId(strike), boss);
        }
    }
    assert(began == 1 && w.unit(player).alive, text(began));
}
