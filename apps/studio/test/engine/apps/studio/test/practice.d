/// The partner's decisions enter the same command list as the human's.
module engine.apps.studio.test.practice;

import engine.apps.studio.partner : Partner;
import engine.apps.studio.practice : Practice, PracticeDef;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.livingweapon : duel, order, use;
import engine.assets.content : Content;
import engine.core.math : Vec3;
import engine.core.random : Random;
import engine.core.time : Tick, Ticks;
import engine.game.cast_ : cooldownEnds;
import engine.game.defs : ClassId, Power, School, SpellId;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.step;
import engine.game.unit : Cooldown, UnitId;
import engine.game.uses : stored;
import engine.game.world : World;
import std.math : abs;
import std.sumtype : match;

private enum player = UnitId(1), other = UnitId(2);
private enum melee = ClassId(3), caster = ClassId(4);
private enum beam = SpellId(59), shard = SpellId(65);

private Partner drill(World w, ulong seed)
{
    auto rows = Content.named("../..", "free").load!LookTables.practice;
    foreach (ref row; rows)
        if (row.class_ == caster)
        {
            assert(row.cast_ == beam && row.reply == shard && row.feintPercent == 33);
            assert(row.cancelFromPercent == 40 && row.cancelToPercent == 70);
            return Partner(true, new Practice(row, w.rules, Random(seed)));
        }
    assert(false);
}

private void run(World w, ref Partner partner, int steps)
{
    foreach (_; 0 .. steps)
        step(w, partner.think(w, other, player));
}

unittest // Both choices present the same bar until the cancelled attempt. No combat roll for a plan.
{
    foreach (feint; [false, true])
    {
        auto w = duel(melee, 1, caster);
        // PCG seed 4 draws 2262 of 10000 and step 56 of [49,85]. Seed 7 draws 4449.
        auto partner = drill(w, feint ? 4 : 7);
        const dice = w.random;
        auto unit = &w.unit(other);
        run(w, partner, 56);
        assert(w.random == dice && unit.cast_.spell == beam && unit.cast_.request == 1);
        assert(unit.cast_.length == Ticks(122) && unit.cast_.ends == Tick(123));
        assert(unit.powers[Power.growths].whole == 4 && unit.body_.position.x == 0);
        run(w, partner, 1);
        if (feint)
        {
            assert(!unit.isCasting && w.random == dice);
            assert(unit.globalCooldownEnds == Tick(57) && cooldownEnds(*unit, w.rules.spell(beam)) <= w.now);
            assert(!unit.lockedUntil[School.arcane].number && unit.powers[Power.growths].whole == 4);
            run(w, partner, 1);
            // Ordinary instant for one growth. Backpedal at 5.5 yards per second.
            assert(unit.powers[Power.growths].whole == 3);
            assert(stored(*unit, w.rules.spell(shard)).count == 2);
            assert(abs(unit.body_.position.x - 0.0916667f) < 0.00001);
        }
        else
        {
            run(w, partner, 65);
            assert(unit.isCasting && unit.powers[Power.growths].whole == 4);
            run(w, partner, 1);
            // Free, eight seconds starting on the real launch step.
            assert(!unit.isCasting && unit.powers[Power.growths].whole == 4);
            assert(cooldownEnds(*unit, w.rules.spell(beam)) == Tick(603));
            assert(w.unit(player).health < 29434);
        }
    }
}

unittest // A feint is on the current bar, including an earned faster cast or damage pushback.
{
    foreach (fast; [false, true])
    {
        auto w = duel(melee);
        auto partner = drill(w, 4);
        if (fast)
            foreach (_; 0 .. 3)
                trigger(w, w.unit(other), SpellId(67), other);
        auto unit = &w.unit(other);
        run(w, partner, 35);
        if (!fast)
        {
            // A landed Slash on step 36 moves the end from 123 to 153.
            w.random = Random(1);
            step(w, [use(player, 53), order(player, StopAttack())] ~ partner.think(w, other, player));
            assert(unit.cast_.ends == Tick(153));
        }
        else
            assert(unit.cast_.length == Ticks(61));
        // Seed 4 gives 40 steps in [25,42] on the fast bar, or 56 plus 30 of pushback.
        run(w, partner, fast ? 5 : 50);
        assert(unit.isCasting);
        run(w, partner, 1);
        assert(!unit.isCasting && !unit.lockedUntil[School.arcane].number);
    }
}

unittest // The same command is emitted on either side of the interrupt. Order decides the lock.
{
    foreach (playerFirst; [false, true])
    {
        auto w = duel(melee, 1, caster);
        auto partner = drill(w, 4);
        if (playerFirst)
            step(w, null);      // the first unit goes first in the even steps
        run(w, partner, 56);
        auto lash = [use(player, 57), order(player, StopAttack())];
        auto choice = partner.think(w, other, player);
        assert(choice.length == 2 && choice[1].action.match!(
            (StopCasting stop) => stop.request == 1, (const _) => false));
        step(w, playerFirst ? lash ~ choice : choice ~ lash);
        assert(!w.unit(other).isCasting && w.unit(player).powers[Power.growths].whole == 3);
        assert(w.unit(other).lockedUntil[School.arcane] == Tick(playerFirst ? 358 : 0));
        run(w, partner, 1);
        assert(stored(w.unit(other), w.rules.spell(shard)).count == 2);
    }
}

unittest // A stopped partner can start again. Reset drops the attempt but keeps the next private draw.
{
    auto w = duel(melee);
    auto partner = drill(w, 4);
    run(w, partner, 5);
    partner.fights = false;
    run(w, partner, 1);
    assert(!w.unit(other).isCasting && w.unit(other).body_.direction == Vec3.init);
    partner.practice.reset();
    partner.fights = true;
    w = duel(melee);
    run(w, partner, 122);
    assert(w.unit(other).cast_.request == 1 && w.unit(other).cast_.ends == Tick(123));
}

unittest // Closing ten yards at 8.5 yd/s takes 36 steps to enter reach. Then stop before casting.
{
    auto w = duel(melee);
    w.unit(other).body_.position.x = 7;
    auto partner = drill(w, 7);
    run(w, partner, 36);
    assert(abs(w.unit(other).body_.position.x - (7 - 36 * 8.5 / 60)) < 0.0001);
    run(w, partner, 1);
    assert(!w.unit(other).isCasting && w.unit(other).body_.direction == Vec3.init);
    run(w, partner, 1);
    assert(w.unit(other).cast_.spell == beam);
}

unittest // Hold Lash through a fake, then root and hit the retreat. No private information needed.
{
    foreach (seed; [1, 3])
    {
        auto w = duel(melee, seed, caster);
        auto partner = drill(w, 4);
        run(w, partner, 58);
        const x = w.unit(other).body_.position.x;
        assert(x > 0 && !w.unit(other).isCasting);
        step(w, [use(player, 56)] ~ partner.think(w, other, player));
        assert(w.unit(other).body_.position.x == x);
        run(w, partner, 59);
        const before = w.unit(other).health;
        step(w, [use(player, 53), order(player, StopAttack())] ~ partner.think(w, other, player));
        // The fifth combat roll is 198 (dodge) or 6003 (hit). The partner never guarantees a hit.
        bool landed;
        foreach (ref event; w.events)
            event.match!((const SpellLanded hit) {
                assert(hit.spell == SpellId(53));
                assert(seed == 1 ? hit.outcome == Outcome.dodge : hit.outcome.landed);
                landed = true;
            }, (const _) {});
        assert(landed && w.unit(other).body_.position.x == x);
        assert((w.unit(other).health < before) == (seed == 3));
        assert(cooldownEnds(w.unit(player), w.rules.spell(SpellId(57))) <= w.now);
    }
}

unittest // The player can interrupt a commitment. The opponent pays for the reply, never for the stopped cast.
{
    auto w = duel(melee);
    auto partner = drill(w, 7);
    run(w, partner, 70);
    const before = w.unit(other).powers[Power.growths].whole;
    step(w, [use(player, 57), order(player, StopAttack())] ~ partner.think(w, other, player));
    assert(w.unit(other).lockedUntil[School.arcane] == Tick(371));
    assert(!w.unit(other).isCasting && w.unit(other).powers[Power.growths].whole == before);
    run(w, partner, 1);
    assert(w.unit(other).powers[Power.growths].whole == before - 1);
    assert(w.unit(other).body_.position.x > 0);
}

unittest // An unseen opponent cannot be tracked. Losing the target stops this request only.
{
    import engine.game.space : canSee;
    auto w = duel(melee);
    auto partner = drill(w, 7);
    run(w, partner, 2);
    auto human = &w.unit(player);
    auto bot = &w.unit(other);
    human.body_.position.x = 3; // behind the caster
    trigger(w, *human, SpellId(22), player);
    assert(!canSee(w, *bot, *human));
    const facing = bot.body_.facing;
    run(w, partner, 2);
    assert(!bot.isCasting && bot.body_.facing == facing && bot.body_.direction == Vec3.init);
    bot.alive = false;
    assert(partner.think(w, other, player).length == 0);
}

unittest // Private differences in the player's state and combat dice cannot change the chosen step.
{
    auto a = duel(melee, 1);
    auto b = duel(melee, 2);
    b.unit(player).powers[Power.growths].parts = 0;
    b.unit(player).cooldowns ~= Cooldown(SpellId(57), Tick(600));
    auto left = drill(a, 4);
    auto right = drill(b, 4);
    foreach (_; 0 .. 57)
    {
        const one = left.think(a, other, player);
        const two = right.think(b, other, player);
        assert(one == two);
        step(a, one);
        step(b, two);
    }
    assert(!a.unit(other).isCasting && !b.unit(other).isCasting);
}

unittest // Refuse inconsistent practice rows on load.
{
    import std.exception : assertThrown;
    const rows = Content.named("../..", "free").load!LookTables.practice;
    auto w = duel(melee);
    PracticeDef row = rows[0];
    row.check(w.rules);
    row.cancelFromPercent = 71;
    assertThrown(row.check(w.rules));
    row = rows[0];
    row.reply = beam;
    assertThrown(row.check(w.rules));
    row = rows[0];
    row.class_ = melee;
    assertThrown(row.check(w.rules));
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
        auto practice = drill(w, 4).practice;
        auto hud = hudOf(rows, content);
        hud.resize(1280, 768, testFonts(rows));
        auto speaker = new Speaker(new Mixer, rows.sounds, rows.soundGroups, new SoundData[][](rows.sounds.length));
        Place place = {collision: buildCollision(content.load!MapTables)};
        auto bodies = Bodies.load();
        Fight makeFight(float x)
        {
            return new Fight(&place, w.rules, bodies.sides, spellNamesIn(content, rows), Vec3(x, -3, 0),
                () => new Stage(rows.weaponMotions, rows.spellMotions), looksOf(rows), hud, rows.marks[0].picture,
                soundsOf(rows), speaker, null, visualsOf(rows), 1, practice);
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
            auto tables = content.load!Tables;
            tables.movement[0].runSpeed = 5;
            return cast(const) new Rules(tables);
        };
        assert(abs(oneSecond() - 5) < 0.1);
        fight.reread = delegate const(Rules)() { throw new Exception("a mistake"); };
        assert(abs(oneSecond() - 5) < 0.1);
        fight.reread = {
            auto tables = content.load!Tables;
            foreach (ref spell; tables.spells)
                if (spell.id == SpellId(72))    // the texts still name the old id
                    spell.id = SpellId(99);
            return cast(const) new Rules(tables);
        };
        assert(abs(oneSecond() - 5) < 0.1);
        fight.reread = () => w.rules;
        tap(Key.r);

        // The first seed-4 bar feints. R keeps P engaged and the second draw commits.
        tap(Key.p);
        foreach (feint; [true, false])
        {
            tap(Key.r);
            tap(Key.tab);
            runFrames(60);
            assert(fight.screen.target.cast_.active);
            runFrames(55);
            assert(fight.screen.target.cast_.active == !feint);
        }

        // Replay four rounds on the same controls. The resting partner gives
        // a fixed origin for measuring the shove and the first pursuit.
        foreach (wall; [false, true])
        {
            const room = wall ? 1.25f : 5f;
            const start = wall ? 22 - 1f / 3 - room - 10 : -5f;
            fight = makeFight(start);
            bool dodged;
            fight.tell = (line) { if (line == "your living_weapon_slash: dodge") dodged = true; };
            // playScript runs through frame t before a key at (t - 0.5) / 60.
            // R seeds the next fight from elapsedSteps, including that frame.
            int frame;
            void through(int next)
            {
                assert(next > frame);
                runFrames(next - frame);
                frame = next;
            }
            foreach (round; 0 .. 4)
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
                through(base + 40); // 37 * 8.5 / 60 = 5.242 yards, gap 4.758
                walk.kind = InputEvent.Kind.keyUp;
                fight.handle(walk);
                through(base + 56);
                const x = start + 10;
                assert(abs(fight.feet(other).x - x) < 0.0001f);
                const instant = round == 3;
                if (instant)
                {
                    tap(Key.digit2);
                    foreach (t; [118, 180, 242, 304])
                    {
                        through(base + t);
                        // The third Slash is dodged. All stacks belong to the attacker.
                        assert(dodged == (t == 304));
                        assert(!fight.screen.slots[2].glows);
                        tap(Key.digit1);
                    }
                    through(base + 368);
                    assert(fight.screen.slots[2].glows);
                }
                else if (round)
                {
                    tap(Key.digit4);
                    through(base + 118);
                }
                const hit = frame + 1 + (instant ? 0 : 90);
                tap(Key.digit3);
                through(frame + 4);
                assert(fight.screen.player.cast_.active == !instant);
                if (round == 2)
                    tap(Key.digit5); // Refused while winding up.
                through(hit + 11); // ten half-yard steps, one tick of picture interpolation
                assert(!fight.screen.player.cast_.active && !fight.screen.slots[2].glows);
                const held = round == 1 || round == 2;
                assert(abs(fight.feet(other).x - x - (held ? 0 : room)) < 0.0001f);
                tap(Key.digit7);
                through(hit + 36);
                // Below the 5-yard minimum it does nothing. Else it closes to 1.5.
                const end = held ? x - 4.758333f : x + room - 1.5f;
                assert(abs(fight.feet(player).x - end) < 0.0001f);
            }
        }
    }
}

unittest // At three yards the same retreat tests the order of the two human presses.
{
    import engine.game.space : limitsOf;

    foreach (feint; [false, true])
    foreach (bindFirst; [false, true])
    {
        auto w = duel(melee, 1, caster);
        auto partner = drill(w, feint ? 4 : 7);
        run(w, partner, 57); // the fake stopped this tick, the real bar is still up
        assert(w.unit(other).isCasting == !feint);
        const bind = use(player, 56);
        const lash = use(player, 57);
        auto presses = bindFirst ? [bind, lash] : [lash, bind];
        step(w, presses ~ partner.think(w, other, player));
        assert(w.unit(player).powers[Power.growths].whole == 2);
        assert(w.unit(other).lockedUntil[School.arcane] == Tick(feint ? 0 : 358));
        assert(limitsOf(w, w.unit(other)).held); // Lash leaves Bind alone, in either order
        // Held, the partner gets nowhere, after a fake as after an interrupt.
        run(w, partner, 2);
        assert(abs(w.unit(other).body_.position.x) < 0.00001);
    }
}
