/// Moves the body of one unit: which clips it plays, how they follow each other, and where its hips point.
module engine.client.view.animator;

import engine.assets.animation : Bone, BoneRole, Clip, Marker;
import engine.client.camera : shortWay;
import engine.client.view.bodypose : below, BodyPose, mix, sample, take;
import engine.client.view.bentpose : Bend, bent, Legs;
import engine.client.view.bodystrain : Snap;
import engine.client.view.channel : Channel, holdAt;
import engine.client.view.locomotion : Locomotion, quarter;
import engine.client.view.motions : isMelee, isReady, Motion, MotionSet;
public import engine.client.view.showing : Showing;
import engine.client.view.travel : Travel;
import engine.core.math : Mat4, Vec3;
import engine.core.random : Random;
import engine.game.unit : Medium;
import std.algorithm : clamp, max, min;
import std.math : abs, exp, PI, sqrt;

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

private enum float eighth = PI / 4;

struct Animator
{
    private const(Bone)[] bones;
    private const(MotionSet)* set;
    private bool[] upper;           /// by bone: belongs to the spine
    private bool[] closed;          /// by bone: a finger around something
    private BodyPose grip;
    private Random random;
    private Locomotion locomotion;
    package Travel travel;
    private Channel action;         /// a strike or a cast over it
    private float actionShare = 0;  /// how much of the action is shown
    private float legShare = 0;     /// how much of it the legs show: all while standing, nothing on the move
    private bool acting;
    private BodyPose pose, over;
    private uint serial, current, queued;
    private uint request, nextRequest;      /// only for predicted strikes
    private bool hasNext;
    private Motion next;            /// waits for the strike that still runs
    private const(Clip)* wound;     /// fades over all that is shown
    private float woundTime = 0;
    private bool woundAll;          /// on the whole body
    const(Marker)[] reached;        /// moments of the strike that passed in the last advance
    uint steps;                     /// feet that came down in it, while going

    this(const(Bone)[] bones, const(MotionSet)* set, float facing, ulong seed)
    {
        this.bones = bones;
        this.set = set;
        upper = below(bones, BoneRole.spine);
        legs = Legs(bones);
        random = Random(seed);
        locomotion = Locomotion(set, facing, random);
    }

    /// Which hands hold something.
    void hold(bool right, bool left)
    {
        closed = closedFingers(bones, right, left);
        sample(set.entries[Motion.grip].variations[0], 0, grip);
    }

    /// Where to turn the body, in radians. The spine makes up for the difference to the facing.
    float hips() const { return locomotion.hips; }

    private Snap snap, nextSnap;
    private float posed = 0;
    private bool nextUrgent, poseOver;
    private Legs legs;

    /// Milliseconds since it landed, below zero before that.
    private float sinceHit() const
    {
        foreach (marker; action.clip.markers)
            if (marker.name == "hit")
                return action.time - marker.at;
        return action.time;
    }

    private enum follow = 120;          // ours, ms of the clip from the hit to its end pose
    private enum patience = 150;        // ours, ms that an ordinary attack waits for one, however long it is

    private void pace(float seconds, bool runs)
    {
        if (snap == Snap.init || !acting || poised || held)
            return;
        const since = sinceHit;
        if (since < 0)
            action.rate = max(action.rate, snap.speed);
        else if (since < follow)
            action.rate = hasNext ? 2 : 1;
        else if (hasNext && (nextUrgent || runs || posed >= min(snap.poseMs, patience)))
        {
            action.rate = 0;
            poseOver = true;        // the next begins once the markers of this frame are told
        }
        else
        {
            action.rate = posed < snap.poseMs && !runs ? 0 : 1;
            posed = runs ? snap.poseMs : posed + seconds * 1000;
        }
    }

    private float pause = 0;
    private bool held, poised;

    bool timed() const { return held || action.contact != 0; }

    /// Keep blending into one frame. Only the displayed cast determines how long it lasts.
    void aimAtMarker(Motion motion, uint number = 0)
    {
        begin(motion, number);
        held = true;
        uint hit;
        action.time = holdAt(*action.clip, hit);
        action.rate = 0;
    }

    /// Draws back for a strike and stays so, until it does something else or stops.
    void poise(Motion motion)
    {
        if (timed)
            return;
        begin(motion, 0);
        uint hit;
        action.time = holdAt(*action.clip, hit);
        action.rate = 0;
        poised = true;
    }

    /// The clip of a wind-up at this share, for as long as nothing else took its place. At its end it would be over.
    void windTo(Motion motion, float share)
    {
        if (shows(motion) && !timed)
            action.time = action.clip.length * min(share, 0.9999f), action.rate = 0;
    }

    void unpoise()
    {
        if (poised)
            stopAction();
    }

    /// Resume the chosen variation in place. A launch without a wind-up still takes over immediately.
    void actTimed(Motion motion, uint swingMs, uint holdMs, uint number = 0, Snap how = Snap.init)
    {
        if (!held || !shows(motion))
            begin(motion, number);
        snap = how;
        held = false;
        action.timeStrike(swingMs, holdMs);
    }

    void releaseHit() { action.released = true; }

    /// Only playback pauses. The unit may still move, turn, be stunned or die.
    void freeze(uint ms) { pause = ms; }
    bool paused() const { return pause > 0; }

    /// Shows this once, or for as long as it loops until stopAction. The legs go on running if the unit does.
    /// A strike does not cut off another: the first runs at twice its speed and the newest waits.
    /// An urgent one, an ability, does not wait for an end pose.
    uint act(Motion motion, uint number = 0, Snap how = Snap.init, bool urgent = false)
    {
        if (timed)
            return 0;
        if (acting && !poised && isMelee(action.motion) && isMelee(motion) && !action.ended &&
            !(urgent && snap != Snap.init && sinceHit >= follow))
        {
            action.rate = 2;
            next = motion;
            nextSnap = how;
            nextUrgent = urgent;
            nextRequest = number;
            hasNext = true;
            queued = ++serial;
            return queued;
        }
        begin(motion, number);
        snap = how;
        return current;
    }

    /// Independent of network requests. A queued strike keeps its number when it begins.
    uint[2] strikes() const
    {
        return [acting ? current : 0, hasNext ? queued : 0];
    }

    /// Milliseconds into the strike or cast over the legs, or -1.
    float intoAction() const { return acting ? action.time : -1; }

    /// The whole-body clip that owns the current foot markers.
    Motion baseMotion() const { return locomotion.base.motion; }
    /// Milliseconds into what the whole body does.
    float intoBase() const { return locomotion.base.time; }

    /// Is that what it does now?
    bool shows(Motion motion) const { return acting && action.motion == motion; }

    /// The rest of the strike at half speed, because it met nothing.
    void swingThrough()
    {
        if (acting && !timed && isMelee(action.motion))
            action.rate = 0.5f;
    }

    /// A hit taken. It only tinges what is shown, from three quarters down to nothing, and interrupts nothing.
    void flinch(Motion motion, const Showing unit)
    {
        if (!unit.alive)
            return;
        const entry = &set.entries[motion];
        wound = &entry.variations[random.below(cast(uint) entry.variations.length)];
        woundTime = 0;
        const stands = (travel.forced || unit.velocity.x == 0 && unit.velocity.y == 0) && unit.medium == Medium.ground;
        woundAll = motion == Motion.flinch && stands || motion == Motion.flinchThrown || !acting && (locomotion.base.motion == Motion.idle || isReady(locomotion.base.motion));
    }

    /// A refusal must not cancel an intervening action or let a queued strike play later.
    void refused(uint number)
    {
        if (hasNext && nextRequest == number)
        {
            hasNext = false;
            action.rate = 1;
        }
        if (acting && request == number)
        {
            if (hasNext)
                beginNext();
            else
                stopAction();
        }
    }

    private void beginNext()
    {
        begin(next, nextRequest, queued);
        snap = nextSnap;
    }

    private void begin(Motion motion, uint number, uint strike = 0)
    {
        current = strike ? strike : ++serial;
        request = number;
        poised = hasNext = false;
        snap = Snap.init;
        posed = 0;
        poseOver = false;
        const entry = &set.entries[motion];
        const which = random.below(cast(uint) entry.variations.length);
        if (actionShare <= 0)
            action = Channel.init;
        action.start(&entry.variations[which], motion, entry.loops, 0);
        acting = true;
    }

    void stopAction()
    {
        if (timed)
            action.rate = 0; // Fade from the cancelled pose without advancing across the marker.
        action.contact = 0;
        held = poised = acting = hasNext = false;
    }

    void advance(Showing unit, float seconds)
    {
        reached = null;
        if (unit.still && unit.alive)
            return;
        const elapsed = seconds;
        if (!unit.alive || unit.stunned)
        {
            stopAction();
            pause = 0;
        }
        if (pause > 0)
        {
            const skipped = min(pause, seconds * 1000);
            pause -= skipped;
            seconds = max(0, seconds - skipped / 1000);
        }
        woundTime += seconds * 1000;
        if (wound && woundTime >= wound.length)
            wound = null;
        // Being carried across the ground has no gait. Preserve vertical
        // motion for an actual takeoff or landing and keep action ownership.
        if (travel.forced)
            unit.velocity.x = unit.velocity.y = 0;
        const vertical = Vec3(unit.velocity.x, unit.velocity.y, 0);
        const speed = sqrt(vertical.x * vertical.x + vertical.y * vertical.y);
        steps = locomotion.advance(unit, speed, seconds, elapsed, random, travel);

        if (action.clip)
        {
            if (action.contact)
            {
                if (!action.holdBeforeHit(seconds, elapsed))
                    stopAction();
            }
            else
            {
                pace(seconds, speed >= 0.1f);
                action.advance(seconds);
            }
            if (acting && !held && !action.loops)
                reached = action.passed;
            if ((action.ended || poseOver) && hasNext)
                beginNext();
            else if (action.ended)
                acting = false;
            const step = seconds * 1000 / max(1, action.clip.blend);
            actionShare = clamp(actionShare + (acting ? step : -step), 0, 1);
            const still = speed < 0.1f && unit.medium == Medium.ground && locomotion.turnedFor <= 0;
            legShare = actionShare <= step ? still : clamp(legShare + (still ? step : -step), 0, 1);
        }
    }

    /// The matrix of each bone, for a body turned by hips.
    void show(const Showing unit, ref Mat4[] matrices, const Bend bend = Bend.init)
    {
        locomotion.base.evaluate(pose);
        if (actionShare > 0)
        {
            action.evaluate(over);
            foreach (i, ref joint; pose.joints)
                mix(joint, over.joints[i], upper[i] ? actionShare : actionShare * legShare);
        }
        if (wound)
        {
            sample(*wound, woundTime, over);
            const left = 1 - woundTime / wound.length;
            foreach (i, ref joint; pose.joints)
                if (woundAll || upper[i])
                    mix(joint, over.joints[i], 0.75f * left * left * (3 - 2 * left));
        }
        if (closed.length)
            take(pose, grip, closed);
        const off = unit.alive ? shortWay(unit.facing - locomotion.hips) : 0;
        const spine = clamp(off / 2, -eighth, eighth);      // half for the back, the rest for the head
        bent(bones, legs, pose, spine, clamp(off - spine, -eighth, eighth), unit.alive ? bend : Bend.init, matrices);
    }
}

version (unittest)
    import engine.client.view.animatortest : sampleBones, sampleSet, frame, running, after, handOf, legOf;

unittest // Refuse the queued strike, the first strike, or a request that no longer owns either.
{
    auto animator = Animator(sampleBones, sampleSet, 0, 1);
    animator.act(Motion.strikeOneHand, 1);
    animator.act(Motion.strikeOffHand, 2);
    animator.refused(2);
    assert(animator.shows(Motion.strikeOneHand) && !animator.hasNext && animator.action.rate == 1);
    animator.act(Motion.strikeOffHand, 3);
    animator.refused(1);
    assert(animator.shows(Motion.strikeOffHand) && !animator.hasNext);
    animator.refused(2);
    assert(animator.shows(Motion.strikeOffHand));
    animator.refused(3);
    assert(!animator.acting);
}

unittest // a second strike waits while the first hurries; each marker is passed once; a miss ends slowly
{
    auto animator = Animator(sampleBones, sampleSet, 0, 1);
    string[] names;
    void pass(uint frames)
    {
        foreach (i; 0 .. frames)
        {
            animator.advance(running(0), frame);
            foreach (marker; animator.reached)
                names ~= marker.name;
        }
    }
    animator.act(Motion.strikeOneHand);
    pass(12);                                   // 200 ms
    assert(names == ["react"]);
    animator.act(Motion.strikeOffHand);
    pass(13);                                   // 200 + 433 at twice the speed
    assert(names == ["react", "hit"] && animator.action.motion == Motion.strikeOneHand);
    pass(12);                                   // over at 400 ms after the second blow
    assert(animator.action.motion == Motion.strikeOffHand && names == ["react", "hit"]);
    pass(26);
    assert(names.length == 4);
    animator.swingThrough();
    const before = animator.action.time;
    pass(6);
    assert(abs(animator.action.time - before - 50) < 0.1);
}

unittest // a flinch begins at three quarters and is gone when its clip ends. On the run only the upper body shows it
{
    auto animator = Animator(sampleBones, sampleSet, 0, 1);
    after(animator, running(0), 60);
    animator.flinch(Motion.flinch, running(0));
    Mat4[] m;
    animator.show(running(0), m);
    assert(abs(legOf(m) - 0.75f * Motion.flinch) < 0.26 && abs(handOf(m) - legOf(m)) < 1e-5);
    after(animator, running(0), 61);
    assert(animator.wound is null);
    after(animator, running(7), 30);
    animator.flinch(Motion.flinchFighting, running(7));
    animator.show(running(7), m);
    assert(legOf(m) <= Motion.run + 1 && handOf(m) > Motion.run + 1);
    Showing dead = {alive: false};
    animator.wound = null;
    animator.flinch(Motion.flinch, dead);
    assert(animator.wound is null);
}

unittest // sideways, backwards and standing
{
    foreach (rate; [30, 150])
    {
        auto animator = Animator(sampleBones, sampleSet, 0, 1);
        Showing left = {velocity: Vec3(0, 7, 0)};
        foreach (i; 0 .. rate / 10)
            animator.advance(left, 1.0f / rate);
        // after a tenth of a second at 20 a second, (1 + 2) / e^2 of the way is left
        assert(abs(animator.hips - quarter * (1 - 3 * exp(-2.0f))) < 1e-4);       // the same at any frame rate
        Showing backLeft = {velocity: Vec3(-3, 3, 0)};
        foreach (i; 0 .. rate)
            animator.advance(backLeft, 1.0f / rate);
        assert(abs(animator.hips + eighth) < 1e-3 && animator.locomotion.base.motion == Motion.back);
    }
    auto animator = Animator(sampleBones, sampleSet, 0, 1);
    Showing looks = {facing: 1.5, steered: true};
    after(animator, looks, 30);
    assert(animator.hips == 0 && animator.locomotion.base.motion == Motion.idle);          // the back and the head do it
    looks.facing = 1.7;
    after(animator, looks, 1);
    assert(abs(animator.hips - (1.7 - quarter)) < 1e-5 && animator.locomotion.base.motion == Motion.turnLeft);
    looks.steered = false;
    after(animator, looks, 4);
    assert(abs(animator.hips - 1.7) < 1e-4);                                    // let go, and the feet catch up
    after(animator, looks, 10);
    assert(animator.locomotion.base.motion == Motion.idle);
    looks.turning = -1;
    looks.steered = true;
    after(animator, looks, 1);
    assert(animator.locomotion.base.motion == Motion.turnRight);
}

unittest // Holding a variation leaves the legs running. The thrust resumes that same clip.
{
    auto set = sampleSet;
    import engine.assets.animation : BoneMotion;
    Clip clip = {length: 1000, weight: 1, bones: new BoneMotion[4], markers: [Marker("swing", 300), Marker("hit", 400)]};
    set.entries[Motion.strikeDagger].variations = [clip, clip];
    auto a = Animator(sampleBones, set, 0, 1);
    a.aimAtMarker(Motion.strikeDagger);
    const chosen = a.action.clip;
    const first = after(a, running(7), 12), second = after(a, running(7), 6);
    assert(legOf(second) > legOf(first) && handOf(first) == handOf(second));
    const before = a.random;
    a.actTimed(Motion.strikeDagger, 100, 500);
    assert(a.random == before); // no second draw even if it would pick the same variation
    assert(a.action.clip is chosen && a.intoAction == 300 && handOf(after(a, running(7), 0)) == handOf(second));
}

unittest // The blocked stance reacts like standing still. A strike keeps its legs, as does a run.
{
    import engine.game.unit : Body;
    foreach (stance; [Motion.idle, Motion.readyOneHand])
    {
        auto body = Animator(sampleBones, sampleSet, 0, 1);
        auto showing = running(7);
        showing.atEase = stance;
        Body a, b;
        body.travel.grounded(a, a);
        body.advance(showing, frame);
        body.flinch(Motion.flinchFighting, showing);
        assert(body.baseMotion == stance && body.woundAll);
        body.act(Motion.strikeOneHand);
        body.flinch(Motion.flinchFighting, showing);
        assert(!body.woundAll);
        body.stopAction();
        b.position.x = 7 * frame;
        body.travel.grounded(a, b);
        body.advance(showing, frame);
        body.flinch(Motion.flinchFighting, showing);
        assert(body.baseMotion == Motion.run && !body.woundAll);
    }
}
