/// The partner's decisions enter the same command list as the human's.
module engine.apps.studio.test.practice;

import engine.game.partner : Partner;
import engine.game.practice : Practice, PracticeDef, PracticeMoveDef, When;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.livingweapon : duel, order, use;
import engine.apps.studio.test.rows : castSteps, oneFight, ran;
import engine.apps.studio.test.vows : standing;
import engine.assets.content : Content;
import engine.core.math : length, Vec3;
import engine.core.random : Random;
import engine.core.time : fromMs, Tick;
import engine.game.auras : hasAura;
import engine.game.cast_ : cooldownEnds;
import engine.game.defs : AuraKind, ClassId, Power, School, SpellId, Stat;
import engine.game.events;
import engine.game.forms : baseOf;
import engine.game.launch : trigger;
import engine.game.step;
import engine.game.unit : Cooldown, UnitId;
import engine.game.world : World;
import std.conv : text;
import std.math : abs, ceil;
import std.sumtype : match;

private enum player = UnitId(1), other = UnitId(2);
private enum melee = ClassId(3), caster = ClassId(4);
private enum beam = SpellId(59), lash = SpellId(57), harden = SpellId(62);

package Partner drill(World w, ulong seed, UnitId who = other)
{
    static const(LookTables)* rows;         // read once for all tests of a thread
    if (!rows)
        rows = new const LookTables(Content.named("../..", "free").load!LookTables.tupleof);
    foreach (ref row; rows.practice)
        if (row.class_ == w.unit(who).class_)
            return Partner(true, new Practice(row, rows.practiceMoves, w.rules, Random(seed)));
    assert(false);
}

private void run(World w, ref Partner partner, int steps)
{
    foreach (_; 0 .. steps)
        step(w, partner.think(w, other, player));
}

private bool launched(World w, UnitId who, SpellId spell)
{
    foreach (ref event; w.events)
        if (event.match!((const CastLaunched go) => go.caster == who && go.spell == spell, (const _) => false))
            return true;
    return false;
}

unittest // It answers what it saw 300 ms ago, 18 steps, and never sooner. A fake can draw the Lash out.
{
    int fooled, late;
    foreach (seed; 0 .. 12)
    foreach (fake; [false, true])
    {
        auto w = duel(caster, 1, melee);
        auto partner = drill(w, seed);
        // Only the answer to a cast is in question here. Nothing else can be paid or is ready.
        run(w, partner, 30);
        w.unit(other).cooldowns = null;
        w.unit(player).auras.length = 1;
        w.unit(player).cooldowns = null;
        w.unit(player).globalCooldownEnds = w.now;
        step(w, [use(player, beam.value)] ~ partner.think(w, other, player));
        assert(w.unit(player).cast_.spell == beam);
        const length_ = w.unit(player).cast_.length.count;
        foreach (i; 1 .. length_ + 60)
        {
            Command[] stop;
            if (fake && i == length_ / 2)
                stop = [order(player, StopCasting())];
            const winding = w.unit(player).isCasting;
            step(w, stop ~ partner.think(w, other, player));
            if (!launched(w, other, lash))
                continue;
            assert(i >= 18);
            fooled += fake && !winding;
            late += !fake && winding;
            break;
        }
    }
    assert(fooled > 0 && fooled < 12 && late > 0);
}

unittest // Harden comes at half health, one reaction later, and not above it.
{
    foreach (hurt; [false, true])
    {
        auto w = duel(melee);
        auto partner = drill(w, 7);
        run(w, partner, 30);
        auto unit = &w.unit(other);
        const half = cast(int) unit.stat(Stat.maxHealth) / 2;
        unit.health = hurt ? half : half + 500;
        unit.cast_ = typeof(unit.cast_).init;
        int at;
        foreach (i; 1 .. 40)
        {
            run(w, partner, 1);
            unit.health = hurt ? half : half + 500;
            if (!at && launched(w, other, harden))
                at = i;
        }
        assert(hurt ? at >= 19 && at <= 22 : !at);
    }
}

unittest // A fake ends between 40 and 70% of its own bar, costs nothing, and is not followed by another wind-up.
{
    int fakes, honest;
    foreach (seed; 0 .. 16)
    {
        auto w = duel(melee);
        w.unit(player).body_.position.x = -20;
        auto partner = drill(w, seed);
        auto unit = &w.unit(other);
        while (!unit.isCasting)
            run(w, partner, 1);
        const bar = unit.cast_, began = w.now;
        while (unit.isCasting)
            run(w, partner, 1);
        const lasted = (w.now - began).count;
        if (lasted >= bar.length.count)
        {
            ++honest;
            continue;
        }
        ++fakes;
        assert(lasted * 100 >= bar.length.count * 39 && lasted * 100 <= bar.length.count * 71);
        assert(cooldownEnds(w, *unit, w.rules.spell(bar.spell)) <= w.now && !unit.lockedUntil[School.arcane].number);
        bool instant;
        while (!w.unit(other).isCasting)
        {
            run(w, partner, 1);
            instant |= launched(w, other, SpellId(65)) || launched(w, other, SpellId(58));  // Shard or Infest
        }
        assert(instant);
    }
    assert(fakes > 0 && honest > 0);
}

unittest // Every version uses everything it has. They keep to the ground and nobody is left standing.
{
    enum machine = ClassId(5);
    bool[SpellId][ClassId] used;
    foreach (sides; [[melee, caster], [machine, caster], [machine, melee]])
    foreach (seed; 0 .. 40)        // Vent is rare: few fights last until the heat is full
    {
        auto w = duel(sides[0], seed + 1, sides[1]);
        w.unit(player).body_.position.x = -10;
        w.unit(other).body_.position.x = 10;
        auto left = drill(w, seed * 2 + 1, player), right = drill(w, seed * 2 + 2);
        int steps;
        while (w.unit(player).alive && w.unit(other).alive)
        {
            step(w, left.think(w, player, other).dup ~ right.think(w, other, player).dup);
            foreach (ref event; w.events)
                event.match!((const CastLaunched go) { used[w.unit(go.caster).class_][baseOf(w.rules.spell(go.spell))] = true; }, (const _) {});
            assert(++steps < 60 * 90);
        }
    }
    foreach (ref move; Content.named("../..", "free").load!LookTables.practiceMoves)
        if (move.spell != SpellId(72) && move.spell != SpellId(221) && move.spell != SpellId(214) && move.spell != SpellId(211) && move.spell != SpellId(290))    // Open Core takes five seconds, and rarely gets them. Core Shot comes after Pile Bunker and wants much Heat. Few fights last until the movement talents
            assert(move.practice >= 4 || move.spell in used[[caster, melee, machine][move.practice - 1]], text(move.spell));       // for the others see healer.d and hacker.d
}

unittest // From a Beam it cannot stop it goes behind the nearest column, and comes back afterwards.
{
    import engine.game.space : isClear;

    foreach (who; [melee, caster])
    {
        auto w = duel(caster, 1, who);
        w.unit(player).body_.position = Vec3(0, -6, 0);
        w.unit(other).body_.position = Vec3(11, 0, 0);
        // Its jumps and whatever stops or avoids a Beam are gone
        foreach (id; [53, 57, 61, 68, 69, 70, 232, 236, 239])
            w.unit(other).cooldowns ~= Cooldown(SpellId(id), Tick(3000));
        auto partner = drill(w, 7);
        partner.fights = false;
        step(w, [use(player, beam.value)]);
        partner.fights = true;
        assert(w.unit(player).isCasting && isClear(w, w.unit(player), w.unit(other)));
        const health = w.unit(other).health;
        while (w.unit(player).isCasting)
            run(w, partner, 1);
        assert(!isClear(w, w.unit(player), w.unit(other)) && w.unit(other).health == health);
        int back;
        while (!isClear(w, w.unit(player), w.unit(other)))
        {
            run(w, partner, 1);
            assert(++back < 240);
        }
    }
}

unittest // An unseen opponent cannot be tracked. Losing the target stops this request only.
{
    import engine.game.space : canSee;

    auto w = duel(melee);
    w.unit(player).body_.position.x = -20;
    auto partner = drill(w, 7);
    auto human = &w.unit(player);
    auto bot = &w.unit(other);
    while (!bot.isCasting)
        run(w, partner, 1);
    human.body_.position = Vec3(3, -3, 0); // behind the caster
    trigger(w, *human, SpellId(22), player);
    assert(!canSee(w, *bot, *human));
    run(w, partner, 20);
    const facing = bot.body_.facing;
    run(w, partner, 5);
    assert(!bot.isCasting && bot.body_.facing == facing && bot.body_.direction == Vec3.init);
    bot.alive = false;
    assert(partner.think(w, other, player).length == 0);
}

unittest // O stops it, and a rematch begins with nothing seen.
{
    auto w = duel(melee);
    auto partner = drill(w, 4);
    run(w, partner, 40);
    partner.fights = false;
    run(w, partner, 2);
    assert(!w.unit(other).isCasting && w.unit(other).body_.direction == Vec3.init);
    partner.mind.reset();
    partner.fights = true;
    w = duel(melee);
    run(w, partner, 18);
    assert(w.unit(other).body_.position.x == 0 && w.unit(player).auras.length == 1);
}

unittest // Private differences in the player's state and combat dice cannot change the chosen step.
{
    auto a = duel(melee, 1);
    auto b = duel(melee, 2);
    foreach (w; [a, b])
        w.unit(player).body_.position.x = -20;
    b.unit(player).powers[Power.growths].parts = 0;
    b.unit(player).cooldowns ~= Cooldown(lash, Tick(600));
    auto left = drill(a, 4), right = drill(b, 4);
    foreach (_; 0 .. 100)
    {
        const one = left.think(a, other, player).dup;
        const two = right.think(b, other, player).dup;
        assert(one == two);
        step(a, one);
        step(b, two);
    }
}

unittest // Refuse inconsistent practice rows on load.
{
    import std.exception : assertThrown;

    const rows = Content.named("../..", "free").load!LookTables;
    auto w = duel(melee);
    void refused(void delegate(ref PracticeDef, ref PracticeMoveDef[]) spoil)
    {
        PracticeDef row = rows.practice[0];
        auto moves = rows.practiceMoves.dup;
        new Practice(row, moves, w.rules, Random(1));
        spoil(row, moves);
        assertThrown(new Practice(row, moves, w.rules, Random(1)));
    }
    refused((ref row, ref moves) { row.cancelFromPercent = 71; });
    refused((ref row, ref moves) { row.reactMs = 0; });
    refused((ref row, ref moves) { row.class_ = melee; });
    refused((ref row, ref moves) { moves[1].order = moves[0].order; });
    refused((ref row, ref moves) { moves = moves[0 .. 5]; });      // nothing to attack with
}

unittest // R forgets both the visible error and the last notice. The next match can show the same failure.
{
    import engine.apps.studio.fight : Fight;
    import engine.apps.studio.screen : hudOf, looksOf;
    import engine.apps.studio.sound : soundsOf;
    import engine.apps.studio.tables : spellNamesIn, visualsOf;
    import engine.apps.studio.test.repeated : Bodies;
    import engine.apps.studio.test.tooltips : testFonts;
    import engine.apps.studio.world : Place;
    import engine.assets.sound : SoundData;
    import engine.audio.mixer : Mixer;
    import engine.client.speaker : Speaker;
    import engine.client.view.stage : Stage;
    import engine.core.input : InputEvent, Key;
    import engine.core.math : Mat4;
    import engine.game.defs : Tables;
    import engine.game.mapdata : MapTables, buildCollision;
    import engine.game.rules : Rules;
    import std.algorithm : canFind;

    {
        const content = Content.named("../..", "free");
        const rows = content.load!LookTables;
        auto w = duel(melee, 1, caster);
        auto practice = drill(w, 4).mind;
        auto hud = hudOf(rows, content);
        hud.resize(1280, 768, testFonts(rows));
        auto speaker = new Speaker(new Mixer, rows.sounds, rows.soundGroups, new SoundData[][](rows.sounds.length));
        Place place = {collision: buildCollision(content.at.load!MapTables)};
        auto bodies = Bodies.load();
        Fight makeFight(float x)
        {
            return new Fight(&place, w.rules, bodies.sides, spellNamesIn(content, rows), Vec3(x, -3, 0),
                () => new Stage(rows.weaponMotions, rows.spellMotions), looksOf(rows), hud, rows.marks[0].picture,
                soundsOf(rows), speaker, null, visualsOf(rows), 1, [practice]);
        }
        auto fight = makeFight(-5);
        void tap(Key key)
        {
            foreach (kind; [InputEvent.Kind.keyDown, InputEvent.Kind.keyUp])
            {
                InputEvent event = {kind: kind, key: key};
                fight.handle(event);
            }
        }
        void runFrames(int frames)
        {
            foreach (_; 0 .. frames)
                fight.advance(1.0 / 60, [1280, 768]);
        }
        auto count()
        {
            return hud.draw(Mat4.init, unit => Vec3.init).quads.length;
        }

        runFrames(1);
        const clean = count();
        const initial = fight.state;
        foreach (_; 0 .. 3)
        {
            tap(Key.tab);
            runFrames(1);
            const selected = count();
            tap(Key.digit1);
            runFrames(12);
            assert(fight.state.canFind("outOfRange") && count() > selected);
            tap(Key.r);
            runFrames(1);
            assert(count() == clean);
            assert(fight.state == initial);
        }

        // R takes the rows as they are now. A mistake in them keeps the numbers of before.
        float oneSecond()
        {
            tap(Key.r);
            InputEvent forward = {kind: InputEvent.Kind.keyDown, key: Key.w};
            fight.handle(forward);
            const from = fight.feet(UnitId(1)).x;
            runFrames(60);
            forward.kind = InputEvent.Kind.keyUp;
            fight.handle(forward);
            return fight.feet(UnitId(1)).x - from;
        }
        fight.reread = {
            auto tables = oneFight(content.load!Tables);
            tables.movement[0].runSpeed = 5;
            return cast(const) new Rules(tables);
        };
        assert(abs(oneSecond() - 5) < 0.1);
        fight.reread = delegate const(Rules)() { throw new Exception("a mistake"); };
        assert(abs(oneSecond() - 5) < 0.1);
        fight.reread = {
            auto tables = oneFight(content.load!Tables);
            foreach (ref spell; tables.spells)
                if (spell.id == SpellId(72))    // the texts still name the old id
                    spell.id = SpellId(99);
            return cast(const) new Rules(tables);
        };
        assert(abs(oneSecond() - 5) < 0.1);
        fight.reread = () => w.rules;
        tap(Key.r);

        // R keeps O engaged. Each time the partner needs its time to react, then acts.
        tap(Key.o);
        foreach (_; 0 .. 2)
        {
            tap(Key.r);
            tap(Key.tab);
            const before = fight.feet(other);
            runFrames(18);
            assert(fight.feet(other) == before && !fight.screen.player.auras.canFind!(aura => aura.harmful));
            runFrames(60);
            assert(fight.screen.player.auras.canFind!(aura => aura.harmful));     // Infest
        }
        tap(Key.o);

        // Replay three rounds on the same controls. The resting partner gives
        // a fixed origin for measuring the shove and the first pursuit.
        foreach (wall; [false, true])
        {
            const room = wall ? 1.25f : 5f;
            const start = wall ? 22 - 1f / 3 - room - 10 : -5f;
            fight = makeFight(start);
            tap(Key.tab);
            runFrames(6);
            while (fight.screen.target.vows.canFind!(vow => vow.spell == standing.value))      // nothing would shove it
            {
                tap(Key.r);
                runFrames(6);
                tap(Key.tab);
                runFrames(6);
            }
            // playScript runs through frame t before a key at (t - 0.5) / 60.
            // R seeds the next fight from elapsedSteps, including that frame.
            int frame;
            // Just over 5.2 of the ten yards: inside melee reach, and below Lunge's minimum of five.
            const paces = cast(int) ceil(5.2f / ran(w, 1));
            const windUp = castSteps(w, player, SpellId(55));
            void through(int next)
            {
                assert(next > frame);
                runFrames(next - frame);
                frame = next;
            }
            foreach (round; 0 .. 3)
            {
                const base = round * 280;
                if (round)
                {
                    through(base);
                    tap(Key.r);
                }
                through(base + 2);
                tap(Key.tab);
                through(base + 3);
                assert(!fight.screen.slots[2].glows);
                InputEvent walk = {kind: InputEvent.Kind.keyDown, key: Key.w};
                fight.handle(walk);
                through(base + 3 + paces);
                walk.kind = InputEvent.Kind.keyUp;
                fight.handle(walk);
                through(base + 56);
                const x = start + 10;
                assert(abs(fight.feet(other).x - x) < 0.0001f);
                if (round)
                {
                    tap(Key.digit4);
                    through(base + 118);
                }
                const hit = frame + 1 + windUp;
                tap(Key.digit3);
                through(frame + 4);
                assert(fight.screen.player.cast_.active);
                if (round == 2)
                    tap(Key.digit5); // Refused while winding up.
                through(hit + 11); // ten half-yard steps, one tick of picture interpolation
                assert(!fight.screen.player.cast_.active && !fight.screen.slots[2].glows);
                const held = round == 1 || round == 2;
                assert(abs(fight.feet(other).x - x - (held ? 0 : room)) < 0.0001f);
                tap(Key.digit7);
                through(hit + 36);
                // Below the 5-yard minimum it does nothing. Else it closes to 1.5.
                const end = held ? start + ran(w, paces) : x + room - 1.5f;
                assert(abs(fight.feet(player).x - end) < 0.0001f);
            }
        }
    }
}

unittest // Bind and Lash in one step, in either order, on a bar and just after a fake.
{
    import engine.game.space : limitsOf;

    foreach (fake; [false, true])
    foreach (rendFirst; [false, true])
    {
        auto w = duel(melee, 1, caster);
        step(w, [use(other, beam.value)]);
        foreach (_; 0 .. 56)
            step(w, null);
        if (fake)
            step(w, [order(other, StopCasting())]);
        assert(w.unit(other).isCasting == !fake);
        const rend = use(player, 54), kick = use(player, lash.value);
        step(w, rendFirst ? [rend, kick] : [kick, rend]);
        assert(w.unit(player).powers[Power.growths].whole == (fake ? 3 : 4));    // what Lash eats gives one back
        assert((w.unit(other).cooldowns.length > 0) == !fake);
        assert(hasAura(w, w.unit(other), AuraKind.periodicDamage));      // Lash leaves Rend alone, in either order
    }
}
