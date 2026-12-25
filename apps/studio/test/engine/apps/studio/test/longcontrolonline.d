/// The long controls through the windows of two players: at the focus with a macro, what the one who is held is told, and the sign when it ends early.
module engine.apps.studio.test.longcontrolonline;

import engine.apps.studio.sound : soundsOf;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.clicks : Table;
import engine.apps.studio.test.longcontrol : all;
import engine.assets.content : Content;
import engine.client.banner : Mood;
import engine.client.sounds : SoundingBody, Sounds;
import engine.core.input : Key;
import engine.core.math : cross, dot, normalized, Vec3;
import engine.game.defs : ClassId, SpellId, Tables;
import engine.game.events : AuraEnd, AuraRemoved, GameEvent;
import engine.game.launch : trigger;
import engine.game.rules : Rules;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.scene.effects : EffectVertex;
import engine.scene.frame : Frame;
import std.algorithm : min;
import std.conv : text;
import std.math : abs;

private enum ClassId[4] casters = [ClassId(9), ClassId(4), ClassId(7), ClassId(10)];
private enum string[4] names = ["Sleep", "Swallow", "Blackout", "Stone Prison"], bars = ["curse_caster", "living_weapon_caster", "machine_caster", "psychic_caster"];

unittest // A macro at the focus casts each of them, and the target stays who it was. The enemy is told what holds them and what ends it, and both see the time.
{
    foreach (i, class_; casters)
        foreach (delayed; [false, true])
        {
            const macros = text("[shared 1]\nname = a\ntext = /cast [@focus,harm] ", names[i], "\n[shared 2]\nname = b\ntext = /focus\ntext = /target player\n");
            auto t = new Table(delayed, 12, bars[i] ~ " = macro 1, macro 2", macros, mine: class_);
            auto fight = t.fight;
            t.tap(Key.tab);
            t.run(15);
            t.tap(Key.digit2);
            t.run(15);
            assert(!fight.screen.target.hostile && fight.screen.focus.hostile, names[i]);
            t.tap(Key.digit1);
            t.run(15);
            assert(fight.screen.player.cast_.name == names[i], text(names[i], " / ", fight.screen.player.cast_.name));
            t.run(130);
            const held = t.pair.windows[1].screen.held, mark = fight.screen.focus.important;
            assert(!fight.screen.target.hostile && fight.screen.target.there);
            assert(held.title == names[i] && held.words.length > 20 && held.left > 0.7f && held.left < 1, text(held));
            assert(mark.picture.length && mark.left > (i == 3 ? 3.5f : 6) && abs(mark.left - held.seconds) < 0.5f, text(mark));
            assert(!fight.screen.held.title.length && fight.screen.focus.controls.length == 1 && fight.screen.focus.controls[0].share == "1/2");
        }
}

/// How much of what lies behind reaches the eye along this line: 1 is a clear view, 0 a wall.
private float seenThrough(const EffectVertex[] all, Vec3 eye, Vec3 goal)
{
    const way = normalized(goal - eye), side = normalized(cross(way, Vec3(0, 0, 1))), rise = cross(side, way);
    float left = 1;
    for (size_t i; i + 2 < all.length; i += 3)
    {
        float[2][3] at;
        bool before = true;
        foreach (k, ref p; at)
        {
            const rel = all[i + k].position - eye, far = dot(rel, way);
            before &= far > 0.1f;
            p = [dot(rel, side) / far, dot(rel, rise) / far];
        }
        float turn(int a, int b) => at[a][0] * at[b][1] - at[a][1] * at[b][0];
        const one = turn(0, 1), two = turn(1, 2), three = turn(2, 0);
        if (before && (one > 0 && two > 0 && three > 0 || one < 0 && two < 0 && three < 0))
            left *= 1 - min(1f, all[i].colour.w);
    }
    return left;
}

unittest // Whoever is swallowed or shut in sees the fight through it, and everybody else sees a wall.
{
    foreach (i; [1, 3])
    {
        auto t = new Table(false, 12, mine: casters[i]);
        auto server = cast(World) t.pair.matches.stateOf(t.pair.connections[0].client.welcome.session);
        trigger(server, server.unit(UnitId(1)), all[i], UnitId(2));
        t.run(90);
        foreach (viewer; 0 .. 2)
        {
            Frame frame;
            t.pair.windows[viewer].show(frame, null, 16f / 9);
            const middle = t.pair.windows[viewer].feet(UnitId(2)) + Vec3(0, 0, 1.3f);
            const left = seenThrough(frame.effects, frame.camera.position, middle);
            assert(viewer ? left > 0.6f : left < 0.01f, text(names[i], " ", viewer, " ", left));
        }
    }
}

unittest // The caster hears that the time is over, the one who was held does not need to be told. When it ends early both hear it.
{
    const content = Content.named("../..", "free");
    const looks = content.load!LookTables;
    const rules = new Rules(content.load!Tables);
    foreach (spell; all)
        foreach (own; [UnitId(1), UnitId(2)])
            foreach (how; [AuraEnd.expired, AuraEnd.broken, AuraEnd.removed])
            {
                auto sounds = new Sounds(rules, soundsOf(looks), [SoundingBody.init, SoundingBody.init], own);
                sounds.heard([GameEvent(AuraRemoved(UnitId(2), UnitId(1), spell, how))]);
                assert(sounds.cues.length == (own == UnitId(1) || how != AuraEnd.expired), text(spell, own, how));
            }
}
