/// What can be forged: a shape in a material, with two colours, a sign and a name. It changes no number of a fight. docs/PLANS.md, section 65.
module engine.game.forging;

import engine.core.ids : Id;
import engine.core.math : Vec3;
import engine.core.table : Key, MaxLength, Numbered, Optional, Ref, Table;
import engine.game.deeds : FormRewardDef, FormStanding, Gives, has;
import engine.game.itemdefs : ItemDef, ItemId, QualityDef;
import engine.game.looks : LookDef, LookId;
import engine.game.talks : MissionDef, MissionId;

alias ShapeId = Id!"forge shape";
alias MaterialId = Id!"forge material";
alias ColourId = Id!"forge colour";
alias SignId = Id!"forge sign";

@Table("forge_shapes") struct ForgeShapeDef
{
    @Key ShapeId id;
    @Ref!ItemDef ItemId item;                   /// the kind of all pieces of this shape. It has no look of its own
    @MaxLength(24) string title;
}

/// Known for good and never used up. By everybody, or to whoever has done this mission, or by form_rewards.
@Table("forge_materials") struct ForgeMaterialDef
{
    @Key MaterialId id;
    @MaxLength(24) string title;
    bool everybody;
    @Optional @Ref!MissionDef MissionId mission;
    @MaxLength(80) string lesson;               /// how one learns it, for whoever has not
    @MaxLength(64) string picture;              /// in the window of the forge
}

/// Also for dyeing: any clothes with areas for them can have these.
@Table("forge_colours") struct ForgeColourDef
{
    @Key ColourId id;
    @MaxLength(24) string title;
    Vec3 value;                                 /// red, green and blue as on the screen, 0 to 1
}

@Table("forge_signs") struct ForgeSignDef
{
    @Key SignId id;
    @MaxLength(24) string title;
    @MaxLength(64) string picture;              /// in the window of the forge
}

/// How a shape looks in a material.
@Table("forge_looks") struct ForgeLookDef
{
    @Key @Numbered uint id;
    @Ref!ForgeShapeDef ShapeId shape;
    @Ref!ForgeMaterialDef MaterialId material;
    @Ref!LookDef LookId look;
}

@Table("forge_rules") struct ForgeRulesDef
{
    @Key uint id;
    ubyte most;                                 /// so many forged pieces for each person
    ubyte shortestName, longestName;            /// in letters. Spaces count for the longest
}

struct ForgeTables
{
    ForgeShapeDef[] shapes;
    ForgeMaterialDef[] materials;
    ForgeColourDef[] colours;
    ForgeSignDef[] signs;
    ForgeLookDef[] looks;
    ForgeRulesDef[] rules;
    // only because the others name their rows
    ItemDef[] items;
    QualityDef[] qualities;
    LookDef[] allLooks;
    MissionDef[] missions;
}

/// What somebody chooses. All of it, whenever a piece is forged or made anew.
struct Design
{
    ShapeId shape;
    MaterialId material;
    ColourId cloth, edge;
    SignId sign;                                /// or none
    string name;                                /// empty: an administrator took it away, and it is called after its shape
}

/// What this person may forge with. It follows from what they have done, so nothing more is saved, and whoever did it before there was a forge knows it too.
MaterialId[] materialsOf(const ForgeMaterialDef[] materials, const FormRewardDef[] rewards, const FormStanding[] forms, const MissionId[] done) pure nothrow @safe
{
    import std.algorithm : canFind;

    MaterialId[] all;
    foreach (ref row; materials)
        if (row.everybody || row.mission && done.canFind(row.mission) || rewards.has(forms, Gives.material, row.id.value))
            all ~= row.id;
    return all;
}
