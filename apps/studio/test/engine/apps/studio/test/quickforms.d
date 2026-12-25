/// What the review of the quick forms found: a blow that kills, one that is sent back, the whip, the sweeps, and what counts as a Strike. PLANS.md, section 49.
module engine.apps.studio.test.quickforms;

import engine.apps.studio.test.fillers : Case, cases, drain, until;
import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.tooltips : tipsOf;
import engine.core.math : Vec3;
import engine.core.time : Ticks;
import engine.game.cast_ : whyNot;
import engine.game.defs;
import engine.game.events;
import engine.game.forms : current, isStandIn;
import engine.game.launch : trigger;
import engine.game.step : StopAttack;
import engine.game.unit;
import engine.game.uses : restoreUse;
import std.algorithm : canFind, countUntil, filter;
import std.array : array;
import std.conv : text;

private enum one = UnitId(1), two = UnitId(2);
private enum slash = SpellId(53), rend = SpellId(54), strike = SpellId(94), elbow = SpellId(451), jab = SpellId(452), lash = SpellId(456);

unittest // The blow that kills brings the ultimate closer too
{
    foreach (ref c; cases)
    {
        auto w = duel(ClassId(c.class_), 3, ClassId(3));
        drain(w, c);
        w.unit(two).health = 100;
        w.unit(one).cooldowns = [Cooldown(c.ultimate, w.now + Ticks(1000))];
        const at = w.now;
        play(w, 1, use(one, c.heavy.value), order(one, StopAttack()));
        while (w.unit(two).alive && (w.now - at).count < 40)
            play(w, 1);
        assert(!w.unit(two).alive, text(c.light));
        assert(until(w, c.ultimate) == 1000 - 60 - (w.now - at).count, text(c.light, " ", until(w, c.ultimate)));
    }
}

unittest // Sent back, it hurts whoever used it and helps nobody: neither them nor whoever sent it back, also when that one has the same button
{
    enum turned = SpellId(442);
    foreach (ref c; cases)
        foreach (other; [10u, c.class_])
        {
            auto w = duel(ClassId(c.class_), 3, ClassId(other));
            drain(w, c);
            SpellId theirs;
            foreach (ref each; cases)
                if (each.class_ == other)
                    theirs = each.ultimate;
            trigger(w, w.unit(two), turned, two);
            w.unit(one).cooldowns = [Cooldown(c.ultimate, w.now + Ticks(1000))];
            w.unit(two).cooldowns = [Cooldown(theirs, w.now + Ticks(1000))];
            const own = w.unit(one).cooldowns[0].ends, their = w.unit(two).cooldowns[0].ends;
            const hits = play(w, 1, use(one, c.heavy.value), order(one, StopAttack())) ~ play(w, 40);
            assert(hits.canFind!(h => h.spell == c.light && h.target == one) && !hits.canFind!(h => h.spell == c.light && h.target == two), text(c.light, hits));
            assert(w.unit(one).cooldowns.canFind!(cd => cd.spell == c.ultimate && cd.ends == own), text(c.light, " ", other));
            assert(w.unit(two).cooldowns.canFind!(cd => cd.spell == theirs && cd.ends == their), text(c.light, " ", other));
        }
}

unittest // The same rule for a growth: a Slash that is sent back brings none sooner to a living weapon that sent it
{
    long grown(bool strikes)
    {
        auto w = duel(ClassId(3), 3, ClassId(3));
        trigger(w, w.unit(two), SpellId(442), two);
        w.unit(two).powers[Power.growths].parts = 0;
        const hits = play(w, 1, strikes ? use(one, slash.value) : order(one, StopAttack()), order(one, StopAttack())) ~ play(w, 40);
        assert(hits.canFind!(h => h.spell == slash && h.target == one) == strikes);
        return w.unit(two).powers[Power.growths].parts;
    }
    assert(grown(true) == grown(false) && grown(false) > 0);
}

unittest // As a whip the quick form reaches as far as Crack and nobody leaps. As a drill, and as blades, it leaps
{
    enum whip = SpellId(226), drill = SpellId(227), crack = SpellId(229), grind = SpellId(230);
    foreach (apart; [6.0f, 12.0f, 14.9f, 15.2f])
    {
        auto w = duel(ClassId(3), 3, ClassId(9));
        trigger(w, w.unit(one), whip, one);
        w.unit(two).body_.position = w.unit(one).body_.position + Vec3(apart, 0, 0);
        assert(current(w, w.unit(one), slash) == crack);
        drain(w, cases[0]);
        assert(current(w, w.unit(one), slash) == lash && isStandIn(w, w.unit(one), lash));
        const far = apart > w.rules.spell(crack).range;
        assert(whyNot(w, w.unit(one), lash, two, false) == (far ? CastFailure.outOfRange : CastFailure.none), text(apart));
        if (far)
            continue;
        w.unit(one).cooldowns = [Cooldown(SpellId(71), w.now + Ticks(1000))];
        const from = w.unit(one).body_.position;
        const hits = play(w, 1, use(one, slash.value), order(one, StopAttack())) ~ play(w, 40);
        const mine = hits.filter!(h => h.spell == lash).array;
        assert(mine.length == 1 && mine[0].amount == 5_200 && until(w, SpellId(71)) == 1000 - 60 - 41, text(apart, hits));
        assert(w.unit(one).body_.position == from);
        restoreUse(w.unit(one), w.rules.spell(slash));
        assert(current(w, w.unit(one), slash) == crack);
    }
    auto w = duel(ClassId(3), 3, ClassId(9));
    trigger(w, w.unit(one), drill, one);
    assert(current(w, w.unit(one), slash) == grind);
    drain(w, cases[0]);
    assert(current(w, w.unit(one), slash) == elbow);
    const a = w.rules.spell(elbow), b = w.rules.spell(lash);
    assert(a.schools == b.schools && a.defense == b.defense && a.globalCooldownMs == b.globalCooldownMs && !b.cost && !b.takesUses);
}

unittest // Each text names the ultimate that is on the button, whatever a talent has made of it
{
    import engine.apps.studio.screen : looksOf;
    import engine.apps.studio.tables : LookTables;
    import engine.assets.content : Content;
    const looks = looksOf(Content.named("../..", "free").load!LookTables);
    foreach (ref c; cases)
    {
        auto w = duel(ClassId(c.class_), 3, ClassId(3));
        auto tips = tipsOf(w);
        drain(w, c);
        const tip = tips.buttonTooltip(w, one, c.heavy).description;
        if (tip.canFind("your ultimate"))
            continue;
        assert(tip.canFind("brings " ~ looks.spell(c.ultimate).title ~ " 1 second closer"), tip);
        foreach (ref spell; w.rules.tables.spells)      // Last Bite has a cooldown of its own and comes no closer
            if (spell.formOf == c.ultimate && !spell.flags.has(SpellFlag.ownCooldown))
                assert(looks.spell(spell.id).title == looks.spell(c.ultimate).title, text(spell.id));
    }
}

unittest // A sweep of the global cooldown begins full each time. Stop one of 1.5 s, start one of 1 s: all of that second is still to come
{
    import engine.apps.studio.screen : hudOf, looksOf;
    import engine.apps.studio.tables : barOf, LookTables;
    import engine.assets.content : Content;
    import engine.client.models : Models, PlateChoice;
    const content = Content.named("../..", "free");
    const rows = content.load!LookTables;
    auto w = duel(ClassId(3), 1, ClassId(4));
    auto models = new Models(looksOf(rows), hudOf(rows, content).colourNames, tipsOf(w), w);
    const bar = barOf(rows, ClassId(3));
    float[2] sweep(size_t place)        // what is left, and of how much
    {
        const slot = models.view(w, one, two, UnitId.init, bar, PlateChoice(false)).slots[place];
        return [slot.cooldownLeft, slot.cooldownTotal];
    }
    const slashAt = bar[].countUntil(slash), rendAt = bar[].countUntil(rend);
    w.unit(one).globalCooldownEnds = w.now + Ticks(90);
    assert(sweep(slashAt) == [1.5f, 1.5f]);
    w.unit(one).globalCooldownEnds = w.now + Ticks(60);
    assert(sweep(slashAt) == [1f, 1f], text(sweep(slashAt)));
    // One of a button's own goes on when it is brought closer. Made ready, and then a shorter one: that begins full
    w.unit(one).globalCooldownEnds = w.now;
    w.unit(one).cooldowns = [Cooldown(rend, w.now + Ticks(600))];
    assert(sweep(rendAt) == [10f, 10f]);
    w.unit(one).cooldowns[0].ends = w.now + Ticks(540);
    assert(sweep(rendAt) == [9f, 10f]);
    w.unit(one).cooldowns[0].ends = w.now;
    assert(sweep(rendAt)[0] == 0);
    w.unit(one).cooldowns[0].ends = w.now + Ticks(300);
    assert(sweep(rendAt) == [5f, 5f]);
}

unittest // A Piston Jab counts as a Strike: as the third it goes off for 8,000 x 1.04, and it neither spends nor gives back a use
{
    enum third = SpellId(180);
    auto w = duel(ClassId(5), 3, ClassId(3));
    foreach (n; 0 .. 2)
        assert(!play(w, 60, use(one, strike.value), order(one, StopAttack())).canFind!(h => h.spell == third));
    drain(w, cases[1]);
    const before = w.unit(one).uses[strike];
    const hits = play(w, 60, use(one, strike.value), order(one, StopAttack())).filter!(h => h.spell).array;
    assert(hits.length == 2 && hits[0].spell == jab && hits[0].amount == 5_200 && hits[1].spell == third && hits[1].amount == 8_320, text(hits));
    assert(w.unit(one).uses[strike] == before);
}

unittest // One in four lights Pile Bunker, which then needs no wind-up: 35,000 x 1.04
{
    enum chambered = SpellId(384), bunker = SpellId(213), loaded = SpellId(385);
    int lit;
    foreach (seed; 1 .. 201)
    {
        auto w = duel(ClassId(5), seed, ClassId(3));
        drain(w, cases[1]);
        play(w, 20, use(one, strike.value), order(one, StopAttack()));
        if (!w.unit(one).auras.canFind!(a => a.spell == chambered))
            continue;
        assert(current(w, w.unit(one), bunker) == loaded);
        play(w, 40);
        const hits = play(w, 2, use(one, bunker.value), order(one, StopAttack())).filter!(h => h.spell).array;
        assert(hits.length == 1 && hits[0].spell == loaded && hits[0].amount == 36_400, text(hits));
        assert(w.unit(one).uses[strike].count == 0);
        lit++;
    }
    assert(lit > 30 && lit < 70, text(lit));        // 50 of 200, and six more or less is what luck does
}

unittest // Awakened it fires the three shells of a Strike, 5,000 x 1.04 each
{
    enum awakened = SpellId(403), shells = SpellId(413);
    foreach (empty; [false, true])
    {
        auto w = duel(ClassId(5), 3, ClassId(3));
        trigger(w, w.unit(one), awakened, one);
        if (empty)
            drain(w, cases[1]);
        const hits = play(w, 50, use(one, strike.value), order(one, StopAttack())).filter!(h => h.spell).array;
        assert(hits[0].spell == (empty ? jab : strike) && hits.filter!(h => h.amount == 5_200 && h.spell != jab).array.length == 3, text(hits));
    }
}

unittest // Awakened Slash leaps 12 yards, and with no use left so does Elbow Blade, whatever the shape. Nobody loses the button at 10 yards. Without the Awakening it leaps 8
{
    enum whip = SpellId(226), awakening = SpellId(400), awakened = SpellId(410);
    foreach (shaped; [false, true])
        foreach (high; [false, true])
        {
            if (shaped && !high)
                continue;           // that is the lash, and does not leap
            foreach (apart; [7.9f, 10.0f, 11.9f, 12.1f])
            {
                auto w = duel(ClassId(3), 3, ClassId(9));
                if (shaped)
                    trigger(w, w.unit(one), whip, one);
                if (high)
                    trigger(w, w.unit(one), awakening, one);
                w.unit(two).body_.position = w.unit(one).body_.position + Vec3(apart, 0, 0);
                assert(current(w, w.unit(one), slash) == (high ? awakened : slash));
                const full = whyNot(w, w.unit(one), high ? awakened : slash, two, false);
                drain(w, cases[0]);
                assert(current(w, w.unit(one), slash) == elbow);
                const reaches = apart < (high ? 12 : 8);
                assert(whyNot(w, w.unit(one), elbow, two, false) == (reaches ? CastFailure.none : CastFailure.outOfRange), text(high, apart));
                assert(whyNot(w, w.unit(one), elbow, two, false) == full, text(high, apart, full));
                const tip = tipsOf(w).buttonTooltip(w, one, elbow).description;
                assert(tip.canFind(high ? "up to 12 yards" : "up to 8 yards"), tip);
                if (!reaches)
                    continue;
                const hits = play(w, 1, use(one, slash.value), order(one, StopAttack())) ~ play(w, 40);
                assert(hits.canFind!(h => h.spell == elbow && h.target == two), text(high, apart, hits));
                const gap = w.unit(two).body_.position.x - w.unit(one).body_.position.x;
                assert(gap > 2.5 && gap < 3.5, text(high, apart, gap));       // it leaps to 3 yards
            }
        }
}

unittest // What brands set off must end there: no proc, aura that gathers, or place that echoes or is lit may answer to its tag. A tag that only modifiers name is fine
{
    import engine.assets.content : Content;
    import engine.game.rules : Rules, RulesException;
    import std.exception : collectExceptionMsg;

    enum mark = SpellId(129);           // set off by Black Ward
    foreach (mode; ["as it is", "proc", "gathers", "echoes", "litBy"])
    {
        auto tables = Content.named("../..", "free").load!Tables;
        const(TagId)[] tags;
        if (mode == "proc")
            tags = tables.procs.filter!(row => row.tags.length).front.tags;
        if (mode == "gathers")
            tags = tables.effects.filter!(row => row.aura == AuraKind.gathers).front.affects;
        if (mode == "echoes")
            tags = tables.zones.filter!(row => row.echoes.length).front.echoes;
        if (mode == "litBy")
            tags = tables.zones.filter!(row => row.litBy.length).front.litBy;
        assert((mode == "as it is") == !tags.length);
        foreach (ref row; tables.spells)
            if (row.id == mark)
                row.tags = row.tags.dup ~ tags.dup;
        const said = collectExceptionMsg!RulesException(new Rules(tables));
        assert(mode == "as it is" ? said is null : said.canFind("triggerSpell must end there"), text(mode, ": ", said));
    }
}
