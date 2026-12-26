module engine.client.view.kits;

import engine.client.looks : ClassLookDef;
import engine.client.view.bearing : ClassBearingDef;
import engine.client.view.crowd : CrowdDef;
import engine.client.view.finish : FinishDef;
import engine.client.view.motions : Motion;
import engine.core.math : Vec3;
import engine.core.table : Key, Numbered, Optional, Ref, Table;
import engine.game.defs : ClassDef, ClassId, SpellDef, SpellId;
import engine.scene.frame : ArtStyle;
import engine.ui.defs : ColourDef;

@Table("spell_visuals") struct SpellVisualDef
{
    @Key @Numbered uint id;
    @Ref!SpellDef SpellId spell;
    @Optional @Ref!VisualKitDef uint aim, launch, impact, flight, state, tick, stateEnd, broken, interrupt, ground;
    @Optional @Ref!VisualKitDef uint stopped;   /// on whoever stopped the blow with a defence
    @Optional @Ref!VisualKitDef uint swarm;     /// each of several missiles from one launch
    @Optional @Ref!VisualKitDef uint leech;     /// from whoever was hit to whom an aura of this spell heals for it
    @Optional @Ref!SpellDef SpellId without;    /// the state shows only while its unit does not have this aura
}

@Table("visual_kits") struct VisualKitDef
{
    @Key uint id;
    uint swingMs, holdMs;
    bool atSwing;
    uint freezeMs, shakeMs;
    float shakeYards = 0, shakeHz = 0;
    float criticalSize = 1, criticalLight = 1;
    float leapYards = 0;        /// on launch: how high the body rises over its path. Only a picture
    float hoverYards = 0;       /// of a state: how high the body floats meanwhile, or how deep it is pressed in. Only a picture
    float hoverSpeed = 0;       /// yards a second to there and back. 0: a calm 2.5, ours
    bool still;                 /// of a state: the body stays as it was when it began. Only a picture
    float closer = 0;           /// aim: by how many percent the camera of whoever casts comes nearer until the end
    float widen = 0;            /// degrees that the view of the two widens at once, and is back after widenMs
    uint widenMs;
    uint blackMs;               /// an impact frame: black world, white fighters
    uint openBlackMs;           /// the same, only for a critical hit
    uint openCutMs;             /// after that black frame the world is cut in two for so long
    @Optional @Ref!ArtStyleDef uint cutStyle;   /// what is behind it
    bool forAll;                /// everybody who fights there feels its shaking and its black frame, not only the two
}

enum Kind { glow, ray, flash, fragments, trail, sweep, crystal, spikes, tendrils, plates, whip,
    rays,                                                               /// light that breaks out of a body to all sides
    lash, drill,                                                        /// both forearms are this instead of what they carry

    rocks, smoke, flames, cracks, wave, orb, bolts,                     /// these are in matter.d
    passing, maw, torn, sky, shade, turning, broken, split, cocoon,     /// each belongs to one ability alone: signatures.d
    slumber, gullet, outage, boulder,                                   /// closes round somebody who is lost: captures.d
    afterimage, falling,

    jet, stilt, charm, gust,                                            /// what a foot finds in the air: footing.d
    beast,                                                              /// runs over the ground after somebody: beast.d
    realm,                                                              /// the world in another style: realms.d
    current,                                                            /// the lines of a nature, in the colour of the class: currents.d
    blade, fan, sparks, scar }                                          /// a blade of light and what it does: bladelight.d
bool isLimb(Kind kind) pure nothrow @nogc @safe { return kind == Kind.lash || kind == Kind.drill; }
bool isCapture(Kind kind) pure nothrow @nogc @safe { return kind >= Kind.slumber && kind <= Kind.boulder; }

enum Point { chest, mainArm, mainBlade, mainHand, feet, offHand, lowerBack, shoulders, forearms, head }

@Table("kit_effects") struct KitEffectDef
{
    @Key @Numbered uint id;
    @Ref!VisualKitDef uint kit;
    Kind kind;
    Point point;
    Vec3 colour, edgeColour;    /// RGB bytes
    float startSize = 0, endSize = 0;
    uint durationMs, darkMs, count, riseMs, fallMs;
    float trailLength = 0, pulseLight = 1, pulseSize = 1;
    float clearance = 0, travel = 0, relief = 0;
    ubyte minStacks;
    bool ragged;
    float speed = 0, spread = 0, length = 0, width = 0;     /// of a lasting glow or blade: speed is beats a second. Of what a leech sends: yards
    float lights = 0;           /// so many yards around it are lit in the colour of its edge. 0: none
    @Optional @Ref!ArtStyleDef uint style;                            /// of a realm
}

/// How a realm draws the world. Colours are RGB bytes.
@Table("art_styles") struct ArtStyleDef
{
    @Key uint id;
    Vec3 ground, groundShade, line, wall, wallShade, skyLow, skyHigh, glow;

    ArtStyle style() const pure nothrow @nogc @safe
    {
        enum byte_ = 1 / 255f;
        return ArtStyle(ground * byte_, groundShade * byte_, line * byte_, wall * byte_, wallShade * byte_, skyLow * byte_, skyHigh * byte_, glow * byte_);
    }
}

/// How a place on the ground looks beyond its edge, which says whose it is.
@Table("zone_looks") struct ZoneLookDef
{
    @Key @Numbered uint id;
    @Ref!SpellDef SpellId spell;
    Vec3 colour;                /// RGB bytes
    ubyte walls;                /// rising from the ground, one inside the other. The last stands on the edge
    float height = 0;
}

struct VisualTables
{
    const(SpellVisualDef)[] spells;
    const(VisualKitDef)[] kits;
    const(KitEffectDef)[] effects;
    const(ClassLookDef)[] classes;
    const(ZoneLookDef)[] zones;
    const(ArtStyleDef)[] styles;
    const(ColourDef)[] colours;
    const(FinishDef)[] finishes;
    const(ClassBearingDef)[] bearings;
    const(CrowdDef)[] crowds;
    private const(SpellVisualDef*)[SpellId] ofSpell;
    private const(VisualKitDef*)[uint] ofKit;
    private const(KitEffectDef*)[][uint] rows;

    this(const SpellVisualDef[] spells, const VisualKitDef[] kits, const KitEffectDef[] effects, const ClassLookDef[] classes, const ZoneLookDef[] zones,
        const ArtStyleDef[] styles, const ColourDef[] colours, const FinishDef[] finishes, const ClassBearingDef[] bearings, const CrowdDef[] crowds)
    {
        this.spells = spells;
        this.kits = kits;
        this.effects = effects;
        this.classes = classes;
        this.zones = zones;
        this.styles = styles;
        this.colours = colours;
        this.finishes = finishes;
        this.bearings = bearings;
        this.crowds = crowds;
        const(SpellVisualDef)*[SpellId] bySpell;
        foreach_reverse (ref row; spells)       // the first one counts
            bySpell[row.spell] = &row;
        const(VisualKitDef)*[uint] byKit;
        foreach (ref row; kits)
            byKit[row.id] = &row;
        ofSpell = bySpell;
        ofKit = byKit;
        foreach (ref row; effects)
            rows[row.kit] ~= &row;
    }

    /// What a kit shows, in the order of the rows.
    const(KitEffectDef*)[] of(uint kit) const
    {
        const all = kit in rows;
        return all ? *all : null;
    }

    ClassLookDef look(ClassId class_) const
    {
        foreach (ref row; classes)
            if (row.class_ == class_)
                return row;
        return ClassLookDef.init;
    }

    /// The colour of a class, that of its buttons when they light up.
    Vec3 tint(ClassId class_) const
    {
        const id = look(class_).glow;
        if (!id)
            return Vec3(1, 1, 1);
        const value = colours[id.value - 1].value;
        return Vec3(value.x, value.y, value.z);
    }

    ArtStyle style(uint id) const
    {
        foreach (ref row; styles)
            if (row.id == id)
                return row.style;
        return ArtStyle.init;
    }

    ZoneLookDef zone(SpellId spell) const
    {
        foreach (ref row; zones)
            if (row.spell == spell)
                return row;
        return ZoneLookDef.init;
    }

    SpellVisualDef find(SpellId spell) const
    {
        const row = spell in ofSpell;
        return row ? **row : SpellVisualDef.init;
    }

    VisualKitDef kit(uint id) const
    {
        const row = id in ofKit;
        return row ? **row : VisualKitDef.init;
    }
}
