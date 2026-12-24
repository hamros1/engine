/// Who gets up onto the ledge of the old crossing from below by an ability, on the real map and with every row of our own classes that carries somebody.
module engine.apps.server.test.ledge;

import engine.apps.server.house : plansOf;
import engine.assets.content : Content;
import engine.core.flags : Flags;
import engine.core.math : Vec3;
import engine.game.cast_ : whyNot;
import engine.game.collision : CollisionMap;
import engine.game.control : Button, MoveInput;
import engine.game.defs;
import engine.game.events : CastFailure;
import engine.game.launch : launch;
import engine.game.rules : Rules;
import engine.game.step : step;
import engine.game.unit : Body, Medium, powerUnit, UnitId;
import engine.game.world : World;
import std.algorithm : any, canFind, filter, find, map, sort, uniq;
import std.array : array;
import std.conv : text;
import std.math : PI;

private enum hold = ModeId(4);

private bool carries(const Rules rules, const ref SpellDef spell)
{
    return spell.leapsFrom || rules.effectsOf(spell.id).any!(row => row.kind == EffectKind.displace || row.kind == EffectKind.pull || row.kind == EffectKind.knockBack
        || row.kind == EffectKind.stepBehind || row.kind == EffectKind.stepBack || row.kind == EffectKind.swapPlaces);
}

/// One stands below and one above, on the same side or not, and one of them does it. Whether whoever was below is above in the end. What has a path of its own
/// is only used where it may be, everything else always.
private bool climbs(const Rules rules, const CollisionMap map, SpellId spell, float low, float height, float high, bool friends, bool fromBelow, bool full, ref CastFailure reason)
{
    auto world = new World(rules, map, ModeId.init, 1);
    ClassId class_ = ClassId(3);
    const button = rules.spell(spell).formOf ? rules.spell(spell).formOf : spell;
    foreach (ref row; rules.tables.classSpells)
        if (row.spell == spell || row.spell == rules.spell(spell).formOf)
            class_ = row.class_;
    TalentId[] talents;                                     // for what only a talent gives
    foreach (ref row; rules.tables.talents)
        if (row.spell == button)
        {
            class_ = row.class_;
            talents = [row.id];
        }
    Body below = Body(Vec3(low, 0, height), PI), above = Body(Vec3(high, 0, 5), 0);
    below.medium = height ? Medium.air : Medium.ground;
    const climber = world.spawn(class_, 80, 1, below), other = world.spawn(class_, 80, friends ? 1 : 0, above);
    const caster = fromBelow ? climber : other, target = fromBelow ? other : climber;
    world.unit(caster).talents = talents;
    foreach (ref pool; world.unit(caster).powers)
        pool.parts = full ? 100 * powerUnit : 0;
    Flags!Button forwards;
    forwards.add(Button.forward);
    const input = MoveInput(1, forwards, PI);
    reason = whyNot(world, world.unit(caster), spell, target, false, false, input);
    if (rules.displacement(spell) && reason != CastFailure.none && reason != CastFailure.needsMarks)
        return false;
    launch(world, world.unit(caster), spell, target, 0, null, input);
    foreach (_; 0 .. 90)
        step(world, null);
    return world.unit(climber).body_.position.z > 4.5f;
}

/// The bones are laid from below, and their owner steps out of them behind somebody above.
private CastFailure stepsUp(const Rules rules, const CollisionMap map, float height)
{
    const step_ = rules.tables.spells.find!(row => row.formOf && rules.effectsOf(row.id).any!(effect => effect.kind == EffectKind.stepBehind))[0].id;
    const bones = rules.spell(step_).formOf;
    const class_ = rules.tables.classSpells.find!(row => row.spell == bones)[0].class_;
    auto world = new World(rules, map, ModeId.init, 1);
    Body below = Body(Vec3(-41, 0, height), PI);
    below.medium = height ? Medium.air : Medium.ground;
    const one = world.spawn(class_, 80, 1, below), other = world.spawn(class_, 80, 0, Body(Vec3(-44.4f, 0, 5), 0));
    launch(world, world.unit(one), bones, UnitId.init, 0);
    foreach (_; 0 .. 60)
        step(world, null);
    return whyNot(world, world.unit(one), step_, other, false);
}

unittest // Paths, leaps and pulls go along the ground and end at the wall, also from the top of two jumps, 2.69 yards up. Two ways lead up: a change of places with
// whoever stands above, and the step out of bones that were laid from the top of the jumps. From the ground they end 2.75 yards up, under the ledge
{
    const content = Content.named("../..", "free");
    string all;
    const rules = new Rules(content.load!Tables);
    const map = plansOf(content, all).find!(one => one.area.mode == hold)[0].map;
    uint tried;
    uint[] up, truly;
    string[] never;
    foreach (ref spell; rules.tables.spells)
        if (carries(rules, spell))
        {
            tried++;
            bool begun;
            CastFailure[] reasons;
            foreach (low; [-43.6f, -41, -34])
                foreach (height; [0f, 2.69f])
                    foreach (high; [-44.4f, -50])
                        foreach (friends; [false, true])
                            foreach (fromBelow; [false, true])
                                foreach (full; [false, true])       // full heat makes another spell of some
                                    {
                                        CastFailure reason;
                                        const isUp = climbs(rules, map, spell.id, low, height, high, friends, fromBelow, full, reason);
                                        if (isUp && !up.canFind(spell.id.value))
                                            up ~= spell.id.value;
                                        if (isUp && reason == CastFailure.none && !truly.canFind(spell.id.value))
                                            truly ~= spell.id.value;
                                        begun |= !rules.displacement(spell.id) || reason == CastFailure.none || reason == CastFailure.needsMarks;
                                        if (!reasons.canFind(reason))
                                            reasons ~= reason;
                                    }
            if (!begun)
                never ~= text(spell.id.value, reasons);
        }
    assert(tried > 20 && !never.length, text(tried, " ", never));
    assert(up == [238, 255] && truly == [255], text(up, truly));
    assert(stepsUp(rules, map, 0) == CastFailure.outOfRange && stepsUp(rules, map, 2.69f) == CastFailure.none);
}
