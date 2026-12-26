/// What stands between the camera and the fight is drawn thin while it is in the way: a pillar, a tree, the roof of a gate. What fills the picture before
/// the own body goes wholly, and so does whatever is close before the camera (Instance.givesWay). Its foot always stays, so that one sees what blocks. Only a picture.
module engine.client.view.thinning;

import engine.client.view.bulk : Bulk, clearUntil, column, crosses, freeBefore, isGround, Line, many, sizeOf, together, within;
import engine.core.math : dot, length, Mat4, Vec3;
import engine.client.view.presentation : Presentation;
import engine.client.view.shadows : eyesOf;
import engine.game.collision : CollisionMap;
import engine.game.rounds : isCreature;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.scene.frame : AssetId, frontOf, Camera, Frame, Instance, levelOf;
import std.algorithm : clamp, max, min;
import std.array : staticArray;

/// Somebody else in the picture.
struct Standing
{
    Vec3 feet;
    float eyes = 0;             /// above them
}

/// The others whom one can see. What covers a creature that one fights gives way. A player may hide behind it.
struct Others
{
    Standing[] fought, players;
    Vec3 feet;                  /// of the own body, and where it walks. Without a map nobody asks what it walks on
    const(CollisionMap) map;
    float step = 0;             /// how high it goes up without a jump
}

/// Creatures within 40 yards, but every player, as far away as they are.
Others othersOf(const World world, const Presentation shown, UnitId own)
{
    enum float near = 40;       // ours
    Others all = {feet: shown.feet(own), map: world.map, step: world.rules.movement.stepHeight};
    foreach (ref one; shown.displayed.candidates)
    {
        const unit = &world.unit(one.id);
        if (one.id == own || !one.alive || unit.apart)
            continue;
        const standing = Standing(one.feet, shown.eyesOf(one.id));
        if (!isCreature(world, *unit))
            all.players ~= standing;
        else if (one.enemy && length(one.feet - shown.feet(own)) <= near)
            all.fought ~= standing;
    }
    return all;
}

/// What it is over in the picture.
private enum Over : ubyte { nothing, others, own }

struct Thinning
{
    private enum float thinnest = 0.915f;   /// leaves dots on 15 of 100 parts of the surface. Ours
    private enum float takes = 0.2f;        /// seconds, both ways. Ours
    private enum float large = 0.25f, vast = 0.4f;  /// half its size by its distance. Over the own body it loses its dots too from the first on, at the second it is half as high as the picture. Ours
    private enum size_t turns = 3;          /// pictures until all have been asked

    /// One thing of the place, measured again only when it has moved.
    private struct Thing
    {
        AssetId model;
        Mat4 place;
        const(Bulk)* bulk;
        Vec3 middle;
        float size = 1;                     /// how many times as large as its model
        float reach = 0;                    /// yards round the middle that it fills
        bool ground;                        /// or something else that one walks on
        bool walked;                        /// that something else: a bridge or stairs
    }

    /// One thing that players have built. It may be another one in the next picture, so nothing of it comes and goes slowly.
    private struct Piece
    {
        Thing thing;
        size_t number;
        bool cut, own;                      /// by the lens, and because it covers the own body
    }

    private float[] thin, bare;             /// of each thing that stands there: how far it has gone to dots, and those of what is over the own body to nothing
    private Thing[] things;
    private Over[] over;
    private bool[] open;                    /// what was found when it was asked last
    private Piece[] pieces;
    private Instance[] drawn;               /// the same memory for each picture
    private Vec3[] self, fought, middle, hiding;    /// where the ways end: to the own body, to creatures, through the picture where nobody hides, and to who may hide
    private Camera camera;                  /// of the picture that was shown last, and of it:
    private float clear = 0, front = 0;
    private double before = 0;
    private size_t turn;

    /// The first instances of the frame are what stands in the place.
    void show(ref Frame frame, size_t standing, const Bulk[AssetId] bulks, double seconds, float aspect, const Others others = Others.init)
    {
        const passed = cast(float)(seconds - before), step = clamp(passed / takes, 0.0f, 1.0f);
        before = seconds;
        const fresh = thin.length != standing;
        if (fresh)
        {
            thin.length = bare.length = things.length = over.length = open.length = standing;
            thin[] = bare[] = 0;
            things[] = Thing.init;
        }
        frame.clear = clearUntil(frame.follows);
        frame.clearAbove = frame.camera.position.z + frame.camera.forward.z * frame.follows - 1.4f;     // half a yard over the ground of a body
        camera = frame.camera;
        clear = frame.clear;
        front = frontOf(frame);
        waysOf(frame, aspect, others);
        turn++;
        bool any;
        foreach (i, ref share; thin)
        {
            // Few pictures a second, and each asks all
            if (fresh || passed > takes / 4 || (i + turn) % turns == 0)
            {
                auto one = &things[i];
                const instance = &frame.instances[i];
                if (one.model != instance.model || one.place !is instance.place)
                    *one = measured(instance.model, instance.place, bulks);
                over[i] = one.reach > 0 && frame.follows > 0 ? overWhat(frame.camera.position, *one) : Over.nothing;
                if (over[i] && !one.ground && isWalked(*one, others))
                {
                    one.ground = one.walked = true;         // from now on, also from below
                    over[i] = overWhat(frame.camera.position, *one);
                }
                open[i] = one.bulk && instance.givesWay && isCut(frame, *one);
            }
            share = over[i] ? min(share + step, 1) : max(share - step, 0);
            bare[i] = over[i] == Over.own ? min(bare[i] + step, 1) : max(bare[i] - step, 0);
            any = any || share > 0 || open[i];
        }
        any |= findPieces(frame, standing, bulks);
        if (!any)
            return;
        drawn.length = frame.instances.length;
        drawn[] = frame.instances[];
        foreach (i, share; thin)
        {
            drawn[i].cutOpen = open[i];
            if (share <= 0)
                continue;
            const ground = things[i].ground;
            drawn[i].givesWay = true;       // of ground too the foot stays, which is what one stands on
            drawn[i].onlyBehind = ground;
            drawn[i].cutOpen = open[i] || ground;
            drawn[i].thin = share * (ground ? 1 : thinnest + bare[i] * (most(frame.camera.position, things[i]) - thinnest));
        }
        foreach (ref one; pieces)
        {
            auto instance = &drawn[one.number];
            instance.cutOpen = one.cut || one.own;
            instance.onlyBehind = one.own;
            instance.thin = one.own;
        }
        frame.instances = drawn;
    }

    /// What players have built comes after what stands there. It stays whole but for what is close before the camera, and at the own back.
    private bool findPieces(const ref Frame frame, size_t standing, const Bulk[AssetId] bulks)
    {
        size_t many;
        bool any;
        foreach (i, ref one; frame.instances[standing .. $])
        {
            if (!one.givesWay)
                continue;
            if (pieces.length == many)
                pieces ~= Piece.init;
            auto piece = &pieces[many++];
            if (piece.thing.model != one.model || piece.thing.place !is one.place || !piece.thing.bulk)
                piece.thing = measured(one.model, one.place, bulks);
            piece.number = standing + i;
            const known = piece.thing.bulk && frame.follows > 0;
            piece.cut = known && isCut(frame, piece.thing);
            piece.own = known && isInWay(frame.camera.position, self, piece.thing);
            any |= piece.cut || piece.own;
        }
        pieces.length = many;
        pieces.assumeSafeAppend;
        return any;
    }

    /// Whether one sees this point in the picture that was shown last, as far as what stands in the place goes: not before what is drawn. Where nothing has
    /// been measured nobody knows, and the answer is no.
    bool shows(Vec3 to) const pure nothrow @nogc @safe
    {
        bool any;
        foreach (i, ref one; things)
        {
            any |= one.bulk !is null;
            if ((!(thin[i] > 0) || one.ground) && hides(one, to, thin[i] > 0, !one.ground))
                return false;
        }
        foreach (ref one; pieces)
        {
            any |= one.thing.bulk !is null;
            if (hides(one.thing, to, one.own, true))
                return false;
        }
        return any;
    }

    /// Opened: what is no further than the own body is not drawn.
    private bool hides(const ref Thing one, Vec3 to, bool opened, bool givesWay) const pure nothrow @nogc @safe
    {
        if (!one.bulk)
            return false;
        const eye = camera.position, way = to - eye, level = levelOf(camera);
        const ahead = dot(way, camera.forward), along = dot(way, level);
        float from = givesWay || opened ? ahead > 0 ? clear / ahead : 1 : 0;
        if (opened)
            from = max(from, along > 0 ? (front - dot(eye, level)) / along : 1);
        return from < 1 && freeBefore(eye + way * from, to, *one.bulk, one.place) < 0.99f;
    }

    /// To the own head, both shoulders, the chest and the middle, half of 1.9 yards up, to the creatures that one fights, and through the middle of the picture as far as the own body, but not
    /// into the ground. And to the players: eyes, middle and shins, and half a yard beside them.
    private void waysOf(const ref Frame frame, float aspect, const Others others)
    {
        const eye = frame.camera.position, head = eye + frame.camera.forward * frame.follows, beside = frame.camera.right * 0.4f;
        foreach (all; [&self, &fought, &middle, &hiding].staticArray)
        {
            (*all).length = 0;
            (*all).assumeSafeAppend;
        }
        self ~= [head, head + beside, head - beside, head - Vec3(0, 0, 0.6f), head - Vec3(0, 0, 0.95f)].staticArray[];
        foreach (one; others.fought)
            fought ~= [one.feet + Vec3(0, 0, one.eyes), one.feet + Vec3(0, 0, one.eyes / 2)].staticArray[];
        foreach (one; others.players)
            foreach (high; [1, 0.5f, 0.15f].staticArray)
                foreach (wide; [-0.5f, 0, 0.5f].staticArray)
                    hiding ~= one.feet + Vec3(0, 0, one.eyes * high) + frame.camera.right * wide;
        foreach (x; [-0.25f, 0.25f])
            foreach (y; [-0.25f, 0.25f])
            {
                const way = frame.camera.towards(x, y, aspect) * (frame.follows * 0.95f);
                const low = frame.clearAbove - eye.z;
                middle ~= eye + (way.z < low && low < 0 ? way * (low / way.z) : way);
            }
    }

    private static Thing measured(AssetId model, const ref Mat4 place, const Bulk[AssetId] bulks)
    {
        Thing one = {model: model, place: place, bulk: model in bulks};
        if (!one.bulk)
            return one;
        one.size = sizeOf(place);
        one.middle = place.transformPoint(one.bulk.middle);
        one.reach = one.bulk.radius * one.size;
        one.ground = isGround(*one.bulk, place);
        return one;
    }

    private Over overWhat(Vec3 eye, const ref Thing one) const
    {
        if (isInWay(eye, self, one))
            return Over.own;
        if (one.walked)         // then only what is nearer than the own body opens, as with a hill, and what is ahead stays whole
            return isInWay(eye, middle, one) && !isInWay(eye, hiding, one) ? Over.others : Over.nothing;
        if (one.ground)
            return Over.nothing;
        return isInWay(eye, fought, one) || isInWay(eye, middle, one) && !isInWay(eye, hiding, one) ? Over.others : Over.nothing;
    }

    /// Whether whoever walks straight on to its middle comes up on it bit by bit: a bridge or stairs. Not a roof, whose middle is far over the head, nor what
    /// lies flat on the ground, nor an anvil or a counter, which one is on at once.
    private static bool isWalked(const ref Thing one, const ref Others others)
    {
        enum float pace = 0.5f, ball = 0.05f;               // yards. Ours
        if (!others.map)
            return false;
        Vec3 way = one.middle - others.feet;
        way.z = 0;
        const far = length(way), up = Vec3(0, 0, others.step), low = one.place.transformPoint(Vec3(0, 0, 0)).z;
        Vec3 at = others.feet;
        for (float gone = 0; gone < far; gone += pace)
        {
            const ahead = at + way * (min(pace, far - gone) / far);
            if (!others.map.isClear(at + up, ahead + up))
                return false;
            const under = others.map.below(ahead + up, ball, 2 * others.step);
            if (!under.found)
                return false;
            const next = ahead + up - Vec3(0, 0, under.drop + ball);
            if (next.z - at.z > others.step / 2)
                return false;
            at = next;
            if (at.z - low > others.step && one.middle.z - at.z <= others.step && isInWay(at + up * 0.5f, [at - up * 0.5f], one))
                return true;
        }
        return false;
    }

    /// Whether some of it is so close that it is not drawn. By its balls, so a little too often.
    private static bool isCut(const ref Frame frame, const ref Thing one)
    {
        const eye = frame.camera.position, forward = frame.camera.forward, reach = frame.clear * 1.12f;
        bool near(Vec3 at, float radius)
        {
            const ahead = dot(at - eye, forward);
            return ahead - radius < reach && ahead + radius > 0 && at.z + radius > frame.clearAbove;
        }
        if (!near(one.middle, one.bulk.radius * one.size))
            return false;
        foreach (ball; one.bulk.balls)
            if (near(one.place.transformPoint(Vec3(ball.x, ball.y, ball.z)), ball.w * one.size))
                return true;
        return false;
    }

    /// How much of it goes when it is over the own body: all of what fills the picture.
    private static float most(Vec3 eye, const ref Thing one)
    {
        const seen = one.bulk.radius * one.size / max(length(one.middle - eye), 0.1f);
        return thinnest + (1 - thinnest) * clamp((seen - large) / (vast - large), 0.0f, 1.0f);
    }

    private static bool isInWay(Vec3 eye, const Vec3[] ends, const ref Thing one)
    {
        const bulk = one.bulk;
        const x = column(one.place, 0), y = column(one.place, 1), z = column(one.place, 2), origin = one.place.transformPoint(Vec3(0, 0, 0));
        foreach (end; ends)
        {
            if (!Line(eye, end).passes(one.middle, one.reach))
                continue;
            const from = within(eye - origin, x, y, z), to = within(end - origin, x, y, z);
            const line = Line(from, to);
            foreach (group, ref large; bulk.groups)
            {
                if (!line.passes(large))
                    continue;
                foreach (number; group * many .. min((group + 1) * many, bulk.balls.length))
                {
                    if (!line.passes(bulk.balls[number]))
                        continue;
                    for (size_t i = number * together; i < min((number + 1) * together, bulk.corners.length); i += 3)
                        if (crosses(from, to, bulk.corners[i], bulk.corners[i + 1], bulk.corners[i + 2]))
                            return true;
                }
            }
        }
        return false;
    }
}

version (unittest)
{
    import engine.assets.model : Model, Vertex;
    import engine.client.view.bulk : bulkOf;
    import engine.core.math : Quat;

    /// A sign across the way along x, so wide and as high, with its middle on the ground.
    private Bulk sign(float wide)
    {
        Model model;
        foreach (corner; [Vec3(0, -wide, -wide), Vec3(0, wide, -wide), Vec3(0, 0, wide)])
            model.vertices ~= Vertex(corner);
        model.indices = [0, 1, 2];
        return bulkOf(model);
    }

    private Instance at(Vec3 place, float scale = 1)
    {
        Instance one = {model: AssetId(1), place: Mat4.transform(place, Quat.around(Vec3(0, 0, 1), 0), Vec3(1, 1, 1) * scale)};
        return one;
    }

    private bool hides(Vec3 eye, Vec3 end, const Bulk bulk, const Instance one)
    {
        const there = Thinning.measured(one.model, one.place, [one.model: bulk]);
        return there.reach > 0 && Thinning.isInWay(eye, [end], there);
    }
}

unittest // The camera is at 0 and the body 20 yards ahead. Of four signs of one yard only the one between them is thin: after 0.1 s by half, after 0.2 s whole
{
    const bulks = [AssetId(1): sign(1)];
    assert(bulks[AssetId(1)].radius > 1.41f && bulks[AssetId(1)].radius < 1.42f);
    const Instance[] standing = [at(Vec3(10, 0, 0)), at(Vec3(25, 0, 0)), at(Vec3(-3, 0, 0)), at(Vec3(10, 3, 0))];
    Thinning thinning;
    Frame frame = {camera: Camera(Vec3(0, 0, 0)), follows: 20};
    float[] shown(double seconds)
    {
        frame.instances = standing ~ at(Vec3(5, 0, 0));       // the last one is somebody's body
        thinning.show(frame, 4, bulks, seconds, 1);
        float[] all;
        foreach (ref one; frame.instances)
            all ~= one.thin;
        return all;
    }
    static bool near(float a, float b) => a - b < 1e-4f && b - a < 1e-4f;
    auto now = shown(0.1);
    assert(near(now[0], 0.4575f) && now[1 .. $] == [0, 0, 0, 0]);
    assert(near(shown(0.3)[0], 0.915f) && standing[0].thin == 0);
    frame.camera.position = Vec3(0, 6, 0);
    assert(near(shown(0.4)[0], 0.4575f) && shown(0.6)[0] == 0);
}

unittest // 40 signs in a row of 3 yards in one model are 120 corners in five balls, and the way is found through the last one too
{
    Model model;
    foreach (i; 0 .. 40)
        foreach (corner; [Vec3(0, -1, -1), Vec3(0, 1, -1), Vec3(0, 0, 1)])
        {
            model.indices ~= cast(uint) model.vertices.length;
            model.vertices ~= Vertex(corner + Vec3(0, i * 3, 0));
        }
    const row = bulkOf(model);
    assert(row.corners.length == 120 && row.balls.length == 5 && row.groups.length == 1);
    assert(hides(Vec3(0, 117, 0), Vec3(20, 117, 0), row, at(Vec3(10, 0, 0))));
    assert(!hides(Vec3(0, 121, 0), Vec3(20, 121, 0), row, at(Vec3(10, 0, 0))));
}

unittest // three times as large it reaches 3 yards to the side, and what is wider than 16 yards opens only before one's own body
{
    const small = sign(1), eye = Vec3(0, 0, 0), end = Vec3(20, 0, 0);
    assert(!hides(eye, end, small, at(Vec3(10, 1.5f, 0))) && hides(eye, end, small, at(Vec3(10, 1.5f, 0), 3)));
    // 5 yards wide, it is 15 of them three times as large and 20 four times. The creature stands 12 aside, and the way to it passes 6 aside
    Bulk ground = small;
    ground.narrow = 5;
    float shown(float aside, float scale)
    {
        Thinning thinning;
        Frame frame = {camera: Camera(eye), follows: 20};
        frame.instances = [at(Vec3(10, aside, 0), scale)];
        const Others creature = {fought: [Standing(Vec3(20, 12, -1), 2)]};
        thinning.show(frame, 1, [AssetId(1): ground], 1, 1, creature);
        assert(frame.instances[0].givesWay == (frame.instances[0].thin > 0));       // and then its foot stays
        return frame.instances[0].thin;
    }
    assert(shown(6, 3) == Thinning.thinnest && shown(6, 4) == 0 && shown(0, 4) == 1);
    assert(freeBefore(eye, end, small, at(Vec3(5, 0, 0)).place) == 0.25f && freeBefore(eye, end, small, at(Vec3(5, 3, 0)).place) == float.infinity);
}

unittest // A sign beside the way to the own body opens for a creature that fights behind it at 20, 10, and not for a player. In the way to the own body it opens for both.
// One of 1.414 yards 3 away, 0.471 of it, goes wholly: from 10 away dots are left
{
    const bulks = [AssetId(1): sign(1)];
    float shown(Vec3 place, const Others others = Others.init)
    {
        Thinning thinning;
        Frame frame = {camera: Camera(Vec3(0, 0, 0)), follows: 20};
        frame.instances = [at(place)];
        thinning.show(frame, 1, bulks, 1, 1, others);
        return frame.instances[0].thin;
    }
    const behind = [Standing(Vec3(20, 10, -1), 2)];
    const Others creature = {fought: behind}, player = {players: behind}, both = {fought: behind, players: behind};
    assert(shown(Vec3(10, 5, 0)) == 0 && shown(Vec3(10, 5, 0), player) == 0);
    assert(shown(Vec3(10, 5, 0), creature) == Thinning.thinnest && shown(Vec3(10, 5, 0), both) == Thinning.thinnest);
    assert(shown(Vec3(10, 0, 0), player) == Thinning.thinnest && shown(Vec3(3, 0, 0)) == 1);
    // As large in the picture, but only over the creature: dots of it stay
    assert(shown(Vec3(3, 1.5f, 0), creature) == Thinning.thinnest);
    // A quarter of the way to the edge of the picture it opens by itself. Not when a player stands behind it
    const corner = Camera(Vec3(0, 0, 0)).towards(0.25f, 0.25f, 1);
    const aside = Vec3(10, corner.y / corner.x * 10, corner.z / corner.x * 10);
    const Others hidden = {players: [Standing(aside * 2 - Vec3(0, 0, 1), 2)]};
    assert(shown(aside) == Thinning.thinnest && shown(aside, hidden) == 0);
    // At 20 yards what stands closer than 8.4 is not drawn, at 9 closer than 3.78, and from 50 closer than 9
    static bool near(float a, float b) => a - b < 1e-4f && b - a < 1e-4f;
    assert(near(clearUntil(20), 8.4f) && near(clearUntil(9), 3.78f) && clearUntil(50) == 9 && clearUntil(0) == 0);
}