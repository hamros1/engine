/// The words and numbers a player sees, on the same rows the two studios load.
module engine.apps.studio.test.tooltips;

import engine.apps.studio.screen : looksOf;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.livingweapon : duel, play, use, order;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.rows : castMs, lastingSteps, stepsOf;
import engine.assets.content : Content;
import engine.client.tooltips : Tooltips;
import engine.client.turns : noteOf;
import engine.core.input : Key;
import engine.core.time : Tick, Ticks;
import engine.game.amounts : weaponRange;
import engine.game.auras : updateAuras;
import engine.game.defs;
import engine.game.launch : trigger;
import engine.game.rules : Rules;
import engine.game.step : step, StopAttack;
import engine.game.unit;
import engine.game.uses : spendUse, restoreUse;
import engine.game.world : World;
import engine.uimodel.views : FrameOf;
import std.algorithm : canFind;
import std.conv : text;
import std.exception : collectExceptionMsg;

private enum melee = ClassId(3), caster = ClassId(4);
private enum first = UnitId(1), other = UnitId(2);
private enum beam = SpellId(59), fast = SpellId(67), impale = SpellId(55), instant = SpellId(228);

/// The line for a wind-up, in seconds with three digits.
package string castLine(uint ms)
{
    import std.format : format;
    return format!"%.3g sec cast"(ms / 1000.0);
}

package Tooltips tipsOf(const World w)
{
    return new Tooltips(w.rules, looksOf(Content.named("../..", "free").load!LookTables));
}

unittest // Every button says what it becomes and when, from the rows. A form says whose button it is. A form with the same name is not told, nor one of a talent that is not chosen
{
    void notes(uint class_, string[uint] wanted)
    {
        auto w = duel(ClassId(class_), 1, caster);
        auto tips = tipsOf(w);
        foreach (id, note; wanted)
            assert(tips.noteOf(w, w.unit(first), SpellId(id)) == note, tips.noteOf(w, w.unit(first), SpellId(id)));
    }
    notes(5, [94: "50 Heat: Barrage", 99: "50 Heat: Reel", 100: "50 Heat: Shock Palm", 101: "100 Heat: Meltdown", 213: "", 211: ""]);
    notes(3, [53: "Also Crack, Grind", 55: "Also Reap, Bore", 71: "Then: Last Bite"]);
    notes(10, [246: "", 147: "When empty: Pebble"]);
    notes(9, [139: "When empty: Nail"]);
    auto w = duel(ClassId(5), 1, caster);
    auto tips = tipsOf(w);
    assert(tips.buttonTooltip(w, first, SpellId(100)).description.canFind("\nFrom 50 Heat: Shock Palm. Draws the palm back"));
    assert(tips.buttonTooltip(w, first, SpellId(206)).description.canFind("\nInstead of Hamstring"));
}

unittest // Both have a Force of 6. Truncate each tick before summing it.
{
    auto w = duel(melee, 1, caster);
    auto tips = tipsOf(w);
    auto button(uint id) { return tips.buttonTooltip(w, id >= 58 && id != 62 ? other : first, SpellId(id)); }
    auto weapon = weaponRange(w.rules, w.unit(first), Hand.main, true);
    assert(weapon.low == 4800 && weapon.high == 4800);
    const lunge = tips.buttonTooltip(w, other, SpellId(69));
    assert(lunge.range == "25 yd range" && lunge.description.canFind("15 yards"));
    assert(button(53).description.canFind("leaps there: 9,360 damage"));
    assert(button(54).description.canFind("2,288 damage and makes it bleed for another 16,224 over 9 seconds"));
    assert(button(55).description.canFind("through the target: 46,800 damage with what you have now, and 5,000 of it for each Growth"));
    assert(button(55).description.canFind("Knocks the target back up to 5 yards."));
    assert(button(57).description.canFind("for 3 seconds. The next shot, curse or heal it uses is eaten"));
    assert(button(57).description.canFind("beyond 12 yards"));
    assert(button(65).description.canFind("16,640 damage. Stores up to 3 uses and recovers one every 3 seconds"));
    assert(button(58).description.canFind("90,480 damage over 18 seconds. Each tick has a 10% chance"));
    assert(button(58).description.canFind("Whoever on your side hits the target is healed for 40% of the damage."));
    assert(button(58).description.canFind("nearest living ally within 10 yards and in line of sight"));
    assert(button(59).description.canFind("62,400 damage"));
    assert(button(60).description.canFind("within 10 yards take 27,040 damage and move 50% slower for 6 seconds"));
    assert(button(61).description.canFind("up to 2.5 seconds"));
    assert(button(62).description.canFind("For each of them, hard plates absorb 14,500 damage, for up to 5 seconds"));
    assert(button(62).description.canFind("3 pieces fall to the ground for 8 seconds"));
    foreach (i, id; [53u,54,55,57,65,58,59,60,61,62])
    {
        const tip = button(id);
        assert(tip.cost == ["","","All your Growths","1 Growth",
            "1 Growth","","","1 Growth","1 Growth","All your Growths"][i]);
        assert(tip.range == (i < 4 ? "Melee Range" : ["30 yd range","30 yd range","35 yd range","","30 yd range",""][i-4]));
        assert(tip.cast_ == (id == 55 ? "1.59 sec cast" : id == 59 ? "1.94 sec cast"
            : "Instant"));
        const cd = [0,0,10,10,0,0,10,30,20,30][i];
        assert(tip.cooldown == (cd ? text(cd, " sec cooldown") : "") && !tip.remaining.length);
    }
}

unittest // Two stacks, three, another at the cap, interrupt, school lock, and finally launch.
{
    auto w = duel(caster, 1, melee);
    auto tips = tipsOf(w);
    auto button() { return tips.buttonTooltip(w, first, beam); }
    auto a = &w.unit(first);
    const ms = castMs(w, first, beam), slow = castLine(ms), half = castLine(ms / 2);
    assert(castLine(2017) == "2.02 sec cast" && castLine(1008) == "1.01 sec cast");
    foreach (_; 0 .. 2)
        trigger(w, *a, fast, first);
    assert(button.cast_ == slow && button.description.canFind("At 3 stacks"));
    a.cooldowns ~= Cooldown(beam, Tick(480));
    trigger(w, *a, fast, first);
    assert(button.cast_ == half && !button.remaining.length);
    a.cooldowns ~= Cooldown(beam, Tick(480));
    play(w, 60);
    trigger(w, *a, fast, first);
    assert(button.remaining == "Cooldown remaining: 7 sec");
    assert(tips.auraTooltip(w, a.auras[$-1]).remaining == "10 seconds remaining");
    a.cooldowns = null;
    play(w, 1, use(first, 59));
    assert(!button.remaining.length && a.globalCooldownEnds > w.now);
    play(w, 1, use(other, 57));
    assert(!a.isCasting && a.cooldowns.length == 1);        // Lash ate it
    assert(button.remaining == text("Cooldown remaining: ", w.rules.spell(beam).cooldownMs / 1000, " sec"));
    assert(button.cast_ == half && button.description.canFind("twice as fast"));
    a.cooldowns = null;
    play(w, 1, order(other, StopAttack()));    // isolate the next cast from auto attack pushback
    assert(!button.remaining.length && button.cast_ == half);
    play(w, stepsOf(ms / 2) + 1, use(first, 59));
    assert(button.cast_ == slow);
    assert(button.remaining == text("Cooldown remaining: ", w.rules.spell(beam).cooldownMs / 1000, " sec"));
}

unittest // Instant, neutral descriptions on another player's aura, expiry and empty stores.
{
    auto w = duel(melee);
    auto tips = tipsOf(w);
    foreach (n; 1 .. 4)
    {
        trigger(w, w.unit(other), fast, other);
        const tip = tips.auraTooltip(w, w.unit(other).auras[$-1]);
        assert(!tip.description.canFind("your") && tip.description.canFind("refreshes all stacks to 10 seconds"));
    }
    trigger(w, w.unit(first), instant, first);
    assert(tips.buttonTooltip(w, first, impale).cast_ == "Instant");
    play(w, 600);
    assert(tips.buttonTooltip(w, first, impale).cast_ == castLine(castMs(w, first, impale)));
    assert(tips.buttonTooltip(w, other, beam).cast_ == castLine(castMs(w, other, beam)));
    const shard = w.rules.spell(SpellId(65));
    foreach (_; 0 .. 3)
    {
        assert(!tips.buttonTooltip(w, other, shard.id).remaining.length);
        spendUse(w, w.unit(other), shard);
    }
    assert(tips.buttonTooltip(w, other, shard.id).remaining == "Cooldown remaining: 3 sec");
    restoreUse(w.unit(other), shard);
    assert(!tips.buttonTooltip(w, other, shard.id).remaining.length);
}

unittest // No observation of source or amount required, even on first sight.
{
    auto w = duel(caster, 1, melee);
    auto tips = tipsOf(w);
    Aura aura;
    auto inspect(uint id)
    {
        aura.spell = SpellId(id);
        return tips.auraTooltip(w, aura);
    }
    assert(inspect(54).description == "Bleeding for 5,408 damage every 3 seconds.");
    assert(inspect(58).description.canFind("Taking 15,080 damage every 3 seconds."));
    assert(inspect(60).description == "Moving 50% slower.");
    assert(inspect(61).description == "Stunned.");
    assert(inspect(62).description == "Absorbs damage. Leaves pieces on the ground if it is broken.");
    foreach (id; [7u,9,10,37,58,60,61])
        assert(inspect(id).kind == "Magic");
    assert(inspect(50).kind == "Poison" && !inspect(1).kind.length);
    assert(!inspect(22).remaining.length && !inspect(22).kind.length);
    aura.ends = Tick(3600);
    assert(inspect(7).remaining == "1 minute remaining");
    w.now = Tick(1);
    assert(inspect(7).remaining == "59 seconds remaining");
    w.now = Tick(3540);
    assert(inspect(7).remaining == "1 second remaining");
    w.now = Tick(3541);
    assert(inspect(7).remaining == "0 seconds remaining");
    assert(!inspect(7).description.length);
    assert(!tips.buttonTooltip(w, first, SpellId(1)).description.length);
    assert(!tips.buttonTooltip(w, other, SpellId(16)).description.length);
}

unittest // Corrupt one real row at a time. Reject even two levels producing the same answer.
{
    const content = Content.named("../..", "free");
    foreach (fault; ["class", "level", "roll", "modifier", "field", "index"])
    {
        auto rows = content.load!Tables;
        auto looks = content.load!LookTables;
        if (fault == "class")
            rows.classSpells ~= ClassSpellDef(0, caster, SpellId(54));
        if (fault == "level")
            foreach (row; rows.classStats.dup)
                if (row.class_ == melee)
                {
                    --row.level;
                    rows.classStats ~= row;
                }
        foreach (ref row; rows.effects)
        {
            if (fault == "roll" && row.spell == SpellId(54) && row.periodMs)
                row.max++;
            if (fault == "modifier" && row.spell == SpellId(9))
                row.stat = Stat.forceBonus;
        }
        foreach (ref row; looks.spellTexts)
            if (row.spell == SpellId(54))
            {
                if (fault == "field") row.auraText = "{2.radius}";
                if (fault == "index") row.auraText = "{3.damage}";
            }
        const rules = new Rules(rows);
        const reason = collectExceptionMsg(new Tooltips(rules, looksOf(looks)));
        assert(reason.canFind("Rend"), reason);
        if (fault == "level" || fault == "class")
            assert(reason.canFind("ambiguous casting build"));
        if (fault == "roll" || fault == "modifier")
            assert(reason.canFind("variable"));
    }
}

unittest // Same launch, rolls, tick events, health, and next random value, even with repeated queries.
{
    foreach (owner; [melee, caster])
    {
        auto w = duel(owner), control = duel(owner);
        auto tips = tipsOf(w);
        foreach (frame; 0 .. 390)
        {
            foreach (ref row; w.rules.tables.classSpells)
                if (row.class_ == owner)
                    tips.buttonTooltip(w, first, row.spell);
            foreach (ref unit; w.units)
                foreach (ref aura; unit.auras)
                    tips.auraTooltip(w, aura);
            auto commands = frame == 0 ? [use(first, owner == melee ? 54 : 58)]
                : frame == 90 ? [use(first, owner == melee ? 53 : 65)] : null;
            const a = step(w, commands);
            const b = step(control, commands);
            assert(a == b && w.random == control.random);
        }
        assert(w.unit(other).health == control.unit(other).health && w.random.next == control.random.next);
    }
}

unittest // Both ends see the same numeric aura despite different power stats. The
         // server reports what Lash ate in the existing readiness timer, also with loss.
{
    foreach (loss; [false, true])
    {
        auto pair = new Pair(loss, caster, melee, 3, "free");
        void press(size_t player, Key key, uint frames)
        {
            pair.key(player, key);
            pair.key(player, key, false);
            pair.run(frames);
        }
        press(0, Key.tab, 2);
        press(1, Key.tab, 2);
        press(0, Key.digit2, 85);
        auto world = pair.connections[0].view.world;
        auto tips = tipsOf(world);
        foreach (link; pair.connections)
        {
            auto w = link.view.world;
            const aura = w.unit(other).auras[$-1];
            assert(aura.spell == SpellId(58) && w.rules.effect(aura.effects[0].def).min == 14_500);
            assert(aura.effects[0].amount == 15_080); // the snapshot has the caster's Force in it
            assert(tips.auraTooltip(w, aura).description.canFind("15,080 damage every 3 seconds"));
        }
        const half = castLine(castMs(world, first, beam) / 2);
        foreach (_; 0 .. 3)
            press(0, Key.digit1, 84);
        assert(tips.buttonTooltip(world, first, beam).cast_ == half);
        press(0, Key.digit3, 18);
        assert(pair.windows[0].screen.player.cast_.active);
        press(1, Key.digit5, 24);
        const slot = pair.windows[0].screen.slots[2];
        const locked = tips.buttonTooltip(world, first, beam);
        assert(!pair.windows[0].screen.player.cast_.active && slot.glows);
        assert(slot.cooldownLeft > 9 && slot.cooldownLeft <= 10 && locked.cast_ == half);
        assert(locked.remaining == text("Cooldown remaining: ", cast(int) slot.cooldownLeft, " sec"));
        assert(!tips.buttonTooltip(world, first, SpellId(65)).remaining.length);
        pair.run(600);
        assert(!tips.buttonTooltip(world, first, beam).remaining.length);
    }
}

package auto testFonts(const ref LookTables rows)
{
    import engine.core.math : Vec4;
    import engine.scene.font : Font, Letter;
    import engine.scene.frame : AssetId;

    auto fonts = new Font[rows.textStyles.length];
    foreach (i, ref font; fonts)
    {
        font.height = rows.textStyles[i].height;
        font.picture = AssetId(i + 1);
        foreach (dchar c; ' ' .. '~' + 1)
            font.letters[c] = Letter(Vec4.init, 0, 0, 5, 8, 5);
    }
    return fonts;
}

unittest // Hit test after layout, including resize, empty slots, hiding the cursor and
         // changing the target. An expired or removed aura leaves no stale hover.
{
    import engine.apps.studio.screen : hudOf;
    import engine.apps.studio.tables : barOf;
    import engine.client.models : Models, PlateChoice;
    import engine.client.input.controls : Controls;
    import engine.core.input : InputEvent, MouseButton;
    import engine.core.math : Mat4, Vec3;

    const content = Content.named("../..", "free");
    const rows = content.load!LookTables;
    auto w = duel(caster, 1, melee);
    auto hud = hudOf(rows, content);
    auto models = new Models(looksOf(rows), hud.colourNames, tipsOf(w), w);
    const bar = barOf(rows, caster);
    auto fonts = testFonts(rows);
    Controls controls;
    auto draw(UnitId target = other)
    {
        hud.pointerPosition = controls.pointerPosition;
        hud.show(models.view(w, first, target, UnitId.init, bar, PlateChoice(false)), 0);
        return hud.draw(Mat4.init, unit => Vec3.init, models).quads.dup;         // the next picture uses the same memory
    }
    auto look(float x, float y, UnitId target = other)
    {
        InputEvent e = {kind: InputEvent.Kind.pointer, x: x, y: y};
        controls.handle(e);
        return draw(target);
    }
    hud.resize(1280, 768, fonts);
    const blank = look(0, 0);
    const visible = look(387, 729);
    assert(visible.length > blank.length && visible[0 .. blank.length] == blank);
    foreach (kind; [InputEvent.Kind.pointerLeft, InputEvent.Kind.focusLost])
    {
        controls.handle(InputEvent(kind));
        assert(draw() == blank && draw() == blank);
        assert(look(387, 729) == visible);
    }
    assert(look(663, 729).length > blank.length); // seventh spell
    assert(look(709, 729).length > blank.length); // the ultimate
    assert(look(801, 729).length > blank.length); // tether, the tenth
    assert(look(847, 729) == blank); // empty eleventh slot
    foreach (ref q; visible[blank.length .. $])
        assert(q.place.x > 1000 && q.place.z <= 1280 && q.place.w <= 768);
    InputEvent down = {kind: InputEvent.Kind.buttonDown, button: MouseButton.right};
    controls.handle(down);
    assert(look(387, 729) == blank);
    down.kind = InputEvent.Kind.buttonUp;
    controls.handle(down);
    hud.resize(1600, 768, fonts);
    assert(look(387, 729) == look(0, 0));
    assert(look(547, 729).length == visible.length);
    trigger(w, w.unit(first), SpellId(58), other);
    const before = look(1100, 634);
    controls.handle(InputEvent(InputEvent.Kind.focusLost));
    assert(draw() == look(0, 0));
    assert(before.length > look(0, 0).length);
    assert(look(1100, 634, UnitId.init) == look(0, 0, UnitId.init));
    assert(models.auraTooltip(FrameOf.target, 0).title == "");
    assert(look(1100, 634) == before);
    assert(models.auraTooltip(FrameOf.target, 0).remaining == "18 seconds remaining");
    play(w, 60);
    look(1100, 634);
    assert(models.auraTooltip(FrameOf.target, 0).remaining == "17 seconds remaining");
    play(w, 1020);
    assert(look(1100, 634) == look(0, 0));
}

unittest // A build with a different sole level remains unambiguous. A lower level
         // where the spell has not been learned does not supply a second build.
{
    const content = Content.named("../..", "free");
    auto rows = content.load!Tables;
    foreach (ref stat; rows.classStats)
        if (stat.class_ == caster)
            ++stat.level;
    foreach (ref known; rows.classSpells)
        if (known.spell == SpellId(58) || known.spell == SpellId(60) || known.spell == SpellId(89))
            known.level = 81;
    ClassStatDef earlier = {class_: caster, level: 80, stat: Stat.force, value: 9};
    rows.classStats ~= earlier;
    foreach (ref stat; rows.classStats)
        if (stat.class_ == caster && stat.level == 81 && stat.stat == Stat.force)
            stat.value += 1;
    const rules = new Rules(rows);
    auto looks = content.load!LookTables;
    auto tips = new Tooltips(rules, looksOf(looks));
    Aura aura = {spell: SpellId(58)};
    auto w = duel(melee);
    assert(tips.auraTooltip(w, aura).description.canFind("15,660 damage")); // 14,500 x 1.08
    looks.tooltipTexts[0].text = "{unavailable}";
    assert(collectExceptionMsg(new Tooltips(rules, looksOf(looks))).canFind("tooltip_texts"));
}

unittest // The tooltip stands over the small buttons, which end 10 + 2 * 28 + 3 = 69 units over the edge. At 960 by 1080 they stand over the frame of the target, up to 27 + 67 + 72 = 166, and over the reminder, up to 210 + 26 = 236: they end at 236 + 3 + 59 = 298. With those elsewhere a 960 by 1080 window lifts it over the bar, and at the same height a wide window has room beside that
{
    import engine.apps.studio.screen : hudOf;
    import engine.apps.studio.tables : barOf;
    import engine.client.models : Models, PlateChoice;
    import engine.core.math : Mat4, Vec3;
    import std.math : round;

    foreach (who; [ClassId(2), melee, caster])
    {
        const content = Content.named("../..", "free");
        const rows = content.load!LookTables;
        auto w = duel(who, 1, melee);
        auto hud = hudOf(rows, content);
        auto models = new Models(looksOf(rows), hud.colourNames, tipsOf(w), w);
        const bar = barOf(rows, who);
        const fonts = testFonts(rows);
        const slot = who == ClassId(2) ? 10 : 0; // Stealth, Slash or Shard
        enum scale = 1.265625f; // 1080 / 768 * 0.9
        const top = 1080 - (42 + 18) * scale;       // a button is 42 high, and stands 18 over the edge. Nobody has the second row without a talent
        foreach (moved; [false, true])
        foreach (width; [960, 1920, 960])
        {
            hud.resize(width, 1080, fonts);
            if (moved)
                hud.loadPlaces("smallButtons = -10, 500\n");
            hud.show(models.view(w, first, other, UnitId.init, bar, PlateChoice(false)), 0);
            hud.pointerPosition = [0, 0];
            const base = hud.draw(Mat4.init, unit => Vec3.init, models).quads.length;
            hud.pointerPosition = [width / 2 + (46 * slot + 21 - 274) * scale, top + 18 * scale];
            const shown = hud.draw(Mat4.init, unit => Vec3.init, models).quads;
            assert(shown.length > base);
            const edge = shown[base].place;
            assert(edge.z == round(width - 13 * scale));
            assert(edge.w == round(1080 - (moved ? (width == 960 ? 42 + 18 : 0) : width == 960 ? 298 : 69) * scale));
        }
    }
}
