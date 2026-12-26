/// Fills what the screens are told from the state of the game.
module engine.client.models;

import engine.client.bookpages : BookPages;
import engine.client.control : controlsOf, cooldownsOf, importantOf;
import engine.client.helping : recipientOf;
import engine.client.lighting : lightOf, luckOf, stepsTo;
import engine.client.looks;
import engine.client.naturepage : Hexagon, hexagonOf, natureOf;
import engine.client.spiritpage : SpiritPage;
import engine.client.pages;
import engine.client.partyframes : callByName, listSides, Once;
import engine.client.plates : levelStep;
import engine.client.practice : Practice;
import engine.client.doom : doomOf;
import engine.client.held : heldOf;
import engine.client.rings : bossOf, ringOf;
import engine.client.same : Lists;
import engine.client.sides : sidesOf;
import engine.client.stops : Stops;
import engine.client.tooltips;
import engine.client.watched : Watched;
import engine.client.predict.casting : CastBar;
import engine.client.view.moves : Moves;
import engine.core.math : length, Vec4;
import engine.core.time : Tick, ticksPerSecond;
import engine.game.cast_ : freeFrom, movingShare, timesOf, whyUnusable;
import engine.game.defs;
import engine.game.effects : isShielded, showsShield, stops;
import engine.game.events;
import engine.game.forms : baseOf, cooldownKey, formNow = current, hasButton, isStandIn;
import engine.game.rules : Rules;
import engine.game.space : canSee, distance, inRange, mayAttack, mayHelp;
import engine.game.unit : forever, place, powerUnit, Unit, UnitId;
import engine.game.world : World;
import engine.ui.defs : ColourId;
import engine.uimodel.views;
import std.algorithm : clamp;
import std.sumtype : match;
import std.typecons : Rebindable;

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
    if (!unit.alive || unit.apart || !canSee(world, viewer, unit) || !(unit.side != viewer.side ? choice.enemies : choice.friends))
        return false;
    return choice.everyDistance || length(unit.body_.position - viewer.body_.position) <= farthest;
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
    private SpellId[barPlaces] buttons;
    private const Vec4 gold, health;
    private const Vec4[2] plateColours;
    private const Vec4[5] levelColours;
    private Span[ulong] spans;
    private SpiritPage spirits;
    private Once once;
    private Lists lists;
    bool[uint] worked;                 /// the spells of pairs of spirits that were seen at work
    private uint[uint] castMs;          /// by unit
    private Watched watched;
    private Stops stopPlaces;
    package Practice practice;
    private BookPages book;
    private Hexagon hexagon;                    /// of the natures in these rules
    private Rebindable!(const Rules) hexagonOfRules;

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
        gold = named("gold");
        health = named("health");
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
            if (key >> 40 != ofCooldown)
                kept[key] = span;
            else if (const now = moves.now(UnitId(cast(uint)(key >> 32 & 0xFF))))
                kept[keyOf(now, SpellId(cast(uint) key))] = span;
        }
        spans = kept;
        watched.arrange(moves);
        stopPlaces.arrange(moves);
        practice.arrange(moves);
        foreach (ref unit; shown)           // what is heard before the next picture is told by these
            unit = moves.now(unit);
    }

    private enum ulong ofCooldown = 2;

    private static ulong keyOf(UnitId unit, SpellId spell)
    {
        return ofCooldown << 40 | ulong(unit.value & 0xFF) << 32 | spell.value;
    }

    void heard(const GameEvent[] events)
    {
        watched.heard(current, looks, events);
        stopPlaces.heard(current, events);
        practice.heard(current, shown[FrameOf.player], events);
        foreach (ref event; events)
            event.match!(
                (const CastStarted cast_) { castMs[cast_.caster.value] = cast_.castMs; },
                (const _) {},
            );
    }

    /// Online, use the bar that already tracks confirmations and refusals by request.
    ScreenView connected(const World world, UnitId own, UnitId target, UnitId focus, const ref SpellId[barPlaces] bar,
        PlateChoice plates, const string[] names, const CastBar shown, double now, const UnitId[] targets = null)
    {
        auto screen = making(world, own, target, focus, bar, plates, false, targets);
        callByName(screen, names);
        lists.keep(screen);
        screen.player.cast_ = CastView.init;
        if (shown.spell)
        {
            screen.player.cast_ = CastView(true, "", "", cast(float) shown.filled(now), 1, shown.secondsLeft(now),
                markOf(world, world.unit(own), shown.spell), isShielded(world, world.unit(own), shown.spell));
            if (const look = looks.spell(shown.spell))
            {
                screen.player.cast_.name = look.title;
                screen.player.cast_.picture = look.picture;
            }
        }
        else
            screen.player.cast_ = heldView(world, world.unit(own), world.unit(own));
        const global = cast(float) (shown.globalLeft(now) / 1000);
        foreach (i, id; buttons)
            if (id && world.rules.spell(id).globalCooldownMs && global > screen.slots[i].cooldownLeft)
            {
                screen.slots[i].cooldownLeft = global;
                screen.slots[i].cooldownTotal = cast(float) (shown.globalTotal / 1000);
            }
        return screen;
    }

    /// Friends and enemies say whose plates show. Targets are those of each place on the bar, when they are not all the same.
    ScreenView view(const World world, UnitId own, UnitId target, UnitId focus, const ref SpellId[barPlaces] bar, PlateChoice plates,
        bool includeGlobal = true, const UnitId[] targets = null)
    {
        auto screen = making(world, own, target, focus, bar, plates, includeGlobal, targets);
        lists.keep(screen);
        return screen;
    }

    /// Its three lists of units are not kept yet: names may still be put in.
    private ScreenView making(const World world, UnitId own, UnitId target, UnitId focus, const ref SpellId[barPlaces] bar, PlateChoice plates,
        bool includeGlobal, const UnitId[] targets)
    {
        if (spans.length > 500)
            foreach (key; spans.keys)
                if (spans[key].ends < world.now)
                    spans.remove(key);
        this.shown = [own, target, focus];
        ScreenView screen = {friends: lists.friends.room, enemies: lists.enemies.room, plates: lists.plates.room};
        const unit = world.unit(own);
        screen.player = viewOf(world, unit, unit);
        if (target && world.exists(target) && canSee(world, unit, world.unit(target)))
        {
            screen.target = viewOf(world, world.unit(target), unit);
            screen.target.practice = practice.of(world, looks, target);
            screen.comboPoints = unit.comboTarget == target ? unit.comboPoints : 0;
        }
        screen.hasTarget = screen.target.there;
        screen.hasMatch = world.mode.value > 0;
        screen.fights = unit.inCombat;
        if (focus && world.exists(focus) && canSee(world, unit, world.unit(focus)))
            screen.focus = viewOf(world, world.unit(focus), unit);
        once.begin(world.units.length);         // most are asked for twice, for their frame and their plate
        UnitView whole(const ref Unit other) => once.of(other, (const ref one) => viewOf(world, one, unit));
        listSides(world, unit, screen.friends, screen.enemies, &whole);
        foreach (ref other; world.units)
            if (other.alive && !other.apart && canSee(world, unit, other))
            {
                auto ring = ringOf(world, other, looks);
                ring.stops = stopPlaces.viewOf(world, other, looks);
                if (ring.there || ring.stops.most)
                    screen.rings ~= ring;
                if (!screen.boss.there)
                {
                    screen.boss = bossOf(world, other, looks);
                    screen.boss.ring.stops = ring.stops;
                    if (screen.boss.there)
                        screen.boss.cast_ = whole(other).cast_;
                }
            }
        foreach (ref other; world.units)
            if (other.id != own && !(screen.boss.there && other.id.value == screen.boss.unit) && showsPlate(world, unit, other, plates))
                screen.plates ~= plateOf(whole(other), other, unit, target);
        foreach (i, base; bar)
        {
            // What a talent teaches is not there before it is learned.
            buttons[i] = hasButton(world, unit, base) ? formNow(world, unit, base) : SpellId.init;
            if (const id = buttons[i])
                screen.slots[i] = slotOf(world, unit, recipientOf(world, own, targets.length ? targets[i] : target, id), id, includeGlobal);
            screen.player.sides.ready |= screen.slots[i].glow == Glow.ultimate;
        }
        screen.book = book.of(looks, tips, world, unit);
        screen.held = heldOf(world, unit, (const ref aura) => tips ? tips.auraTooltip(world, aura) : TooltipView.init);
        screen.talents = talentsOf(looks, world, unit);
        if (hexagonOfRules !is world.rules)
        {
            hexagonOfRules = world.rules;
            hexagon = hexagonOf(world.rules);
        }
        screen.nature = natureOf(looks, hexagon, world, unit);
        screen.spirits = spirits.of(looks, world, unit, worked);
        screen.rounds = roundsOf(world, unit);
        screen.stats = statsOf(world.rules, unit);
        return screen;
    }

    SpellId named(const Rules rules, ClassId class_, const(char)[] title) const
    {
        return .named(looks, rules, class_, title);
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

    /// Of a mark over a frame: what it says as an aura. The same on everybody who has it.
    TooltipView markTooltip(SpellId spell)
    {
        if (tips && current)
            foreach (ref unit; current.units)
                foreach (ref aura; unit.auras)
                    if (aura.spell == spell)
                        return tips.auraTooltip(current, aura);
        return TooltipView.init;
    }

    TooltipView auraTooltip(FrameOf whose, size_t i)
    {
        const id = shown[whose];
        if (tips && current && current.exists(id))
            foreach (ref aura; current.unit(id).auras)
                if (looks.spell(aura.spell) && !isMarked(current, current.unit(id), aura.spell))
                {
                    if (!i)
                        return tips.auraTooltip(current, aura);
                    --i;
                }
        return TooltipView.init;
    }

    /// What it holds on somebody: a bar that empties, as in WoW.
    private CastView heldView(const World world, const ref Unit unit, const ref Unit viewer)
    {
        import engine.game.channel : heldBy;
        const held = heldBy(world, unit.id);
        if (held.spell)
            foreach (ref aura; world.unit(held.target).auras)
                if (aura.id == held.aura)
                    if (const look = looks.spell(held.spell))
                        return CastView(true, look.title, look.picture, secondsTo(world, aura.ends), aura.length.count / float(ticksPerSecond), secondsTo(world, aura.ends), 0, showsShield(world, unit, held.spell, viewer));
        return CastView.init;
    }

    package UnitView viewOf(const World world, const ref Unit unit, const ref Unit viewer)
    {
        UnitView view = {there: true, unit: unit.id.value, level: unit.level, alive: unit.alive || unit.yielded, hostile: unit.side != viewer.side};
        foreach (ref row; looks.classes)
            if (row.class_ == unit.class_)
                view.name = row.title;
        view.health = unit.health;
        view.maxHealth = cast(int) unit.stat(Stat.maxHealth);
        view.healthColour = looks.colourOf(unit.class_, health);
        view.doomed = doomOf(world, unit);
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
        if (unit.id == viewer.id)
            view.sides = sidesOf(world, unit, looks, view.powerShare, view.powerColour, shown[1]);
        if (unit.isCasting)
        {
            const total = unit.cast_.length.count ? unit.cast_.length.count / float(ticksPerSecond)
                : castMs.get(unit.id.value, 0) / 1000.0f;
            view.cast_ = CastView(true, "", "", 0, total, secondsTo(world, unit.cast_.ends));
            if (const look = looks.spell(unit.cast_.spell))
            {
                view.cast_.name = look.title;
                view.cast_.picture = look.picture;
            }
            // a cast that damage delays goes back, as in WoW, and does not get longer
            view.cast_.done = total - secondsTo(world, unit.cast_.ends);
            view.cast_.standFrom = markOf(world, unit, unit.cast_.spell);
            view.cast_.shielded = showsShield(world, unit, unit.cast_.spell, viewer);
        }
        else
            view.cast_ = heldView(world, unit, viewer);
        const at = unit.id.place;
        view.controls = lists.controls.keep(at, controlsOf(world, unit, looks, lists.controls.room));
        view.important = importantOf(world, unit, looks);
        view.vows = lists.vows.keep(at, vowsOf(looks, world, unit, lists.vows.room));
        foreach (ref aura; unit.auras)          // empty places before the first one is there
            foreach (ref proc; world.rules.procsOf(aura.spell))
                if (proc.on.has(ProcOn.used))
                    if (const look = looks.spell(proc.trigger))
                        view.marksOf = look.marks;
        foreach (ref aura; unit.auras)
            if (const look = looks.spell(aura.spell))
                if (look.marks)
                {
                    const counts = world.rules.spell(aura.spell).maxStacks > 1;
                    view.marksOf = look.marks;
                    view.marks = counts ? aura.stacks : look.marks;
                    view.marksLeft = counts || !aura.length.count ? 0 : clamp((aura.ends - world.now).count / float(aura.length.count), 0, 1);
                }
        if (view.hostile)
        {
            view.cooldowns = lists.cooldowns.keep(at, cooldownsOf(world, unit, looks, (spell, ends) => remember(world, keyOf(unit.id, spell), ends), lists.cooldowns.room));
            view.watched = lists.watched.keep(at, watched.marksOf(world, looks, unit, lists.watched.room));
        }
        auto worn = lists.auras.room;
        foreach (ref aura; unit.auras)
        {
            const look = looks.spell(aura.spell);
            if (!look || isMarked(world, unit, aura.spell))
                continue;
            AuraView one = {picture: look.picture, stacks: aura.stacks, own: aura.caster == viewer.id};
            one.harmful = !world.exists(aura.caster) || world.unit(aura.caster).side != unit.side;
            ColourId border = look.border;
            if (const kind = !border ? world.rules.spell(aura.spell).dispel : 0)
                if (one.harmful)
                    border = looks.dispelTypes[kind - 1].border;
            if (border)
                one.border = looks.colours[border.value - 1].value;
            if (aura.ends != forever)
            {
                one.left = secondsTo(world, aura.ends);
                one.total = aura.length.count ? aura.length.count / float(ticksPerSecond) : remember(world, ulong(1) << 40 | aura.id, aura.ends);
            }
            worn ~= one;
        }
        view.auras = lists.auras.keep(at, worn);
        return view;
    }

    private PlateView plateOf(const UnitView whole, const ref Unit unit, const ref Unit viewer, UnitId target)
    {
        PlateView plate = {unit: unit.id.value, name: whole.name, level: unit.level, health: whole.health, maxHealth: whole.maxHealth};
        plate.isTarget = unit.id == target;
        plate.hostile = whole.hostile;
        plate.cast_ = whole.cast_;
        plate.important = whole.important;
        // An enemy's class, as WoW's plates can show it (NamePlateFrame.cpp, UpdateColorDisplay). Ours always do.
        plate.healthColour = whole.hostile ? looks.colourOf(unit.class_, plateColours[0]) : plateColours[1];
        plate.levelColour = levelColours[levelStep(unit.level, viewer.level)];
        return plate;
    }

    /// The share of a cast that its bar marks: from where a step breaks it, or from where it can be let go.
    private static float markOf(const World world, const ref Unit unit, SpellId id)
    {
        const spell = world.rules.spell(id);
        const whole = timesOf(world, unit, spell).castMs;
        return spell.holdMs && whole ? 1 - spell.holdMs / float(whole) : movingShare(world, unit, spell) / 100;
    }

    private SlotView slotOf(const World world, const ref Unit unit, UnitId target, SpellId id, bool includeGlobal)
    {
        const spell = world.rules.spell(id);
        const light = lightOf(world, unit, spell);
        SlotView slot = {there: true, glow: light.glow, glowLeft: light.left, glowSeconds: light.seconds, lucky: light.lucky, glowColour: looks.glowOf(unit.class_, gold),
            button: baseOf(spell).value, standsIn: isStandIn(world, unit, id)};
        slot.changed = spell.formOf && !slot.standsIn;
        auto built = stepsTo(world, unit, spell);
        if (!built[1])
            built = luckOf(world, unit, spell);
        slot.steps = built[0];
        slot.stepsOf = built[1];
        import engine.game.uses : mostUses, stored;
        if (mostUses(unit, spell) > 1)          // one alone is an ordinary cooldown
        {
            import std.conv : text;
            slot.uses = text(stored(unit, spell).count);
        }
        if (const look = looks.spell(id))
        {
            slot.picture = look.picture;
            if (look.showsLeft && target && world.exists(target))
                foreach (ref aura; world.unit(target).auras)
                    if (aura.spell == id && aura.caster == unit.id && aura.ends != forever && aura.length.count)
                    {
                        slot.lasts = secondsTo(world, aura.ends);
                        slot.lastsTotal = aura.length.count / float(ticksPerSecond);
                        slot.lastsColour = look.border ? looks.colours[look.border.value - 1].value : slot.glowColour;
                    }
        }
        const reason = whyUnusable(world, unit, id);
        slot.usable = reason == CastFailure.none;
        slot.lacksPower = reason == CastFailure.notEnoughPower;
        if (world.rules.needsTarget(id) && target && world.exists(target)
            && (world.rules.helps(id) ? mayHelp(unit, world.unit(target)) : mayAttack(unit, world.unit(target))))
        {
            const other = &world.unit(target);
            slot.tooNear = distance(unit, *other) < spell.minRange;
            slot.tooFar = !slot.tooNear && !inRange(world, unit, *other, spell);
            slot.answers = slot.usable && !slot.tooNear && !slot.tooFar && freeFrom(world, unit, id) <= world.now && stops(world, spell, *other);
        }
        const own = freeFrom(world, unit, id), shared_ = includeGlobal && spell.globalCooldownMs ? unit.globalCooldownEnds : Tick.init;
        const ends = own > shared_ ? own : shared_;
        ulong key = keyOf(unit.id, cooldownKey(spell));
        if (own <= world.now)
            spans.remove(key);          // it was made ready. The next one begins anew, however short it is
        if (ends > world.now)
        {
            slot.cooldownLeft = secondsTo(world, ends);
            slot.cooldownTotal = remember(world, own > shared_ ? key : keyOf(unit.id, SpellId.init), ends, own > shared_);  // the shared one is nobody's own
        }
        return slot;
    }

    /// goesOn: one that ends sooner than it did is the same one, brought closer. The global cooldown never is: a cast that is stopped ends it,
    /// and the next may be shorter.
    private float remember(const World world, ulong key, Tick ends, bool goesOn = true)
    {
        const known = key in spans;
        if (goesOn && known && ends < known.ends && known.ends > world.now)
            spans[key] = Span(ends, known.total);
        else if (!known || known.ends != ends)
            spans[key] = Span(ends, (ends - world.now).count);
        return spans[key].total / float(ticksPerSecond);
    }

    private static float secondsTo(const World world, Tick moment)
    {
        return (moment - world.now).count / float(ticksPerSecond);
    }
}
