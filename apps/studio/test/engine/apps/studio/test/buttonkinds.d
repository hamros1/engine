/// What each button is for its spec, on the real rows: PLANS section 54, and the lists of the natures.
module engine.apps.studio.test.buttonkinds;

import engine.assets.content : Content;
import engine.game.buttons : isAny;
import engine.game.defs;
import engine.game.rules : Rules;
import std.algorithm : count, filter;

private enum TagId main = TagId(90), big = TagId(91), ultimate = TagId(76), defence = TagId(92), setup = TagId(93), control = TagId(94), dash = TagId(95);

unittest // each of the ten specs has one button of each of the seven kinds, and WoW's classes have none
{
    const rules = new Rules(Content.named("../..", "free").load!Tables);
    foreach (class_; 3 .. 13)
        foreach (kind; [main, big, ultimate, defence, setup, control, dash])
            assert(rules.tables.classButtons.count!(row => row.class_ == ClassId(class_) && row.tag == kind) == 1);
    assert(rules.tables.classButtons.length == 70);
    assert(!new Rules(Content.named("../..", "wow").load!Tables).tables.classButtons.length);
}

unittest // Shard 65 is the main attack of the caster 4, with its form Rain. The healer 6 has it too, but there Graft is
{
    const rules = new Rules(Content.named("../..", "free").load!Tables);
    SpellId named(uint class_, TagId kind) { return rules.tables.classButtons.filter!(row => row.class_ == ClassId(class_) && row.tag == kind).front.spell; }
    const shard = rules.spell(named(4, main));
    assert(shard.id == SpellId(65) && isAny(rules, ClassId(4), shard, [main]) && !isAny(rules, ClassId(6), shard, [main]));
    uint forms;
    foreach (ref spell; rules.tables.spells)
        if (spell.formOf == shard.id)
        {
            forms++;
            assert(isAny(rules, ClassId(4), spell, [big, main]) && !isAny(rules, ClassId(4), spell, [big]));
        }
    assert(forms == 4);         // Feeding Shot, Rain, the awakened Shard, and Splinter while there is no Growth
    // one button can be two kinds: Pin 61 prepares and holds
    assert(isAny(rules, ClassId(4), rules.spell(SpellId(61)), [setup]) && isAny(rules, ClassId(4), rules.spell(SpellId(61)), [control]));
}
