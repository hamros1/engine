/// The rows of worlds that players build themselves: what can be placed, what of it nobody walks through, and how much there may be.
module engine.game.worldrows;

import engine.core.ids : Id;
import engine.core.math : Vec3;
import engine.core.table : Key, MaxLength, Numbered, Ref, Table;
import engine.game.mapdata : SolidKind;
import std.conv : text;

alias ThingId = Id!"world thing";
alias MoodId = Id!"world mood";

/// The groups of the window from which one picks.
enum ThingGroup : ubyte { frame, home, nature, shrine, machine, strange }

/// `world_` and the name of its row is the name of its shape in `thing_pieces`. Its own space begins in the middle of its floor.
@Table("world_things") struct WorldThingDef
{
    @Key ThingId id;
    ThingGroup group;
    Vec3 size;                              /// about it goes the box that has this size, for snapping to edges and for choosing
    bool passes;                            /// one walks through it from the beginning. Whoever places it can change that only if it has solids
    bool letsSightThrough;
}

/// What nobody walks through of a thing, in its own space. As `map_solids`.
@Table("world_solids") struct WorldSolidDef
{
    @Key @Numbered uint id;
    @Ref!WorldThingDef ThingId thing;
    SolidKind kind;
    Vec3 centre;                            /// of its floor
    Vec3 size;
    float turn = 0;
}

/// The name of its row says which. How it looks is for whoever draws it.
@Table("world_moods") struct WorldMoodDef
{
    @Key MoodId id;
}

/// One row.
@Table("world_rules") struct WorldRulesDef
{
    @Key uint id;
    uint pieces;                            /// in one world at the most
    uint steps;                             /// that one can undo
    uint blueprints;                        /// of one person
    uint changes;                           /// by one person in a second. A group counts as one
    uint solid;                             /// how much solid there may be: triangles, each counted once in every cell of 4 yards that its box touches
    uint solidInCell;                       /// and in one cell
    uint remembered;                        /// pieces that guests took away and the owner can bring back
    ushort smallest, largest;               /// hundredths of its own size
    ubyte colours;                          /// of each mood
    Vec3 low, high;                         /// the space. No piece has its middle outside, and whoever leaves it stands at the door again
    uint saveMs;                            /// so long at the most is a change only in memory
    uint emptyMs;                           /// a world where nobody is any more goes on for so long
}

struct WorldTables
{
    WorldThingDef[] things;
    WorldSolidDef[] solids;
    WorldMoodDef[] moods;
    WorldRulesDef[] rules;

    /// Null, or what is wrong with the rows.
    string problem() const @safe
    {
        import std.algorithm : canFind;

        if (rules.length != 1 || !moods.length || !things.length)
            return "worlds need one row of rules, a mood and a thing";
        const rule = &rules[0];
        if (!rule.pieces || rule.pieces > ushort.max || !rule.smallest || rule.smallest > rule.largest || !rule.colours || !rule.changes || !rule.steps || !rule.solid || !rule.solidInCell)
            return "a limit of world_rules is missing";
        if (rule.low.x >= rule.high.x || rule.low.y >= rule.high.y || rule.low.z >= rule.high.z)
            return "the space of world_rules is empty";
        foreach (ref thing; things)
            if (!thing.passes && !solids.canFind!((ref const row) => row.thing == thing.id))
                return text("thing ", thing.id.value, " has no solids, so it must be one that passes");
        return null;
    }
}
