/// Fills what the screens are told from the state of the game.
module engine.client.models;

import engine.client.tooltips;
import engine.client.predict.casting : CastBar;
import engine.client.view.kits : VisualKitDef;
import engine.client.view.moves : Moves;
import engine.core.math : length, Vec4;
import engine.core.table : Key, MaxLength, Numbered, Optional, Ref, Table;
import engine.core.time : Tick, ticksPerSecond;
import engine.game.auras : hasAura;
import engine.game.cast_ : freeFrom, movingShare, whyUnusable;
import engine.game.defs;
import engine.game.events;
import engine.game.rules : Rules;
import engine.game.space : canSee, distance, inRange, mayAttack;
import engine.game.unit : forever, powerUnit, Unit, UnitId;
import engine.game.world : World;
import engine.ui.defs : ColourDef, ColourId;
import engine.uimodel.views;
import std.sumtype : match;
import std.uni : sicmp;

@Table("spell_looks") struct SpellLookDef
{
    @Key @Numbered uint id;
    @Ref!SpellDef SpellId spell;
    @MaxLength(40) string title;
    @MaxLength(80) string picture;
    @Optional @Ref!ColourDef ColourId border;
    @Optional @Ref!DispelTypeDef DispelTypeId dispel;
}

@Table("class_looks") struct ClassLookDef
{
    @Key @Numbered uint id;
    @Ref!ClassDef ClassId class_;
    @MaxLength(40) string title;
    /// On the body: one level for each point of its power, and one for each quarter of the other that health lost fills.
    @Optional @Ref!VisualKitDef uint powerKit, secondaryKit;
    Vec4 portrait;
}

@Table("power_looks") struct PowerLookDef
{
    @Key @Numbered uint id;
    Power power;
    @Ref!ColourDef ColourId colour;
    @MaxLength(80) string lacking;
}

@Table("failure_texts") struct FailureTextDef
{
    @Key @Numbered uint id;
    CastFailure reason;
    @MaxLength(80) string text;
}

@Table("outcome_texts") struct OutcomeTextDef
{
    @Key @Numbered uint id;
    Outcome outcome;
    bool absorbed;              /// it landed, but a shield took all of it
    @MaxLength(40) string text;
}

struct Looks
{
    const(SpellLookDef)[] spells;
    const(ClassLookDef)[] classes;
    const(PowerLookDef)[] powers;
    const(FailureTextDef)[] failures;
    const(OutcomeTextDef)[] outcomes;
    const(ColourDef)[] colours;
    const(DispelTypeDef)[] dispelTypes;
    const(SpellTextDef)[] spellTexts;
    const(TooltipTextDef)[] tooltipTexts;

@safe:

    /// Null for a spell that is not shown.
    const(SpellLookDef)* spell(SpellId id) const return
    {
        foreach (i, ref row; spells)
            if (row.spell == id)
                return &spells[i];
        return null;
    }

    /// Why a cast of somebody with this power was refused.
    string textOf(CastFailure reason, Power power) const
    {
        if (reason == CastFailure.notEnoughPower)
            return lookOf(power).lacking;
        foreach (ref row; failures)
            if (row.reason == reason)
                return row.text;
        throw new Exception("there is no text for a reason why a cast fails");
    }

    /// What is shown instead of a number.
    string textOf(Outcome outcome, bool absorbed) const
    {
        foreach (ref row; outcomes)
            if (absorbed ? row.absorbed : !row.absorbed && row.outcome == outcome)
                return row.text;
        throw new Exception("there is no text for an outcome");
    }

    private ref const(PowerLookDef) lookOf(Power power) const return
    {
        foreach (i, ref row; powers)
            if (row.power == power)
                return powers[i];
        throw new Exception("there is no row in power_looks for a power");
    }
}

/// Whose plates the player wants to see.
struct PlateChoice
{
    bool enemies = true, friends;
    bool everyDistance;         /// in an arena; elsewhere they end at 41 yards
}

/// CGUnit_C::ShouldShowNamePlate, as far as we have what it asks for. As in WoW a wall does not hide a plate.
bool showsPlate(const World world, const ref Unit viewer, const ref Unit unit, PlateChoice choice) @safe
{
    enum float farthest = 41;
    if (!unit.alive || !canSee(world, viewer, unit) || !(unit.side != viewer.side ? choice.enemies : choice.friends))
        return false;
    return choice.everyDistance || length(unit.body_.position - viewer.body_.position) <= farthest;
}

/// 0 for a level far above the viewer's to 4 for one that is no challenge. NamePlateFrame.cpp:92
private size_t levelStep(int level, int own) pure nothrow @nogc @safe
{
    static immutable ubyte[8] green = [4, 4, 5, 5, 6, 6, 7, 7];     // by five levels of one's own; 8 after that
    const above = level - own;
    if (above >= -2)
        return above >= 5 ? 0 : above >= 3 ? 1 : 2;
    return -above <= (own / 5 < green.length ? green[own / 5] : 8) ? 3 : 4;
}

@safe unittest
{
    assert(levelStep(80, 80) == 2 && levelStep(82, 80) == 2 && levelStep(83, 80) == 1 && levelStep(85, 80) == 0);
    assert(levelStep(77, 80) == 3 && levelStep(72, 80) == 3 && levelStep(71, 80) == 4 && levelStep(5, 10) == 3 && levelStep(4, 10) == 4);
}

/// The game says when something ends. A screen also needs to know how long it took, so that is remembered from when it was first seen.
final class Models
{
    private static struct Span
    {
        Tick ends;
        long total;
    }

    private const Looks looks;
    private Tooltips tips;
    private const(World) current;
    private UnitId[FrameOf.max + 1] shown;      /// whose frames were asked for last
    private SpellId[12] buttons;
    private const Vec4[2] plateColours;
    private const Vec4[5] levelColours;
    private Span[ulong] spans;
    private uint[uint] castMs;          /// by unit

@safe:

    this(const Looks looks, const ColourId[string] names, Tooltips tips, const World world)
    {
        this.looks = looks;
        this.tips = tips;
        current = world;
        Vec4 named(string name) @safe
        {
            return looks.colours[names[name].value - 1].value;
        }
        plateColours = [named("hostile"), named("friendlyPlayer")];
        levelColours = [named("levelFar"), named("levelHigh"), named("levelEven"), named("levelLow"), named("levelTrivial")];
    }

    /// Somebody came or left. How long a cast or cooldown was stays known.
    void arrange(const Moves moves)
    {
        uint[uint] casts;
        foreach (unit, ms; castMs)
            if (const now = moves.now(UnitId(unit)))
                casts[now.value] = ms;
        castMs = casts;
        Span[ulong] kept;
        foreach (key, span; spans)
        {
            if (key >> 40 != cooldownKey)
                kept[key] = span;
            else if (const now = moves.now(UnitId(cast(uint)(key >> 32 & 0xFF))))
                kept[keyOf(now, SpellId(cast(uint) key))] = span;
        }
        spans = kept;
    }

    private enum ulong cooldownKey = 2;

    private static ulong keyOf(UnitId unit, SpellId spell)
    {
        return cooldownKey << 40 | ulong(unit.value & 0xFF) << 32 | spell.value;
    }

    void heard(const GameEvent[] events)
    {
        foreach (ref event; events)
            event.match!(
                (const CastStarted cast_) { castMs[cast_.caster.value] = cast_.castMs; },
                (const _) {},
            );
    }

    /// Online, use the bar that already tracks confirmations and refusals by request.
    ScreenView connected(const World world, UnitId own, UnitId target, UnitId focus, const ref SpellId[12] bar,
        PlateChoice plates, const string[] names, const CastBar shown, double now, const UnitId[] targets = null)
    {
        auto screen = view(world, own, target, focus, bar, plates, false, targets);
        screen.player.name = names[own.value - 1];
        if (screen.hasTarget)
            screen.target.name = names[target.value - 1];
        if (screen.focus.there)
            screen.focus.name = names[focus.value - 1];
        foreach (ref plate; screen.plates)
            plate.name = names[plate.unit - 1];
        screen.player.cast_ = CastView.init;
        if (shown.spell)
        {
            screen.player.cast_ = CastView(true, "", "", cast(float) shown.filled(now), 1,
                movingShare(world, world.unit(own), world.rules.spell(shown.spell)) / 100);
            if (const look = looks.spell(shown.spell))
            {
                screen.player.cast_.name = look.title;
                screen.player.cast_.picture = look.picture;
            }
        }
        const global = cast(float) (shown.globalLeft(now) / 1000);
        foreach (i, id; bar)
            if (id && world.rules.spell(id).globalCooldownMs && global > screen.slots[i].cooldownLeft)
            {
                screen.slots[i].cooldownLeft = global;
                screen.slots[i].cooldownTotal = cast(float) (shown.globalTotal / 1000);
            }
        return screen;
    }

    /// Friends and enemies say whose plates show. Targets are those of each place on the bar, when they are not all the same.
    ScreenView view(const World world, UnitId own, UnitId target, UnitId focus, const ref SpellId[12] bar, PlateChoice plates,
        bool includeGlobal = true, const UnitId[] targets = null)
    {
        if (spans.length > 500)
            foreach (key; spans.keys)
                if (spans[key].ends < world.now)
                    spans.remove(key);
        this.shown = [own, target, focus];
        buttons = bar;
        ScreenView screen;
        const unit = world.unit(own);
        screen.player = viewOf(world, unit, unit);
        if (target && world.exists(target) && canSee(world, unit, world.unit(target)))
        {
            screen.target = viewOf(world, world.unit(target), unit);
            screen.comboPoints = unit.comboTarget == target ? unit.comboPoints : 0;
        }
        screen.hasTarget = screen.target.there;
        if (focus && world.exists(focus) && canSee(world, unit, world.unit(focus)))
            screen.focus = viewOf(world, world.unit(focus), unit);
        foreach (ref other; world.units)
            if (other.id != own && showsPlate(world, unit, other, plates))
                screen.plates ~= plateOf(world, other, unit, target);
        foreach (i, id; bar)
            if (id)
                screen.slots[i] = slotOf(world, unit, targets.length ? targets[i] : target, id, includeGlobal);
        screen.book = bookOf(world.rules, unit.class_, unit.level);
        screen.talents = talentsOf(world, unit);
        return screen;
    }

    /// In the order of the rows. An ability without a look is not shown.
    private BookView[] bookOf(const Rules rules, ClassId class_, ubyte level)
    {
        BookView[] book;
        foreach (ref row; rules.tables.classSpells)
            if (row.class_ == class_ && row.level <= level)
                if (const look = looks.spell(row.spell))
                    book ~= BookView(row.spell.value, look.title, look.picture, rules.isPassive(row.spell),
                        rules.directionalSpell(class_, level) == row.spell);
        return book;
    }

    private TalentRowView[] talentsOf(const World world, const ref Unit unit)
    {
        import engine.game.talents : opensAt;
        import std.algorithm : canFind;
        TalentRowView[] rows;
        foreach (ref row; world.rules.tables.talentRows)
        {
            const opens = opensAt(world.rules, row.id);
            TalentRowView view = {opensIn: opens > world.now ? secondsTo(world, opens) : 0};
            foreach (ref talent; world.rules.tables.talents)
                if (talent.class_ == unit.class_ && talent.row == row.id)
                    if (const look = looks.spell(talent.spell))
                        view.options ~= TalentView(talent.id.value, talent.spell.value, look.title, look.picture,
                            unit.talents.canFind(talent.id), unit.planned.canFind(talent.id));
            if (view.options.length)
                rows ~= view;
        }
        return rows;
    }

    /// The ability that this class calls so. Large and small letters are the same, as in WoW.
    SpellId named(const Rules rules, ClassId class_, const(char)[] title) const
    {
        foreach (ref row; rules.tables.classSpells)
            if (row.class_ == class_)
                if (const look = looks.spell(row.spell))
                    if (!sicmp(look.title, title))
                        return row.spell;
        return SpellId.init;
    }

    string pictureOf(SpellId spell) const
    {
        const look = looks.spell(spell);
        return look ? look.picture : "";
    }

    /// The HUD asks only about the icon under the pointer. The index is in view order,
    /// before the two frames group their harmful and helpful icons differently.
    TooltipView buttonTooltip(size_t i)
    {
        if (!tips || !current || !buttons[i])
            return TooltipView.init;
        return spellTooltip(buttons[i]);
    }

    TooltipView spellTooltip(SpellId spell)
    {
        return tips && current ? tips.buttonTooltip(current, shown[FrameOf.player], spell) : TooltipView.init;
    }

    TooltipView auraTooltip(FrameOf whose, size_t i)
    {
        const id = shown[whose];
        if (tips && current && current.exists(id))
            foreach (ref aura; current.unit(id).auras)
                if (looks.spell(aura.spell))
                {
                    if (!i)
                        return tips.auraTooltip(current, aura);
                    --i;
                }
        return TooltipView.init;
    }

    private UnitView viewOf(const World world, const ref Unit unit, const ref Unit viewer)
    {
        UnitView view = {there: true, level: unit.level, alive: unit.alive, hostile: unit.side != viewer.side};
        foreach (ref row; looks.classes)
            if (row.class_ == unit.class_)
            {
                view.name = row.title;
                view.portrait = row.portrait;
            }
        view.health = unit.health;
        view.maxHealth = cast(int) unit.stat(Stat.maxHealth);
        const power = world.rules.class_(unit.class_).power;
        view.power = unit.powers[power].whole;
        view.maxPower = world.maximumOf(unit, power);
        import std.conv : text;
        view.powerShare = view.maxPower ? float(unit.powers[power].parts) / (view.maxPower * powerUnit) : 0;
        view.powerLabel = text(view.power, " / ", view.maxPower);
        if (unit.id == viewer.id && tips)
            if (auto row = world.rules.secondary(unit.class_))
            {
                const points = unit.powers[row.power].whole;
                view.secondaryShare = float(points) / world.maximumOf(unit, row.power);
                view.secondaryLabel = tips.powerText(row.power, points);
                view.secondaryColour = looks.colours[looks.lookOf(row.power).colour.value - 1].value;
            }
        view.powerColour = looks.colours[looks.lookOf(power).colour.value - 1].value;
        if (unit.isCasting)
        {
            const total = unit.cast_.length.count ? unit.cast_.length.count / float(ticksPerSecond)
                : castMs.get(unit.id.value, 0) / 1000.0f;
            view.cast_ = CastView(true, "", "", 0, total);
            if (const look = looks.spell(unit.cast_.spell))
            {
                view.cast_.name = look.title;
                view.cast_.picture = look.picture;
            }
            // a cast that damage delays goes back, as in WoW, and does not get longer
            view.cast_.done = total - secondsTo(world, unit.cast_.ends);
            view.cast_.standFrom = movingShare(world, unit, world.rules.spell(unit.cast_.spell)) / 100;
        }
        foreach (ref aura; unit.auras)
        {
            const look = looks.spell(aura.spell);
            if (!look)
                continue;
            AuraView one = {picture: look.picture, stacks: aura.stacks, own: aura.caster == viewer.id};
            one.harmful = !world.exists(aura.caster) || world.unit(aura.caster).side != unit.side;
            ColourId border = look.border;
            if (!border && look.dispel && one.harmful)
                border = looks.dispelTypes[look.dispel.value - 1].border;
            if (border)
                one.border = looks.colours[border.value - 1].value;
            if (aura.ends != forever)
            {
                one.left = secondsTo(world, aura.ends);
                one.total = aura.length.count ? aura.length.count / float(ticksPerSecond) : remember(world, ulong(1) << 40 | aura.id, aura.ends);
            }
            view.auras ~= one;
        }
        return view;
    }

    private PlateView plateOf(const World world, const ref Unit unit, const ref Unit viewer, UnitId target)
    {
        const whole = viewOf(world, unit, viewer);
        PlateView plate = {unit: unit.id.value, name: whole.name, level: unit.level, health: whole.health, maxHealth: whole.maxHealth};
        plate.isTarget = unit.id == target;
        plate.cast_ = whole.cast_;
        plate.healthColour = plateColours[!whole.hostile];
        plate.levelColour = levelColours[levelStep(unit.level, viewer.level)];
        return plate;
    }

    /// A full bonus, or enough of what health lost fills. Regardless of readiness or selection.
    private static bool lit(const World world, const ref Unit unit, const ref SpellDef spell)
    {
        import engine.game.powers : costOf;
        const row = world.rules.secondary(unit.class_);
        return row && spell.power == row.power && spell.cost && unit.powers[row.power].whole >= costOf(world, unit, spell)
            || glows(world, unit, spell);
    }

    /// The local player's bonus alone.
    package static bool glows(const World world, const ref Unit unit, const ref SpellDef spell)
    {
        import engine.game.modifiers : shareTag;
        foreach (ref aura; unit.auras)
            if (aura.stacks == world.rules.spell(aura.spell).maxStacks)
                foreach (ref effect; world.rules.effectsOf(aura.spell))
                    if (effect.atMaxStacks && shareTag(effect.affects, spell.tags))
                        return true;
        return false;
    }

    private SlotView slotOf(const World world, const ref Unit unit, UnitId target, SpellId id, bool includeGlobal)
    {
        const spell = world.rules.spell(id);
        SlotView slot = {there: true, glows: lit(world, unit, spell)};
        import engine.game.uses : mostUses, stored;
        if (mostUses(unit, spell) > 1)          // one alone is an ordinary cooldown
        {
            import std.conv : text;
            slot.uses = text(stored(unit, spell).count);
        }
        if (const look = looks.spell(id))
            slot.picture = look.picture;
        const reason = whyUnusable(world, unit, id);
        slot.usable = reason == CastFailure.none;
        slot.lacksPower = reason == CastFailure.notEnoughPower;
        if (world.rules.needsTarget(id) && target && world.exists(target) && mayAttack(unit, world.unit(target)))
        {
            const other = &world.unit(target);
            slot.tooNear = distance(unit, *other) < spell.minRange;
            slot.tooFar = !slot.tooNear && !inRange(world, unit, *other, spell);
        }
        const own = freeFrom(world, unit, id), shared_ = includeGlobal && spell.globalCooldownMs ? unit.globalCooldownEnds : Tick.init;
        const ends = own > shared_ ? own : shared_;
        if (ends > world.now)
        {
            slot.cooldownLeft = secondsTo(world, ends);
            slot.cooldownTotal = remember(world, keyOf(unit.id, id), ends);
        }
        return slot;
    }

    private float remember(const World world, ulong key, Tick ends)
    {
        const known = key in spans;
        if (!known || known.ends != ends)
            spans[key] = Span(ends, (ends - world.now).count);
        return spans[key].total / float(ticksPerSecond);
    }

    private static float secondsTo(const World world, Tick moment)
    {
        return (moment - world.now).count / float(ticksPerSecond);
    }
}
