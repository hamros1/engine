/// Whoever is slowed walks up what everybody walks up: on a veranda, the hearth and a stall of the village, on rims set in the court and at the old crossing,
/// in Studio's own fight and through the server, however many pictures there are in a second. Why it was not so is in game/test/slowedsteps.d.
module engine.apps.studio.test.slowedsteps;

import engine.apps.studio.fight : Fight;
import engine.apps.studio.screen : hudOf, looksOf;
import engine.apps.studio.sound : soundsOf;
import engine.apps.studio.tables : LookTables, spellNamesIn, visualsOf;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.repeated : Bodies;
import engine.apps.studio.test.rows : oneFight;
import engine.apps.studio.test.tooltips : testFonts;
import engine.apps.studio.test.yard : Yard;
import engine.apps.studio.world : Place;
import engine.assets.content : Content;
import engine.assets.sound : SoundData;
import engine.audio.mixer : Mixer;
import engine.client.speaker : Speaker;
import engine.client.view.stage : Stage;
import engine.core.input : InputEvent, Key;
import engine.core.math : length, Vec3;
import engine.game.collision : CollisionMap;
import engine.game.defs : AuraKind, ClassId, SpellId, Tables;
import engine.game.mapdata : buildCollision, MapSolidDef, MapTables, SolidKind;
import engine.game.movement : MoveLimits, stepBody;
import engine.game.rules : Rules;
import engine.game.space : limitsOf;
import engine.game.unit : Aura, AuraEffect, Body, Medium, UnitId;
import engine.game.world : World;
import engine.net : LinkSimulation;
import std.conv : text;
import std.math : abs, PI, sin, cos;

private enum oil = SpellId(123);                            // a slow and nothing else
private enum float[] slows = [0, 0.3f, 0.5f, 0.7f, 0.9f];
private enum float run = 8.5f, back = 5.5f;                 // yards a second, data/free/movement.txt

private float paceOf(float slow, bool backs) { return (backs ? back : run) * (1 - slow); }

private void slowBy(World w, UnitId who, float slow)
{
    if (!slow)
        return;
    const effect = &w.rules.effectsOf(oil)[0];
    assert(effect.aura == AuraKind.speedDown);
    Aura aura = {id: 60_000, spell: oil, caster: who, effects: [AuraEffect(effect.id, slow * 100)]};       // without an end
    w.unit(who).auras ~= aura;
    const limits = limitsOf(w, w.unit(who));                // forward one's own speed counts as well
    assert(abs(limits.backward - (1 - slow)) < 0.001f && limits.forward < 1, text(limits));
}

/// A way of so many yards from a place on the ground, and how high one stands at its end.
private struct Way { string map; Vec3 from; float turn; float yards; float height; }

unittest // Straight at real things: a veranda of 0.5, the hearth of 1.04, a stall of 1.12. A run of 8.5 reaches up to
// 1.3333 - (0.3333 - 0.1417) * 0.6428 / 0.7660 = 1.1725 yards, and so does everybody else
{
    const content = Content.named("../..", "free");
    const rules = new Rules(content.load!Tables).movement;
    Way[] ways = [Way("tomoshibi", Vec3(18.5f, 10.95f, 0), 90, 1.6f, 0.5f), Way("tomoshibi", Vec3(4.8f, -7.75f, 0), -90, 1.4f, 1.04f),
        Way("tomoshibi", Vec3(12, 6.6f, 0), 90, 1.6f, 1.12f)];
    foreach (name; ["court", "old_crossing"])                                   // the rims lie 1 yard east of a free place
        foreach (height; [0.1f, 0.2f, 1 / 3f, 0.5f, 0.8f, 1, 1.165f, 1.18f])
            ways ~= Way(name, Vec3(1, -2, 0), 0, 2, height > 1.17f ? -height : height);
    foreach (way; ways)
    {
        auto places = content.at(way.map).load!MapTables;
        if (way.map != "tomoshibi")
            places.solids ~= MapSolidDef(900, SolidKind.box, Vec3(3, -2, 0), Vec3(2, 2, abs(way.height)));
        const map = buildCollision(places);
        const ahead = Vec3(cos(way.turn * PI / 180), sin(way.turn * PI / 180), 0);
        foreach (slow; slows)
            foreach (backs; [false, true])
            {
                auto body_ = Body(way.from, (way.turn + (backs ? 180 : 0)) * PI / 180);
                body_.direction = ahead;
                foreach (_; 0 .. cast(int)(way.yards * 60 / paceOf(slow, backs)))
                {
                    stepBody(map, rules, body_, MoveLimits(false, 1 - slow, 1 - slow));
                    assert(body_.medium == Medium.ground, text(way, slow, backs, body_.position));
                }
                assert(abs(body_.position.z - (way.height > 0 ? way.height : 0)) < 0.001f, text(way, slow, backs, body_.position));
            }
    }
}

/// From a yard before the veranda straight at it, until the house behind it stops them: its front is at 13.2, and a body has a radius of a third.
private enum begin = Vec3(18.5f, 10.95f, 0);
private enum float stop = 13.2f - 1 / 3f, top = 0.5f;

private void key(Fight fight, Key which, bool down)
{
    InputEvent event = {kind: down ? InputEvent.Kind.keyDown : InputEvent.Kind.keyUp, key: which};
    fight.handle(event);
}

private void turnTo(Fight fight, bool backs)
{
    fight.play.actions.controls.restart(backs ? -PI / 2 : PI / 2);
}

private bool isUp(Vec3 at) { return abs(at.z - top) < 0.01f && abs(at.y - stop) < 0.02f && abs(at.x - begin.x) < 0.02f; }

unittest // Alone, with 180, 60 and 20 pictures a second
{
    const content = Content.named("../..", "free");
    const rows = content.load!LookTables;
    const rules = new Rules(oneFight(content.load!Tables));
    Place place = {collision: buildCollision(content.at("tomoshibi").load!MapTables)};
    auto bodies = Bodies.load();
    auto hud = hudOf(rows, content);
    hud.resize(1280, 768, testFonts(rows));
    foreach (pictures; [180, 60, 20])
        foreach (slow; slows)
            foreach (backs; [false, true])
            {
                auto speaker = new Speaker(new Mixer, rows.sounds, rows.soundGroups, new SoundData[][](rows.sounds.length));
                auto fight = new Fight(&place, rules, bodies.sides, spellNamesIn(content, rows), begin, () => new Stage(rows.weaponMotions, rows.spellMotions),
                    looksOf(rows), hud, rows.marks[0].picture, soundsOf(rows), speaker, null, visualsOf(rows));
                auto w = cast(World) fight.play.world;
                const me = fight.play.own;
                void advance(double seconds)
                {
                    foreach (_; 0 .. cast(int)(seconds * pictures + 0.999))
                        fight.advance(1.0 / pictures, [1280, 768]);
                }
                advance(0.1);
                w.unit(me).body_.position = begin;
                slowBy(w, me, slow);
                turnTo(fight, backs);
                key(fight, backs ? Key.s : Key.w, true);
                advance(2 / paceOf(slow, backs) + 0.1);             // for 1.917 yards
                assert(isUp(w.unit(me).body_.position) && w.unit(me).body_.medium == Medium.ground, text(pictures, " ", slow, backs, w.unit(me).body_.position));
            }
}

unittest // Through the server with 80 ms each way: it has them up there too, and what is shown never springs back
{
    foreach (pictures; [180, 60, 20])
        foreach (slow; slows)
            foreach (backs; [false, true])
            {
                if (pictures != 60 && slow != 0 && slow != 0.5f && slow != 0.9f)
                    continue;
                auto pair = new Pair(true, ClassId(3), ClassId(4), 10, "free", Bodies.load().sides, yard: Yard.empty, line: LinkSimulation(80));
                auto fight = pair.windows[0];
                const own = &pair.connections[0].client.world;
                pair.run(60);
                World w;
                UnitId me;
                w = cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
                me = w.at(own.area.you);
                w.unit(me).body_.position = begin;
                slowBy(w, me, slow);
                pair.run(60);
                assert(length(own.own.shown - begin) < 0.02f, text(own.own.shown));
                turnTo(fight, backs);
                key(fight, backs ? Key.s : Key.w, true);
                uint due;
                Vec3 before = own.own.shown;
                foreach (_; 0 .. cast(int)((2 / paceOf(slow, backs) + 0.5) * 60) / 3 * 3)
                {
                    pair.seconds = ++pair.steps / 60.0;
                    pair.matches.step(pair.gate, pair.gate.poll(pair.seconds, &pair.matches.tickOf), pair.seconds);
                    pair.gate.flush();
                    due += pictures;
                    for (; due >= 60; due -= 60)
                    {
                        fight.advance(1.0 / pictures, [1280, 768]);
                        const now = own.own.shown;
                        // A picture between two steps may be a few hundredths too high, or go some way into the house behind, at a run as well, and that fades.
                        // Before the house nothing goes back, and nothing falls below the rim again
                        assert(now.y > (before.y < stop ? before.y : stop) - 0.02f && now.z > (before.z < top ? before.z : top) - 0.02f && now.z < top + 0.1f, text(pictures, " ", slow, backs, before, now));
                        before = now;
                    }
                    pair.windows[1].advance(1.0 / 60, [1280, 768]);
                }
                assert(isUp(w.unit(me).body_.position), text(pictures, " ", slow, backs, w.unit(me).body_.position));
                assert(isUp(own.own.shown) && isUp(own.own.state.body_.position), text(pictures, " ", slow, backs, own.own.shown));
            }
}
