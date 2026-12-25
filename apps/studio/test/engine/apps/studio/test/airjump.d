/// The second jump, on the real rows. Heights and times are worked out by hand: 7.9555 up, then 6.3644, against 19.2911 of gravity.
module engine.apps.studio.test.airjump;

import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.repeated : Bodies;
import engine.apps.studio.test.rows : ran;
import engine.assets.content : Content;
import engine.client.sounds : Cue;
import engine.client.view.motions : Motion;
import engine.core.input : Key;
import engine.core.math : length, Vec3;
import engine.core.random : Random;
import engine.game.collision : CollisionMap;
import engine.game.defs;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.movement : canTakeOff, MoveLimits, stepBody;
import engine.game.step : Move;
import engine.game.unit;
import std.algorithm : any, count, find, max;
import std.conv : text;
import std.math : abs, PI;

private enum melee = ClassId(3), caster = ClassId(4);
private enum one = UnitId(1), two = UnitId(2);

package struct Jumper
{
    const CollisionMap map;
    MovementDef rules;
    Body body_;
    MoveLimits limits;

    this(string set, string ground = "")
    {
        const content = Content.named("../..", set);
        map = buildCollision((ground.length ? Content.named("../..", ground) : content).at.load!MapTables);
        rules = content.load!Tables.movement[0];
    }

    bool step(bool jump = false, Vec3 direction = Vec3.init)
    {
        body_.direction = direction;
        body_.jump = jump;
        return stepBody(map, rules, body_, limits);
    }
}

private bool near(float a, float b, float by = 0.001f) => abs(a - b) <= by;

unittest // One jump: 1.640 yards and 50 steps. Two, the second at the top: 1.639 + 1.050 yards and 76 steps. At the last moment: 90 steps, a second and a half.
{
    foreach (press, expected; [0: [1.640f, 50], 25: [2.689f, 76], 50: [1.640f, 90]])
    {
        auto w = Jumper("free");
        float highest = 0;
        int steps;
        do
        {
            ++steps;
            assert(w.step(steps == 1 || steps == press) == (steps == 1 || steps == press));
            highest = max(highest, w.body_.position.z);
            assert(w.body_.airJumped == (press && steps >= press && w.body_.medium == Medium.air));
        }
        while (w.body_.medium == Medium.air);
        assert(near(highest, expected[0]) && steps == cast(int) expected[1], text(press, " ", highest, " ", steps));
    }
}

unittest // The keys at the second press give the way, at 8.5 yards a second. Without keys it goes straight up. A third press does nothing, and the ground gives it back.
{
    enum north = Vec3(0, 1, 0), east = Vec3(1, 0, 0);
    auto w = Jumper("free");
    w.step(true, east);
    foreach (_; 0 .. 11)
        w.step(false, north);
    assert(near(w.body_.position.x, 12 * 8.5f / 60) && w.body_.position.y == 0);
    assert(canTakeOff(w.map, w.rules, w.body_, w.limits) && w.step(true, north));
    foreach (_; 0 .. 11)
        assert(!canTakeOff(w.map, w.rules, w.body_, w.limits) && !w.step(true, east));
    assert(near(w.body_.position.x, 12 * 8.5f / 60) && near(w.body_.position.y, 12 * 8.5f / 60));
    while (w.body_.medium == Medium.air)
        w.step();
    assert(w.step(true, east) && w.step(true));
    assert(w.body_.velocity.x == 0 && w.body_.velocity.y == 0 && near(w.body_.velocity.z, 6.3644f - 19.2911f / 60));
}

unittest // Not while something carries or holds the body, and not where the row says 0. A throw has to run out first.
{
    auto w = Jumper("free");
    w.body_ = Body(Vec3(0, 0, 3), 0, Vec3.init, false, Vec3.init, Medium.air);
    w.limits.held = true;                               // stunned, rooted or gripped
    assert(!w.step(true) && !w.body_.airJumped);
    w.limits.held = false;
    foreach (forced; [true, false])                     // 6 yards at 30 a second are 12 steps
    {
        w.body_ = Body(Vec3(0, 0, 3), 0, Vec3.init, false, Vec3.init, Medium.air, Travel(Vec3(30, 0, 0), 12, 1, 0, forced));
        foreach (_; 0 .. 12)
            assert(!canTakeOff(w.map, w.rules, w.body_, w.limits) && !w.step(true) && !w.body_.airJumped);
        assert(near(w.body_.position.x, 6) && w.body_.medium == Medium.air);
        assert(w.step(true, Vec3(-1, 0, 0)) && w.body_.velocity.x < -5);
    }
    auto wow = Jumper("wow");
    assert(wow.rules.airJumpSpeed == 0 && wow.step(true) && !wow.step(true) && !wow.body_.airJumped);
}

unittest // Bone Forest takes hold after 42 steps. Whenever the second jump comes, nobody is above it: places count 2.75 yards up, and 2.69 is the most.
{
    foreach (press; [0, 2, 12, 20, 23, 25, 30, 42])
    {
        auto w = duel(melee);
        float highest = 0;
        bool hit;
        foreach (i; 1 .. 50)
        {
            auto hits = i == 1 ? play(w, 1, use(one, 236), order(two, Move(Vec3.init, PI, true)))
                : play(w, 1, order(two, Move(Vec3.init, PI, i == press)));
            hit |= hits.any!(h => h.target == two && h.spell != SpellId.init);
            if (!hit)
                highest = max(highest, w.unit(two).body_.position.z);
        }
        assert(hit, text(press));
        assert(press != 23 || highest > 2.6f, text(highest));
    }
}

unittest // Nobody gets onto the walls, columns and pillars, however they jump. On the small arena the ledges, 3 yards high with ramps, stay the highest place to stand.
{
    foreach (set, highest; ["free": 0.01f, "wow": 3.01f])
    {
        auto w = Jumper(set);
        w.rules.airJumpSpeed = Jumper("free").rules.airJumpSpeed;
        w.rules.runSpeed = 8.5f;
        w.limits.forward = 2.05f;                       // more than the fastest: Overdrive and Shed Armour, 1.95
        auto random = Random(7);
        foreach (run; 0 .. 60)
        {
            w.body_ = Body(Vec3(random.between(-15, 15), random.between(-3, 3), 0));
            Vec3 way;
            foreach (i; 0 .. 60 * 60)
            {
                if (random.below(45) == 0)
                    way = Vec3(random.between(-100, 100), random.between(-100, 100), 0);
                w.step(random.below(12) == 0, way);
                assert(w.body_.medium != Medium.ground || w.body_.position.z <= highest, text(set, w.body_.position));
            }
        }
    }
}

unittest // Straight at the 4-yard wall of the small arena, from the floor and from its step of 0.8, at every moment.
{
    auto w = Jumper("wow");
    w.rules.airJumpSpeed = 6.3644f;
    foreach (high; [0f, 0.8f])
        foreach (press; 2 .. 60)
        {
            w.body_ = Body(Vec3(-17, 10, high));
            foreach (i; 1 .. 200)
            {
                w.step(i == 1 || i == press, Vec3(1, 0, 0));
                assert(w.body_.position.x < -14.5f && w.body_.position.z < 3.5f);
            }
        }
}

unittest // Through the server, at once and over 100 ms with loss: one takeoff more, one sound and one picture in both windows, and no dispute is left.
{
    auto bodies = Bodies.load();
    const looks = Content.named("../..", "free").load!LookTables;
    const row = looks.classLooks.find!(look => look.class_ == melee)[0];
    foreach (delayed; [false, true])
    {
        auto pair = new Pair(delayed, melee, caster, 10, "free", bodies.sides);
        const you = pair.connections[0].client.world.area.you;
        uint[2] sounds, pictures, takeoffs;
        float[2] highest = 0;
        Motion[2] before;
        float[2] elapsed = 0;
        foreach (i, fight; pair.windows)
            (size_t i) {
                pair.windows[i].listen = (const Cue[] cues) {
                    foreach (cue; cues)
                        sounds[i] += cue.sound == row.airJumpSound && cue.at == pair.connections[i].view.local(you);
                };
            }(i);
        void run(uint steps)
        {
            foreach (_; 0 .. steps)
            {
                pair.run(1);
                foreach (i, fight; pair.windows)
                {
                    const id = pair.connections[i].view.local(you);
                    foreach (ref v; fight.visuals.active)
                        pictures[i] += v.owner == id && v.row.kit == row.airJumpKit && v.age == 0;
                    auto animator = fight.visuals.animation(id);
                    takeoffs[i] += animator.baseMotion == Motion.jumpUp && (before[i] != Motion.jumpUp || animator.intoBase < elapsed[i]);
                    before[i] = animator.baseMotion;
                    elapsed[i] = animator.intoBase;
                    highest[i] = max(highest[i], pair.connections[i].view.world.unit(id).body_.position.z);
                }
            }
        }
        void tap(Key key)
        {
            pair.key(0, key);
            pair.key(0, key, false);
        }
        tap(Key.space);
        run(24);
        pair.key(0, Key.w);
        const from = pair.connections[0].client.world.own.state.body_.position.x;
        tap(Key.space);
        run(1);
        // Predicted in the same step, before any answer.
        const speed = ran(pair.connections[0].view.world, 60);      // 8.5 and its Speed
        assert(near(pair.connections[0].client.world.own.state.body_.velocity.x, speed) && pair.connections[0].client.world.own.state.body_.airJumped);
        run(9);
        pair.key(0, Key.w, false);
        tap(Key.space);                                 // the third is refused by both
        run(120);
        const own = pair.connections[0].client.world.own;
        const server = pair.matches.stateOf(pair.connections[0].client.welcome.session).unit(UnitId(you)).body_;
        assert(own.state.body_.position == server.position && !own.movementUncertain && !server.airJumped && server.medium == Medium.ground);
        // In the air from step 24 to 76 the way of the press goes on: 52 steps, the last of them cut short by the floor.
        assert(abs(server.position.x - from - 52 * speed / 60) < (delayed ? 0.6f : 0.15f), text(server.position.x - from));
        assert(sounds == [1, 1] && takeoffs == [2, 2], text(delayed, sounds, takeoffs));
        assert(pictures[0] && pictures[1] && pictures[0] < 20 && pictures[1] < 20, text(pictures));
        assert(near(highest[0], 2.689f, 0.02f) && highest[1] > 2.5f && highest[1] < 2.72f, text(highest));
    }
}

unittest // Hopping on at once: the ground lies between two snapshots, and still each of five second jumps is heard in both windows.
{
    auto bodies = Bodies.load();
    const looks = Content.named("../..", "free").load!LookTables;
    const row = looks.classLooks.find!(look => look.class_ == melee)[0];
    auto pair = new Pair(false, melee, caster, 10, "free", bodies.sides);
    uint[2] sounds;
    foreach (i, fight; pair.windows)
        (size_t i) {
            pair.windows[i].listen = (const Cue[] cues) { sounds[i] += cues.count!(cue => cue.sound == row.airJumpSound); };
        }(i);
    pair.run(10);
    foreach (hop; 0 .. 5)
    {
        pair.key(0, Key.space);
        pair.key(0, Key.space, false);
        pair.run(24);
        pair.key(0, Key.space);
        pair.key(0, Key.space, false);
        const own = () => pair.connections[0].client.world.own.state.body_.medium;
        pair.run(2);
        while (own() != Medium.ground)
            pair.run(1);
    }
    pair.run(20);
    assert(sounds == [5, 5], text(sounds));
}

unittest // A ghost brings somebody back in the middle of a double jump. The ground there gives the second jump back, also if they jump in the same step.
{
    auto w = duel(ClassId(10));
    auto body_ = &w.unit(UnitId(1)).body_;
    body_.airJumped = true;         // as `put` leaves it
    body_.jump = true;
    stepBody(w.map, w.rules.movement, *body_, MoveLimits.init);
    assert(body_.medium == Medium.air && !body_.airJumped);
}

unittest // Whoever comes back in the middle of it is told that the second jump is used.
{
    auto pair = new Pair(false, melee, caster, 10, "free");
    auto picture = &pair.connections[0].client.world;
    foreach (i; 0 .. 2)
    {
        pair.key(0, Key.space);
        pair.key(0, Key.space, false);
        pair.run(15);
    }
    assert(picture.reported.body_.airJumped);
    picture.own = null;                                 // as after a new entry: only the report counts
    pair.run(4);
    assert(picture.own && picture.own.state.body_.airJumped && picture.own.state.body_.medium == Medium.air);
    pair.key(0, Key.space);
    pair.run(1);
    assert(picture.own.state.body_.velocity.z < 6);
}
