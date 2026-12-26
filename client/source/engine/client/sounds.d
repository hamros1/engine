/// Decides what is heard: a list of sounds for what happened. Nothing is played here.
module engine.client.sounds;

import engine.client.held : endsEarly;
import engine.client.view.moves : Moves;
import engine.client.view.stage : noWeapon;
import engine.core.random : Random;
import engine.core.ids : Id;
import engine.core.table : Key, MaxLength, Numbered, Optional, Ref, Table;
import engine.game.defs : Hand, School, SpellDef, SpellFlag, SpellId;
import engine.game.events;
import engine.game.rules : Rules;
import engine.game.unit : UnitId;
import std.sumtype : match;

alias SoundId = Id!"sound";

@Table("sounds") struct SoundDef
{
    @Key @Numbered SoundId id;
    float gain = 1;
    float near = 8, far = 45;       /// yards: full to the first, silent from the second
    bool loops;
    ubyte copies = 3;               /// so many play at once
    float spread = 0;               /// the pitch varies by up to this share
}

@Table("sound_files") struct SoundFileDef
{
    @Key @Numbered uint id;
    @Ref!SoundDef SoundId sound;
    @MaxLength(120) string file;
}

enum SoundGroup : ubyte { general, swing, strike, ownStep, otherStep, rustle }

@Table("sound_groups") struct SoundGroupDef
{
    @Key @Numbered uint id;
    SoundGroup group;
    ubyte limit;                    /// so many of the group play at once; 0: any number
    ubyte ownPriority = 128;
    float ownGain = 1;
}

enum SpellMoment : ubyte { aim, launch, land, state, end }      /// end: its aura is over before its time

@Table("spell_sounds") struct SpellSoundDef
{
    @Key @Numbered uint id;
    @Ref!SpellDef SpellId spell;
    SpellMoment moment;
    @Ref!SoundDef SoundId sound;
}

@Table("weapon_sounds") struct WeaponSoundDef
{
    @Key @Numbered uint id;
    uint kind;                      /// as in weapon_motions
    @Ref!SoundDef SoundId swing, swingCritical;
    @Ref!SoundDef SoundId flesh, fleshCritical, chain, chainCritical, plate, plateCritical, parry;
}

/// What a weapon finds on a body.
enum Struck : ubyte { flesh, chain, plate }

@Table("armour_sounds") struct ArmourSoundDef
{
    @Key @Numbered uint id;
    uint material;                  /// WoW's number
    Struck struck;
    @Optional @Ref!SoundDef SoundId rustle;
}

@Table("fizzle_sounds") struct FizzleSoundDef
{
    @Key @Numbered uint id;
    School school;
    @Ref!SoundDef SoundId sound;
}

enum SoundEvent : ubyte { pressSpell, pressAbility, select, selectFriend, deselect, miss, absorb, hurt, hurtCritical, die, step,
    count, fight, win, lose,      /// with what the banner says
    forge }                     /// one strikes a piece on the anvil

@Table("event_sounds") struct EventSoundDef
{
    @Key @Numbered uint id;
    SoundEvent event;
    @Ref!SoundDef SoundId sound;
}

struct SoundTables
{
    const(SpellSoundDef)[] spells;
    const(WeaponSoundDef)[] weapons;
    const(ArmourSoundDef)[] armour;
    const(FizzleSoundDef)[] fizzles;
    const(EventSoundDef)[] events;
}

/// One thing to play, or to stop.
struct Cue
{
    SoundId sound;                  /// none: whatever this unit casts is quiet from now on
    UnitId at;                      /// none: it has no place, such as the press of a button
    SoundGroup group;
    bool own;                       /// the player did it, or it was done to them
    bool casting;                   /// it loops until the unit stops casting
}

/// What a unit has that can be heard.
struct SoundingBody
{
    uint[Hand.max + 1] weapons = noWeapon;
    uint armour;                    /// WoW's number for the material on the chest
}

final class Sounds
{
    private const Rules rules;
    private const SoundTables tables;
    private const(SoundingBody)[] bodies;       /// by the number of the unit, from 1
    private UnitId own;
    private bool casts;                         /// the player has a cast bar, so the press was heard already
    private Random random;
    Cue[] cues;                                 /// whoever plays them empties it

@safe:

    this(const Rules rules, const SoundTables tables, const SoundingBody[] bodies, UnitId own)
    {
        this.rules = rules;
        this.tables = tables;
        this.bodies = bodies;
        this.own = own;
        random = Random(1);
    }

    /// Somebody came or left.
    void arrange(const Moves moves, const SoundingBody[] bodies, UnitId own)
    {
        this.bodies = bodies;
        this.own = own;
        Cue[] kept;
        foreach (cue; cues)
        {
            const placed = cue.at.value != 0;
            cue.at = moves.now(cue.at);
            if (!placed || cue.at)
                kept ~= cue;
        }
        cues = kept;
    }

    /// Pressed says that the sound of the key came with the key.
    void heard(const GameEvent[] events, bool pressed = false)
    {
        foreach (ref event; events)
            event.match!(
                (const CastStarted cast_) {
                    if (!pressed)
                        press(cast_.caster, cast_.spell);
                    casts |= cast_.caster == own;
                    of(cast_.spell, SpellMoment.aim, cast_.caster, true);
                },
                (const CastLaunched cast_) {
                    if (!pressed && (cast_.caster != own || !casts))
                        press(cast_.caster, cast_.spell);
                    if (!rules.spell(cast_.spell).flags.has(SpellFlag.keepsCast))      // what still sounds is a cast that goes on
                        ended(cast_.caster);
                    of(cast_.spell, SpellMoment.launch, cast_.caster);
                },
                (const SpellTriggered proc) => of(proc.spell, SpellMoment.launch, proc.caster),
                (const CastStopped cast_) {
                    ended(cast_.caster);
                    fizzle(cast_.spell, cast_.caster);
                },
                (const CastFailed failed) {
                    if (failed.caster == own)
                        fizzle(failed.spell, own);
                },
                (const SpellLanded landed) {
                    if (landed.outcome.landed)
                        of(landed.spell, SpellMoment.land, landed.target);
                    else if (landed.caster && landed.outcome == Outcome.parry)
                        parried(landed.caster, Hand.main, landed.target);
                    else if (landed.outcome == Outcome.immune || landed.outcome == Outcome.countered)
                        add(soundOf(SoundEvent.absorb), landed.target);
                },
                (const AuraApplied aura) => of(aura.spell, SpellMoment.state, aura.target),
                (const AuraRemoved aura) {
                    // Whoever has put it there also hears that its time is over: now the enemy is back
                    if (endsEarly(rules, aura) || aura.caster == own && aura.reason == AuraEnd.expired)
                        of(aura.spell, SpellMoment.end, aura.target);
                },
                (const UnitDied died) {
                    ended(died.unit);
                    add(soundOf(SoundEvent.die), died.unit);
                },
                (const _) {},
            );
    }

    /// The weapon goes through the air. A miss and a dodge have a sound of their own when they show.
    void swung(const ref Damaged blow)
    {
        if (blow.outcome == Outcome.miss || blow.outcome == Outcome.dodge)
            return;
        const weapon = weaponOf(blow.source, blow.hand);
        add(blow.outcome == Outcome.critical ? weapon.swingCritical : weapon.swing, blow.source, SoundGroup.swing, concerns(blow));
    }

    /// The result of an auto attack is shown. UnitCombat_C.cpp, PlayVictimWorldFeedback and what goes before it.
    void shown(const ref Damaged blow)
    {
        if (!blow.source || blow.spell || blow.periodic)
            return;
        const nothingLeft = blow.outcome.landed && blow.amount + blow.overkill == 0;
        if (blow.outcome == Outcome.parry)
            parried(blow.source, blow.hand, blow.target);
        else if (blow.outcome == Outcome.immune || nothingLeft)
            add(soundOf(SoundEvent.absorb), blow.target);
        if (blow.outcome == Outcome.miss || blow.outcome == Outcome.dodge || nothingLeft)
            add(soundOf(SoundEvent.miss), blow.source, SoundGroup.general, concerns(blow));
        if (!blow.outcome.landed || nothingLeft)
            return;
        const critical = blow.outcome == Outcome.critical;
        add(strikeOf(weaponOf(blow.source, blow.hand), armourOf(blow.target).struck, critical), blow.target, SoundGroup.strike, concerns(blow));
        enum uint oftenHurt = 60;               // in a hundred, UnitSound_C.cpp:21
        if (critical || random.below(101) <= oftenHurt)
            add(soundOf(critical ? SoundEvent.hurtCritical : SoundEvent.hurt), blow.target);
    }

    /// A foot came down. Whoever sneaks must not be told of. With: what else is heard of a step of this class.
    void stepped(UnitId unit, SoundId with_ = SoundId.init)
    {
        add(with_, unit, unit == own ? SoundGroup.ownStep : SoundGroup.otherStep, unit == own);
        add(armourOf(unit).rustle, unit, SoundGroup.rustle, unit == own);
        add(soundOf(SoundEvent.step), unit, unit == own ? SoundGroup.ownStep : SoundGroup.otherStep, unit == own);
    }

    /// A second jump, off whatever its foot finds in the air.
    void jumped(UnitId unit, SoundId sound)
    {
        add(sound, unit, SoundGroup.general, unit == own);
    }

    /// The player has another target, or none.
    void selected(bool somebody, bool hostile)
    {
        add(soundOf(!somebody ? SoundEvent.deselect : hostile ? SoundEvent.select : SoundEvent.selectFriend), UnitId.init);
    }

    /// With the words across the whole screen.
    void said(SoundEvent event) { add(soundOf(event), UnitId.init); }

    void press(UnitId caster, SpellId spell)
    {
        if (caster == own)
            add(soundOf(rules.spell(spell).schools.has(School.physical) ? SoundEvent.pressAbility : SoundEvent.pressSpell), UnitId.init);
    }

    void ended(UnitId caster)
    {
        if (caster == own)
            casts = false;
        Cue quiet = {at: caster};
        cues ~= quiet;
    }

    private void of(SpellId spell, SpellMoment moment, UnitId at, bool casting = false)
    {
        foreach (ref row; tables.spells)
            if (row.spell == spell && row.moment == moment)
                cues ~= Cue(row.sound, at, SoundGroup.general, at == own, casting);
    }

    private void fizzle(SpellId spell, UnitId at)
    {
        foreach (school; 0 .. School.max + 1)
            if (rules.spell(spell).schools.has(cast(School) school))
            {
                foreach (ref row; tables.fizzles)
                    if (row.school == school)
                        add(row.sound, at);
                return;
            }
    }

    private void parried(UnitId source, Hand hand, UnitId target)
    {
        add(weaponOf(source, hand).parry, target, SoundGroup.strike, source == own || target == own);
    }

    private void add(SoundId sound, UnitId at, SoundGroup group = SoundGroup.general, bool isOwn = false)
    {
        if (sound)
            cues ~= Cue(sound, at, group, isOwn);
    }

    private bool concerns(const ref Damaged blow) const
    {
        return blow.source == own || blow.target == own;
    }

    private static SoundId strikeOf(const WeaponSoundDef weapon, Struck struck, bool critical)
    {
        final switch (struck)
        {
        case Struck.flesh: return critical ? weapon.fleshCritical : weapon.flesh;
        case Struck.chain: return critical ? weapon.chainCritical : weapon.chain;
        case Struck.plate: return critical ? weapon.plateCritical : weapon.plate;
        }
    }

    private WeaponSoundDef weaponOf(UnitId unit, Hand hand) const
    {
        foreach (ref row; tables.weapons)
            if (row.kind == bodies[unit.value - 1].weapons[hand])
                return row;
        throw new Exception("no row in weapon_sounds for this kind of weapon");
    }

    /// Bare skin for a material that is not in the table, such as that of a shirt.
    private ArmourSoundDef armourOf(UnitId unit) const
    {
        foreach (ref row; tables.armour)
            if (row.material == bodies[unit.value - 1].armour)
                return row;
        return ArmourSoundDef.init;
    }

    private SoundId soundOf(SoundEvent event) const
    {
        foreach (ref row; tables.events)
            if (row.event == event)
                return row.sound;
        return SoundId.init;
    }
}
