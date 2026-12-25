/// A nature from the village to a match, through the real server: kept for the spec that chose it, told to the enemy, and refused whole when it is forged.
module engine.apps.studio.test.natureson;

import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.yard : seekBoth, Yard;
import engine.client.wearing : wear;
import engine.game.defs : ClassId, SpellId, TalentId;
import engine.game.spiritdefs : Ground;
import engine.game.spirits : SetFailure;
import engine.game.unit : CombatLink, Tally, Unit;
import engine.game.world : World;
import std.algorithm : any, find, map, sort;
import std.array : array;
import std.conv : text;

private enum standing = 13, unshaped = 150, heavy = 151, near = 152, swift = 154, fate = 156, leansHeavy = 158, leansNear = 159, leansCertain = 160, leansFate = 163;

private TalentId[] ids(const uint[] numbers...)
{
    return numbers.map!(number => TalentId(number)).array;
}

unittest
{
    foreach (slow; [false, true])
    {
        auto pair = new Pair(slow, ClassId(3), ClassId(4), 10, "free", yard: Yard.empty);
        const wait = slow ? 40 : 20;
        World world() => cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
        ref Unit of(uint class_) => world.units.find!(unit => unit.class_ == ClassId(class_) && !unit.gone)[0];
        auto told() => pair.connections[0].client.whole;
        bool sees(uint spell) => pair.connections[1].view.world.units.any!(unit => unit.class_ == ClassId(3) && unit.auras.any!(aura => aura.spell == SpellId(spell)));
        pair.run(wait);

        // Heavy that leans towards Near, with a vow. The other sees both signs
        wear(pair.connections[0], Ground.matches, ids(standing, heavy, leansNear));
        pair.run(wait);
        assert(of(3).talents == ids(standing, heavy, leansNear) && told.matches == [standing, heavy, leansNear] && told.failure == SetFailure.none);
        assert(sees(562) && sees(569) && !sees(565));

        // forged: two whole ones, opposites, the opposite of a neighbour, itself, a half alone, a half of nobody, two halves
        foreach (i, const all; [ids(heavy, near), ids(heavy, swift), ids(heavy, leansCertain), ids(heavy, leansHeavy), ids(leansNear), ids(unshaped, leansNear), ids(heavy, leansNear, leansFate)])
        {
            wear(pair.connections[0], Ground.matches, all);
            pair.run(wait);
            const why = i < 2 || i == 6 ? SetFailure.tooMany : SetFailure.notBeside;
            assert(told.failure == why && of(3).talents == ids(standing, heavy, leansNear) && told.matches == [standing, heavy, leansNear], text(i, told));
        }

        // nor does one come by itself, past the whole
        pair.connections[0].swear(TalentId(swift));
        pair.run(wait);
        assert(of(3).talents == ids(standing, heavy, leansNear));

        // open to everybody on missions too, without having earned it
        wear(pair.connections[0], Ground.missions, ids(heavy, leansFate));
        pair.run(wait);
        assert(told.failure == SetFailure.none && told.missions == [heavy, leansFate]);

        // during a fight it waits, and changes nothing until that is over
        of(3).combat = [CombatLink(of(4).id, world.now + typeof(world.now - world.now)(6000))];
        wear(pair.connections[0], Ground.matches, ids(swift));
        pair.run(wait);
        assert(of(3).talents == ids(standing, heavy, leansNear) && of(3).plansWhole && sees(562) && !sees(565));
        of(3).combat = null;
        pair.run(wait);
        assert(of(3).talents == ids(swift) && sees(565) && !sees(562) && !sees(569));

        // it goes along into a match, and another one waits for its end
        seekBoth(pair);
        pair.run(60);
        assert(pair.matches.count == 1 && of(3).talents == ids(swift) && sees(565));
        wear(pair.connections[0], Ground.matches, ids(fate));
        pair.run(wait);
        assert(told.matches == [fate] && of(3).talents == ids(swift) && !sees(567));
    }
}

unittest // The count of luck is on the button that it will light up, and only its own player hears of it. Whoever comes back is told again
{
    foreach (slow; [false, true])
    {
        auto pair = new Pair(slow, ClassId(3), ClassId(4), 10, "free", yard: Yard.empty);
        const wait = slow ? 40 : 20;
        World world() => cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
        ref Unit of(uint class_) => world.units.find!(unit => unit.class_ == ClassId(class_) && !unit.gone)[0];
        ubyte[2] shown()
        {
            foreach (ref slot; pair.windows[0].screen.slots)
                if (slot.there && slot.button == 55)        // Impale, which Own Will lights up
                    return [slot.steps, slot.stepsOf];
            assert(false);
        }
        pair.run(wait);
        assert(shown == [0, 0]);
        of(3).tallies = [Tally(SpellId(375), 6, 7)];            // Own Will
        pair.run(wait);
        assert(shown == [6, 7] && !pair.connections[1].client.world.luck.length, text(shown));
        pair.reconnect(0);
        pair.run(wait);
        assert(shown == [6, 7], text(shown));
        of(3).tallies = null;                                   // a new round
        pair.run(wait);
        assert(shown == [0, 0]);
    }
}

unittest // In the window: the point is dragged between Heavy and Near, and nothing is asked before it is confirmed. Then it is kept for both grounds
{
    import engine.apps.studio.test.clicks : Table, unit;
    import engine.client.hexagon : placeOf, Stand;
    import engine.client.hud : Spot;
    import engine.client.naturewindow : NatureWindow;
    import engine.core.input : InputEvent;
    import engine.core.math : Vec2;

    foreach (slow; [false, true])
    {
        auto table = new Table(slow, turned: true, yard: Yard.empty);
        auto hud = table.fight.play.presentation.hud;
        // The window is 720 by 500 in the middle of the screen. The hexagon has its middle at 184, 206 from the corner and reaches 0.32 * 320 = 102.4
        float[2] at(float x, float y) => [800 + (x - 360) * unit, 450 + (y - 250) * unit];
        float[2] on(Vec2 point) => at(184 + 102.4f * point.x, 206 + 102.4f * point.y);
        ref kept() => table.pair.connections[0].client.whole;
        hud.pressWindow(Spot(Spot.Kind.nature, NatureWindow.opener));
        table.run(2);
        assert(hud.windows.natures.isOpen && table.fight.screen.nature.there && table.fight.screen.nature.chosen == Stand.init);
        void point(float[2] to)
        {
            InputEvent event = {kind: InputEvent.Kind.pointer, x: to[0], y: to[1]};
            table.fight.handle(event);
            table.run(1);
        }
        table.mouse(true, on(placeOf(Stand(0))));       // nobody has moved it yet, so it has no place
        table.run(1);
        point(on(placeOf(Stand(0))));
        point(on(placeOf(Stand(0, 1))));
        table.mouse(false, on(placeOf(Stand(0, 1))));
        table.run(slow ? 40 : 20);
        assert(!kept.matches.length);
        table.click(at(184, 470));
        table.run(slow ? 40 : 20);
        assert(kept.failure == 0 && kept.matches == [heavy, leansNear] && kept.missions == [heavy, leansNear], text(kept));
        assert(table.fight.screen.nature.chosen == Stand(0, 1));
        assert(hud.closeWindows() && !hud.windows.natures.isOpen);
    }
}

unittest // The vow is always the one that is shown, in the village, on both grounds, and in the next match: with a nature, after it, and with one again
{
    import engine.client.wearing : wearWith;
    enum open_ = 14, blood = 16;
    foreach (slow; [false, true])
    {
        auto pair = new Pair(slow, ClassId(3), ClassId(4), 10, "free", yard: Yard.empty);
        const wait = slow ? 40 : 20;
        World world() => cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
        ref Unit of(uint class_) => world.units.find!(unit => unit.class_ == ClassId(class_) && !unit.gone)[0];
        auto told() => pair.connections[0].client.whole;
        /// What each ground would begin with.
        const(TalentId)[] begins(Ground ground)
        {
            import engine.game.spirits : bringing, wornFor;
            const one = __traits(getMember, pair.matches, "characters").of('A');
            return bringing(world.rules, one.kept, wornFor(one.worn, one.class_, ground));
        }
        void all(const uint[] numbers...)
        {
            pair.run(wait);
            assert(of(3).talents.dup.sort!((a, b) => a.value < b.value).array == ids(numbers) && begins(Ground.matches) == ids(numbers) && begins(Ground.missions) == ids(numbers),
                text(numbers, of(3).talents, begins(Ground.matches), begins(Ground.missions), told));
        }
        void take(const uint[] numbers...) { wearWith(pair.connections[0], pair.connections[0].view.world, ids(numbers)); }
        void swear(uint vow) { pair.connections[0].swear(TalentId(vow)); }

        pair.run(wait);
        swear(standing);
        all(standing);
        take(standing, heavy);
        all(standing, heavy);
        take(standing);                     // Unshaped again
        all(standing);
        swear(open_);
        all(open_);
        swear(blood);
        all(blood);
        take(blood, heavy, leansNear);
        all(blood, heavy, leansNear);
        take(open_, heavy, leansNear);      // from the window of the talents, with a nature on
        all(open_, heavy, leansNear);
        swear(standing);                    // by itself, past the nature: it takes the place of the other in both
        all(standing, heavy, leansNear);
        take();                             // nothing at all. The vow of before does not come back
        all();
        swear(blood);
        all(blood);
        seekBoth(pair);
        pair.run(60);
        assert(pair.matches.count == 1 && of(3).talents == ids(blood), text(of(3).talents));
    }
}
