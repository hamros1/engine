/// A spell selects a kit for each moment. A kit may have many shapes and may time a strike.
module engine.client.view.visuals;

import engine.client.view.animator : Showing;
import engine.client.view.attachments : Points;
import engine.client.view.impact : Shake;
import engine.client.view.moves : Moves;
import engine.client.view.stage : Stage;
import engine.core.math : Vec3;
import engine.core.table : Key, Numbered, Ref, Table;
import engine.core.time : toMs;
import engine.game.defs : SpellDef, SpellId;
import engine.game.events;
import engine.game.unit : UnitId;
import engine.game.world : World;
import std.algorithm : min;

@Table("spell_visuals") struct SpellVisualDef
{
    @Key @Numbered uint id;
    @Ref!SpellDef SpellId spell;
    @Ref!VisualKitDef uint aim, launch, impact;
}

@Table("visual_kits") struct VisualKitDef
{
    @Key uint id;
    uint swingMs, holdMs;
    uint freezeMs, shakeMs;
    float shakeYards = 0, shakeHz = 0;
    float criticalSize = 1, criticalLight = 1;
}

enum Kind { glow, ray, flash, fragments, trail }
enum Point { chest, mainArm, mainBlade }

@Table("kit_effects") struct KitEffectDef
{
    @Key @Numbered uint id;
    @Ref!VisualKitDef uint kit;
    Kind kind;
    Point point;
    Vec3 colour, edgeColour;    /// RGB bytes
    float startSize = 0, endSize = 0;
    uint durationMs, darkMs, count;
    float speed = 0, spread = 0, length = 0, width = 0;
}

struct VisualTables
{
    const(SpellVisualDef)[] spells;
    const(VisualKitDef)[] kits;
    const(KitEffectDef)[] effects;

    SpellVisualDef find(SpellId spell) const
    {
        foreach (ref row; spells)
            if (row.spell == spell)
                return row;
        return SpellVisualDef.init;
    }

    VisualKitDef kit(uint id) const
    {
        foreach (ref row; kits)
            if (row.id == id)
                return row;
        return VisualKitDef.init;
    }
}

struct Visual
{
    const(KitEffectDef)* row;
    UnitId owner, other; // the moment chooses which of the two bodies carries the kit
    float age = 0, size = 1, light = 1;
    bool fresh = true;
    Vec3 origin, direction;
    bool placed;
    Vec3[] path;
}

struct Aim
{
    SpellId spell;
    uint kit;
    float progress = 0;
    uint left;
    bool struck;
}

final class Visuals
{
    private VisualTables tables;
    private Stage stage;
    private UnitId own;
    private SpellLanded[] waiting;
    private float prediction = 0;
    private SpellId predicted;
    Shake shake;
    Aim[] aims;
    Points[] points;
    Visual[] active;

    this(VisualTables tables, Stage stage, UnitId own, size_t count)
    {
        this.tables = tables;
        this.stage = stage;
        this.own = own;
        aims.length = points.length = count;
    }

    void arrange(UnitId own, const Moves moves)
    {
        this.own = own;
        const old = aims;
        aims = new Aim[moves.before.length];
        points = new Points[aims.length];
        foreach (i, id; moves.before)
            if (id)
                aims[i] = old[id.value - 1];
        size_t kept;
        foreach (ref v; active)
        {
            v.owner = moves.now(v.owner);
            v.other = moves.now(v.other);
            if (v.owner && v.other)
                active[kept++] = v;
        }
        active.length = kept;
        kept = 0;
        foreach (hit; waiting)
        {
            hit.caster = moves.now(hit.caster);
            hit.target = moves.now(hit.target);
            if (hit.caster && hit.target)
                waiting[kept++] = hit;
        }
        waiting.length = kept;
    }

    void predict(SpellId spell, float progress)
    {
        predicted = spell;
        prediction = progress;
    }

    private void start(uint id, UnitId owner, UnitId other, bool critical = false)
    {
        if (!id || !owner || !other)
            return;
        const kit = tables.kit(id);
        foreach (ref effect; tables.effects)
            if (effect.kit == id)
                active ~= Visual(&effect, owner, other, 0,
                    critical ? kit.criticalSize : 1, critical ? kit.criticalLight : 1);
    }

    void begin(const CastStarted cast_)
    {
        const row = tables.find(cast_.spell);
        if (row.aim)
            aims[cast_.caster.value - 1] = Aim(cast_.spell, row.aim, 0, cast_.castMs ? cast_.castMs : uint.max);
    }

    void stop(UnitId who)
    {
        auto aim = &aims[who.value - 1];
        if (aim.struck)
        {
            stage.animation(who).stopAction();
            import std.algorithm : remove;
            active = active.remove!(v => v.owner == who && v.row.kind == Kind.trail);
        }
        *aim = Aim.init;
    }

    /// The launch of a timed strike releases its existing action. Do not start it again.
    bool launch(const CastLaunched done)
    {
        const row = tables.find(done.spell);
        if (!row.id)
            return false;
        const kit = tables.kit(row.launch);
        auto aim = &aims[done.caster.value - 1];
        const started = aim.struck;
        *aim = Aim.init;
        if (!kit.swingMs)
        {
            start(row.launch, done.caster, done.target);
            return false;
        }
        if (!started)
        {
            stage.timed(done.caster, done.spell, kit.swingMs, kit.holdMs);
            start(kit.id, done.caster, done.target);
        }
        stage.animation(done.caster).releaseHit();
        return true;
    }

    /// Only contact feedback can wait for an early confirmation.
    bool defer(const SpellLanded hit)
    {
        const row = tables.find(hit.spell);
        if (!row.id || !hit.caster)
            return false;
        if (tables.kit(row.launch).swingMs && stage.animation(hit.caster).timed)
        {
            waiting ~= hit;
            return true;
        }
        contact(hit);
        return false;
    }

    private void contact(const SpellLanded hit)
    {
        if (!hit.outcome.landed)
            return;
        const row = tables.find(hit.spell);
        const kit = tables.kit(row.impact);
        start(row.impact, hit.target, hit.caster, hit.outcome == Outcome.critical);
        if (kit.freezeMs)
        {
            stage.animation(hit.caster).freeze(kit.freezeMs);
            stage.animation(hit.target).freeze(kit.freezeMs);
        }
        if (own == hit.caster || own == hit.target)
            shake.start(kit.shakeMs, kit.shakeYards, kit.shakeHz);
    }

    void advance(const World world, const Showing[] units, float seconds)
    {
        import engine.game.cast_ : timesOf;
        shake.advance(seconds);
        size_t kept;
        foreach (ref v; active)
        {
            if (!v.fresh)
                v.age += seconds * 1000;
            if (v.age < v.row.durationMs)
                active[kept++] = v;
        }
        active.length = kept;
        foreach (i, ref aim; aims)
        {
            if (!aim.spell)
                continue;
            const unit = &world.units[i];
            if (!units[i].alive || units[i].stunned || world.ended)
            {
                stop(unit.id);
                continue;
            }
            const cast_ = unit.cast_;
            if (cast_.spell == aim.spell)
            {
                aim.left = toMs(cast_.ends - world.now);
                const total = toMs(cast_.length);
                aim.progress = total ? 1 - min(1, float(aim.left) / total) : 1;
            }
            else if (unit.id == own && predicted == aim.spell)
            {
                const total = timesOf(world, *unit, world.rules.spell(aim.spell)).castMs;
                aim.left = cast(uint)(total * (1 - prediction));
            }
            if (unit.id == own && predicted == aim.spell)
                aim.progress = prediction;
            const kit = tables.kit(tables.find(aim.spell).launch);
            if (kit.swingMs && !aim.struck && aim.left <= kit.swingMs)
            {
                aim.struck = true;
                stage.timed(unit.id, aim.spell, kit.swingMs, kit.holdMs);
                start(kit.id, unit.id, cast_.target ? cast_.target : unit.id);
            }
        }
    }

    SpellLanded[] released()
    {
        SpellLanded[] now;
        size_t kept;
        foreach (hit; waiting)
            if (stage.animation(hit.caster).timed)
                waiting[kept++] = hit;
            else
            {
                contact(hit);
                now ~= hit;
            }
        waiting.length = kept;
        foreach (i, ref aim; aims)
            if (aim.struck && !stage.animation(UnitId(cast(uint) i + 1)).timed)
                aim.kit = 0;    // The hold expired. Remember the swing, even after the glow has gone.
        foreach (ref v; active)
            v.fresh = false;    // All starts get one full frame, including hits released by the marker.
        return now;
    }

    const(KitEffectDef)[] effects() const { return tables.effects; }
}
