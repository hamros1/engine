/// Whatever the player does next wins over a hit reaction, also over a throw: every spell whose blow throws in the picture, by the real rules and rows,
/// as the victim sees it.
module engine.apps.studio.test.letsgo;

import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.online : Pair;
import engine.assets.content : Content;
import engine.client.view.motions : Motion;
import engine.core.input : Key;
import engine.game.defs : ClassId, SpellId;
import engine.game.events : GameEvent, SpellLanded;
import engine.game.helpless : isHelpless;
import engine.game.launch : trigger;
import engine.game.unit : UnitId;
import engine.game.world : World;
import std.algorithm : any, canFind, max, sort;
import std.conv : text;
import std.sumtype : match;

private enum attacker = ClassId(11), victim = ClassId(4), first = UnitId(1), second = UnitId(2);

private enum Then { nothing, walks, strikes }

/// In steps of a sixtieth of a second: when the body began to give way, when the player pressed a key, the last step in which the rules held or carried them,
/// and when the body stood straight again.
private struct Seen
{
    int began = -1, pressed = -1, held = -1, straight = -1;
    bool carried, stunned;
}

private Seen hit(SpellId spell, Then then)
{
    auto pair = new Pair(false, attacker, victim, 6, "free", null, 2);
    auto server = cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
    pair.run(30);
    pair.key(1, Key.tab);
    pair.run(5);
    const already = server.events.length;
    // A charge that ends at a wall meets the one who charged
    trigger(server, server.unit(spell == SpellId(97) ? second : first), spell, second);
    const(GameEvent)[] events = server.events[already .. $];
    // What strikes along a line has nobody without its line, which only a cast lays down
    if (!events.any!(event => event.match!((const SpellLanded landed) => landed.spell == spell && landed.target == second, (const _) => false)))
    {
        SpellLanded landed = {caster: first, target: second, spell: spell};
        events ~= GameEvent(landed);
    }
    pair.windows[1].play.presentation.heard(events);        // the match forgets them with its next step
    Seen seen;
    foreach (step; 0 .. 240)
    {
        pair.run(1);
        const world = pair.connections[1].view.world;
        const unit = world.unit(second);
        const carried = unit.body_.travel.remaining > 0 && unit.body_.travel.forced, stunned = isHelpless(world, unit);
        seen.carried |= carried;
        seen.stunned |= stunned;
        if (carried || stunned)
            seen.held = step;
        const bent = pair.windows[1].bendOf(second).nod != 0;       // no strike of its own moves the head
        if (bent && seen.began < 0)
            seen.began = step;
        if (seen.began < 0)
            continue;
        if (!bent)
        {
            seen.straight = step;
            break;
        }
        if (then != Then.nothing && step == seen.began + 6)         // 100 ms, when all of the bend is there
        {
            pair.key(1, then == Then.walks ? Key.w : Key.digit1);
            seen.pressed = step;
        }
    }
    return seen;
}

unittest // 660 ms and the 25 of the head for whoever does nothing. With a step or a strike 80 ms, from when the rules let them. Stunned they hang in it to the end
{
    const looks = Content.named("../..", "free").load!LookTables;
    uint[] stun, carry;
    int spells;
    foreach (ref row; looks.spellMotions)
    {
        if (row.flinch != Motion.flinchThrown)
            continue;
        spells++;
        const still = hit(row.spell, Then.nothing), walks = hit(row.spell, Then.walks), strikes = hit(row.spell, Then.strikes);
        const all = text(row.spell, still, walks, strikes);
        assert(still.began >= 0 && walks.pressed > 0 && strikes.pressed > 0, all);
        if (still.stunned)
        {
            stun ~= row.spell.value;
            foreach (one; [still, walks, strikes])
                assert(one.straight > one.held && one.straight <= one.held + 8, all);
            continue;
        }
        if (still.carried)
            carry ~= row.spell.value;
        assert(still.straight - still.began >= 39 && still.straight - still.began <= 42, all);
        assert(walks.straight <= max(walks.pressed, walks.held) + 7, all);
        assert(strikes.straight <= strikes.pressed + 7, all);
    }
    assert(spells == 39, text(spells));
    // By the rules: these stun, and these throw or pull. All others only look like it, but for two: Open Core throws along its line, and the wave pushes from its circle
    assert(stun.sort.release == [73, 97, 150, 151, 206, 237], text(stun));
    assert(carry.sort.release == [93, 99, 132, 149, 167, 210, 232, 397, 398], text(carry));
}
