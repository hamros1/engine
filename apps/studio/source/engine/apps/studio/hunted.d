/// Whoever a mission sets on its players, fought here in one of its forms. The server runs the same in errand.d.
module engine.apps.studio.hunted;

import engine.apps.studio.tables : LookTables;
import engine.assets.content : Content;
import engine.client.view.fighter : Side;
import engine.core.math : Vec3;
import engine.core.random : Random;
import engine.game.defs : ClassId, SpellId;
import engine.game.encounter : Encounter;
import engine.game.helpers : EncounterHelperDef, Helpers;
import engine.game.minds : mindOf;
import engine.game.mission : Task;
import engine.game.missionforms : MissionFormDef;
import engine.game.missionrows : MissionTables;
import engine.game.partner : Partner;
import engine.game.unit : Body, UnitId;
import engine.game.world : World;
import std.algorithm : any, find;

struct Hunted
{
    MissionFormDef form;            /// without one there is no mission, only a class
    ClassId class_;
    private SpellId[] byNumber;     /// what so many players give its enemies
    private const(Side)[] bodies;
    private const(LookTables)* looks;
    private Helpers helpers;

    /// By the name of the row in mission_forms, for so many players. Nothing if there is none of this name.
    static Hunted named(const Content content, string name, size_t players, const(Side)[] bodies, const(LookTables)* looks)
    {
        const rows = content.load!MissionTables;
        Hunted found = {bodies: bodies, looks: looks};
        foreach (i, label; content.namesIn("mission_forms"))
            if (label == name)
                found.form = rows.forms[i];
        if (!found)
            return Hunted.init;
        foreach (ref row; rows.units)
            if (row.mission == found.form.mission && row.side && row.task == Task.fight)
                found.class_ = rows.people.find!((ref const person) => person.id == row.person)[0].class_;
        foreach (ref row; rows.sizes)
            if (row.mission == found.form.mission && row.players == players)
                found.byNumber ~= row.spell;
        return found;
    }

    bool opCast(T : bool)() const @safe
    {
        return cast(bool) form.id;
    }

    const(SpellId)[] given() const
    {
        return byNumber.dup ~ (form.spell ? [form.spell] : null);
    }

    /// Before a new match.
    void begin(Partner[] partners)
    {
        helpers = Helpers.init;
        foreach (ref partner; partners)
            if (auto creature = cast(Encounter) partner.mind)
                creature.showForm(form);
    }

    /// Before each step. The first partner is unit 2. True if somebody has come.
    bool update(World world, ref Partner[] partners, ref const(Side)[] sides)
    {
        const count = partners.length;
        foreach (i, partner; partners[0 .. count])
            if (auto creature = cast(Encounter) partner.mind)
                if (partner.fights)
                    helpers.update(world, UnitId(cast(uint) i + 2), creature, (const EncounterHelperDef row, Body place) @trusted {
                        partners ~= Partner(true, mindOf(*looks, row.class_, world.rules, Random(world.now.number)));
                        sides ~= bodies.find!((ref const side) => side.class_ == row.class_ && !side.look)[0];
                        return world.spawn(row.class_, 80, 1, place, byNumber);
                    }, (who) @trusted {
                        world.leave(who);
                        world.units[who.value - 1].body_.position.z -= 1000;        // the picture here knows nobody who has left
                    });
        return partners.length > count;
    }
}
