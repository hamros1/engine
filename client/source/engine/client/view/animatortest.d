/// Movement and blending checks through the public animation interface.
module engine.client.view.animatortest;

version (unittest):
import engine.assets.animation : Bone, BoneRole, BoneMotion, Clip, Marker, Track;
import engine.client.camera : shortWay;
import engine.client.view.animator;
import engine.client.view.motions : isMelee, Motion, MotionDef, MotionSet;
import engine.core.math : Mat4, Vec3;
import engine.core.random : Random;
import std.math : abs, floor, PI;
import std.traits : EnumMembers;

/// Root, a leg, a spine and a hand. In each clip the leg and the hand stand at the number of the motion, plus the share of the clip.
package const(Bone)[] sampleBones()
{
    return [Bone(-1, Vec3.init, BoneRole.root), Bone(0), Bone(0, Vec3.init, BoneRole.spine), Bone(2)];
}

package MotionSet* sampleSet()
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
        if (isMelee(motion))
            clip.markers = [Marker("react", 100), Marker("hit", 400)];
        clips ~= clip;
    }
    return new MotionSet(defs, clips);
}

package enum float frame = 1.0f / 60;

package Showing running(float speed)
{
    Showing unit = {velocity: Vec3(speed, 0, 0)};
    return unit;
}

package Mat4[] after(ref Animator animator, const Showing unit, uint frames)
{
    Mat4[] matrices;
    foreach (i; 0 .. frames)
        animator.advance(unit, frame);
    animator.show(unit, matrices);
    return matrices;
}

package float legOf(const Mat4[] m)
{
    return m[1].at(0, 3);
}

package float handOf(const Mat4[] m)
{
    return m[3].at(0, 3);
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

unittest // running straight the hips do not lag behind a turn; after going sideways they swing back first
{
    auto animator = Animator(sampleBones, sampleSet, 0, 1);
    Showing unit = {velocity: Vec3(0, 7, 0), facing: (float(PI) / 2), steered: true};
    after(animator, unit, 1);
    assert(abs(animator.hips - (float(PI) / 2)) < 1e-5);
    unit.velocity = Vec3(7, 0, 0);
    after(animator, unit, 60);
    assert(abs(animator.hips) < 1e-3);
    unit.velocity = Vec3(0, 7, 0);
    after(animator, unit, 1);
    assert(animator.hips < (float(PI) / 2) / 2);
    after(animator, unit, 30);
    assert(abs(animator.hips - (float(PI) / 2)) < 1e-5);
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

unittest // Twice as fast to the hit at 400 ms, on for 120, then still for 150. Running ends the pose at once.
{
    import engine.client.view.bodystrain : Snap;
    foreach (runs; [false, true])
    {
        auto animator = Animator(sampleBones, sampleSet, 0, 1);
        after(animator, running(0), 1);
        animator.act(Motion.strikeOneHand, 0, Snap(2, 150));
        after(animator, running(0), 12);            // 200 ms
        assert(abs(animator.intoAction - 400) < 1);
        after(animator, running(0), 10);            // 7 or 8 frames on, then still
        const posed = animator.intoAction;
        assert(posed > 519 && posed < 540);
        after(animator, running(runs ? 7 : 0), 3);
        assert(abs(animator.intoAction - posed - (runs ? 50 : 0)) < 0.1);
        after(animator, running(0), 12);
        assert(animator.intoAction > posed + 50);
    }
}

unittest // In the end pose an ability begins at once, while the next ordinary attack waits until the pose is over.
{
    import engine.client.view.bodystrain : Snap;
    foreach (urgent; [true, false])
    {
        auto animator = Animator(sampleBones, sampleSet, 0, 1);
        animator.act(Motion.strikeOneHand, 0, Snap(2, 150));
        after(animator, running(0), 21);                // 12 to the hit, 8 more to the pose, and one in it
        const number = animator.act(Motion.strikeOffHand, 0, Snap.init, urgent);
        assert((animator.strikes[0] == number) == urgent);
        after(animator, running(0), 10);                // 150 ms are 9 frames
        assert(animator.strikes[0] == number);
    }
}

unittest // jumping, landing on the run, falling off something, dying
{
    import engine.game.unit : Medium;
    auto animator = Animator(sampleBones, sampleSet, 0, 1);
    Showing air = {velocity: Vec3(7, 0, 5), medium: Medium.air};
    after(animator, air, 1);
    assert(animator.baseMotion == Motion.jumpUp);
    after(animator, air, 70);
    assert(animator.baseMotion == Motion.jumpOn);
    after(animator, running(7), 1);
    assert(animator.baseMotion == Motion.landRunning);
    after(animator, running(7), 70);
    assert(animator.baseMotion == Motion.run);
    air.velocity.z = -1;
    after(animator, air, 1);
    assert(animator.baseMotion == Motion.fall);
    after(animator, running(0), 1);
    assert(animator.baseMotion == Motion.landStanding);
    Showing dead = {alive: false};
    assert(abs(legOf(after(animator, dead, 200)) - Motion.dead - 1) < 1e-4);    // and stays down
}
