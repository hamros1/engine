/// Two fighters on a stage, and checks through its public interface.
module engine.client.view.stagetest;

version (unittest):
import engine.client.view.animator : Showing;
import engine.client.view.motions : Motion;
import engine.client.view.moves : Moves;
import engine.client.view.stage;
import engine.game.defs : SpellId;
import engine.game.events;
import engine.game.unit : UnitId;
import engine.client.view.animatortest : sampleBones, sampleSet;

package enum first = UnitId(1), second = UnitId(2);

/// Both have the weapon with number 7. Strikes react at 100 and hit at 400 ms.
package Stage twoFighters()
{
    auto set = sampleSet;
    const weapons = [
        WeaponMotionDef(1, 7, Motion.strikeOneHand, Motion.strikeOffHand, Motion.readyOneHand, Motion.parryOneHand),
        WeaponMotionDef(2, noWeapon, Motion.strikeEmpty, Motion.strikeOffHand, Motion.readyEmpty, Motion.parryEmpty),
    ];
    auto stage = new Stage(weapons, [SpellMotionDef(1, SpellId(5), Motion.aimAtOne, Motion.launchAtOne, Motion.flinchFighting)]);
    foreach (_; 0 .. 2)
    {
        Look look = {bones: sampleBones, motions: set, weapons: [7, noWeapon]};
        stage.add(look, 0);
    }
    return stage;
}

package size_t shownAfter(Stage stage, uint frames, bool alive = true)
{
    foreach (i; 0 .. frames)
    {
        Showing[2] units;
        units[1].alive = alive;
        stage.advance(units, first, 1.0f / 60);
    }
    return stage.results.length;
}

package GameEvent blow(Outcome outcome, int amount = 0)
{
    Damaged damaged = {source: first, target: second, outcome: outcome, amount: amount};
    return GameEvent(damaged);
}

unittest // the second unit becomes the first and goes on with its strike, and what was meant for whoever left is dropped
{
    auto stage = twoFighters;
    Damaged back = {source: second, target: first, amount: 7};
    stage.heard([GameEvent(back)]);
    shownAfter(stage, 6);
    assert(stage.intoAction(second) > 99 && stage.intoAction(second) < 101);
    Look look(UnitId) => Look(sampleBones, sampleSet, [7, noWeapon]);
    stage.arrange(Moves([second]), &look, id => 0.0f);
    assert(stage.intoAction(first) > 99 && stage.intoAction(first) < 101 && !stage.results.length);
    Showing[1] alone;
    foreach (_; 0 .. 60)
        stage.advance(alone, first, 1.0f / 60);
    assert(!stage.results.length);

    // the striker leaves before the blade arrives: the blow still shows, from nobody
    stage = twoFighters;
    stage.heard([blow(Outcome.hit, 10)]);
    shownAfter(stage, 6);
    stage.arrange(Moves([second, UnitId.init]), &look, id => 1.5f);
    assert(stage.results.length == 1 && !stage.results[0].source && stage.results[0].target == first && stage.results[0].amount == 10);
    assert(stage.intoAction(second) == -1);
}

unittest // an auto attack shows at its marker, a spell at once, and the next blow pushes the last one out
{
    auto stage = twoFighters;
    stage.heard([blow(Outcome.hit, 10)]);
    assert(shownAfter(stage, 23) == 0 && shownAfter(stage, 2) == 1);        // 383 and 417 ms
    assert(shownAfter(stage, 60) == 1);
    Damaged spell = {source: first, target: second, spell: SpellId(5), amount: 20};
    stage.heard([GameEvent(spell)]);
    assert(stage.results.length == 2);
    stage.heard([blow(Outcome.hit, 30)]);
    stage.heard([blow(Outcome.hit, 40)]);
    assert(stage.results.length == 3 && stage.results[2].amount == 30);
    assert(shownAfter(stage, 60) == 4 && stage.results[3].amount == 40);
}

unittest // a strike that is cut off still shows its result, once
{
    auto stage = twoFighters;
    stage.heard([blow(Outcome.hit, 10)]);
    Showing[2] units;
    units[0].alive = false;
    foreach (i; 0 .. 120)
        stage.advance(units, first, 1.0f / 60);
    assert(stage.results.length == 1);
}
