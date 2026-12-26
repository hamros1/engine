/// How whoever is hit shows it, whatever class: by how hard the blow was and from where it came. It bends the finished pose,
/// so it stops no ability, and it moves nobody.
module engine.client.view.reaction;

import engine.client.view.bentpose : Bend;
import engine.client.view.impact : Drama;
import engine.client.view.motions : Motion;
import engine.client.view.showing : Showing;
import engine.client.view.stage : Stage;
import engine.core.math : length, Vec3;
import engine.core.table : Key, Numbered, Table;
import engine.game.defs : Stat;
import engine.game.events : Damaged, landed, Outcome;
import engine.game.unit : Medium, UnitId;
import engine.game.world : World;
import std.algorithm : max, min;
import std.math : abs, atan2, PI;

enum Force : ubyte { light, heavy, thrown }

/// Where the blow came from, as the body sees it.
enum From : ubyte { front, left, back, right }

/// How far each goes. The body leaves the way that the blow went. Degrees, yards and milliseconds. Ours.
@Table("hit_reactions") struct HitReactionDef
{
    @Key @Numbered uint id;
    Force force;
    float share = 0;            /// heavy: from so many percent of all health on. A critical blow always is
    uint restMs;                /// so long after one that is more than light the next is light too
    float lean = 0;             /// of the upper body
    float twist = 0;            /// the side that was hit goes back
    float head = 0;             /// how much farther the head goes. It is later than the breast
    float shoulder = 0;         /// how far the shoulder on that side is pushed
    float sink = 0, sway = 0;   /// of the hips
    float step = 0;             /// one foot catches it, for whoever stands
    float slump = 0;            /// thrown: the share that stays for as long as they are stunned
    uint riseMs, holdMs, fallMs;
}

/// Angle: from the way that the hips point to where the blow came from, to the left positive.
From fromWhere(float angle) pure nothrow @nogc @safe
{
    const quarters = cast(int)((angle / (PI / 2)) + 8.5f);
    return cast(From)(quarters % 4);
}

/// At which place in the rows. Since: how long ago the last one was that was more than light. -1 without rows.
ptrdiff_t reactionTo(const HitReactionDef[] rows, bool throws, bool critical, float share, float sinceMs) pure nothrow @nogc @safe
{
    ptrdiff_t light = -1, best = -1;
    foreach (i, ref row; rows)
    {
        if (row.force == Force.light)
            light = i;
        else if (sinceMs >= row.restMs && (row.force == Force.thrown ? throws : !throws && (critical || share >= row.share)))
            best = i;
    }
    return best >= 0 ? best : light;
}

/// A share of the way there and back.
private float swell(const ref HitReactionDef row, float ms, float stays) pure nothrow @nogc @safe
{
    if (ms <= 0)
        return 0;
    if (ms < row.riseMs)
    {
        const left = 1 - ms / row.riseMs;
        return 1 - left * left;
    }
    const past = min(1, max(0, (ms - row.riseMs - row.holdMs) / row.fallMs));
    return 1 - (1 - stays) * past * past * (3 - 2 * past);
}

struct Reaction
{
    private enum float gives = 80;          /// ours, ms until it is gone when the player does something else
    private enum float later = 25;          /// ours, ms that the head is behind the breast
    private enum float besideAction = 0.55f;        /// ours: how much is seen of it over an ability that already runs

    private const(HitReactionDef)* row;
    private From from;
    private bool other;                     /// every second blow from the front or from behind turns the other shoulder
    private bool stands, stunned;
    private bool walks;                     /// its own steps have not stopped since the blow, so they are nothing new
    private float hardest = 0;              /// what the blow took that it shows
    private float ms = 0, since = float.infinity, much = 1, gone = 0, stays = 0;
    private uint strike;                    /// what the body did when it was hit
    private Bend held;                      /// where the last one had the body, and how much of that is left
    private float left = 0;

    /// Null while a harder one is still on its way.
    const(HitReactionDef)* start(const HitReactionDef[] rows, bool throws, bool critical, float share, From from, const Showing unit, uint strike)
    {
        auto at = reactionTo(rows, throws, critical, share, since);
        // A harder blow takes over what a heavy one began, so that a small critical one does not hide it. It is still the same one
        const over = at >= 0 && row && row.force == Force.heavy && rows[at].force == Force.light && share >= row.share && share > hardest && !gone;
        if (over)
            foreach (i, ref one; rows)
                if (one.force == Force.heavy)
                    at = i;
        if (at < 0 || !unit.alive || !over && row && rows[at].force < row.force && ms < row.riseMs + row.holdMs && !gone)
            return null;
        held = now;
        left = 1;
        row = &rows[at];
        if (row.force != Force.light && !over)
            since = 0;
        hardest = share;
        this.from = from;
        this.strike = strike;
        other = !other;
        stands = unit.medium == Medium.ground && unit.velocity.x == 0 && unit.velocity.y == 0;
        walks = !stands;
        much = strike ? besideAction : 1;
        ms = gone = stays = 0;
        return row;
    }

    /// Strike: the number of what the body does now, or 0. Carried: somebody else moves it, or a leap, and that is no step of the player's.
    /// What the player does next always wins, also over a throw. Whoever is stunned can take no step, and hangs in it.
    void advance(const Showing unit, uint strike, float seconds, bool carried = false)
    {
        const step = seconds * 1000;
        since += step;
        if (!unit.alive)
            this = Reaction.init;
        if (!row)
            return;
        ms += step;
        left = max(0, left - step / row.riseMs);
        const moves = !carried && !unit.stunned && (unit.velocity.x != 0 || unit.velocity.y != 0 || unit.medium != Medium.ground);
        if (strike && strike != this.strike || moves && !walks || gone > 0)
            gone += step;
        walks = walks && moves;
        if (strike != this.strike && !strike)
            this.strike = 0;                // that ended by itself
        stunned = unit.stunned;
        stays = stunned ? row.slump : max(0, stays - step / row.fallMs);
        if (gone >= gives || !stays && ms >= row.riseMs + row.holdMs + row.fallMs + later)
            row = null;
    }

    Bend now() const
    {
        if (!row)
            return Bend.init;
        const share = much * (1 - min(1, gone / gives));
        const body_ = swell(*row, ms, stays) * share, skull = swell(*row, ms - later, stays) * share;
        const side = from == From.left ? 1 : from == From.right ? -1 : 0;
        const ahead = from == From.front ? -1 : from == From.back ? 1 : 0;
        const turned = side ? side : other ? 1 : -1;            // the shoulder that goes back: 1 is the left one
        Bend bend = {sink: row.sink * body_, twist: row.twist * turned * (from == From.back ? -1 : 1) * body_};
        bend.forward = row.lean * ahead * body_;
        bend.aside = -row.lean * side * body_;
        // Hit from behind the head stays behind, too: it flies back while the breast goes on
        bend.nod = (from == From.back ? -0.8f : ahead) * row.head * skull;
        bend.tilt = -side * row.head * skull;
        bend.shoulders[turned > 0 ? 0 : 1] = row.shoulder * body_;
        bend.sway = Vec3(ahead * row.sway, -side * row.sway, 0) * body_;
        if (stands && row.step && !stunned)
            bend.steps[side ? side > 0 : turned > 0 ? 0 : 1] = foot(ahead, side);
        if (left > 0)
            bend = bend.plus(held.times(left * left));
        return bend;
    }

    /// Up and out within the first half, and back again.
    private Vec3 foot(int ahead, int side) const
    {
        const whole = float(row.riseMs + row.holdMs + row.fallMs), at = min(1, ms / whole);
        const out_ = at < 0.3f ? at / 0.3f : at < 0.62f ? 1 : (1 - at) / 0.38f;
        const lifted = at < 0.3f ? at / 0.3f : at < 0.62f ? 0 : (at - 0.62f) / 0.38f;
        const far = out_ * out_ * (3 - 2 * out_) * row.step * much * (1 - min(1, gone / gives));
        return Vec3(ahead * far, -side * far, 4 * lifted * (1 - lifted) * row.step * 0.35f * much);
    }
}

/// Everything that met somebody in this picture: spells at their contact, white blows when their weapon got there.
/// Returns those of spells.
package const(Damaged)[] react(Stage stage, const World world, const Vec3[] feet, const Showing[] units, ref Drama drama, UnitId own)
{
    void one(const ref Damaged blow, bool throws)
    {
        const target = world.unit(blow.target);
        const self = blow.source == blow.target;            // whoever runs into a wall is thrown by nobody else
        if (!blow.source || (self ? !throws : target.side == world.unit(blow.source).side))
            return;
        const share = 100.0f * blow.amount / max(1, target.stat(Stat.maxHealth));
        const way = feet[blow.target.value - 1] - feet[blow.source.value - 1];
        stage.struck(blow, throws, share, way, units[blow.target.value - 1]);
        const row = stage.strains.reaction(blow, share);
        if (row && (own == blow.source || own == blow.target))
            drama.widen(row.widen, row.widenMs);
    }
    const met = stage.blows.take;
    foreach (ref blow; met)
    {
        if (!blow.outcome.landed)
            continue;                       // it was stopped or missed: nobody reels
        const flinch = stage.motionsOf(blow.spell).flinch;
        if (blow.amount > 0 || flinch != Motion.idle)
            one(blow, flinch == Motion.flinchThrown);
    }
    foreach (ref blow; stage.results)
        if (!blow.spell && !blow.periodic && blow.outcome.landed && blow.amount > 0)
            one(blow, false);
    return met;
}

version (unittest)
{
    private HitReactionDef[] sample()
    {
        HitReactionDef[] rows = [{force: Force.light, lean: 8, head: 20, shoulder: 15, riseMs: 40, holdMs: 40, fallMs: 120},
            {force: Force.heavy, share: 5, restMs: 800, lean: 30, twist: 40, head: 20, step: 0.4, sway: 0.1, riseMs: 60, holdMs: 120, fallMs: 220},
            {force: Force.thrown, restMs: 800, lean: 50, slump: 0.4, riseMs: 60, holdMs: 200, fallMs: 300}];
        return rows;
    }
}

unittest // 4.9 percent is light, 5 heavy, and a critical blow always. A throw is a throw. Within 800 ms of a heavy one all are light
{
    const rows = sample;
    assert(reactionTo(rows, false, false, 4.9, 9999) == 0 && reactionTo(rows, false, false, 5, 9999) == 1);
    assert(reactionTo(rows, false, true, 1, 9999) == 1 && reactionTo(rows, true, false, 1, 9999) == 2 && reactionTo(rows, true, true, 30, 9999) == 2);
    assert(reactionTo(rows, false, true, 30, 799) == 0 && reactionTo(rows, false, true, 30, 800) == 1 && reactionTo(rows, true, false, 30, 799) == 0);
    assert(reactionTo(null, false, true, 30, 9999) == -1);
}

unittest // Four sides, with their borders at 45 degrees
{
    foreach (turns; [-1, 0, 1])
    {
        assert(fromWhere((0.24f + turns) * 2 * PI) == From.left && fromWhere((0.12f + turns) * 2 * PI) == From.front);
        assert(fromWhere((0.13f + turns) * 2 * PI) == From.left && fromWhere((0.5f + turns) * 2 * PI) == From.back && fromWhere((-0.25f + turns) * 2 * PI) == From.right);
    }
}

unittest // From each side the body goes the other way, and the foot of that way catches it. It is over after 400 ms and the 25 of the head
{
    const rows = sample;
    foreach (from; [From.front, From.left, From.back, From.right])
    {
        Reaction one;
        assert(one.start(rows, false, true, 1, from, Showing(), 0));
        foreach (_; 0 .. 10)
            one.advance(Showing(), 0, 0.01f);
        const bend = one.now;
        final switch (from)
        {
            case From.front: assert(bend.forward == -30 && !bend.aside && bend.steps[0].x + bend.steps[1].x < 0 && bend.sway.x < 0); break;
            case From.back: assert(bend.forward == 30 && bend.nod < 0 && bend.steps[0].x + bend.steps[1].x > 0); break;
            case From.left: assert(bend.aside == -30 && bend.twist == 40 && bend.steps[1].y < 0 && bend.steps[0] == Vec3.init); break;
            case From.right: assert(bend.aside == 30 && bend.twist == -40 && bend.steps[0].y > 0 && bend.steps[1] == Vec3.init); break;
        }
        foreach (_; 0 .. 32)
            one.advance(Showing(), 0, 0.01f);
        assert(one.row);
        one.advance(Showing(), 0, 0.01f);
        assert(!one.row && !one.now.any);
    }
}

unittest // Twenty hard blows in 1.6 s show two heavy ones, and never does the body leap
{
    const rows = sample;
    Reaction one;
    uint heavy;
    float before = 0;
    foreach (i; 0 .. 160)
    {
        if (i % 8 == 0)
        {
            const row = one.start(rows, false, true, 20, From.front, Showing(), 0);
            heavy += row && row.force == Force.heavy;
        }
        one.advance(Showing(), 0, 0.01f);
        assert(abs(one.now.forward - before) < 12);
        before = one.now.forward;
    }
    assert(heavy == 2);
}

unittest // A small critical blow, and 100 ms later one of 25%: the big one is seen, from its own side. One of 25% after that is light, and it is not longer than 0.8 s
{
    const rows = sample;
    Reaction one;
    one.start(rows, false, true, 2, From.front, Showing(), 0);
    foreach (_; 0 .. 10)
        one.advance(Showing(), 0, 0.01f);
    assert(one.start(rows, false, false, 25, From.back, Showing(), 0).force == Force.heavy);
    foreach (_; 0 .. 10)
        one.advance(Showing(), 0, 0.01f);
    assert(one.now.forward == 30);
    assert(!one.start(rows, false, false, 25, From.front, Showing(), 0));
}

unittest // What the player does next ends it within 80 ms: a strike that begins, or a step. An ability that already ran goes on, and only half of the blow is seen
{
    const rows = sample;
    Showing runs = {velocity: Vec3(7, 0, 0)};
    foreach (how; 0 .. 2)
    {
        Reaction one;
        one.start(rows, false, true, 20, From.front, Showing(), 3);
        one.advance(Showing(), 3, 0.1f);
        assert(abs(one.now.forward + 30 * 0.55f) < 1e-4);
        foreach (_; 0 .. 8)
            one.advance(how ? runs : Showing(), how ? 3 : 4, 0.01f);
        assert(!one.now.any);
    }
    Reaction pulled;                        // the blow itself drags whoever stood
    pulled.start(rows, false, true, 20, From.front, Showing(), 0);
    foreach (_; 0 .. 10)
        pulled.advance(runs, 0, 0.01f, true);
    assert(pulled.now.forward == -30);
    Reaction one;                           // whoever already ran does not step, and goes on
    one.start(rows, false, true, 20, From.front, runs, 0);
    one.advance(runs, 0, 0.1f);
    assert(one.now.forward == -30 && one.now.steps[0] == Vec3.init && one.now.steps[1] == Vec3.init);
}

unittest // Over a throw, too, the player wins, once nobody carries them any more: standing before the blow or running, and by a strike also on the way
{
    const rows = sample;
    Showing runs = {velocity: Vec3(7, 0, 0)}, flies = {velocity: Vec3(30, 0, 0)};
    foreach (before; [Showing(), runs])
        foreach (strikes; [false, true])
        {
            Reaction one;
            one.start(rows, true, false, 3, From.front, before, 0);
            foreach (_; 0 .. 10)
                one.advance(flies, 0, 0.01f, true);
            assert(one.now.forward == -50);
            foreach (_; 0 .. 8)
                one.advance(strikes ? flies : runs, strikes, 0.01f, strikes);
            assert(!one.now.any);
        }
}

unittest // Whoever is stunned in the middle of a step hangs in the throw all the same
{
    const rows = sample;
    Showing slides = {velocity: Vec3(7, 0, 0), stunned: true};
    Reaction one;
    one.start(rows, true, false, 3, From.front, Showing(), 0);
    foreach (_; 0 .. 20)
        one.advance(slides, 0, 0.01f);
    assert(one.now.forward == -50);
}

unittest // Thrown into a stun: four tenths of the bend stay until it is over
{
    const rows = sample;
    Showing stunned = {stunned: true};
    Reaction one;
    one.start(rows, true, false, 3, From.front, Showing(), 0);
    foreach (_; 0 .. 200)
        one.advance(stunned, 0, 0.01f);
    assert(abs(one.now.forward + 20) < 1e-3);
    foreach (_; 0 .. 31)
        one.advance(Showing(), 0, 0.01f);
    assert(!one.now.any);
}

unittest // The length of the way does not matter, only from where: whoever looks at the attacker is hit in front
{
    assert(fromWhere(atan2(-0.0f, 1.0f)) == From.front && length(Vec3(0, 0, 0)) == 0);
}
