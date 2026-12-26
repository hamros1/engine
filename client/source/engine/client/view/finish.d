/// The end of somebody great: for a few seconds the picture leaves the fight and shows whoever struck in front, their friends behind, and one cut through the
/// one who fell, while the ring of what they had learnt breaks tooth by tooth. Drawn on a stage of its own, so that no wall is ever in the way.
/// Only a picture. It hears what happened and is never asked by anybody: the server knows nothing of it, and whoever wants to go on, goes on. All ours.
module engine.client.view.finish;

import engine.client.ink;
import engine.client.rings : breakRing, BrokenTooth, ringOf;
import engine.client.view.bodies : BodyChange, changeOf;
import engine.client.view.fighter : Side;
import engine.client.view.clothing : Worn;
import engine.client.view.finishstage;
import engine.client.view.kits : ArtStyleDef;
import engine.client.view.motions : Motion;
import engine.client.view.moves : Moves;
import engine.client.view.presentation : Presentation;
import engine.core.input : InputEvent, Key;
import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.core.table : Id = Key, Numbered, Ref, Table;
import engine.game.defs : ClassDef, ClassId, SpellId;
import engine.game.events;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;
import engine.scene.flat : DrawList, FlatVertex;
import engine.scene.frame : Frame, Sky;
import std.algorithm : clamp, max, min;
import std.sumtype : match;

/// Whose fall ends in such a picture, and when what happens in it. Milliseconds from its beginning.
@Table("finishes") struct FinishDef
{
    @Id @Numbered uint id;
    @Ref!ClassDef ClassId class_;
    uint waitMs;                    /// after the last blow, so that one sees it land
    uint lastsMs;
    uint blackMs;                   /// it begins with an impact frame
    uint cutMs;                     /// the blow goes through
    uint breakMs, eachMs;           /// the first tooth breaks, and each of the others so long after the one before
    Motion falls;                   /// how whoever fell stands there until the blow goes through
    Motion sinks;                   /// and how they go down after it,
    uint sinksMs;                   /// so far into that movement, slower and slower until the end
    @Ref!ArtStyleDef uint style;    /// the sky and the ground of the stage
    @Ref!ArtStyleDef uint behind;   /// what looks out through the cut
}

struct Finish
{
    /// Who is in it, as they were when it was over.
    private struct Fallen
    {
        const(FinishDef)* row;
        Side side;
        const(BodyChange)* change;
        ubyte teeth;
        Side striker;
        Worn wears;                         /// whoever struck, then
        UnitId struck;                      /// by whom
        SpellId with_;
    }

    private Fallen great;                   /// that is there, or was there last
    private bool falls;                     /// it is dead, and the picture waits
    private bool danger;                    /// somebody can still be hurt, so it waits longer
    private Actor[] actors;
    private float age = -1;                 /// seconds of the picture. Below 0 there is none
    private float waited = 0;
    private bool still, flashes;            /// for whoever cannot bear flashes; the impact frame was allowed
    private Sky before, own;                /// of the place, given back afterwards
    private bool holds;

    bool runs() const { return age >= 0; }

    /// It runs, or is about to. Whatever is said across the screen waits for its end.
    bool comes() const { return runs || falls && !danger; }

    /// Numbers have changed. Whoever struck may have left before the picture came, and then it is drawn without them.
    void arrange(const Moves moves)
    {
        great.struck = moves.now(great.struck);
    }

    /// For another match. The sky is still given back.
    void clear()
    {
        great = Fallen.init;
        falls = false;
        age = -1;
    }

    void heard(const World world, const Presentation shown, const ref GameEvent event)
    {
        event.match!(
            (const Damaged blow) {
                if (great.row && blow.source && world.exists(blow.target) && world.unit(blow.target).class_ == great.row.class_ && blow.outcome.landed)
                {
                    great.struck = blow.source;
                    great.striker = shown.sideOf(blow.source);
                    great.wears = wornBy(shown, blow.source);
                    great.with_ = blow.spell;
                }
            },
            (const UnitDied died) { falls = falls || great.row && world.exists(died.unit) && world.unit(died.unit).class_ == great.row.class_; },
            (const _) {},
        );
    }

    /// Does the finish swallow it? Escape only ends it. Any other key or button ends it too, but not before the cut has been seen, when the ring begins to
    /// break: whoever still walks or hammers the last blow shall see it. It always does what it always does.
    bool takes(const InputEvent event)
    {
        if (!runs)
            return false;
        const escape = event.kind == InputEvent.Kind.keyDown && event.key == Key.escape;
        if (escape || age * 1000 >= great.row.breakMs && (event.kind == InputEvent.Kind.keyDown || event.kind == InputEvent.Kind.buttonDown))
            clear();
        return escape;
    }

    void advance(const World world, UnitId own, Presentation shown, float seconds)
    {
        foreach (i, ref unit; world.units)
            if (unit.alive)
                foreach (ref row; shown.finishes)
                    if (row.class_ == unit.class_)
                        remember(world, unit, shown, row);
        danger = isDanger(world, own);
        if (runs)
        {
            age += seconds;
            if (danger || age * 1000 >= great.row.lastsMs)
                clear();
            return;
        }
        if (!falls)
            return;
        // Nobody can be hurt any more: whoever else fights for them has fallen too.
        waited = danger ? 0 : waited + seconds;
        if (waited * 1000 < great.row.waitMs)
            return;
        actors = castOf(world, own, shown, great.side, great.change, great.striker, great.wears, great.struck, shown.launchOf(great.with_), *great.row);
        waited = age = 0;
        falls = false;
        still = shown.hud.unquiet <= 0;
        flashes = !still && shown.visuals.drama.blacken(great.row.blackMs);      // never two within three seconds
    }

    private void remember(const World world, const ref Unit unit, const Presentation shown, const ref FinishDef row)
    {
        great.row = &row;
        great.side = shown.sideOf(unit.id);
        great.change = changeOf(great.side, unit);
        great.teeth = ringOf(world, unit, shown.looks).most;
    }

    private static bool isDanger(const World world, UnitId own)
    {
        foreach (ref unit; world.units)
            if (unit.alive && !unit.apart && unit.side != world.unit(own).side)
                return true;
        return false;
    }

    /// The moment that is drawn. A still picture shows the one in which everything is there.
    private float moment() const
    {
        return still ? (great.row.breakMs + 1.5f * great.row.eachMs) / 1000 : age;
    }

    /// Nothing of the fight is in it but the people.
    void show(ref Frame frame, const Presentation shown, float aspect)
    {
        if (holds && frame.sky == own)
            frame.sky = before;
        holds = runs;
        if (!runs)
            return;
        before = frame.sky;
        const at = moment, cutAt = great.row.cutMs / 1000f;
        const style = shown.artStyle(great.row.style);
        frame = Frame.init;
        frame.camera = cameraAt(at, cutAt, great.row.lastsMs / 1000f, aspect);
        frame.sky = own = skyFrom(style, before.ink);
        frame.black = flashes && at * 1000 < great.row.blackMs;
        frame.lines = still ? 0 : linesAt(at, cutAt);
        frame.linesNumber = still ? 0 : cast(uint)(at * 12);
        frame.cut = cutAtMoment(at - cutAt, actors[0].feet, frame.camera);
        frame.cut.behind = shown.artStyle(great.row.behind);
        foreach (i, ref one; actors)
            frame.instances ~= one.drawn(at - cutAt, i != 0, frame.black);
        frame.effects = floorOf(style, frame.cut);
    }

    /// Black paper torn above and below, the stroke of the blow, and the ring.
    DrawList over(const Presentation shown, const Mat4 projection, Vec2 window) const
    {
        FlatVertex[] paint;
        const at = moment, one = window.y / 900, cutAt = great.row.cutMs / 1000f, ends = great.row.lastsMs / 1000f;
        Vec2 seen(Vec3 place)
        {
            const p = projection * Vec4(place.x, place.y, place.z, 1);
            return Vec2((p.x / p.w + 1) / 2 * window.x, (1 - p.y / p.w) / 2 * window.y);
        }
        if (flashes && at * 1000 < great.row.blackMs)
            return DrawList.init;
        const middle = seen(actors[0].chest), since = at - cutAt;
        if (great.teeth)
        {
            BrokenTooth[] teeth;
            foreach (i; 0 .. great.teeth)
            {
                const kind = &shown.looks.kinds[i % $];
                teeth ~= BrokenTooth(kind.shape, shown.looks.colours[kind.colour.value - 1].value, at - (great.row.breakMs + i * great.row.eachMs) / 1000f);
            }
            // Beside the horns, and never under the paper
            const crown = seen(actors[0].crown);
            breakRing(paint, Vec2(crown.x + 150 * one, max(crown.y + 20 * one, 185 * one)), 74 * one, teeth, still ? 0 : cast(uint)(at * 12));
        }
        enum float strikes = 0.30f;
        if (!still && since >= 0 && since < strikes)
        {
            const far = Vec2(cutSlope.x, -cutSlope.y) * (1100 * one), thin = 1 - since / strikes, reach = min(1, since / 0.06f);
            stroke(paint, middle - far, middle - far + far * (2 * reach), 74 * one * thin, black, 0.4f);
            stroke(paint, middle - far, middle - far + far * (2 * reach), 46 * one * thin, paper, 0.3f);
        }
        // the paper comes in at once, and closes over the picture at the end
        const comes = still ? 1 : min(1, at / 0.18f), shuts = still ? 0 : clamp(1 - (ends - at) / 0.20f, 0.0f, 1.0f);
        const high = (62 * comes + 420 * shuts * shuts) * one;
        foreach (upper; [true, false])
        {
            const box = upper ? Vec4(-60 * one, -80 * one, window.x + 60 * one, high) : Vec4(-60 * one, window.y - high, window.x + 60 * one, window.y + 80 * one);
            Strip(box, 0, 26 * one, upper ? 41 : 87).draw(paint, black);
        }
        return DrawList(null, paint, 0, 0);
    }
}
