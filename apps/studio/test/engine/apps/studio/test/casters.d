/// What the living weapon's and the curse user's casters got on 23 December 2026, on the real rows. Worked out by hand: a Force of 6 adds 4%.
module engine.apps.studio.test.casters;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.rows : castSteps;
import engine.apps.studio.test.talents : with_;
import engine.core.math : length, Vec3;
import engine.game.auras : hasAura;
import engine.game.cast_ : whyNot;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events;
import engine.game.forms : current;
import engine.game.launch : trigger;
import engine.game.marks : marksOn;
import engine.game.space : isClear;
import engine.core.flags : Flags;
import engine.game.control : Button, MoveInput;
import engine.game.step : Move, StopAttack, UseSpell;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, count, filter;
import std.array : array;
import std.conv : text;
import std.math : abs, atan2;

private enum shooter = ClassId(4), hexer = ClassId(9), melee = ClassId(3);
private enum one = UnitId(1), two = UnitId(2);
private enum shard = SpellId(65), beam = SpellId(59), pin = SpellId(61), splitOff = SpellId(288), splitShard = SpellId(289), burrow = SpellId(290),
    mark = SpellId(129), hex = SpellId(139), circle = SpellId(141), domain = SpellId(145), decoy = SpellId(247), beast = SpellId(291),
    sureHit = SpellId(292), sureDomain = SpellId(293), sharedFate = SpellId(294), paperStep = SpellId(295), paperBomb = SpellId(296),
    paperDoll = SpellId(297), paperBurst = SpellId(298);

private bool has(World w, UnitId who, SpellId spell) => w.unit(who).auras.any!(a => a.spell == spell);
private int marks(World w) => marksOn(w, one, w.unit(two));

private World apart(World w, float gap)
{
    w.unit(one).body_.position = Vec3(-gap / 2, -3, 0);
    w.unit(two).body_.position = Vec3(gap / 2, -3, 0);
    return w;
}

private void brand(World w, int n)
{
    foreach (_; 0 .. n)
        trigger(w, w.unit(one), mark, two);
    assert(marks(w) == n);
}

unittest // Beam 60,000 x 1.04, twice that on whoever is pinned. A Shard 16,000 x 1.04 on both.
{
    foreach (open; [false, true])
        foreach (i, spell; [beam, shard])
        {
            auto w = apart(duel(shooter, 3, melee), 10);
            if (open)
                trigger(w, w.unit(one), pin, two);
            const hits = play(w, 135, use(one, spell.value), order(two, StopAttack())).filter!(h => h.spell == spell).array;
            assert(hits.length == 1 && hits[0].amount == (i ? 16_640 : 62_400 * (open ? 2 : 1)), text(hits));
        }
}

unittest // Split Off: after a second's rest or before it, each Shard comes from the piece as well: 8,000 x 1.04. Not when a wall is between, and not after it is crushed.
{
    auto w = apart(with_(shooter, splitOff), 20);
    play(w, 1, order(one, UseSpell(splitOff)));
    assert(w.zones.length == 1);
    const at = w.zones[0].at;
    w.unit(one).body_.position.y = 1;
    auto hits = play(w, 60, use(one, shard.value));
    assert(hits.count!(h => h.spell == shard && h.amount == 16_640) == 1 && hits.count!(h => h.spell == splitShard && h.amount == 8320) == 1, text(hits));
    // An enemy who treads on it ends it. Its owner does not.
    w.unit(one).body_.position = at;
    play(w, 2);
    assert(w.zones.length == 1);
    w.unit(two).body_.position = at + Vec3(1.6f, 0, 0);
    play(w, 1);
    assert(w.zones.length == 1);
    w.unit(two).body_.position = at + Vec3(1.4f, 0, 0);
    play(w, 1);
    assert(!w.zones.length);
    w.unit(two).body_.position = at + Vec3(15, 0, 0);
    play(w, 60);
    hits = play(w, 60, use(one, shard.value));
    assert(hits.count!(h => h.spell == splitShard) == 0 && hits.count!(h => h.spell == shard) == 1);
}

unittest // With the pillar between the piece and the enemy only the owner's own Shard comes.
{
    auto w = apart(with_(shooter, splitOff), 20);
    w.unit(one).body_.position = Vec3(-12, 6, 0);
    w.unit(two).body_.position = Vec3(0, 6, 0);
    play(w, 1, order(one, UseSpell(splitOff)));
    assert(!isClear(w, w.unit(one), w.unit(two)));
    w.unit(one).body_.position = Vec3(-12, -3, 0);
    w.unit(one).body_.facing = atan2(9.0f, 12.0f);
    w.unit(two).body_.position = Vec3(0, 6, 0);
    assert(isClear(w, w.unit(one), w.unit(two)));
    const hits = play(w, 60, use(one, shard.value));
    assert(hits.count!(h => h.spell == shard) == 1 && !hits.any!(h => h.spell == splitShard), text(hits));
}

unittest // It stands for eight seconds, 480 steps, and nobody crushes it in the first.
{
    auto w = apart(with_(shooter, splitOff), 1);
    play(w, 1, order(one, UseSpell(splitOff)));
    play(w, 58);
    assert(w.zones.length == 1);
    play(w, 3);
    assert(!w.zones.length);
    w = apart(with_(shooter, splitOff), 20);
    play(w, 1, order(one, UseSpell(splitOff)));
    play(w, 478);
    assert(w.zones.length == 1);
    play(w, 3);
    assert(!w.zones.length);
}

unittest // Burrow: 12 yards the way they run in 48 steps, and until then nothing hits them.
{
    auto w = apart(with_(shooter, burrow), 20);
    const from = w.unit(one).body_.position;
    play(w, 1, order(one, UseSpell(burrow, one, 1, 0, MoveInput(0, Flags!Button(Button.left), 0))));
    assert(has(w, one, burrow) && w.unit(one).body_.travel.remaining);
    trigger(w, w.unit(two), pin, one);
    const whole = w.unit(one).health;
    trigger(w, w.unit(two), SpellId(53), one);
    play(w, 40, order(one, Move()));
    assert(w.unit(one).health == whole && !hasAura(w, w.unit(one), AuraKind.stun) && has(w, one, burrow));
    play(w, 12);
    assert(!has(w, one, burrow) && abs(w.unit(one).body_.position.y - from.y - 12) < 0.3f, text(w.unit(one).body_.position - from));
    trigger(w, w.unit(two), pin, one);
    assert(hasAura(w, w.unit(one), AuraKind.stun));
}

unittest // Beast: takes a mark, runs at 11 yards a second and bites for 20,000 x 1.04 and a mark. 20 yards are 20 - 1.5 at 11, 101 steps.
{
    auto w = apart(with_(hexer, beast), 20);
    assert(whyNot(w, w.unit(one), beast, two, false) != CastFailure.none);          // without a mark
    brand(w, 1);
    assert(!play(w, 1, use(one, beast.value)).length && marks(w) == 0 && w.projectiles.length == 1);
    int steps = 1;
    Damaged[] hits;
    while (w.projectiles.length)
    {
        hits ~= play(w, 1).filter!(h => h.spell == beast).array;
        assert(++steps < 400);
    }
    assert(hits.length == 1 && hits[0].amount == 20_800 && marks(w) == 1, text(hits));
    assert(steps >= 100 && steps <= 103, text(steps));
}

unittest // Whoever runs away from it is caught later: it gains 2.5 yards a second. A Dash shakes it off, and so do a wall and the end of its six seconds.
{
    World hunted(float gap)
    {
        auto w = apart(with_(hexer, beast), gap);
        brand(w, 1);
        play(w, 1, use(one, beast.value));
        return w;
    }
    auto w = hunted(8);
    foreach (_; 0 .. 30)
        play(w, 1);
    play(w, 2, order(two, UseSpell(SpellId(70), UnitId.init, 1, 0, MoveInput(0, Flags!Button(Button.right), 0))));
    const bites = play(w, 30).filter!(h => h.spell == beast).array;
    assert(!w.projectiles.length && !bites.length && marks(w) == 0, "dash");

    w = hunted(8);
    w.unit(two).body_.position = Vec3(0, 6, 0);         // behind the pillar, seen from where it runs
    foreach (ref shot; w.projectiles)
        shot.from = Vec3(-12, 6, 0);
    assert(!play(w, 100).any!(h => h.spell == beast) && !w.projectiles.length, "wall");

    w = hunted(8);
    foreach (step; 0 .. 365)            // always eight yards away, to and fro
    {
        foreach (ref shot; w.projectiles)
            w.unit(two).body_.position = shot.from + Vec3(step % 2 ? 8 : -8, 0, 0);
        assert(!play(w, 1).any!(h => h.spell == beast));
        assert((w.projectiles.length > 0) == (step < 359), text(step));
    }
}

unittest // Sure Hit: with the Domain comes the aura, and a Hex leaves two marks. Without it one.
{
    foreach (talent; [false, true])
    {
        auto w = apart(talent ? with_(hexer, sureHit) : duel(hexer, 1, melee), 10);
        w.unit(one).powers[Power.spite] = PowerPool(100 * powerUnit);
        play(w, castSteps(w, one, domain) + 2, order(one, UseSpell(domain)));
        assert(has(w, one, sureDomain) == talent);
        play(w, 60);
        play(w, 1, use(one, hex.value));
        assert(marks(w) == (talent ? 2 : 1), text(marks(w)));
    }
}

unittest // Shared Fate: in the Circle half of a blow of 10,000 goes back to whoever has a mark. Not without the Circle, and not without a mark.
{
    foreach (inCircle; [false, true])
        foreach (marked; [false, true])
        {
            auto w = apart(with_(hexer, sharedFate), 10);
            if (inCircle)
            {
                brand(w, 1);
                play(w, 1, use(one, circle.value));
                assert(has(w, one, circle) && !marks(w));
            }
            if (marked)
                brand(w, 1);
            play(w, 1, order(one, UseSpell(sharedFate)));
            const before = w.unit(two).health;
            Hit blow = {source: two, target: one, spell: SpellId(53), schools: Schools(School.physical), outcome: Outcome.hit, amount: 10_000};
            const lost = apply(w, blow).lost;
            assert(lost > 9000);
            const back = before - w.unit(two).health;
            assert(inCircle && marked ? back == lost / 2 : back == 0, text(inCircle, marked, " ", back, " ", lost));
        }
}

unittest // Paper Step: 12 yards at once. Paper Bomb: the doll bursts after a second, 15,000 x 1.04 and a mark within five yards.
{
    auto w = apart(with_(hexer, paperStep), 20);
    const from = w.unit(one).body_.position;
    play(w, 1, order(one, UseSpell(paperStep, one, 1, 0, MoveInput(0, Flags!Button(Button.left), 0))));
    play(w, 4);
    assert(w.unit(one).body_.position.y - from.y > 11.5f, text(from, " ", w.unit(one).body_.position, w.unit(one).body_.travel));

    foreach (near; [true, false])
    {
        w = apart(with_(hexer, paperBomb), near ? 4 : 6);
        assert(current(w, w.unit(one), decoy) == paperDoll);
        play(w, 1, order(one, UseSpell(decoy)), order(two, StopAttack()));
        assert(w.zones.length == 1);
        const hits = play(w, 62).filter!(h => h.spell == paperBurst).array;
        assert(hits.length == near && marks(w) == near && !w.zones.length, text(near, hits));
        if (near)
            assert(hits[0].amount == 15_600, text(hits));
    }
}
