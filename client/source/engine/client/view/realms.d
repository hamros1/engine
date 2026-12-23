/// A great power that draws the world in its own style while it lasts: a ball that grows from where it began, and falls together at the end.
/// Only a picture. Whoever looks sees it from anywhere, and walls, ways and blows stay as they are.
module engine.client.view.realms;

import engine.client.view.kits : ArtStyleDef, KitEffectDef;
import engine.client.view.moves : Moves;
import engine.core.math : Vec3;
import engine.game.unit : UnitId;
import engine.scene.frame : ArtStyle, Realm;
import std.algorithm : min, remove;

struct Realms
{
    private static struct One
    {
        UnitId unit;
        const(KitEffectDef)* row;
        Vec3 centre;
        float age = 0;          /// in ms
        float fallen = 0;       /// ms since the power ended
        bool seen;
    }

    private One[] all;

    /// The power of this unit still lasts. The first time says where it began, and for how long already.
    void hold(UnitId unit, const(KitEffectDef)* row, Vec3 feet, float age)
    {
        foreach (ref one; all)
            if (one.unit == unit && one.row is row && !one.fallen)
            {
                one.seen = true;
                return;
            }
        all ~= One(unit, row, feet, age, 0, true);
    }

    /// After every hold of this step.
    void advance(float seconds)
    {
        foreach (ref one; all)
        {
            one.age += seconds * 1000;
            if (!one.seen)
                one.fallen += seconds * 1000;
            one.seen = false;
        }
        all = all.remove!(one => one.fallen > 0 && one.fallen >= one.row.fallMs);
    }

    /// Other units are in sight. One whose unit has gone falls together where it is.
    void arrange(const Moves moves)
    {
        foreach (ref one; all)
            if (one.unit)
                one.unit = moves.now(one.unit);
    }

    const(Realm)[] shown(const ArtStyleDef[] styles) const
    {
        const(Realm)[] result;
        foreach (ref one; all)
            foreach (ref style; styles)
                if (style.id == one.row.style)
                    result ~= Realm(one.centre, reach(*one.row, one.age, one.fallen), one.age / 1000, style.style);
        return result;
    }
}

/// It starts slowly and then rushes over the place. The end is as fast at first as the beginning was at last.
private float reach(const ref KitEffectDef row, float age, float fallen) pure nothrow @nogc @safe
{
    const grown = row.riseMs ? min(1, age / row.riseMs) : 1;
    const left = fallen > 0 ? 1 - min(1, fallen / row.fallMs) : 1;
    return row.endSize * grown * grown * left * left;
}

unittest // 100 yards in 2 s: a quarter after one. It stays where it began. Ended, half the fall later a quarter is left, and then nothing.
{
    KitEffectDef row = {endSize: 100, riseMs: 2000, fallMs: 400, style: 1};
    const ArtStyleDef[1] styles = [{id: 1, glow: Vec3(255, 0, 255)}];
    Realms realms;
    foreach (i; 0 .. 4)
    {
        realms.hold(UnitId(1), &row, Vec3(i, 0, 0), 0);
        realms.advance(0.25f);
    }
    auto seen = realms.shown(styles);
    assert(seen.length == 1 && seen[0].radius == 25 && seen[0].centre.x == 0 && seen[0].age == 1 && seen[0].style.glow == Vec3(1, 0, 1));
    foreach (i; 0 .. 4)
    {
        realms.hold(UnitId(1), &row, Vec3(9, 0, 0), 0);
        realms.advance(0.25f);
    }
    assert(realms.shown(styles)[0].radius == 100);
    realms.advance(0.2f);
    assert(realms.shown(styles)[0].radius == 25);
    realms.hold(UnitId(1), &row, Vec3(9, 0, 0), 0);         // it was used again: a new one begins beside the old one
    assert(realms.shown(styles).length == 2);
    realms.advance(0.2f);
    assert(realms.shown(styles).length == 1 && realms.shown(styles)[0].centre.x == 9);
}

unittest // Others come into sight: it goes on under its unit's new number. The unit goes out of sight: it falls together where it is.
{
    KitEffectDef row = {endSize: 100, fallMs: 400, style: 1};
    const ArtStyleDef[1] styles = [{id: 1}];
    Realms realms;
    realms.hold(UnitId(1), &row, Vec3(3, 0, 0), 0);
    realms.advance(0.1f);
    realms.arrange(Moves([UnitId.init, UnitId(1)]));
    realms.hold(UnitId(2), &row, Vec3(9, 0, 0), 0);
    realms.advance(0.1f);
    assert(realms.shown(styles).length == 1 && realms.shown(styles)[0].centre.x == 3 && realms.shown(styles)[0].radius == 100);
    realms.arrange(Moves([UnitId.init]));
    realms.advance(0.2f);
    assert(realms.shown(styles)[0].radius == 25 && realms.shown(styles)[0].centre.x == 3);
    realms.advance(0.2f);
    assert(!realms.shown(styles).length);
}
