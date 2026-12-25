/// The long controls through the windows of two players: at the focus with a macro, what the one who is held is told, and the sign when it ends early.
module engine.apps.studio.test.longcontrolonline;

import engine.apps.studio.test.clicks : Table;
import engine.apps.studio.test.longcontrol : all;
import engine.client.banner : Mood;
import engine.core.input : Key;
import engine.game.defs : ClassId, SpellId;
import engine.game.launch : trigger;
import engine.game.unit : UnitId;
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
