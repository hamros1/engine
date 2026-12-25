/// The motions a unit can show, and which one its state asks for.
module engine.client.view.motions;

import engine.assets.animation : Clip;
import engine.core.table : Key, MaxLength, Numbered, Ref, Table;
import engine.game.defs : ClassDef, ClassId;

enum Motion : ubyte
{
    idle, walk, run, back, runFast, turnLeft, turnRight,
    jumpUp, jumpOn, fall, landStanding, landRunning,
    stunned, dead, kneel,
    readyEmpty, readyOneHand,
    stanceLow, stanceFists, stanceCalm, stanceBent,         /// how a class stands in a fight
    strikeEmpty, strikeOneHand, strikeDagger, strikeOffHand, strikeOffHandDagger, finisher, strikeFoot,
    strikeWide, strikeOverhead, strikeSpin, strikeSmash, strikeClaw, strikeDash, strikeCross, strikeShove,
    strikeLeap, strikeWhirl, strikeSweep, strikeHew, strikeSlide, strikeDouble,
    parryEmpty, parryOneHand, dodge,
    flinch, flinchFighting, flinchCritical,
    flinchThrown,       /// the whole body, while something carries it away
    grip,               /// only the fingers of a hand that holds something
    aimAtOne, aimAround, launchAtOne, launchAround, hurl, channelAtOne, channelAround,
    raiseHand, pushBoth, aimWide, aimKneel,
    aimHaul, aimPalm, aimRam, aimCore,          /// wind-ups that end in one strong shape
    castPalm, castKneel, castSkyward, castRise, castBurst, castShield, castCall, castClutch, castDig, castWide, castRoll,
}

@Table("motions") struct MotionDef
{
    @Key uint id;
    Motion motion;
    uint clip;                  /// the number of its clips in the model
    float groundSpeed = 0;      /// instead of the clip's own, where that is missing
    bool loops;                 /// otherwise it holds its last moment
}

/// A clip of a class's own instead of the common one. Whoever has none keeps that.
@Table("class_motions") struct ClassMotionDef
{
    @Key @Numbered uint id;
    @Ref!ClassDef ClassId class_;
    Motion motion;
    @MaxLength(80) string mesh;     /// the file that brings the clip, for the same joints
    uint clip;
    float groundSpeed = 0;
    bool loops;
}

/// Does the next one wait until it is over? WoW counts parrying and dodging too.
bool isMelee(Motion motion) pure nothrow @nogc @safe
{
    return motion >= Motion.strikeEmpty && motion <= Motion.dodge;
}

bool isReady(Motion motion) pure nothrow @nogc @safe
{
    return motion >= Motion.readyEmpty && motion <= Motion.stanceBent;
}

/// These also stand while the body turns: the feet have no clip for it.
bool isStance(Motion motion) pure nothrow @nogc @safe
{
    return motion >= Motion.stanceLow && motion <= Motion.stanceBent;
}

struct MotionTables
{
    MotionDef[] motions;
}

/// The clips of one kind of body, by motion.
struct MotionSet
{
    struct Entry
    {
        const(Clip)[] variations;       /// the common one first
        float groundSpeed = 0;
        bool loops;
    }

    Entry[Motion.max + 1] entries;

    /// Every motion needs a row and a clip.
    this(const MotionDef[] defs, const Clip[] clips)
    {
        import std.conv : text;

        foreach (ref def; defs)
            take(def, clips);
        foreach (i, ref entry; entries)
            if (entry.variations.length == 0)
                throw new Exception(text("no row in motions for ", cast(Motion) i));
    }

    /// A row of motions, or one of class_motions, which replaces it.
    void take(Row)(const ref Row def, const Clip[] clips)
    {
        import std.algorithm : filter, map, sort;
        import std.array : array;
        import std.conv : text;

        const(Clip)[] found;
        foreach (place; clips.filter!((ref clip) => clip.number == def.clip).map!(clip => uint(clip.variation)).array.sort)
            foreach (ref clip; clips)
                if (clip.number == def.clip && clip.variation == place)
                    found ~= clip;
        if (found.length == 0)
            throw new Exception(text("the model has no clip for ", def.motion));
        entries[def.motion] = Entry(found, def.groundSpeed ? def.groundSpeed : found[0].groundSpeed, def.loops);
    }
}

/// On the ground, from the speed in yards a second and whether the way leads backwards. The limits are WoW's.
Motion onFoot(float speed, bool backwards) pure nothrow @nogc @safe
{
    if (speed < 0.1f)
        return Motion.idle;
    if (backwards)
        return Motion.back;
    return speed >= 11 ? Motion.runFast : speed > 5 ? Motion.run : Motion.walk;
}

@safe pure unittest // a runner slowed by 40 % walks
{
    assert(onFoot(0, false) == Motion.idle && onFoot(7, false) == Motion.run && onFoot(4.2, false) == Motion.walk);
    assert(onFoot(4.5, true) == Motion.back && onFoot(11.9, false) == Motion.runFast && onFoot(2.5, false) == Motion.walk);
}
