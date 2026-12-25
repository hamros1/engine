/// The tables of how the game looks.
module engine.apps.studio.tables;

import engine.game.encounter : EncounterMoveDef, EncounterPhaseDef, EncounterRageDef;
import engine.game.helpers : EncounterHelperDef;
import engine.game.practice : PracticeDef, PracticeMoveDef;
import engine.assets.content : Content;
import engine.client.bookrows : CategoryLookDef, SpellCategoryDef, SpellComboDef;
import engine.client.input.bindings : BindingDef, CommandDef;
import engine.client.tooltips;
import engine.client.looks : BuildDef, ClassLookDef, DiminishingLookDef, FailureTextDef, KindLookDef, OutcomeTextDef, PowerLookDef, SpellLookDef;
import engine.client.sounds : ArmourSoundDef, EventSoundDef, FizzleSoundDef, SoundDef, SoundFileDef, SoundGroupDef, SpellSoundDef, WeaponSoundDef;
import engine.client.view.bearing : ClassBearingDef;
import engine.client.view.bodies : BodyChangeDef;
import engine.client.chat.rows : ChatCommandDef, ChatKindDef, DuelTextDef, MapLookDef, SocialTextDef;
import engine.client.goods.rows : GoodsRows, ItemAnswerTextDef, ItemLookDef, ItemThoughtDef, QualityLookDef, ShimmerDef;
import engine.client.forge.scene : ForgeSceneDef;
import engine.client.deedrows : DeedTextDef, TitleDef, VowSignDef, WinnerWallDef;
import engine.client.errandrows : GoalTextDef, LookTradeDef, MissionTextDef, ObjectPaperDef, OptionTextDef, PaperPlaceDef, WayPointDef;
import engine.client.levelrows : LevelTextDef;
import engine.client.talkwindow : TalkTextDef;
import engine.client.view.carrying : LookShapeDef;
import engine.client.view.clothing : ClothesDef, ClothesSignDef, garmentsOf;
import engine.client.view.marks : MarkDef;
import engine.client.view.shadows : ShadowDef;
import engine.client.view.signs : SignDef;
import engine.client.view.motions : MotionDef;
import engine.client.view.finish : FinishDef;
import engine.client.view.crowd : CrowdDef;
import engine.client.view.kits : ArtStyleDef, ZoneLookDef;
import engine.client.view.visuals : VisualTables, SpellVisualDef, VisualKitDef, KitEffectDef;
import engine.client.view.stage : BodyStrainDef, HitReactionDef, SpellMotionDef, WeaponMotionDef;
import engine.core.table : Key, MaxLength, Numbered, Ref, Table;
import engine.formats.armour : Slot;
import engine.game.defs;
import engine.game.forging;
import engine.game.itemdefs : ItemDef, QualityDef;
import engine.game.mapdata : MapDef;
import engine.game.looks : LookDef;
import engine.game.mission : MissionGoalDef, MissionStageDef;
import engine.game.objectdefs : ObjectDef;
import engine.game.missionforms : MissionFormDef;
import engine.game.people : PersonDef;
import engine.game.talentdefs : TalentDef, TalentRowDef;
import engine.game.talks : ConditionDef, MissionDef, TalkDef, TalkOptionDef;
import engine.ui.defs : ColourDef, TextStyleDef, WidgetDef;
import engine.uimodel.views : barPlaces, firstBar;

/// One thing that an outfit consists of, by its number in WoW.
@Table("outfits") struct OutfitDef
{
    @Key @Numbered uint id;
    @MaxLength(16) string outfit;
    @Ref!ClassDef ClassId class_;
    Slot slot;
    uint item;
}

@Table("bars") struct BarDef
{
    @Key @Numbered uint id;
    @Ref!ClassDef ClassId class_;
    ubyte place;                    /// from 1. 13 is the first of the second row
    @Ref!SpellDef SpellId spell;
}

struct LookTables
{
    MotionDef[] motions;
    OutfitDef[] outfits;
    BarDef[] bars;
    PracticeDef[] practice;
    PracticeMoveDef[] practiceMoves;
    EncounterPhaseDef[] encounterPhases;
    EncounterMoveDef[] encounterMoves;
    EncounterRageDef[] encounterRages;
    EncounterHelperDef[] encounterHelpers;
    WeaponMotionDef[] weaponMotions;
    SpellMotionDef[] spellMotions;
    BodyStrainDef[] bodyStrains;
    HitReactionDef[] hitReactions;
    ClassBearingDef[] classBearings;
    SpellVisualDef[] spellVisuals;
    VisualKitDef[] visualKits;
    KitEffectDef[] kitEffects;
    ZoneLookDef[] zoneLooks;
    ArtStyleDef[] artStyles;
    FinishDef[] finishes;
    CrowdDef[] crowds;
    ShadowDef[] shadows;
    SignDef[] signs;
    TitleDef[] titles;
    VowSignDef[] vowSigns;
    WinnerWallDef[] winnerWalls;
    DeedTextDef[] deedTexts;
    LevelTextDef[] levelTexts;
    CommandDef[] commands;
    BindingDef[] bindings;
    ColourDef[] colours;
    TextStyleDef[] textStyles;
    WidgetDef[] widgets;
    SpellLookDef[] spellLooks;
    SpellCategoryDef[] spellCategories;
    SpellComboDef[] spellCombos;
    CategoryLookDef[] categoryLooks;
    BuildDef[] builds;
    DispelTypeDef[] dispelTypes;
    SpellTextDef[] spellTexts;
    TooltipTextDef[] tooltipTexts;
    ClassLookDef[] classLooks;
    PowerLookDef[] powerLooks;
    DiminishingLookDef[] diminishingLooks;
    KindLookDef[] kindLooks;
    BodyChangeDef[] bodyChanges;
    FailureTextDef[] failureTexts;
    OutcomeTextDef[] outcomeTexts;
    MarkDef[] marks;
    TalkTextDef[] talkTexts;
    OptionTextDef[] optionTexts;
    ObjectPaperDef[] objectPapers;
    WayPointDef[] wayPoints;
    MissionTextDef[] missionTexts;
    GoalTextDef[] goalTexts;
    PaperPlaceDef[] paperPlaces;
    LookShapeDef[] lookShapes;
    ItemLookDef[] itemLooks;
    ItemThoughtDef[] itemThoughts;
    QualityLookDef[] qualityLooks;
    ShimmerDef[] shimmers;
    ItemAnswerTextDef[] itemAnswerTexts;
    ClothesDef[] clothes;
    ClothesSignDef[] clothesSigns;
    ForgeShapeDef[] forgeShapes;
    ForgeMaterialDef[] forgeMaterials;
    ForgeColourDef[] forgeColours;
    ForgeSignDef[] forgeSigns;
    ForgeLookDef[] forgeLooks;
    ForgeRulesDef[] forgeRules;
    ForgeSceneDef[] forgeScenes;
    LookTradeDef[] lookTrades;
    ChatCommandDef[] chatCommands;
    ChatKindDef[] chatKinds;
    SocialTextDef[] socialTexts;
    DuelTextDef[] duelTexts;
    MapLookDef[] mapLooks;
    SoundDef[] sounds;
    SoundFileDef[] soundFiles;
    SoundGroupDef[] soundGroups;
    SpellSoundDef[] spellSounds;
    WeaponSoundDef[] weaponSounds;
    ArmourSoundDef[] armourSounds;
    FizzleSoundDef[] fizzleSounds;
    EventSoundDef[] eventSounds;
    // only because the others name their rows
    ClassDef[] classes;
    SpellDef[] spells;
    SpellTagDef[] tags;
    TalentRowDef[] talentRows;
    TalentDef[] talents;
    DiminishingGroupDef[] diminishingGroups;
    LessonKindDef[] lessonKinds;
    PersonDef[] people;
    TalkDef[] talks;
    ConditionDef[] conditions;
    TalkOptionDef[] talkOptions;
    ObjectDef[] objects;
    MissionDef[] missions;
    MissionStageDef[] missionStages;
    MissionFormDef[] missionForms;
    MissionGoalDef[] missionGoals;
    LookDef[] looks;
    ItemDef[] items;
    QualityDef[] qualities;
    MapDef[] maps;
}

GoodsRows goodsOf(const LookTables looks)
{
    return GoodsRows(looks.items, looks.itemLooks, looks.itemThoughts, looks.qualityLooks, looks.shimmers, looks.itemAnswerTexts, garmentsOf(looks.clothes, looks.clothesSigns, looks.forgeColours.length),
        const ForgeTables(looks.forgeShapes, looks.forgeMaterials, looks.forgeColours, looks.forgeSigns, looks.forgeLooks, looks.forgeRules), looks.forgeScenes);
}

VisualTables visualsOf(const LookTables looks)
{
    return VisualTables(looks.spellVisuals, looks.visualKits, looks.kitEffects, looks.classLooks, looks.zoneLooks, looks.artStyles, looks.colours, looks.finishes, looks.classBearings, looks.crowds);
}

SpellId[barPlaces] barOf(const LookTables looks, ClassId class_)
{
    SpellId[barPlaces] bar;
    foreach (ref row; looks.bars)
        if (row.class_ == class_)
            bar[row.place - 1] = row.spell;
    return bar;
}

/// The rows' names in spells.txt, to show them to the developer.
string[SpellId] spellNamesIn(const Content content, const LookTables looks)
{
    string[SpellId] names;
    foreach (i, name; content.namesIn("spells"))
        names[looks.spells[i].id] = name;
    return names;
}

/// The numbers of a table's rows, by their names.
Id[string] numbersIn(Id)(const Content content, string table)
{
    Id[string] numbers;
    foreach (i, name; content.namesIn(table))
        numbers[name] = Id(cast(uint) i + 1);
    return numbers;
}

unittest // the looks of every set fit the game: each ability on a bar is known to its class and moves it, unless it is meant to be quiet
{
    import engine.game.forms : buttonsOf;
    import engine.game.rules : Rules;
    import engine.game.spirits : isPart;
    import std.algorithm : any, canFind;

    foreach (set; ["wow", "free"])
    {
        const content = Content.named("../..", set);
        const looks = content.load!LookTables;
        const rules = new Rules(content.load!Tables);
        const names = spellNamesIn(content, looks);
        string[] quiet;
        foreach (ref bar; looks.bars)
        {
            assert(bar.place >= 1 && bar.place <= firstBar);
            assert(buttonsOf(rules, bar.class_, 80).canFind(bar.spell));
            if (!looks.spellMotions.canFind!(row => row.spell == bar.spell))
                quiet ~= names[bar.spell];
        }
        const ours = set == "free";
        assert(looks.bars.length == 11 + 9 + (ours ? 13 + 13 + 14 + 15 + 14 + 10 + 13 + 15 + 14 + 15 : 0));
        assert(quiet.length == (ours ? 5 : 3));     // Rush and the healer's Lunge, too: the trail and the blow at its end say it
        size_t active, directional;
        foreach (ref row; rules.tables.classes)
            if (!rules.tables.creatures.canFind!(one => one.class_ == row.id))     // nobody plays those
            foreach (spell; buttonsOf(rules, row.id, 80))
            {
                const bound = rules.directionalSpell(row.id, 80) == spell;
                const onBar = looks.bars.canFind!(bar => bar.class_ == row.id && bar.spell == spell);
                if (!onBar && !bound && rules.tables.talents.any!(one => one.spell == spell && isPart(rules, one.id)))
                    continue;                       // borrowed: only the class that lends it has a place for it
                assert(bound != onBar);
                directional += bound;
                active++;
            }
        assert(directional == (ours ? 10 : 0) && active == looks.bars.length + directional);
    }
}
