/// What somebody has chosen in calm: a vow or technique by itself, and a whole choice of nature, vow and spirits for each ground.
module engine.server.wholes;

import engine.core.bytes : WireException;
import engine.game.defs : TalentId;
import engine.game.spiritdefs : Ground;
import engine.game.spirits : SetFailure, wearing, wornFor;
import engine.protocol : ChooseWhole, WholeKept;
import engine.server.characters : EquipmentSet;
import engine.server.gate : Gate;
import engine.server.travel : Person;
import engine.server.whereabouts : Whereabouts;
import std.algorithm : map;
import std.array : array;

/// It is the character's from now on, unless they wear a spirit that does the same. The unit takes it when there is calm around it, and in a match the next one begins with it.
package bool keep(Whereabouts all, Gate gate, Person person, TalentId talent)
{
    if (person.loading && !person.isListed)
        throw new WireException("it does not know yet whom they have");
    const character = all.characters.of(person.account);
    if (!all.maker.isKept(talent) || !character.number)
        return true;
    if (all.maker.isWornAsSpirit(character, talent))
        return false;
    const kept = all.maker.keeping(character.kept, talent), worn = all.maker.swearing(character, talent);
    if (worn != character.worn)
    {
        all.characters.wear(person.account, worn);
        Whereabouts.tell(gate, person, all.wornBy(person));
        const here = person.loading || !person.where ? null : wornFor(worn, character.class_, all.maker.groundOf(person.where));
        if (here.length)
            person.where.area.receive(person.unit, ChooseWhole(all.maker.groundOf(person.where), here.map!(id => uint(id.value)).array));
    }
    if (kept == character.kept)
        return true;
    all.characters.keep(person.account, kept);
    if (person.loading)
        all.describe(gate, person);
    return true;
}

/// A whole choice for the spec that they play, on one ground. It is kept as one or refused as one, and the answer says what is kept now.
package void wear(Whereabouts all, Gate gate, Person person, in ChooseWhole m)
{
    if (!person.loading && all.characters.of(person.account).number)
        Whereabouts.tell(gate, person, all.wornBy(person, all.keepWhole(person, m)));
}

/// The spirits and vow of an equipment set, by whoever has just put it on. They are for the class that saved it, and an empty list says nothing about that ground.
package void wear(Whereabouts all, Person person, const EquipmentSet set)
{
    if (person.loading || all.characters.of(person.account).class_ != set.class_)
        return;
    foreach (i, choice; [set.inMatches, set.onMissions])
        if (choice.length)
            all.presence.send(person.account, all.wornBy(person, all.keepWhole(person, ChooseWhole([Ground.matches, Ground.missions][i], choice.dup))));
}

private ubyte keepWhole(Whereabouts all, Person person, in ChooseWhole m)
{
    const character = all.characters.of(person.account);
    const choice = m.talents.map!(id => TalentId(id)).array;
    if (m.ground > Ground.max)
        return SetFailure.unknown;
    const ground = cast(Ground) m.ground;
    const failure = all.maker.whyNotWear(character, ground, choice);
    if (failure == SetFailure.none)
    {
        all.characters.wear(person.account, wearing(character.worn, character.class_, ground, choice));
        if (person.where && all.maker.groundOf(person.where) == ground)
        {
            person.where.area.receive(person.unit, m);
            const beside = all.maker.keepingBeside(character.kept, choice);
            if (beside != character.kept)
                all.characters.keep(person.account, beside);
        }
    }
    return failure;
}

package WholeKept wornBy(const Whereabouts all, const Person person, ubyte failure = 0)
{
    const character = all.characters.of(person.account);
    uint[] kept(Ground ground) { return wornFor(character.worn, character.class_, ground).map!(id => uint(id.value)).array; }
    return WholeKept(failure, kept(Ground.matches), kept(Ground.missions));
}
