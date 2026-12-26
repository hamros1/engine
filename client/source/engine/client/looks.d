/// The rows that say how the game's things look and what they are called on the screens.
module engine.client.looks;

import engine.client.bookrows : BookRows;
import engine.client.sounds : SoundDef, SoundId;
import engine.client.deedrows : DeedRows;
import engine.client.errandrows : ErrandRows;
import engine.client.goods.rows : GoodsRows;
import engine.client.levelrows : LevelTextDef;
import engine.client.talkwindow : TalkTextDef;
import engine.game.talks : TalkId;
import engine.client.tooltips : DispelTypeDef, DispelTypeId, SpellTextDef, TooltipTextDef;
import engine.client.view.kits : VisualKitDef;
import engine.client.view.motions : Motion;
import engine.core.math : Vec4;
import engine.core.table : Key, MaxLength, Numbered, Optional, Ref, Table;
import engine.game.defs;
import engine.game.encounter : EncounterPhaseDef;
import engine.game.events : CastFailure, Outcome;
import engine.game.missionforms : MissionFormDef;
import engine.ui.defs : ColourDef, ColourId;
import engine.uimodel.views : SidesLook, ToothShape, Warning;

@Table("spell_looks") struct SpellLookDef
{
    @Key @Numbered uint id;
    @Ref!SpellDef SpellId spell;
    @MaxLength(40) string title;
    @MaxLength(80) string picture;
    @Optional @Ref!ColourDef ColourId border;
    ubyte importance;     /// the highest is shown large, on the frame and over the head. 0: never. Ours
    Warning warning;      /// its aura puts panels beside the body of a class with sides. Ours
    bool shout;           /// the title of its aura stands across the screen of the two when it begins, and breaks with it. Not for whom a card says that they are held. Ours
    ubyte marks;          /// its stacks stand as so many marks on the frame, or all of them for as long as it lasts. Ours
    bool showsLeft;       /// its button shows how long its aura of the player still lasts on the target. Ours
    Tracked tracked;      /// a mark at the enemy's frame, dark from the moment one sees it used until it is ready again. Ours
    @MaxLength(60) string gain, price;      /// of a nature, spirit or vow, for its window: what one gets and what one pays, against whoever has none. One line each. Ours
    @MaxLength(26) string brief;            /// of a vow: what it asks for, beside its name. Ours
    @MaxLength(60) string gainElse, priceElse, noUse;   /// of a spirit, where it does something else for a spec, and why it can do nothing for one. Ours
}

/// What fights are traded with. One of each for a class at most.
enum Tracked : ubyte { no, wayOut, shield, setup }

/// A kind of control whose next one is shorter.
@Table("diminishing_looks") struct DiminishingLookDef
{
    @Key @Numbered uint id;
    @Ref!DiminishingGroupDef DiminishingId group;
    @MaxLength(80) string picture;
}

@Table("class_looks") struct ClassLookDef
{
    @Key @Numbered uint id;
    @Ref!ClassDef ClassId class_;
    @MaxLength(40) string title;
    @MaxLength(90) string says;                 /// what it does in one line, where one chooses it. Ours
    Motion pose;                                /// what its body does there, and at which share of that it stays for a moment. Ours
    float poseAt = 0;
    /// On the body: one level for each point of its power, and one for each quarter of the other that health lost fills.
    @Optional @Ref!VisualKitDef uint powerKit, secondaryKit;
    Motion stance;              /// idle: only a ready weapon while it attacks
    @Optional @Ref!ColourDef ColourId colour;   /// of its health: on every frame, and on the plate of an enemy. Ours
    @Optional @Ref!ColourDef ColourId glow;     /// of its buttons that light up, but for the ultimate. Ours
    SidesLook sides;            /// beside the player's own body, for the class's power. Ours
    @Optional @Ref!VisualKitDef uint airJumpKit;        /// what its foot finds in the air on a second jump. Ours
    @Optional @Ref!SoundDef SoundId airJumpSound;
}

@Table("power_looks") struct PowerLookDef
{
    @Key @Numbered uint id;
    Power power;
    @Ref!ColourDef ColourId colour;
    @MaxLength(80) string lacking;
}

/// How a kind of attack looks on the ring of whoever learns. Ours.
@Table("kind_looks") struct KindLookDef
{
    @Key @Numbered uint id;
    @Ref!LessonKindDef LessonKindId kind;
    ToothShape shape;
    @Ref!ColourDef ColourId colour;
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

/// A whole choice that is ready to take, named by what it does. Ours.
@Table("builds") struct BuildDef
{
    @Key @Numbered uint id;
    @Ref!ClassDef ClassId class_;
    @MaxLength(24) string title;
    @Ref!TalentDef @MaxLength(8) TalentId[] talents;
}

/// The rows of spells, and where the first one of each spell is: that is asked for each aura and each button in every picture.
struct SpellLooks
{
    const(SpellLookDef)[] rows;
    private size_t[SpellId] at;

    alias rows this;

    this(const(SpellLookDef)[] rows) @safe
    {
        this.rows = rows;
        foreach (i, ref row; rows)
            if (row.spell !in at)
                at[row.spell] = i;
    }
}

struct Looks
{
    SpellLooks spells;
    const(ClassLookDef)[] classes;
    const(PowerLookDef)[] powers;
    const(FailureTextDef)[] failures;
    const(OutcomeTextDef)[] outcomes;
    const(ColourDef)[] colours;
    const(DispelTypeDef)[] dispelTypes;
    const(SpellTextDef)[] spellTexts;
    const(TooltipTextDef)[] tooltipTexts;
    const(DiminishingLookDef)[] diminishing;
    const(KindLookDef)[] kinds;
    const(EncounterPhaseDef)[] phases;      /// where the bar of a creature has its notches
    const(TalkTextDef)[] talks;
    ErrandRows errands;
    const(ClassId)[] practised;     /// whom the computer plays too
    BookRows book;
    GoodsRows goods;
    DeedRows deeds;
    const(MissionFormDef)[] forms;          /// in which of them a creature shows itself its passive says
    const(LevelTextDef)[] levels;
    const(BuildDef)[] builds;

@safe:

    /// Whether people are asked to play this one: our own. A set without any has WoW's.
    bool isOffered(const Tables tables, ClassId id) const
    {
        import std.algorithm : any, canFind;
        return practised.length ? practised.canFind(id) : !tables.creatures.any!((ref const row) => row.class_ == id);
    }

    /// Null for a spell that is not shown.
    const(SpellLookDef)* spell(SpellId id) const return
    {
        const found = id in spells.at;
        return found ? &spells.rows[*found] : null;
    }

    /// The colour of a class: in it its buttons light up. Without one of its own it is another.
    Vec4 glowOf(ClassId class_, Vec4 otherwise = Vec4(1, 1, 1, 1)) const
    {
        foreach (ref row; classes)
            if (row.class_ == class_ && row.glow)
                return colours[row.glow.value - 1].value;
        return otherwise;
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

    /// What tells a class from the others. One without a colour of its own has the other one.
    Vec4 colourOf(ClassId class_, Vec4 other) const
    {
        foreach (ref row; classes)
            if (row.class_ == class_ && row.colour)
                return colours[row.colour.value - 1].value;
        return other;
    }

    ref const(TalkTextDef) talk(TalkId talk) const return
    {
        foreach (i, ref row; talks)
            if (row.talk == talk)
                return talks[i];
        throw new Exception("there is no text for something that a person says");
    }

    ref const(PowerLookDef) lookOf(Power power) const return
    {
        foreach (i, ref row; powers)
            if (row.power == power)
                return powers[i];
        throw new Exception("there is no row in power_looks for a power");
    }
}
