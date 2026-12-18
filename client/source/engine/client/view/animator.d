/// Moves the body of one unit: which clips it plays, how they follow each other, and where its hips point.
module engine.client.view.animator;

import engine.assets.animation : Bone, BoneRole, Clip;
import engine.client.view.bodypose : below, BodyPose, mix, sample, take, toMatrices;
import engine.client.view.motions : Motion, MotionSet, onFoot;
import engine.core.math : Mat4, Vec3;
import engine.core.random : Random;
import engine.game.unit : Medium;
import std.algorithm : clamp, max, min;
import std.math : abs, atan2, cos, exp, floor, PI, sin, sqrt;

/// What the animation needs to know of a unit. Nothing here is decided by it.
struct Showing
{
    Vec3 velocity;
    float facing = 0;
    Medium medium;
    bool alive = true;
    bool stunned;
    Motion atEase = Motion.idle;        /// or a ready stance while it attacks
}

/// By bone: a finger of a hand that holds something.
bool[] closedFingers(const Bone[] bones, bool right, bool left)
{
    auto closed = new bool[bones.length];
    if (right)
        closed[] |= below(bones, BoneRole.rightFinger)[];
    if (left)
        closed[] |= below(bones, BoneRole.leftFinger)[];
    return closed;
}

private enum float quarter = PI / 2, eighth = PI / 4;

/// The same angle, between half a turn back and half a turn on.
private float shortWay(float angle) pure nothrow @nogc @safe
{
    return cast(float)(angle - 2 * PI * floor(angle / (2 * PI) + 0.5));
}

/// One clip running, fading in over whatever was shown before it.
private struct Channel
{
    const(Clip)* clip;
    Motion motion;
    bool loops;
    float time = 0;             /// milliseconds
    float rate = 1;
    private BodyPose before;    /// what was shown when the clip began. Standing still, so three changes in a row cannot leap
    private float faded = 1;

    bool ended() const
    {
        return !loops && time >= clip.length;
    }

    void start(const(Clip)* next, Motion motion, bool loops, float time)
    {
        if (clip)
        {
            BodyPose now;
            evaluate(now);
            before.copy(now);
            faded = 0;
        }
        clip = next;
        this.motion = motion;
        this.loops = loops;
        this.time = time;
        rate = 1;
    }

    /// Returns whether a loop began again.
    bool advance(float seconds)
    {
        faded = clip.blend ? min(1, faded + seconds * 1000 / clip.blend) : 1;
        time += seconds * 1000 * rate;
        if (time < clip.length)
            return false;
        if (!loops)
        {
            time = clip.length;
            return false;
        }
        time -= clip.length * floor(time / clip.length);
        return true;
    }

    void evaluate(ref BodyPose pose) const
    {
        sample(*clip, time, pose);
        if (faded >= 1)
            return;
        const away = 1 - faded * faded * (3 - 2 * faded);
        foreach (i, ref joint; pose.joints)
            mix(joint, before.joints[i], away);
    }
}

struct Animator
{
    private const(Bone)[] bones;
    private const(MotionSet)* set;
    private bool[] upper;           /// by bone: belongs to the spine
    private bool[] closed;          /// by bone: a finger around something
    private BodyPose grip;
    private Random random;
    private Channel base;           /// the whole body
    private Channel action;         /// a strike or a cast over it
    private float actionShare = 0;  /// how much of the action is shown
    private float legShare = 0;     /// how much of it the legs show: all while standing, nothing on the move
    private bool acting, turning, inAir;
    private float hips_ = 0, wanted = 0;
    private BodyPose pose, over;

    this(const(Bone)[] bones, const(MotionSet)* set, float facing, ulong seed)
    {
        this.bones = bones;
        this.set = set;
        upper = below(bones, BoneRole.spine);
        random = Random(seed);
        hips_ = facing;
        begin(base, Motion.idle, 0);
    }

    /// Which hands hold something.
    void hold(bool right, bool left)
    {
        closed = closedFingers(bones, right, left);
        sample(set.entries[Motion.grip].variations[0], 0, grip);
    }

    /// Where to turn the body, in radians. The spine makes up for the difference to the facing.
    float hips() const
    {
        return hips_;
    }

    /// Shows this once, or for as long as it loops until stopAction. The legs go on running if the unit does.
    void act(Motion motion)
    {
        const entry = &set.entries[motion];
        const which = random.below(cast(uint) entry.variations.length);
        if (actionShare <= 0)
            action = Channel.init;
        action.start(&entry.variations[which], motion, entry.loops, 0);
        acting = true;
    }

    void stopAction()
    {
        acting = false;
    }

    void advance(const Showing unit, float seconds)
    {
        const vertical = Vec3(unit.velocity.x, unit.velocity.y, 0);
        const speed = sqrt(vertical.x * vertical.x + vertical.y * vertical.y);
        turnHips(unit, speed, seconds);
        const motion = chooseBase(unit, speed);
        if (motion != base.motion)
            change(motion);
        const pace = set.entries[motion].groundSpeed;
        base.rate = pace > 0 && speed > 0.1f ? speed / pace : 1;
        if (base.advance(seconds) && motion == Motion.idle)
            begin(base, Motion.idle, 0);
        inAir = unit.medium == Medium.air;

        if (!unit.alive || unit.stunned)
            acting = false;
        if (action.clip)
        {
            action.advance(seconds);
            if (action.ended)
                acting = false;
            const step = seconds * 1000 / max(1, action.clip.blend);
            actionShare = clamp(actionShare + (acting ? step : -step), 0, 1);
            const still = speed < 0.1f && unit.medium == Medium.ground && !turning;
            legShare = actionShare <= step ? still : clamp(legShare + (still ? step : -step), 0, 1);
        }
    }

    /// The matrix of each bone, for a body turned by hips.
    void show(const Showing unit, ref Mat4[] matrices)
    {
        base.evaluate(pose);
        if (actionShare > 0)
        {
            action.evaluate(over);
            foreach (i, ref joint; pose.joints)
                mix(joint, over.joints[i], upper[i] ? actionShare : actionShare * legShare);
        }
        if (closed.length)
            take(pose, grip, closed);
        const off = unit.alive ? shortWay(unit.facing - hips_) : 0;
        const spine = clamp(off, -eighth, eighth);
        toMatrices(bones, pose, spine, clamp(off - spine, -eighth, eighth), matrices);
    }

    private Motion chooseBase(const Showing unit, float speed)
    {
        if (!unit.alive)
            return Motion.dead;
        if (unit.stunned)
            return Motion.stunned;
        if (unit.medium == Medium.air)
        {
            if (!inAir)
                return unit.velocity.z > 0 ? Motion.jumpUp : Motion.fall;
            return base.motion == Motion.jumpUp && base.ended ? Motion.jumpOn : base.motion;
        }
        const backwards = speed > 0.1f && unit.velocity.x * cos(unit.facing) + unit.velocity.y * sin(unit.facing) < -0.35f * speed;
        const going = onFoot(speed, backwards);
        if (inAir && (base.motion == Motion.jumpUp || base.motion == Motion.jumpOn || base.motion == Motion.fall))
            return going == Motion.idle ? Motion.landStanding : going == Motion.run ? Motion.landRunning : going;
        if (base.motion == Motion.landStanding && going == Motion.idle && !base.ended
            || base.motion == Motion.landRunning && going == Motion.run && !base.ended)
            return base.motion;
        if (going != Motion.idle)
            return going;
        if (turning)
            return shortWay(unit.facing - hips_) > 0 ? Motion.turnLeft : Motion.turnRight;
        return unit.atEase;
    }

    /// The same foot stays down between two ways of going.
    private void change(Motion motion)
    {
        const goes = set.entries[motion].groundSpeed > 0 && set.entries[base.motion].groundSpeed > 0 && base.loops;
        begin(base, motion, goes ? base.time / base.clip.length : 0);
    }

    private void begin(ref Channel channel, Motion motion, float phase)
    {
        const entry = &set.entries[motion];
        size_t which;
        if (motion == Motion.idle && channel.clip && channel.motion == Motion.idle)
            which = pick(entry.variations);
        const clip = &entry.variations[which];
        if (channel.clip is clip && channel.motion == motion)
            return;
        channel.start(clip, motion, entry.loops, phase * clip.length);
    }

    private size_t pick(const(Clip)[] variations)
    {
        uint all;
        foreach (ref clip; variations)
            all += clip.weight;
        if (all == 0)
            return 0;
        uint drawn = random.below(all);
        foreach (i, ref clip; variations)
        {
            if (drawn < clip.weight)
                return i;
            drawn -= clip.weight;
        }
        assert(0);
    }

    /// Going sideways the hips point the way and the legs run forwards; going backwards they point the other way. Standing, the
    /// facing may lead by a quarter turn before the feet follow.
    private void turnHips(const Showing unit, float speed, float seconds)
    {
        enum float quickness = 20;      // a second, WoW's
        if (!unit.alive || unit.stunned)
            return;
        if (speed > 0.1f && unit.medium != Medium.air)
        {
            const way = shortWay(atan2(unit.velocity.y, unit.velocity.x) - unit.facing);
            const backwards = cos(way) < -0.35f;
            wanted = shortWay(unit.facing + (backwards ? shortWay(way + cast(float) PI) : way));
            turning = false;
            hips_ = shortWay(hips_ + shortWay(wanted - hips_) * (1 - exp(-quickness * seconds)));
            return;
        }
        const off = shortWay(unit.facing - hips_);
        if (abs(off) > quarter)
            turning = true;
        if (!turning)
            return;
        enum float feet = PI;           // radians a second, as fast as the keys turn a player
        const step = feet * seconds;
        // never more than a quarter behind, however fast the mouse turns
        const left = clamp(off, -quarter, quarter);
        hips_ = shortWay(unit.facing - left + clamp(left, -step, step));
        if (abs(left) <= step)
            turning = false;
    }
}

version (unittest)
{
    import engine.assets.animation : BoneMotion, Track;
    import engine.client.view.motions : MotionDef;
    import engine.core.math : length;
    import std.traits : EnumMembers;

    /// Root, a leg, a spine and a hand. In each clip the leg and the hand stand at the number of the motion, plus the share of the clip.
    private const(Bone)[] sampleBones()
    {
        return [Bone(-1, Vec3.init, BoneRole.root), Bone(0), Bone(0, Vec3.init, BoneRole.spine), Bone(2)];
    }

    private MotionSet* sampleSet()
    {
        MotionDef[] defs;
        Clip[] clips;
        foreach (motion; EnumMembers!Motion)
        {
            const number = cast(uint) motion;
            MotionDef def = {motion: motion, clip: number, loops: motion <= Motion.turnRight || motion == Motion.jumpOn};
            def.groundSpeed = motion == Motion.run ? 7 : motion == Motion.walk ? 2.5 : 0;
            defs ~= def;
            Clip clip = {number: number, length: 1000, blend: 100, weight: 1};
            const line = Track!Vec3([0, 1000], [Vec3(number, 0, 0), Vec3(number + 1, 0, 0)]);
            clip.bones = [BoneMotion.init, BoneMotion(line), BoneMotion.init, BoneMotion(line)];
            clips ~= clip;
        }
        return new MotionSet(defs, clips);
    }

    private enum float frame = 1.0f / 60;

    private Showing running(float speed)
    {
        Showing unit = {velocity: Vec3(speed, 0, 0)};
        return unit;
    }

    private Mat4[] after(ref Animator animator, const Showing unit, uint frames)
    {
        Mat4[] matrices;
        foreach (i; 0 .. frames)
            animator.advance(unit, frame);
        animator.show(unit, matrices);
        return matrices;
    }

    private float legOf(const Mat4[] m)
    {
        return m[1].at(0, 3);
    }

    private float handOf(const Mat4[] m)
    {
        return m[3].at(0, 3);
    }
}

unittest // a strike on the run: the legs run on, and neither starting nor stopping to run makes the strike leap
{
    auto animator = Animator(sampleBones, sampleSet, 0, 1);
    after(animator, running(7), 60);
    animator.act(Motion.strikeOneHand);
    auto m = after(animator, running(7), 12);       // 200 ms
    assert(abs(handOf(m) - (Motion.strikeOneHand + 0.2)) < 0.01);
    assert(legOf(m) >= Motion.run && legOf(m) <= Motion.run + 1);

    float before = handOf(m);
    foreach (i; 0 .. 45)
    {
        m = after(animator, running(i < 20 ? 0 : 7), 1);
        if (i < 30)
        {
            assert(abs(handOf(m) - before - 1.0 / 60) < 1e-3);
            before = handOf(m);
        }
        if (i == 19)
            assert(abs(legOf(m) - handOf(m)) < 1e-3);       // standing, the legs take part
        if (i == 29)
            assert(legOf(m) <= Motion.run + 1);
    }
    m = after(animator, running(7), 20);
    assert(handOf(m) <= Motion.run + 1);                    // over, and the arms run again
}

unittest // the same foot stays down between walking and running, and the pace follows the speed
{
    auto animator = Animator(sampleBones, sampleSet, 0, 1);
    after(animator, running(7), 75);
    const ran = legOf(after(animator, running(7), 15)) - Motion.run;
    const walks = after(animator, running(2.5), 30);            // half a second later
    const expected = ran + 0.5f - floor(ran + 0.5f);
    assert(abs(legOf(walks) - Motion.walk - expected) < 0.02);
    const slowed = legOf(after(animator, running(5), 15)) - Motion.walk;       // twice as fast: half a round in a quarter second
    assert(abs(shortWay((slowed - expected - 0.5f) * 2 * cast(float) PI)) < 0.15);
}

unittest // sideways, backwards and standing
{
    foreach (rate; [30, 144])
    {
        auto animator = Animator(sampleBones, sampleSet, 0, 1);
        Showing left = {velocity: Vec3(0, 7, 0)};
        foreach (i; 0 .. rate / 10)
            animator.advance(left, 1.0f / rate);
        assert(abs(animator.hips - quarter * (1 - exp(-2.0f))) < 0.02);         // the same at any frame rate
        Showing backLeft = {velocity: Vec3(-3, 3, 0)};
        foreach (i; 0 .. rate)
            animator.advance(backLeft, 1.0f / rate);
        assert(abs(animator.hips + eighth) < 1e-3 && animator.base.motion == Motion.back);
    }
    auto animator = Animator(sampleBones, sampleSet, 0, 1);
    Showing looks = {facing: 1.5};
    after(animator, looks, 30);
    assert(animator.hips == 0 && animator.base.motion == Motion.idle);          // the spine and head do it
    looks.facing = 1.7;
    after(animator, looks, 2);
    assert(animator.base.motion == Motion.turnLeft);
    after(animator, looks, 60);
    assert(abs(animator.hips - 1.7) < 1e-4 && animator.base.motion == Motion.idle);
}

unittest // jumping, landing on the run, falling off something, dying
{
    auto animator = Animator(sampleBones, sampleSet, 0, 1);
    Showing air = {velocity: Vec3(7, 0, 5), medium: Medium.air};
    after(animator, air, 1);
    assert(animator.base.motion == Motion.jumpUp);
    after(animator, air, 70);
    assert(animator.base.motion == Motion.jumpOn);
    after(animator, running(7), 1);
    assert(animator.base.motion == Motion.landRunning);
    after(animator, running(7), 70);
    assert(animator.base.motion == Motion.run);
    air.velocity.z = -1;
    after(animator, air, 1);
    assert(animator.base.motion == Motion.fall);
    after(animator, running(0), 1);
    assert(animator.base.motion == Motion.landStanding);
    Showing dead = {alive: false};
    assert(abs(legOf(after(animator, dead, 200)) - Motion.dead - 1) < 1e-4);    // and stays down
}

unittest // the fingers close around what a hand holds, and only those of that hand
{
    const bones = sampleBones ~ [Bone(3, Vec3.init, BoneRole.rightFinger), Bone(4), Bone(3, Vec3.init, BoneRole.leftFinger)];
    assert(closedFingers(bones, true, false) == [false, false, false, false, true, true, false]);
    assert(closedFingers(bones, false, true) == [false, false, false, false, false, false, true]);
}

unittest // many changes in a short time never make a bone leap
{
    auto animator = Animator(sampleBones, sampleSet, 0, 1);
    float before = legOf(after(animator, running(0), 30));
    Random random = Random(3);
    foreach (i; 0 .. 600)
    {
        const speeds = [0f, 2.5f, 7, 12];
        const now = legOf(after(animator, running(speeds[random.below(4)]), 1));
        // at most 4 from idle to the fastest run, 1.5 / 100 ms at the steepest of the curve, and the loops begin again at one less
        assert(abs(now - before) < 4 * 1.5 / 6 + 1.1);
        before = now;
    }
}
