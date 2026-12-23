/// What the thrown player sees of a throw which arrives with most of its way gone.
module engine.apps.studio.test.thrown;

import engine.apps.studio.test.rows : even;
import engine.assets.content : Content;
import engine.client.predict.moving : Mover;
import engine.core.flags : Flags;
import engine.core.math : Vec3;
import engine.core.time : Tick;
import engine.game.control : Button, OwnState;
import engine.game.defs : SpellId, Tables;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.rules : Rules;
import engine.game.unit : Body, Travel;
import std.math : abs;

unittest // Impale's throw glides. The same distance without a path is a correction, and shown at once.
{
    const content = Content.named("../..", "free");
    const rules = new Rules(even(content.load!Tables));
    const map = buildCollision(content.at.load!MapTables);
    const effect = rules.effectsOf(SpellId(55))[0];
    assert(effect.travelDistance == 5 && effect.travelSpeed == 30); // half a yard a step, ten steps
    foreach (thrown; [true, false])
    {
        auto owner = Mover(map, rules.movement, OwnState(Tick(0), 0, Body(Vec3(0, -3, 0))));
        foreach (_; 0 .. 12)
            owner.step(Flags!Button.init, 0);
        // The server has taken two steps of the throw. The ten inputs after that contain the other eight.
        auto report = OwnState(Tick(20), 2, Body(Vec3(thrown ? 1 : 5, -3, 0)));
        if (thrown)
            report.body_.travel = Travel(Vec3(effect.travelSpeed, 0, 0), 8, 1, 0, true);
        owner.answer(report);
        assert(abs(owner.state.body_.position.x - 5) < 0.0001f);
        assert(abs(owner.shown.x - (thrown ? 0 : 5)) < 0.0001f);
        owner.step(Flags!Button.init, 0);
        assert(abs(owner.shown.x - (thrown ? 0.75f : 5)) < 0.0001f); // 5 - 5 * 0.85
        foreach (_; 0 .. 13)
            owner.step(Flags!Button.init, 0);
        assert(abs(owner.shown.x - (thrown ? 4.4862f : 5)) < 0.001f); // 5 - 5 * 0.85^14
        // A later mistake of more than three yards is again shown at once.
        report = OwnState(Tick(40), 26, Body(Vec3(9, -3, 0)));
        owner.answer(report);
        assert(abs(owner.shown.x - 9) < 0.0001f);
    }
}
