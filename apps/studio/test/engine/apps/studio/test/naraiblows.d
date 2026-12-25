/// What nobody gets round in the forms of Narai, and what he waits for. The numbers are worked out by hand: docs/PLANS.md, section 56.
module engine.apps.studio.test.naraiblows;

import engine.apps.studio.screen : looksOf;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.livingweapon : order, play;
import engine.apps.studio.test.narai : Hunt;
import engine.assets.content : Content;
import engine.client.rings : bossOf;
import engine.client.stops : Stops;
import engine.core.math : length, normalized, Vec3;
import engine.game.auras : hasAura;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.space : isClear;
import engine.game.step;
import engine.game.unit;
import engine.game.world : World;
import engine.game.zones : layDown;
import std.algorithm : countUntil;
import std.conv : text;
import std.math : cos, PI, sin;
import std.sumtype : match;

private enum weapon = ClassId(3), healer = ClassId(6), machine = ClassId(7), shell = ClassId(15);
private enum player = UnitId(1), other = UnitId(2);
private enum uint slash = 53, strike = 94, shard = 65, pin = 61, needles = 325, spears = 322, change = 329, echoed = 613, eclipse = 614, lesson = 615;

private SpellId named(string name)
{
    const content = Content.named("../..", "free");
    return content.load!Tables.spells[content.namesIn("spells").countUntil(name)].id;
}

private bool falls(World w, uint steps, Command[] commands...)
{
    play(w, steps, commands);
    return !w.unit(player).alive;
}

unittest // Neither smoke, nor a wall of dark, nor a flash in his eyes, nor a pillar saves anybody from Red Eclipse or Last Lesson. The shadow within 6 yards does, from the first
{
    foreach (big; [eclipse, lesson])
        foreach (how; ["", "machine_smoke", "curse_domain", "machine_flash", "pillar"])
        {
            auto h = Hunt([machine, machine], 3, 1, 0, false);
            auto w = h.world;
            w.unit(h.boss).body_.position = Vec3(8, -3, 0);
            w.unit(player).body_.position = Vec3(-7, -3, 0);
            w.unit(other).body_.position = Vec3(5, -3, 0);          // 3 yards
            if (how == "pillar")
                w.unit(player).body_.position = behind(w, w.unit(h.boss), w.unit(player));
            play(w, 2);
            play(w, 100, order(h.boss, UseSpell(SpellId(big), h.boss)));
            if (how == "machine_flash")
                trigger(w, w.unit(player), named(how), h.boss);
            else if (how.length && how != "pillar")
                layDown(w, w.unit(player), named(how), player, w.unit(player).powers);
            assert(w.unit(h.boss).isCasting && w.unit(player).alive);
            assert(falls(w, 265), text(big, " ", how));             // 6 s are 360 steps
            assert(w.unit(other).alive == (big == eclipse), text(big, " ", how));
        }
}

/// A place within 25 yards of him that something stands before.
private Vec3 behind(World w, const ref Unit from, ref Unit who)
{
    foreach (far; 8 .. 25)
        foreach (turn; 0 .. 48)
        {
            who.body_.position = from.body_.position + Vec3(cos(turn * PI / 24), sin(turn * PI / 24), 0) * far;
            if (!isClear(w, from, who))
                return who.body_.position;
        }
    assert(0, "there is no pillar");
}

unittest // Camouflage does not end his Last Lesson: the cast goes on, and whoever is hidden falls
{
    auto h = Hunt([machine], 3, 1, 0, false);
    auto w = h.world;
    h.partners[$ - 1].fights = true;
    uint casts, hiddenAt;
    bool was;
    foreach (i; 0 .. 60 * 12)
    {
        if (!w.unit(player).alive)
            break;
        w.unit(player).health = cast(int) w.unit(player).stat(Stat.maxHealth);
        w.unit(player).body_.position = Vec3(-10, 3, 0);
        w.unit(h.boss).health = 90_000;
        h.step();
        const now = w.unit(h.boss).cast_.spell == SpellId(lesson);
        casts += now && !was;
        was = now;
        if (now && !hiddenAt)
            hiddenAt = i;
        if (hiddenAt && i == hiddenAt + 60)
            trigger(w, w.unit(player), named("machine_camouflage"), player);
    }
    assert(hiddenAt && casts == 1 && !w.unit(player).alive, text(casts));
}

/// Keeps so far away for so long, and gives the step in which the eclipse began. 0: it did not.
private uint begins(float yards, uint steps, out float gap)
{
    auto h = Hunt([weapon], 3, 1, 0, false);
    auto w = h.world;
    h.partners[$ - 1].fights = true;
    foreach (i; 0 .. steps)
    {
        w.unit(player).health = cast(int) w.unit(player).stat(Stat.maxHealth);
        w.unit(h.boss).health = 300_000;
        if (i < 10)
            w.unit(h.boss).body_.position = Vec3(0, 0, 0);
        const way = w.unit(player).body_.position - w.unit(h.boss).body_.position;
        w.unit(player).body_.position = w.unit(h.boss).body_.position + normalized(Vec3(way.x, way.y, 0)) * yards;
        h.step();
        gap = length(w.unit(player).body_.position - w.unit(h.boss).body_.position);
        if (w.unit(h.boss).cast_.spell == SpellId(eclipse))
            return i;
    }
    return 0;
}

unittest // He begins Red Eclipse from 22 yards on, and 10 s later anyhow, so that nobody gets past it by keeping away
{
    float near, far;
    const soon = begins(21, 60 * 30, near), late = begins(26, 60 * 30, far);
    assert(soon >= 300 && late >= soon + 540 && late <= soon + 900 && near < 22, text(soon, " ", late, " ", near));
}

unittest // From 22 yards the slowest body gets into the shadow with 1 s to see it: 22 - 6 = 16 yards are 1.96 s at 8.16 a second, and 3 s less 1 s are 2
{
    foreach (yards; [22, 25])
    {
        auto h = Hunt([ClassId(9)], 3, 1, 0, false);
        auto w = h.world;
        w.unit(h.boss).body_.position = Vec3(17, 0, 0);
        w.unit(player).body_.position = Vec3(17 - yards, 0, 0);
        play(w, 2);
        play(w, 60, order(h.boss, UseSpell(SpellId(eclipse), h.boss)));
        foreach (_; 0 .. 130)
            step(w, [order(player, Move(Vec3(1, 0, 0), 0))]);
        assert(w.unit(player).alive == (yards == 22), text(yards));
    }
}

unittest // Last Lesson waits for the end of Needle Star: the first blow is not lost in it
{
    auto h = Hunt([weapon], 3, 1, 0, false);
    auto w = h.world;
    h.partners[$ - 1].fights = true;
    foreach (_; 0 .. 5)
        h.step();
    trigger(w, w.unit(h.boss), SpellId(needles), h.boss);
    uint waited, began;
    foreach (i; 0 .. 60 * 5)
    {
        w.unit(h.boss).health = 90_000;
        w.unit(player).health = cast(int) w.unit(player).stat(Stat.maxHealth);
        h.step();
        const holds = hasAura(w, w.unit(h.boss), AuraKind.counter);
        waited += holds;
        assert(!holds || !w.unit(h.boss).isCasting);
        if (!began && w.unit(h.boss).cast_.spell == SpellId(lesson))
            began = i;
    }
    assert(waited > 90 && began && began < 60 * 3, text(waited, " ", began));
}

unittest // The armour goes back in the step in which the change goes off that says so, and he heals in that step. Whoever fells it before gets neither.
{
    auto h = Hunt([weapon], 2, 1, 0, false);
    auto w = h.world;
    h.partners[$ - 1].fights = true;
    uint came, gone, changed, healed;
    foreach (i; 0 .. 60 * 60)
    {
        if (!came && w.units.length == 3)
            came = i;
        if (came && i == came + 2690)                   // the change has to wait for the end of this
            trigger(w, w.unit(h.boss), SpellId(needles), h.boss);
        w.unit(player).health = 480_000;
        if (i == 10)
            w.unit(h.boss).health = 800_000;
        const before = w.unit(h.boss).health, there = w.units.length == 3 && w.exists(UnitId(3));
        h.step();
        foreach (ref event; w.events)
            event.match!((const CastLaunched e) { if (e.spell == SpellId(change)) changed = i; }, (const _) {});
        if (there && !w.exists(UnitId(3)))
            gone = i;
        if (w.unit(h.boss).health > before)
            healed = i;
    }
    assert(changed > came + 2750 && gone >= changed && gone <= changed + 1 && healed >= changed && healed <= changed + 1, text(changed, " ", gone, " ", healed));
}

unittest // His armour strikes the ground every 9 s, but not while his two crosses are still to strike, so there is always somewhere to stand
{
    foreach (crosses; [false, true])
    {
        auto h = Hunt([weapon], 2, 1, 0, false);
        auto w = h.world;
        h.partners[$ - 1].fights = true;
        uint strikes, came;
        foreach (i; 0 .. 60 * 25)
        {
            w.unit(player).health = 480_000;
            w.unit(player).body_.position = Vec3(-8, 0, 0);
            if (i == 10)
                w.unit(h.boss).health = 800_000;
            if (!came && w.units.length == 3)
                came = i;
            if (crosses && came && (i - came) % 200 == 0)       // they lie for 2 + 1.4 s, 204 steps
                layDown(w, w.unit(h.boss), SpellId(echoed), player, w.unit(h.boss).powers);
            h.step();
            foreach (ref event; w.events)
                event.match!((const CastLaunched e) { strikes += w.unit(e.caster).class_ == shell; }, (const _) {});
        }
        assert(crosses ? !strikes : strikes >= 2, text(crosses, " ", strikes));
    }
}

unittest // Every spec, played by the computer with 0.3 s to see, stops Last Lesson with its own buttons before its 6 s are over
{
    string missed;
    foreach (class_; 3 .. 13)
        foreach (seed; 1 .. 4)
        {
            auto h = Hunt([ClassId(class_)], 3, seed, 300);
            auto w = h.world;
            int began = -1, over = -1;
            foreach (i; 0 .. 60 * 40)
            {
                if (!w.unit(player).alive || over >= 0)
                    break;
                w.unit(player).health = cast(int) w.unit(player).stat(Stat.maxHealth);
                w.unit(h.boss).health = i < 300 ? 1_000_000 : 90_000;
                h.step();
                const now = w.unit(h.boss).cast_.spell == SpellId(lesson);
                if (now && began < 0)
                    began = i;
                if (began >= 0 && !now)
                    over = i;
            }
            if (!w.unit(player).alive || began < 0 || over < 0 || over - began >= 360)
                missed ~= text(" ", class_, "/", seed, ": ", began, " to ", over);
        }
    assert(!missed.length, missed);
}

unittest // The computer with a weapon that changes its shape has one kind in each: it strikes with the first, changes, and strikes with the second. Below a tenth of his health it keeps the last change.
{
    foreach (shape; ["living_weapon_change_shape", "living_weapon_whip", "living_weapon_drill"])
    {
        auto h = Hunt([weapon], 3, 1, 600);
        auto w = h.world;
        foreach (_; 0 .. 5)
            h.step();
        trigger(w, w.unit(player), named(shape), player);
        w.unit(player).uses[named("living_weapon_change_shape")] = Stored(1);
        h.partners[$ - 1].fights = false;
        foreach (_; 0 .. 60 * 5)                        // 300 steps, and a use comes back after 480
        {
            w.unit(h.boss).health = 200_000;
            h.step();
            assert(w.unit(player).uses[named("living_weapon_change_shape")].count >= 1, shape);
        }
        for (uint tries; w.unit(h.boss).cast_.spell != SpellId(lesson); tries++)      // he may be open, or in the middle of something
        {
            assert(tries < 600, shape);
            w.unit(h.boss).health = 200_000;
            w.unit(player).health = cast(int) w.unit(player).stat(Stat.maxHealth);
            h.step(order(h.boss, UseSpell(SpellId(lesson), h.boss)));
        }
        uint lasted;
        while (w.unit(h.boss).isCasting && lasted < 400)
        {
            h.partners[$ - 1].fights = true;            // its own mind goes on with the cast
            w.unit(h.boss).health = 90_000;
            h.step();
            lasted++;
        }
        assert(lasted < 360 && w.unit(player).alive, text(shape, " ", lasted));
    }
}

unittest // The bar of each form has only its own notches: a half, then a half and a quarter, then a half, a fifth and a twentieth
{
    foreach (i, notches; [[0.5f], [0.5f, 0.25f], [0.5f, 0.2f, 0.05f]])
    {
        auto h = Hunt([weapon], cast(ubyte)(i + 1), 1, 0, false);
        assert(bossOf(h.world, h.world.unit(h.boss), looksOf(h.rows)).notches == notches, text(i));
    }
}

unittest // A player sees two empty places, the first in the sign of the kind that struck, and that the same kind once more did nothing. A second kind ends it.
{
    auto h = Hunt([weapon], 3, 1, 0, false);
    auto w = h.world;
    const looks = looksOf(h.rows);
    Stops stops;
    void run(uint steps, Command[] commands...)
    {
        foreach (i; 0 .. steps)
        {
            step(w, i ? null : commands);
            stops.heard(w, w.events);
        }
    }
    auto seen() { return stops.viewOf(w, w.unit(h.boss), looks); }
    run(1);
    assert(!seen.most);
    run(30, order(h.boss, UseSpell(SpellId(lesson), h.boss)));
    assert(seen.most == 2 && !seen.struck.length);
    void blow(uint spell)
    {
        trigger(w, w.unit(player), SpellId(spell), h.boss);
        stops.heard(w, w.events);
        w.events = null;
    }
    blow(slash);
    run(30);
    trigger(w, w.unit(h.boss), SpellId(spears), player);       // another spell of his goes off meanwhile
    stops.heard(w, [GameEvent(CastLaunched(h.boss, SpellId(spears), player))]);
    assert(seen.struck.length == 1 && !seen.again.colour.w && seen.struck[0].colour.w == 1);
    blow(slash);
    run(6);
    assert(seen.struck.length == 1 && seen.again == seen.struck[0] && seen.sinceAgain < 0.2f);
    blow(strike);
    run(1);
    assert(!seen.most);
}
