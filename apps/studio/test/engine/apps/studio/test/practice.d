/// The partner's decisions enter the same command list as the human's.
module engine.apps.studio.test.practice;

import engine.apps.studio.partner : Partner;
import engine.apps.studio.practice : Practice, PracticeDef;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.livingweapon : duel, order, use;
import engine.apps.studio.test.rows : castMs, castSteps, cooldownSteps, growthsLeft, lastingSteps, ran, stepsOf;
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
private enum beam = SpellId(59), shard = SpellId(65), bind = SpellId(56), lash = SpellId(57);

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

/// The step in which seed 4 gives up a cast of this length: its second draw, from 40 to 70% of the bar.
private int givesUp(uint length)
{
    auto dice = Random(4);
    assert(dice.percent(33)); // 2262 of 10000. Seed 7 draws 4449.
    return dice.between((length * 40 + 99) / 100, length * 70 / 100);
}

unittest // [49,85] of 122 steps, and [25,42] of 61
{
    assert(givesUp(122) == 56 && givesUp(61) == 40);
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
        auto partner = drill(w, feint ? 4 : 7);
        const dice = w.random;
        auto unit = &w.unit(other);
        const length = castSteps(w, other, beam), stop = givesUp(length), full = w.unit(player).health;
        run(w, partner, stop);
        assert(w.random == dice && unit.cast_.spell == beam && unit.cast_.request == 1);
        assert(unit.cast_.length == Ticks(length) && unit.cast_.ends == Tick(length + 1));
        assert(unit.powers[Power.growths].whole == 4 && unit.body_.position.x == 0);
        run(w, partner, 1);
        if (feint)
        {
            assert(!unit.isCasting && w.random == dice);
            assert(unit.globalCooldownEnds == Tick(stop + 1) && cooldownEnds(*unit, w.rules.spell(beam)) <= w.now);
            assert(!unit.lockedUntil[School.arcane].number && unit.powers[Power.growths].whole == 4);
            run(w, partner, 1);
            // An ordinary instant at its ordinary cost, and a step backwards.
            assert(unit.powers[Power.growths].whole == growthsLeft(w, shard));
            assert(stored(*unit, w.rules.spell(shard)).count == 2);
            assert(abs(unit.body_.position.x - w.rules.movement.backSpeed / 60) < 0.00001);
        }
        else
        {
            run(w, partner, length - stop - 1);
            assert(unit.isCasting && unit.powers[Power.growths].whole == 4);
            run(w, partner, 1);
            // Free, and the cooldown starts on the real launch step.
            assert(!unit.isCasting && unit.powers[Power.growths].whole == 4);
            assert(cooldownEnds(*unit, w.rules.spell(beam)) == Tick(length + 1 + cooldownSteps(w, beam)));
            assert(w.unit(player).health < full);
        }
    }
}

unittest // A feint is on the current bar, including an earned faster cast or damage pushback.
{
    foreach (fast; [false, true])
    {
        auto w = duel(melee);
        auto partner = drill(w, 4);
        const slow = castMs(w, other, beam);
        if (fast)
            foreach (_; 0 .. 3)
                trigger(w, w.unit(other), SpellId(67), other);
        auto unit = &w.unit(other);
        const length = stepsOf(fast ? slow / 2 : slow);
        int left = givesUp(length);
        if (!fast)
        {
            // A landed Slash on step 36 moves the end by half a second.
            run(w, partner, 35);
            w.random = Random(1);
            step(w, [use(player, 53), order(player, StopAttack())] ~ partner.think(w, other, player));
            assert(unit.cast_.ends == Tick(length + 1 + 30));
            left += 30 - 36;
        }
        run(w, partner, left);
        assert(unit.isCasting && unit.cast_.length == Ticks(length));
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
        const stop = givesUp(castSteps(w, other, beam));
        const late = (stop % 2 == 0) == playerFirst;    // the first unit goes first in the even steps
        if (late)
            step(w, null);
        run(w, partner, stop);
        auto interrupt = [use(player, 57), order(player, StopAttack())];
        auto choice = partner.think(w, other, player);
        assert(choice.length == 2 && choice[1].action.match!(
            (StopCasting stop) => stop.request == 1, (const _) => false));
        step(w, playerFirst ? interrupt ~ choice : choice ~ interrupt);
        assert(!w.unit(other).isCasting && w.unit(player).powers[Power.growths].whole == growthsLeft(w, lash));
        assert(w.unit(other).lockedUntil[School.arcane] == Tick(playerFirst ? late + stop + 1 + lastingSteps(w, lash) : 0));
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
    const length = castSteps(w, other, beam);
    run(w, partner, length);
    assert(w.unit(other).cast_.request == 1 && w.unit(other).cast_.ends == Tick(length + 1));
}

unittest // Ten yards away it runs five to enter reach. Then it stops before casting.
{
    import std.math : ceil;

    auto w = duel(melee);
    w.unit(other).body_.position.x = 7;
    auto partner = drill(w, 7);
    const steps = cast(int) ceil(5 / ran(w, 1));
    run(w, partner, steps);
    assert(abs(w.unit(other).body_.position.x - (7 - ran(w, steps))) < 0.0001);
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
        run(w, partner, givesUp(castSteps(w, other, beam)) + 2);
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
    assert(w.unit(other).lockedUntil[School.arcane] == Tick(71 + lastingSteps(w, lash)));
    assert(!w.unit(other).isCasting && w.unit(other).powers[Power.growths].whole == before);
    run(w, partner, 1);
    assert(w.unit(other).powers[Power.growths].whole == before - w.rules.spell(shard).cost);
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
    foreach (_; 0 .. givesUp(castSteps(a, other, beam)) + 1)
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
    import std.math : ceil;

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
            // It runs five yards first, and then the attempt lasts until just before the step in which seed 4 gives up.
            runFrames(cast(int) ceil(5 / ran(w, 1)) + givesUp(castSteps(w, other, beam)));
            assert(fight.screen.target.cast_.active);
            runFrames(5);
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
            // Just over 5.2 of the ten yards: inside melee reach, and below Lunge's minimum of five.
            const paces = cast(int) ceil(5.2f / ran(w, 1));
            const windUp = castSteps(w, player, SpellId(55));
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
                through(base + 3 + paces);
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
                const hit = frame + 1 + (instant ? 0 : windUp);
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
                const end = held ? start + ran(w, paces) : x + room - 1.5f;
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
        const stop = givesUp(castSteps(w, other, beam));
        run(w, partner, stop + 1); // the fake stopped this tick, the real bar is still up
        assert(w.unit(other).isCasting == !feint);
        const hold = use(player, 56), interrupt = use(player, 57);
        auto presses = bindFirst ? [hold, interrupt] : [interrupt, hold];
        step(w, presses ~ partner.think(w, other, player));
        assert(w.unit(player).powers[Power.growths].whole == growthsLeft(w, bind, lash));
        assert(w.unit(other).lockedUntil[School.arcane] == Tick(feint ? 0 : stop + 2 + lastingSteps(w, lash)));
        assert(limitsOf(w, w.unit(other)).held); // Lash leaves Bind alone, in either order
        // Held, the partner gets nowhere, after a fake as after an interrupt.
        run(w, partner, 2);
        assert(abs(w.unit(other).body_.position.x) < 0.00001);
    }
}
