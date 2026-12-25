/// Whom the player has selected, and how the next one is found: with a key or by a click.
module engine.client.targeting;

import engine.client.view.moves : Moves;
import engine.core.input : MouseButton;
import engine.scene.frame : Camera;
import engine.core.math : length, Vec3;
import engine.game.space : canSee, isClear, mayAttack;
import engine.game.unit : Unit, UnitId;
import engine.core.time : ticksPerSecond;
import engine.game.world : World;
import std.algorithm : max, min, sort;
import std.math : atan2, cos, PI, sqrt;

/// Somebody who could be selected.
struct Candidate
{
    UnitId id;
    Vec3 feet;
    bool alive;
    bool enemy;             /// that can be attacked now
}

/// All whom this unit can see.
Candidate[] candidatesOf(const World world, UnitId self, Candidate[] storage = null) @safe
{
    if (storage.length < world.units.length)
        storage = new Candidate[world.units.length];
    size_t count;
    const unit = world.unit(self);
    foreach (ref other; world.units)
        if (other.id != self && canSee(world, unit, other) && !(world.mode && other.apart))       // whoever only looks on is not in the fight
            storage[count++] = Candidate(other.id, other.body_.position, other.alive, mayAttack(unit, other));
    return storage[0 .. count];
}

/// The last drawn view. Resolve the ray once, at button-down.
struct PickFrame
{
    Camera camera;
    float[2] size = 0;
    float aspect;
    Candidate[] candidates;
    bool delegate(Vec3) const pure nothrow @nogc @safe shows;       /// whether one sees a point past the things that are drawn, or null where nothing gives way

    void renumber(const Moves moves) @safe pure
    {
        foreach (ref one; candidates)
            one.id = moves.now(one.id);
    }

    UnitId at(float x, float y, const World world) const @safe
    {
        return pick(candidates, camera.position, camera.towards(x, y, aspect),
            world.rules.movement.bodyHeight, (from, to) => sees(from, to, world));
    }

    /// What one sees can be clicked, and nobody whom something hides. What is solid may be drawn thin or not at all, so then the picture decides.
    bool sees(Vec3 from, Vec3 to, const World world) const @safe
    {
        return world.map.isClear(from, to) || shows && shows(to);
    }
}

struct Targeting
{
    // WoW's: yards, a share of a circle to each side, and milliseconds
    private enum float farthestAhead = 41, farthestAround = 10, ahead = PI / 6;
    private enum double forgetsAfter = 3000, sortsAgainAfter = 1000;

    UnitId target;
    UnitId focus;            /// somebody to keep an eye on, and to cast at without selecting them
    bool hasPress;           /// A press in a valid viewport, including empty sky.
    UnitId pressed;          /// winner at button-down, or none if it has since left
    MouseButton clicked;
    UnitId picked;           /// awaiting the command step after button-up
    private UnitId[] order;
    private size_t place;
    private double sortedAt, usedAt = -double.infinity;

    /// The next enemy whom the player could cast at. Reports a change separately from finding one, which can be the old target.
    bool next(const World world, UnitId own, double elapsedSteps, bool back, out bool changed) @safe
    {
        const old = target;
        const unit = &world.unit(own);
        const found = next(candidatesOf(world, own), unit.body_.position, unit.body_.facing, elapsedSteps * 1000 / ticksPerSecond, back,
            (id) => isClear(world, *unit, world.unit(id)));
        changed = found && old != target;
        return found;
    }

    /// Those ahead before those around, the nearest first. The order stays while the key is pressed again within three seconds, so that nobody
    /// is passed over because they moved. Sees is ours, WoW does not ask for walls. Everybody has a place in the order, and who is behind
    /// something is passed over at the press alone: so they are back as soon as they can be seen. Returns whether there is one.
    bool next(const Candidate[] all, Vec3 feet, float facing, double now, bool back, scope bool delegate(UnitId) @safe sees) @safe
    {
        if (order.length == 0 || usedAt + forgetsAfter <= now)
        {
            arrange(all, feet, facing, now);
            back = false;                       // from the nearest on, also when that one is hidden
        }
        else if (order[place] == target && pass(back, now))
            arrange(all, feet, facing, now, back);
        for (size_t left = order.length; left; left--)
        {
            foreach (ref one; all)
                if (one.id == order[place] && one.enemy && sees(one.id))
                {
                    usedAt = now;
                    target = one.id;
                    return true;
                }
            const round = pass(back, now);
            if (round || left == 1 && sortedAt < now)       // nobody in it can be seen, but somebody may have come since
            {
                arrange(all, feet, facing, now, back);
                left = order.length + 1;
            }
        }
        order = null;
        return false;
    }

@safe pure:

    bool select(UnitId id)
    {
        if (target == id)
            return false;
        target = id;
        return true;
    }

    bool hasEnemy(const ref Unit unit, const Unit[] units) const
    {
        return target && mayAttack(unit, units[target.value - 1]);
    }

    /// An attack goes over to the new target, and ends when there is none.
    bool attack(const ref Unit unit, const Unit[] units, out UnitId id) const
    {
        if (!unit.attacking)
            return false;
        if (hasEnemy(unit, units))
            id = target;
        return true;
    }

    /// One place on. Returns whether it came round with an order that is old by now. WoW asks that only forwards.
    private bool pass(bool back, double now)
    {
        const round = back ? place == 0 : place + 1 == order.length;
        place = round ? (back ? order.length - 1 : 0) : back ? place - 1 : place + 1;
        return round && sortedAt + sortsAgainAfter <= now;
    }

    /// Somebody came or left. Whoever is selected stays so while they are seen, and the keys go on in the same order.
    void renumber(const Moves moves)
    {
        target = moves.now(target);
        focus = moves.now(focus);
        pressed = moves.now(pressed);
        picked = moves.now(picked);
        UnitId[] kept;
        size_t passed;
        foreach (i, id; order)
            if (const now = moves.now(id))
            {
                kept ~= now;
                passed += i < place;
            }
        order = kept;
        place = order.length ? passed % order.length : 0;
    }

    /// Backwards it begins at the last, or at the one before if the last is the target already.
    private void arrange(const Candidate[] all, Vec3 feet, float facing, double now, bool back = false)
    {
        static struct Found
        {
            UnitId id;
            bool behind;
            float gap;
        }
        Found[] found;
        foreach (ref one; all)
        {
            const to = one.feet - feet;
            const inFront = cos(atan2(to.y, to.x) - facing) > cos(ahead);
            const gap = length(to);
            if (one.enemy && gap <= (inFront ? farthestAhead : farthestAround))
                found ~= Found(one.id, !inFront, gap);
        }
        found.sort!((a, b) => a.behind != b.behind ? b.behind : a.gap < b.gap);
        order = null;
        foreach (one; found)
            order ~= one.id;
        place = back && order.length ? order.length - 1 : 0;
        if (back && place && order[place] == target)
            place--;
        sortedAt = now;
    }
}

/// Who stands under the pointer: the living before the dead, then the nearest. Way has length 1. WoW asks the drawn triangles; ours asks an
/// upright cylinder around the body, with a size of our own.
UnitId pick(const Candidate[] all, Vec3 from, Vec3 way, float height, scope bool delegate(Vec3 from, Vec3 to) @safe isClear) @safe
{
    UnitId best;
    bool bestAlive;
    float nearest = float.infinity;
    foreach (ref one; all)
    {
        const at = reach(from - one.feet, way, 0.5f, one.alive ? height : 0.5f);
        if (at < 0 || !isClear(from, from + way * at))
            continue;
        // A unit can leave after rendering. Its cylinder still wins the ray with id zero.
        if (nearest == float.infinity || one.alive && !bestAlive || one.alive == bestAlive && at < nearest)
        {
            best = one.id;
            bestAlive = one.alive;
            nearest = at;
        }
    }
    return best;
}

/// How far it is along the way to a cylinder that stands at zero, or -1.
private float reach(Vec3 from, Vec3 way, float radius, float height) @safe pure nothrow @nogc
{
    float enter = 0, leave = float.infinity;
    const a = way.x * way.x + way.y * way.y, b = from.x * way.x + from.y * way.y, c = from.x * from.x + from.y * from.y - radius * radius;
    if (a > 1e-9f)
    {
        const inside = b * b - a * c;
        if (inside < 0)
            return -1;
        enter = max(enter, (-b - sqrt(inside)) / a);
        leave = min(leave, (-b + sqrt(inside)) / a);
    }
    else if (c > 0)
        return -1;
    if (way.z > 1e-9f || way.z < -1e-9f)
    {
        const low = -from.z / way.z, high = (height - from.z) / way.z;
        enter = max(enter, min(low, high));
        leave = min(leave, max(low, high));
    }
    else if (from.z < 0 || from.z > height)
        return -1;
    return enter <= leave ? enter : -1;
}

version (unittest)
{
    private Candidate enemy(uint id, float x, float y) @safe pure nothrow @nogc
    {
        return Candidate(UnitId(id), Vec3(x, y, 0), true, true);
    }
}

@safe unittest // ahead before around, near before far; and around it goes
{
    // 2 is behind at 5 yards, 3 ahead at 40, 4 ahead at 20, 5 behind at 11, 6 ahead at 42
    const all = [enemy(2, -5, 0), enemy(3, 40, 0), enemy(4, 20, 0), enemy(5, -11, 0), enemy(6, 42, 0)];
    Targeting player;
    uint[] seen;
    foreach (i; 0 .. 4)
    {
        assert(player.next(all, Vec3.init, 0, 10_000 + i * 100, false, id => true));
        seen ~= player.target.value;
    }
    assert(seen == [4, 3, 2, 4]);
    player.next(all, Vec3.init, 0, 10_400, true, id => true);
    assert(player.target.value == 2);
    player.next(all, Vec3.init, 0, 13_400, false, id => true);      // three seconds later it begins at the nearest
    assert(player.target.value == 4);
}

@safe unittest // 4, 3, 2 in that order. 3 is selected when 2 leaves: the others become 2 and 3, and the next is the old 4
{
    Targeting player;
    const all = [enemy(2, 30, 0), enemy(3, 20, 0), enemy(4, 10, 0)];
    player.next(all, Vec3.init, 0, 0, false, id => true);
    player.next(all, Vec3.init, 0, 100, false, id => true);
    assert(player.target.value == 3);
    player.focus = UnitId(4);
    player.renumber(Moves([UnitId(1), UnitId(3), UnitId(4)]));
    assert(player.target.value == 2 && player.focus.value == 3);
    player.next([enemy(2, 20, 0), enemy(3, 10, 0)], Vec3.init, 0, 200, false, id => true);
    assert(player.target.value == 3);
    player.renumber(Moves([UnitId(1), UnitId(2)]));
    assert(!player.target && !player.focus);
}

@safe unittest // the dead and the far are passed over, and the cone is 30 degrees to each side
{
    auto all = [enemy(2, 10, 0), enemy(3, 20, 0)];
    Targeting player;
    player.next(all, Vec3.init, 0, 0, false, id => true);
    all[1].enemy = all[1].alive = false;
    player.next(all, Vec3.init, 0, 100, false, id => true);
    assert(player.target.value == 2);
    assert(!player.next([enemy(4, 50, 0)], Vec3.init, 0, 5000, false, id => true) && player.target.value == 2);
    assert(player.next([enemy(4, 20, 11.4)], Vec3.init, 0, 5000, false, id => true));        // 29.7 degrees
    Targeting other;
    assert(!other.next([enemy(4, 20, 11.7)], Vec3.init, 0, 5000, false, id => true));        // 30.3 degrees
}

@safe unittest // Behind a wall nobody is chosen, in either direction, and whoever comes out is back within one round
{
    // 2 at 10 yards, 3 at 20, 4 at 30
    const all = [enemy(2, 10, 0), enemy(3, 20, 0), enemy(4, 30, 0)];
    bool[5] hidden;
    Targeting player;
    uint press(double now, bool back = false)
    {
        player.next(all, Vec3.init, 0, now, back, id => !hidden[id.value]);
        return player.target.value;
    }
    hidden[2] = true;
    assert(press(0) == 3 && press(100) == 4 && press(200) == 3);
    assert(press(300, true) == 4 && press(400, true) == 3);         // backwards past the nearest as well
    hidden[2] = false;
    assert(press(500) == 4 && press(600) == 2);                     // has its place, although it was hidden when they were put in order
    hidden[3] = true;
    assert(press(700) == 4);                                        // seen when they were put in order, and gone behind the wall since
    hidden[] = true;
    assert(!player.next(all, Vec3.init, 0, 800, false, id => !hidden[id.value]) && player.target.value == 4);  // the target stays
    hidden[3] = false;
    assert(press(900) == 3);

    Targeting first;                                                // the first press backwards is the nearest too
    hidden[] = false;
    hidden[2] = true;
    first.next(all, Vec3.init, 0, 0, true, id => !hidden[id.value]);
    assert(first.target.value == 3);
}

@safe unittest // Past the hidden end of an order that is a second old they are put in order again, as past the end itself
{
    auto all = [enemy(2, 10, 0), enemy(3, 20, 0), enemy(4, 30, 0)];
    Targeting player;
    foreach (i, now; [0, 500])
        player.next(all, Vec3.init, 0, now, false, id => id.value != 4);
    assert(player.target.value == 3);
    all[0].feet.x = 25;
    all ~= enemy(5, 5, 0);
    player.next(all, Vec3.init, 0, 1000, false, id => id.value != 4);
    assert(player.target.value == 5);
}

@safe unittest // 3 is chosen at 20 yards while 7 is at 45, too far for the order. Half a second later 3 is behind the pillar and 7 at 40: the next press takes 7
{
    foreach (back; [false, true])
    {
        auto all = [enemy(3, 20, 0), enemy(7, 45, 0)];
        Targeting player;
        player.next(all, Vec3.init, 0, 0, back, id => true);
        assert(player.target.value == 3);
        all[1].feet.x = 40;
        assert(player.next(all, Vec3.init, 0, 500, back, id => id.value != 3) && player.target.value == 7);
        assert(!player.next(all, Vec3.init, 0, 500, back, id => false) && player.target.value == 7);
    }
}

@safe unittest // Backwards an order that is a second old is sorted anew as well when it comes round
{
    // 2 at 10 yards, 3 at 20, and later 7 at 30
    const two = [enemy(2, 10, 0), enemy(3, 20, 0)], three = two ~ enemy(7, 30, 0);
    foreach (at; [900, 1000])
    {
        Targeting player;
        player.next(two, Vec3.init, 0, 0, false, id => true);
        player.next(three, Vec3.init, 0, at, true, id => true);
        assert(player.target.value == (at == 900 ? 3 : 7));
    }
    // 2 has become the farthest meanwhile, at 25. It is the target, so the one before it is next
    Targeting player;
    player.next(two, Vec3.init, 0, 0, false, id => true);
    player.next([enemy(2, 25, 0), enemy(3, 20, 0)], Vec3.init, 0, 1000, true, id => true);
    assert(player.target.value == 3);
}

@safe unittest // a click: the nearest, the living first, nobody behind a wall
{
    auto all = [enemy(2, 10, 0), enemy(3, 5, 0)];
    const eyes = Vec3(0, 0, 1), way = Vec3(1, 0, 0);
    assert(pick(all, eyes, way, 2, (a, b) => true).value == 3);
    all[1].alive = false;
    assert(pick(all, eyes, way, 2, (a, b) => true).value == 2);
    assert(!pick(all, eyes, way, 2, (a, b) => b.x < 9));
    assert(!pick(all, eyes, Vec3(0, 1, 0), 2, (a, b) => true));
    assert(reach(Vec3(-10, 0, 1), way, 0.5, 2) == 9.5 && reach(Vec3(-10, 0, 3), way, 0.5, 2) == -1);
    assert(reach(Vec3(0, 0, 10), Vec3(0, 0, -1), 0.5, 2) == 8);
}
