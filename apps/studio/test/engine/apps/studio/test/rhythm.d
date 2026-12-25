/// Stack ownership, timing and stored uses on the rows loaded by Studio.
module engine.apps.studio.test.rhythm;

import engine.apps.studio.test.livingweapon : duel, play, order, use;
import engine.apps.studio.test.online : ofSpells, Pair;
import engine.apps.studio.test.rows : castMs, castSteps, cooldownSteps, growthsLeft, stepsOf;
import engine.apps.studio.test.tooltips : castLine, tipsOf;
import engine.client.view.visuals : Kind;
import engine.core.input : Key;
import engine.core.math : Vec3;
import engine.core.random : Random;
import engine.core.time : Tick, Ticks;
import engine.game.auras : removeAuras;
import engine.game.cast_ : cooldownEnds, timesOf, whyNot;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : launch, trigger;
import engine.game.step;
import engine.game.unit;
import engine.game.uses : spendUse, stored, restoreUse;
import engine.game.world : World;
import engine.uimodel.views : Glow;
import std.algorithm : any, count, canFind, filter;
import std.array : array;
import std.sumtype : match;

private enum melee = ClassId(3), caster = ClassId(4);
private enum first = UnitId(1), other = UnitId(2);
private enum slash = SpellId(53), rend = SpellId(54), impale = SpellId(55), infest = SpellId(58),
    beam = SpellId(59), shard = SpellId(65), instant = SpellId(228), fast = SpellId(67);

private Aura on(World w, UnitId unit, SpellId spell, UnitId source = first)
{
    foreach (a; w.unit(unit).auras)
        if (a.spell == spell && a.caster == source)
            return a;
    return Aura.init;
}

private void grant(World w, SpellId spell, int times = 1)
{
    foreach (_; 0 .. times)
        trigger(w, w.unit(first), spell, first);
}

private Outcome result(World w, SpellId spell)
{
    foreach (ref event; w.events)
    {
        SpellLanded hit;
        event.match!((const SpellLanded landed) { hit = landed; }, (const _) {});
        if (hit.spell == spell)
            return hit.outcome;
    }
    assert(false);
}

unittest // Check the attacker and the victim before damage removes the bleed.
{
    foreach (mode; ["foreign", "killing", "absorbed"])
    {
        auto w = duel(caster);
        const ally = w.spawn(caster, 80, 0, Body(Vec3(-2,-3,0), 0));
        trigger(w, w.unit(mode == "foreign" ? ally : first), infest, other);
        if (mode == "killing") w.unit(other).health = 1;
        if (mode == "absorbed") trigger(w, w.unit(other), SpellId(62), other);
        w.random = Random(1);
        const hits = play(w, 9, use(first, 65));
        if (mode == "absorbed") assert(!hits[0].amount && hits[0].absorbed > 0);
        if (mode == "killing") assert(!w.unit(other).alive);
        assert((on(w, first, fast).stacks == 1 && on(w, first, fast).id != 0)
            == (mode == "killing" || mode == "absorbed"));
    }
}

unittest // A missile checks the aura at impact. A foreign copy does not count.
{
    foreach (own; [false, true])
    {
        auto w = duel(caster);
        const ally = w.spawn(caster, 80, 0, Body(Vec3(-2,-3,0), 0));
        play(w, 8, use(first, 65)); // minimum 5 yards at 38 yd/s, eight ticks after launch
        assert(!on(w, first, fast).id);
        w.random = Random(1);
        trigger(w, w.unit(own ? first : ally), infest, other);
        play(w, 1);
        assert((on(w, first, fast).id != 0) == own);
    }
}

unittest // The row's time, 3% less with a Control of 6, then half of that.
{
    auto w = duel(caster, 1, melee);
    auto a = &w.unit(first);
    const spell = w.rules.spell(beam);
    const slow = cast(uint)(spell.castMs * 0.97);
    grant(w, fast, 2);
    assert(timesOf(w, *a, spell).castMs == slow);
    a.cooldowns ~= Cooldown(beam, Tick(480));
    grant(w, fast);
    assert(timesOf(w, *a, spell).castMs == slow / 2);
    assert(cooldownEnds(w, *a, spell) == w.now);
    a.cooldowns ~= Cooldown(beam, Tick(480));
    play(w, 30);
    grant(w, fast);
    assert(cooldownEnds(w, *a, spell) == Tick(480));
    assert(on(w, first, fast).ends == Tick(630));
    a.cooldowns = null;
    play(w, 1, use(first, 59));
    assert(a.cast_.ends == Tick(31 + stepsOf(slow / 2)));
    play(w, 1, use(other, 57));
    assert(!a.isCasting && on(w, first, fast).stacks == 3 && a.cooldowns.length == 1);      // eaten by Lash, but the bonus stays
    assert(whyNot(w, *a, beam, other, false) == CastFailure.cooldown);
}

unittest // Only a launched cast that started with the bonus consumes that series.
{
    auto w = duel(caster);
    const slow = castMs(w, first, beam), half = stepsOf(slow / 2);
    play(w, 1, use(first, 59));
    grant(w, fast, 3);
    play(w, stepsOf(slow));
    assert(on(w, first, fast).stacks == 3);
    w = duel(caster);
    grant(w, fast, 3);
    play(w, 1, use(first, 59));
    play(w, 1, order(first, StopCasting()));
    assert(on(w, first, fast).stacks == 3);
    play(w, 597);
    play(w, 1, use(first, 59)); // the last tick of the old bonus
    assert(!on(w, first, fast).id && w.unit(first).cast_.ends == Tick(600 + half));
    grant(w, fast, 3);
    assert(play(w, half).length == 1 && on(w, first, fast).id);
    w = duel(caster);
    grant(w, fast, 3);
    play(w, 1, use(first, 59));
    grant(w, fast);
    w.random = Random(644);
    play(w, half);
    assert(result(w, beam) == Outcome.hit && !on(w, first, fast).id);
}

unittest // The instant keeps its cost, 1 s global and its own cooldown, even moving.
{
    auto w = duel(melee);
    auto a = &w.unit(first);
    a.body_.direction = Vec3(1,0,0);
    assert(timesOf(w, *a, w.rules.spell(impale)).castMs == 1590);
    grant(w, instant);
    assert(whyNot(w, *a, impale, other, false) == CastFailure.none);
    play(w, 1, use(first, 55));
    assert(!a.isCasting && !on(w, first, instant).id && a.powers[Power.growths].whole == growthsLeft(w, impale));
    assert(a.globalCooldownEnds == Tick(60));
    assert(cooldownEnds(w, *a, w.rules.spell(impale)) == Tick(1 + cooldownSteps(w, impale)));
}

unittest // Three uses. Serial 180-tick recharge. With 24 ticks to go a queue is legal. The healer has nothing that stands in for a Shard
{
    auto w = duel(ClassId(6), 644);
    auto a = &w.unit(first);
    const spell = w.rules.spell(shard);
    assert(stored(*a, spell) == Stored(3));
    play(w, 9, use(first, 65));
    assert(result(w, shard) == Outcome.hit && stored(*a, spell) == Stored(2, Tick(181)));
    // Isolate the store from the global cooldown.
    spendUse(w, *a, spell);
    spendUse(w, *a, spell);
    play(w, 147);
    assert(whyNot(w, *a, shard, other, false) == CastFailure.cooldown);
    play(w, 1, use(first, 65));
    assert(a.queued.spell == shard);
    play(w, 23);
    assert(!stored(*a, spell).count && a.queued.spell == shard);
    play(w, 1);
    assert(!a.queued.spell && stored(*a, spell) == Stored(0, Tick(361)));
    play(w, 180);
    assert(stored(*a, spell) == Stored(1, Tick(541)));
    restoreUse(*a, spell);
    assert(stored(*a, spell) == Stored(2, Tick(541)));
    restoreUse(*a, spell);
    restoreUse(*a, spell);
    assert(stored(*a, spell) == Stored(3));
    play(w, 200);
    spendUse(w, *a, spell);
    assert(stored(*a, spell) == Stored(2, Tick(741)));
}

unittest // At tick 181 Infest rolls 1.96% or 87.37%. The normal use is due at tick 182.
{
    foreach (win; [false, true])
    {
        auto w = duel(caster);
        const spell = w.rules.spell(shard);
        play(w, 2, use(first, 58));
        spendUse(w, w.unit(first), spell);
        play(w, 178);
        w.random = Random(win ? 14 : 1);
        play(w, 1);
        assert(stored(w.unit(first), spell) == (win ? Stored(3) : Stored(2, Tick(182))));
        play(w, 1);
        assert(stored(w.unit(first), spell) == Stored(3));
    }
}

private void kill(World w, UnitId victim)
{
    Hit hit = {source: victim == first ? other : first, target: victim, schools: Schools(School.nature),
        amount: w.unit(victim).health};
    apply(w, hit);
    assert(!w.unit(victim).alive);
}

unittest // Two casters, two victims. One caster dies. Replace an existing copy without a roll.
{
    auto w = duel(caster);
    const ally = w.spawn(caster, 80, 0, Body(Vec3(-2,-3,0), 0));
    const next = w.spawn(caster, 80, 1, Body(Vec3(10,-3,0), 0));
    foreach (id; [first, ally])
    {
        w.random = Random(1);
        trigger(w, w.unit(id), infest, other);
    }
    w.random = Random(1);
    trigger(w, w.unit(first), infest, next);
    const old = on(w, next, infest).id;
    const amount = on(w, other, infest).effects[0].amount;
    play(w, 60);
    kill(w, first);
    const rolls = w.random;
    kill(w, other);
    assert(rolls == w.random && on(w, next, infest).id != old);
    assert(w.unit(next).auras.count!(a => a.spell == infest) == 2);
    foreach (id; [first, ally])
    {
        const a = on(w, next, infest, id);
        assert(a.ends == Tick(1140) && a.effects[0].nextPeriod == Tick(240));
        const tip = tipsOf(w).auraTooltip(w, a);
        assert(tip.remaining == "18 seconds remaining" && tip.description.canFind("15,080 damage"));
        assert(a.effects[0].amount == amount); // compare the entire snapshot before integer damage below
    }
    assert(!play(w, 179).length);
    auto hits = play(w, 1);
    assert(hits.length == 2 && hits[0].amount == 15_080 && hits[1].amount == 15_080);
}

unittest // The pillar blocks a jump in 2v2. Outside ten yards also fails.
{
    foreach (pillar; [true, false])
    {
        auto w = duel(caster);
        w.spawn(caster, 80, 0, Body(Vec3(-2,-3,0), 0));
        trigger(w, w.unit(first), infest, other);
        assert(on(w, other, infest).id);
        if (pillar) w.unit(other).body_.position = Vec3(2,6,0); // court, east_north at (6,6)
        const next = w.spawn(caster, 80, 1, Body(pillar ? Vec3(10,6,0) : Vec3(10.01f,-3,0), 0));
        kill(w, other);
        assert(!on(w, next, infest).id);
    }
}

unittest // Three victims allow a second jump. At a tie, take the lower id.
{
    auto w = duel(caster);
    auto a = w.spawn(caster, 80, 1, Body(Vec3(2,-3,0),0));
    auto b = w.spawn(caster, 80, 1, Body(Vec3(-2,-3,0),0));
    trigger(w, w.unit(first), infest, other);
    kill(w, other);
    assert(on(w, a, infest).id && !on(w, b, infest).id);
    play(w, 30);
    kill(w, a);
    assert(on(w, b, infest).ends == Tick(1110));
}

private void press(Pair pair, Key key, uint ticks)
{
    pair.key(0, key);
    pair.key(0, key, false);
    pair.run(ticks);
}

unittest // 100 ms each way, 2% loss. Give only the predicting view the wrong stack count.
{
    foreach (serverInstant; [false, true])
    {
        auto pair = new Pair(true, melee, caster, 3, "free");
        auto link = pair.connections[0];
        auto fx = pair.windows[0].visuals;
        press(pair, Key.tab, 2);
        auto w = link.view.world;
        auto authoritative = cast(World) pair.matches.stateOf(link.client.welcome.session);
        if (serverInstant)
            grant(authoritative, instant);
        pair.run(20);
        assert(authoritative.unit(first).auras.any!(a => a.spell == instant) == serverInstant);
        if (serverInstant)
            removeAuras(w, w.unit(first), AuraEnd.removed, (const ref a) => a.spell == instant);
        else
            grant(w, instant);
        assert(pair.windows[0].screen.slots[2].glows != serverInstant);
        auto tips = tipsOf(w);
        assert((tips.buttonTooltip(w, first, impale).cast_ == "Instant") != serverInstant);
        press(pair, Key.digit3, 0);
        assert((fx.aims[0].spell == impale) == serverInstant);
        assert(fx.active.any!(v => v.row.kind == Kind.trail) != serverInstant);
        pair.run(22);
        assert((link.client.world.casts.shown.spell == impale) != serverInstant);
        assert((fx.aims[0].spell == impale) != serverInstant);
        assert(!fx.aims[0].request);
        assert(tips.buttonTooltip(w, first, impale).cast_ == castLine(castMs(w, first, impale)));
        assert(!pair.windows[0].screen.slots[2].glows);
        if (!serverInstant)
        {
            assert(!fx.active.any!(v => v.row.kind == Kind.trail));
            assert(pair.windows[0].motionOf(first)[0] == 333); // held swing marker
        }
        pair.run(115);
        assert(!fx.aims[0].spell && !link.client.world.casts.shown.spell);
        assert(!fx.active.any!(v => v.row.kind == Kind.trail));
        assert(!on(w, first, instant).id);
    }
}

unittest // Both views get the stacks. Only the owner learns the serial timer.
{
    foreach (loss; [false, true])
    {
        auto pair = new Pair(loss, caster, melee, 8, "free");
        press(pair, Key.tab, 2);
        press(pair, Key.digit2, 82);
        press(pair, Key.digit1, 42);
        auto link = pair.connections[0];
        const left = stored(link.view.world.unit(first), link.view.world.rules.spell(shard));
        assert(left.count == 2 && left.next > link.view.world.now);
        assert(shard !in pair.connections[1].client.world.uses);
        foreach (view; pair.connections)
            assert(on(view.view.world, first, fast).id);
        pair.run(165);
        assert(stored(link.view.world.unit(first), link.view.world.rules.spell(shard)) == Stored(3));
    }
}

unittest // The caster's stacks. Replace the smaller light at three, follow each hand.
{
    import engine.client.view.effects : drawEffects;
    import engine.client.view.visuals : Point;
    import engine.scene.effects : Triangles;
    import engine.scene.frame : Camera;

    foreach (id; [fast])
    {
        auto pair = new Pair(false, melee, caster, 3, "free");
        auto w = pair.connections[0].view.world;
        auto fx = pair.windows[0].visuals;
        const unit = id == instant ? first : other;
        auto points = &fx.points[unit.value - 1];
        foreach (n; 1 .. 4)
        {
            trigger(w, w.unit(unit), id, unit);
            fx.states.advance(w, 0);
            const size = n == 3 ? 0.45f : 0.25f;
            fx.states.items = fx.ofSpells.filter!(s => s.row.kind == Kind.glow).array;       // the ready blade is a shape of its own
            const lights = fx.states.items;
            assert(lights.length == (n == 1 ? 1 : 2));
            assert(lights.count!(s => s.row.point == Point.mainHand) == 1);
            assert(lights.count!(s => s.row.point == Point.offHand) == (n == 1 ? 0 : 1));
            foreach (ref light; lights)
                assert(light.row.kind == Kind.glow && light.row.startSize == size && light.target == unit);
            // Each disc has 32 sectors of three triangles. Its centre sits one radius forward.
            points.hand = Vec3(1,0,0);
            points.leftHand = Vec3(2,0,0);
            Triangles mesh;
            drawEffects(mesh, fx, Camera.init);
            assert(mesh.length == 32 * 9 * lights.length);
            assert(mesh[0].position == Vec3(1 - size / 2,0,0));
            if (n > 1)
                assert(mesh[32 * 9].position == Vec3(2 - size / 2,0,0));
            points.hand = Vec3(3,0,0);
            mesh.clear();
            drawEffects(mesh, fx, Camera.init);
            assert(mesh[0].position == Vec3(3 - size / 2,0,0));
        }
        removeAuras(w, w.unit(unit), AuraEnd.removed, (const ref a) => a.spell == id);
        fx.states.advance(w, 0);
        assert(!fx.ofSpells.length);
    }
}

unittest // Only stored spells have a count, including zero. The first use starts the shared clock.
{
    auto pair = new Pair(false, caster, melee, 8, "free");
    auto w = pair.connections[0].view.world;
    const spell = w.rules.spell(shard);
    assert(pair.windows[0].screen.slots[0].uses == "3");
    assert(!pair.windows[1].screen.slots[1].uses.length);     // Rend. Slash has them too
    foreach (s; ["2", "1", "0"])
    {
        spendUse(w, w.unit(first), spell);
        assert(pair.windows[0].screen.slots[0].uses == s);
    }
    assert(pair.windows[0].screen.slots[0].cooldownLeft == 0 && pair.windows[0].screen.slots[0].standsIn);      // Splinter meanwhile
    restoreUse(w.unit(first), spell);
    assert(pair.windows[0].screen.slots[0].uses == "1");
    assert(pair.windows[0].screen.slots[0].cooldownLeft == 0);
}

unittest // The bonus works without a target and on cooldown. Only its button lights.
{
    foreach (id; [fast])
    {
        const owner = id == instant ? melee : caster;
        const spell = id == instant ? impale : beam;
        auto pair = new Pair(false, owner, owner == melee ? caster : melee, 3, "free");
        auto w = pair.connections[0].view.world;
        auto window = pair.windows[0];
        assert(!window.screen.hasTarget);
        assert(!window.screen.slots[2].stepsOf);
        grant(w, id, 2);
        assert(!window.screen.slots[2].glows && window.screen.slots[2].steps == 2 && window.screen.slots[2].stepsOf == 3 && !window.screen.slots[0].stepsOf);
        grant(w, id);
        assert(window.screen.slots[2].glow == Glow.full && window.screen.slots[].count!(slot => slot.glows) == 1);
        assert(!pair.windows[1].screen.slots[2].glows);
        w.unit(first).cooldowns ~= Cooldown(spell, w.now + Ticks(360));
        assert(window.screen.slots[2].cooldownLeft == 6 && window.screen.slots[2].glows);
        grant(w, id);
        assert(window.screen.slots[2].glows);
        // Advance the same view to one step before expiry, then run its aura update.
        import engine.game.auras : updateAuras;
        w.now = w.now + Ticks(599);
        updateAuras(w, w.unit(first));
        assert(window.screen.slots[2].glows);
        w.now = w.now + Ticks(1);
        updateAuras(w, w.unit(first));
        assert(!window.screen.slots[2].glows);

        grant(w, id, 3);
        assert(window.screen.slots[2].glows);
        const length = castSteps(w, first, spell);
        play(w, 1, use(first, spell.value));
        if (spell == beam)
        {
            assert(window.screen.slots[2].glows);
            play(w, length);
        }
        assert(!window.screen.slots[2].glows && !on(w, first, id).id);
    }
}
