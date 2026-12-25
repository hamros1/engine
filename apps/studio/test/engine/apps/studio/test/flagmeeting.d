/// A duel around a flag, where it meets spirits, natures and the long controls. On the real rows, worked out by hand: border 50 yards, 10 s, which are 600 steps.
module engine.apps.studio.test.flagmeeting;

import engine.apps.studio.test.given : eventsOf, has;
import engine.apps.studio.test.livingweapon : order, play, use;
import engine.apps.studio.test.rows : even;
import engine.assets.content : Content;
import engine.core.math : Vec3;
import engine.game.auras : hasAura;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events;
import engine.game.helpless : isHelpless;
import engine.game.launch : trigger;
import engine.game.mapdata : buildCollision, MapSolidDef, MapTables, SolidKind;
import engine.game.rules : Rules;
import engine.game.step : ChooseWhole, GiveUp, step;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : all, canFind;
import std.conv : text;
import std.math : PI;

private enum one = UnitId(1), two = UnitId(2);
private enum flagDuel = ModeId(5);
private enum weapon = ClassId(3), hexer = ClassId(9);
private enum slash = SpellId(53), prison = SpellId(473);
private enum echo = SpellId(501);
private enum standing = TalentId(13), heavyNature = TalentId(151);

private World flagged(const TalentId[] his, const SpellId[] given = null, Vec3 there = Vec3(2, 0, 0))
{
    const rules = new Rules(even(Content.named("../..", "free").load!Tables));
    MapTables flat;
    flat.solids = [MapSolidDef(1, SolidKind.box, Vec3(0, 0, -1), Vec3(400, 400, 1))];
    auto world = new World(rules, buildCollision(flat), flagDuel, 1);
    world.spawn(weapon, 80, 0, Body(Vec3(-1, 0, 0), 0), given, his);
    world.spawn(hexer, 80, 1, Body(there, PI));
    return world;
}

private void fell(World world, UnitId who)
{
    Hit hit = {source: who == one ? two : one, target: who, schools: Schools(School.holy), amount: 1e8};
    apply(world, hit);
}

unittest // Whoever is shut in the prison beyond the border cannot come back, and the ten seconds go on all the same: 600 steps after the warning they have fled, and are whole
{
    auto w = flagged(null, null, Vec3(50.5, 0, 0));
    play(w, 1);
    assert(w.unit(two).awayUntil.number);
    const began = w.now;
    trigger(w, w.unit(one), prison, two);
    assert(has(w, two, prison) && isHelpless(w, w.unit(two)));
    play(w, 299);
    assert(has(w, two, prison));                // 5 s are 300 steps
    play(w, 3);
    assert(!has(w, two, prison) && w.unit(two).alive);
    while (w.unit(two).alive)
        play(w, 1);
    assert(w.now.number - began.number == 600 && w.unit(two).yielded == Yielded.fled, text(w.now.number - began.number));
    assert(w.unit(two).health == cast(int) w.unit(two).stat(Stat.maxHealth) && w.ended);
}

unittest // Nobody who is held loses the right to give up, and then the prison is gone with the fight: they kneel and are free
{
    auto w = flagged(null);
    trigger(w, w.unit(one), prison, two);
    play(w, 1, order(two, GiveUp()));
    const unit = &w.unit(two);
    assert(!unit.alive && unit.yielded == Yielded.gaveUp && !isHelpless(w, *unit) && w.unit(one).yielded == Yielded.no);
    assert(unit.auras.all!((ref const aura) => w.rules.isPassive(aura.spell)));
}

unittest // The second half of Echo comes when the first has beaten them: they stay at 1, and it does nothing
{
    auto w = flagged(null, [echo]);
    w.unit(two).health = 1000;                  // Slash does 9,000 and half of that again
    uint died, hurt;
    foreach (i; 0 .. 120)
    {
        step(w, i ? null : [use(one, slash.value)]);
        died += cast(uint) eventsOf!UnitDied(w).length;
        if (!w.unit(two).alive && !eventsOf!UnitDied(w).length)
            hurt += cast(uint) eventsOf!Damaged(w).length;
    }
    assert(died == 1 && !hurt && w.unit(two).health == 1 && w.unit(two).yielded == Yielded.beaten && w.unit(one).yielded == Yielded.no, text(died, hurt));
}

unittest // The vow, the spirits and the nature count from the first step, nothing else can be chosen as a whole until it is over, and being beaten takes none of them
{
    const kept = [standing, heavyNature, TalentId(122)];
    auto w = flagged(kept);
    bool wearsAll() => kept.all!(id => w.unit(one).talents.canFind(id) && (!w.rules.isPassive(w.rules.talent(id).spell) || has(w, one, w.rules.talent(id).spell)));
    assert(wearsAll);
    play(w, 10, order(one, ChooseWhole([standing])));
    assert(wearsAll);
    fell(w, one);
    assert(w.unit(one).health == 1 && w.unit(one).yielded == Yielded.beaten && wearsAll);
}
