/// A whole choice, on the real rows: what fits together, when it counts, and what everybody else is told. PLANS section 54, worked out by hand.
module engine.apps.studio.test.wholechoice;

import engine.apps.studio.test.livingweapon : order;
import engine.apps.studio.test.rows : even;
import engine.assets.content : Content;
import engine.core.math : Vec3;
import engine.game.cast_ : whyNot;
import engine.game.defs;
import engine.game.events : CastFailure;
import engine.game.forms : hasButton;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.rules : Rules;
import engine.game.spirits;
import engine.game.step : ChooseTalent, ChooseWhole, step;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : canFind, map;
import std.array : array;
import std.math : PI;

private enum one = UnitId(1), two = UnitId(2);
private enum blade = ClassId(3), hacker = ClassId(7), mind = ClassId(10);
private enum standing = 13, open_ = 14, skin = 121, camouflage = 122, circle = 123, flight = 124;

private TalentId[] ids(const uint[] numbers...)
{
    return numbers.map!(number => TalentId(number)).array;
}

private World calm(ClassId class_, const TalentId[] kept = null)
{
    const content = Content.named("../..", "free");
    auto world = new World(new Rules(even(content.load!Tables)), buildCollision(content.at.load!MapTables), ModeId.init, 1);
    world.spawn(class_, 80, 0, Body(Vec3(-3, -3, 0), 0), null, kept);
    world.spawn(blade, 80, 1, Body(Vec3(0, -3, 0), PI));
    return world;
}

unittest // One borrowed at most, never from the own class, a vow at most, and only what is part of it
{
    const rules = calm(blade).rules;
    SetFailure why(ClassId class_, const uint[] all...) => whyNotWear(rules, class_, ids(all));
    assert(why(blade) == SetFailure.none && why(blade, camouflage) == SetFailure.none && why(blade, standing, camouflage) == SetFailure.none);
    assert(why(blade, skin) == SetFailure.ownBorrowed && why(hacker, camouflage) == SetFailure.ownBorrowed && why(mind, flight) == SetFailure.ownBorrowed);
    assert(why(hacker, skin) == SetFailure.none && why(blade, camouflage, circle) == SetFailure.tooManyBorrowed);
    assert(why(blade, camouflage, camouflage) == SetFailure.twice && why(blade, standing, open_) == SetFailure.tooMany);
    assert(why(blade, 23) == SetFailure.unknown && why(blade, 77) == SetFailure.unknown && why(blade, 9999) == SetFailure.unknown);     // Flying Cuts, a technique, nobody's
    assert(costOf(rules, ids(standing, skin, circle, flight)) == 9 && pointsOf(rules, ids(standing)) == 12);        // 4 + 2 + 3
    // on missions only what one has earned, but an ordinary vow is everybody's
    assert(whyNotWear(rules, blade, Ground.matches, ids(camouflage), null) == SetFailure.none);
    assert(whyNotWear(rules, blade, Ground.missions, ids(standing), null) == SetFailure.none);
    assert(whyNotWear(rules, blade, Ground.missions, ids(standing, camouflage), null) == SetFailure.notEarned);
    assert(whyNotWear(rules, blade, Ground.missions, ids(standing, camouflage), ids(camouflage)) == SetFailure.none);
    foreach (ref mode; rules.tables.matchModes)
        assert(openIn(rules, mode.id).ground == (mode.id == ModeId(2) ? Ground.missions : Ground.matches));       // errand is 2
}

unittest // Kept for each spec and each ground by itself. What is empty is gone, and the order in which one chooses does not matter
{
    const rules = calm(blade).rules;
    const a = wearing(null, blade, Ground.matches, ids(camouflage, standing));
    const b = wearing(a, hacker, Ground.matches, ids(skin));
    const c = wearing(b, blade, Ground.missions, ids(open_));
    assert(wornFor(c, blade, Ground.matches) == ids(standing, camouflage) && wornFor(c, hacker, Ground.matches) == ids(skin) && wornFor(c, blade, Ground.missions) == ids(open_));
    assert(c == wearing(wearing(wearing(null, blade, Ground.missions, ids(open_)), hacker, Ground.matches, ids(skin)), blade, Ground.matches, ids(standing, camouflage)));
    assert(!wornFor(wearing(c, hacker, Ground.matches, null), hacker, Ground.matches).length && wearing(c, hacker, Ground.matches, null).length == 2);
    // the choice says which vow counts, and that none does. The technique stays
    assert(bringing(rules, ids(standing, 77), null) == ids(standing, 77) && bringing(rules, ids(standing, 77), ids(camouflage)) == ids(77, camouflage));
}

unittest // It comes into force as one, in calm. The button is there, and goes with the next choice. A vow cannot be sworn past it
{
    auto w = calm(blade, ids(standing, 77));
    const unit = &w.unit(one);
    assert(unit.talents == ids(standing, 77));
    step(w, [order(one, ChooseWhole(ids(open_, camouflage)))]);
    assert(unit.talents == ids(77, open_, camouflage) && hasButton(w, *unit, SpellId(285)));
    assert(unit.auras.canFind!(aura => aura.spell == SpellId(191)) && !unit.auras.canFind!(aura => aura.spell == w.rules.talent(TalentId(standing)).spell));
    assert(whyNot(w, *unit, SpellId(285), UnitId.init, false) == CastFailure.none);
    step(w, [order(one, ChooseTalent(TalentId(standing)))]);
    step(w, [order(one, ChooseTalent(TalentId(circle)))]);
    assert(unit.talents == ids(77, open_, camouflage) && !unit.planned.length);
    // refused whole: neither the vow nor the first spirit counts
    step(w, [order(one, ChooseWhole(ids(standing, circle, flight)))]);
    assert(unit.talents == ids(77, open_, camouflage) && !unit.plansWhole);
    step(w, [order(one, ChooseWhole(null))]);
    assert(unit.talents == ids(77) && !hasButton(w, *unit, SpellId(285)));
    step(w, [order(one, ChooseTalent(TalentId(standing)))]);
    assert(unit.talents == ids(77, standing));
}

unittest // In a fight it waits, and what comes along with somebody new is checked as a whole too
{
    auto w = calm(blade);
    w.unit(one).combat = [CombatLink(two, w.now + typeof(w.now - w.now)(600))];
    step(w, [order(one, ChooseWhole(ids(circle)))]);
    assert(w.unit(one).plansWhole && !w.unit(one).talents.length);
    w.unit(one).combat = null;
    step(w, null);
    assert(w.unit(one).talents == ids(circle) && !w.unit(one).plansWhole);
    assert(calm(blade, ids(77, skin, standing)).unit(one).talents == ids(77));     // her own class's skin: none of the choice
    assert(calm(hacker, ids(skin, standing)).unit(one).talents == ids(skin, standing));
}

unittest // Everybody else is told the two dearest: 4 and 4 points, then 3 and 2. Vows and techniques are told as before
{
    const rules = calm(blade).rules;
    assert(shownOf(rules, ids(flight, circle, 77, standing, camouflage, skin)) == ids(77, standing, camouflage, skin));
    assert(shownOf(rules, ids(circle, flight, skin)) == ids(flight, skin) && shownOf(rules, ids(circle)) == ids(circle) && !shownOf(rules, null).length);
}

unittest // and that is all that the server sends: the other client never hears of the cheaper ones, and one's own knows them all
{
    import engine.apps.studio.test.clicks : Table;
    foreach (delay; [false, true])
    {
        auto t = new Table(delay);
        t.run(delay ? 20 : 2);
        auto server = cast(World) t.pair.matches.stateOf(t.pair.connections[0].client.welcome.session);
        server.unit(one).talents = ids(standing, circle, flight, skin, camouflage);
        t.run(delay ? 60 : 12);
        const theirs = t.pair.connections[1].view.world, mine = t.pair.connections[0].view.world;
        assert(theirs.unit(one).talents == ids(standing, skin, camouflage));
        assert(mine.unit(one).talents == ids(standing, circle, flight, skin, camouflage));
    }
}
