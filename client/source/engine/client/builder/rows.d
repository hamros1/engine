/// The rows of how building looks and which key does what in it. What the things are is in engine.game.worldrows.
module engine.client.builder.rows;

import engine.core.input : Key;
import engine.core.math : Vec3;
import engine.core.table : MaxLength, Numbered, Ref, Table;
import row = engine.core.table;
import engine.game.worldrows : MoodId, ThingId, WorldMoodDef, WorldRulesDef, WorldSolidDef, WorldTables, WorldThingDef;

/// How a thing of world_things looks, and what it is called in the window.
@Table("world_thing_looks") struct WorldThingLookDef
{
    @(row.Key) @Numbered uint id;
    @Ref!WorldThingDef ThingId thing;
    @MaxLength(32) string title;
    @MaxLength(32) string shape;        /// in thing_pieces
    ubyte colour;                       /// that it has at first, from 1
    float every;                        /// yards from one to the next in a line. No more than its length: they stand edge to edge
    @(row.Optional) @Ref!WorldThingDef ThingId joint;       /// what stands in each joint of such a line, as high as it is
}

/// What a stroke of ink is. One row.
@Table("world_strokes") struct WorldStrokeDef
{
    @(row.Key) @Numbered uint id;
    float brush, narrowest, widest;     /// yards across
    float closes;                       /// so near its beginning a stroke is a ring
    uint ringShare;                     /// so many hundredths larger or smaller the things of a ring may be
    uint leastRing;                     /// so many things at least
    float step;                         /// yards up or down at which a line ends
    float wheel;                        /// yards that one step of the wheel puts between two
    float farthest;                     /// yards between two at the most
    uint jointOver;                     /// hundredths that a joint is higher than what it joins
    uint eachMs, allMs;                 /// how long one thing rises, and a whole stroke
}

@Table("world_mood_looks") struct WorldMoodLookDef
{
    @(row.Key) @Numbered uint id;
    @Ref!WorldMoodDef MoodId mood;
    @MaxLength(24) string title;
    @MaxLength(24) string daylight;     /// its sky and light, and what drifts in the air: the name of a row in both
}

/// Each mood has the same twelve places in the same order, dark wood first, so that a world keeps its sense when its mood changes. After them comes the
/// colour of what glows, which nobody chooses.
@Table("mood_colours") struct MoodColourDef
{
    @(row.Key) @Numbered uint id;
    @Ref!WorldMoodDef MoodId mood;
    ubyte place;                        /// from 1
    @MaxLength(24) string title;
    Vec3 colour;
}

/// What a key does while one builds. The first ones last as long as it is held.
enum Act : ubyte
{
    forward, back, left, right, up, down, fast,
    move, turn, size, quarter, copy, remove, undo, redo, grid, edges, solid, look, window, leave,
}

/// Only while one builds, and all of them stand on the screen.
@Table("build_keys") struct BuildKeyDef
{
    @(row.Key) @Numbered uint id;
    Act does;
    Key key;
    bool control;
    @MaxLength(20) string mouse;        /// instead of a key: what one does with the mouse, only to be read
    @MaxLength(32) string title;        /// none: it stands in the line before
}

struct BuildRows
{
    WorldThingDef[] things;
    WorldSolidDef[] solids;
    WorldMoodDef[] moods;
    WorldRulesDef[] rules;
    WorldThingLookDef[] thingLooks;
    WorldMoodLookDef[] moodLooks;
    MoodColourDef[] colours;
    WorldStrokeDef[] strokes;
    BuildKeyDef[] keys;

    /// Those that the server knows too.
    const(WorldTables) world() const { return const WorldTables(things, solids, moods, rules); }
}
