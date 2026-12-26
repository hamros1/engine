/// The word over whoever stops an ability, in a match on the server and on the real rows. The caster sees it once for each press, and nobody else over that head.
module engine.apps.studio.test.stoppedwords;

import engine.apps.studio.test.online : Pair;
import engine.core.input : Key;
import engine.game.auras : applyAura;
import engine.game.defs : ClassId, Power, SpellId;
import engine.game.launch : trigger;
import engine.game.unit : AuraEffect, powerUnit, UnitId;
import engine.game.world : World;
import engine.net : LinkSimulation;
import std.algorithm : canFind, count;
import std.conv : text;

private enum caster = ClassId(4), opponent = ClassId(5), psychic = ClassId(10);
private enum infest = SpellId(58), pin = SpellId(61), sink = SpellId(172), burrow = SpellId(290), volley = SpellId(411);

/// The caster has chosen the opponent, eight yards away.
private final class Bout
{
    Pair pair;
    World server;
    UnitId me, them;

    this(bool delayed, ClassId who = caster)
    {
        pair = new Pair(delayed, who, opponent, 8, "free", battleSeed: 3, line: LinkSimulation(50, 0, 0, 100));
        pair.run(30);
        server = cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
        me = UnitId(pair.connections[0].client.world.area.you);
        them = UnitId(pair.connections[1].client.world.area.you);
        tap(Key.tab);
        pair.run(20);
    }

    /// Under the ground where they stand: what it does besides the way.
    void burrows()
    {
        const spell = server.rules.spell(burrow);
        applyAura(server, them, server.unit(them), spell, [AuraEffect(server.rules.effectsOf(burrow)[1].id)], 0);
    }

    void tap(Key key)
    {
        pair.key(0, key);
        pair.key(0, key, false);
    }

    /// Everything that has begun to fly over a head in the picture of the caster. The opponent never sees anything fly.
    string[] flown(uint steps)
    {
        string[] all, before = pair.windows[0].display.numberTexts;
        foreach (_; 0 .. steps)
        {
            pair.run(1);
            const now = pair.windows[0].display.numberTexts;
            // the oldest go first
            size_t gone;
            while (gone < before.length && (before.length - gone > now.length || before[gone .. $] != now[0 .. before.length - gone]))
                gone++;
            all ~= now[before.length - gone .. $];
            before = now.dup;
            assert(!pair.windows[1].display.numberPlaces.length);
        }
        return all;
    }
}

unittest // Shard, Infest, Beam, Burst and Pin into Heat Sink, which takes one of them: one word each, whether or not the ability does damage
{
    foreach (delayed; [false, true])
        foreach (key; [Key.digit1, Key.digit2, Key.digit3, Key.digit4, Key.digit5])
        {
            auto bout = new Bout(delayed);
            bout.tap(key);
            string[] words;
            foreach (_; 0 .. 40)            // a Beam is cast for longer than the sink stands
            {
                if (!words.length && !bout.server.unit(bout.them).auras.canFind!(a => a.spell == sink))
                    trigger(bout.server, bout.server.unit(bout.them), sink, bout.them);
                words ~= bout.flown(4);
            }
            assert(words == ["Countered"], text(key, " ", words));
        }
}

unittest // Infest is on the enemy when they burrow, and its tick falls into that: no word. Shard into the burrow is one word
{
    auto bout = new Bout(false);
    bout.tap(Key.digit2);
    assert(!bout.flown(60).length);
    assert(bout.server.unit(bout.them).auras.canFind!(a => a.spell == infest));
    uint silent;
    foreach (_; 0 .. 6)
    {
        // it ticks every 3 s, and the burrow lasts 0.8 s: always under the ground for these 4 s
        foreach (i; 0 .. 10)
        {
            bout.burrows();
            silent += bout.flown(4).length;
        }
    }
    assert(!silent, text(silent));
    bout.tap(Key.digit1);
    string[] words;
    foreach (_; 0 .. 15)
    {
        bout.burrows();
        words ~= bout.flown(4);
    }
    assert(words == ["Immune"], text(words));
    // missiles that come a second later without a press of their own belong to that one, and it has said its word
    trigger(bout.server, bout.server.unit(bout.me), volley, bout.them);
    foreach (_; 0 .. 15)
    {
        bout.burrows();
        words ~= bout.flown(4);
    }
    assert(words == ["Immune"], text(words));
}

unittest // Collapse hits at the press, pulls after one second and bursts after two. Whoever is under the ground for all makes one word fly, for it was one press, and so does whoever is only for the last one, after the numbers of the first two
{
    foreach (always; [true, false])
    {
        auto bout = new Bout(false, psychic);
        bout.tap(Key.digit1);
        const before = bout.flown(60);
        assert(before.length && !before.canFind("Immune"), text(before));
        bout.server.unit(bout.me).powers[Power.pressure].parts = 100 * powerUnit;
        bout.pair.run(30);
        bout.tap(Key.digit8);
        string[] words;
        foreach (i; 0 .. 45)            // the pull comes after 60 steps and the blast after 120
        {
            if (always || i >= 20)
                bout.burrows();
            words ~= bout.flown(4);
        }
        assert(words.count("Immune") == 1 && words[$ - 1] == "Immune" && words.length == (always ? 1 : 3), text(always, words));
    }
}

unittest // The fourth stun within 18 s does not hold at all. Pin does nothing else, so it says so once
{
    auto bout = new Bout(false);
    foreach (_; 0 .. 3)
        trigger(bout.server, bout.server.unit(bout.me), pin, bout.them);
    bout.pair.run(120);
    bout.tap(Key.digit5);
    const words = bout.flown(80);
    assert(words == ["Immune"], text(words));
}
