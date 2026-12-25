/// What somebody has chosen in calm: a vow or technique by itself, and a whole choice of nature, vow and spirits for each ground.
module engine.server.wholes;

import engine.core.bytes : WireException;
import engine.game.defs : ClassId, TalentId;
import engine.game.spiritdefs : Ground;
import engine.game.spirits : SetFailure, wearing, wornFor;
import engine.protocol : ChooseTalent, ChooseWhole, WholeKept;
import engine.server.characters : EquipmentSet;
import engine.server.gate : Gate;
import engine.server.travel : Person;
import engine.server.whereabouts : Whereabouts;
import std.algorithm : filter, map;
import std.array : array;

/// As whom they play now: in a match one can become somebody else, and what one chooses there belongs to that class.
package ClassId playing(const Whereabouts all, const Person person)
{
    return person.where && !person.loading ? person.where.area.state.unit(person.unit).class_ : all.characters.of(person.account).class_;
}

/// Whoever has become somebody else is told what that one wears, and has the wishes of that one. Once in every step.
package void follow(Whereabouts all, Gate gate, Person person)
{
    const now = all.playing(person);
    if (person.toldAs && person.toldAs != now)
    {
        Whereabouts.tell(gate, person, all.wornBy(person));
        if (person.where && !person.loading)
            foreach (id; all.characters.of(person.account).kept.filter!(id => all.maker.isWish(id)))
                person.where.area.receive(person.unit, ChooseTalent(id.value));
    }
    person.toldAs = now;
}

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
    const kept = all.maker.keeping(character.kept, talent), class_ = all.playing(person), worn = all.maker.swearing(character, class_, talent);
    if (worn != character.worn)
    {
        all.characters.wear(person.account, worn);
        Whereabouts.tell(gate, person, all.wornBy(person));
        const here = person.loading || !person.where ? null : wornFor(worn, class_, all.maker.groundOf(person.where));
        if (here.length)
            person.where.area.receive(person.unit, ChooseWhole(all.maker.groundOf(person.where), here.map!(id => uint(id.value)).array));
    }
    if (kept == character.kept)
        return true;
    all.characters.keep(person.account, kept);
    return true;
}

/// A talent for matches is the character's too, as in WoW: the next match begins with it as a wish, also after another start of the game or of the server.
package void remember(Whereabouts all, Person person, TalentId talent)
{
    const character = all.characters.of(person.account);
    if (!character.number || !all.maker.isWish(talent))
        return;
    const kept = all.maker.keeping(character.kept, talent);
    if (kept != character.kept)
        all.characters.keep(person.account, kept);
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
    if (person.loading || all.playing(person) != set.class_)
        return;
    foreach (i, choice; [set.inMatches, set.onMissions])
        if (choice.length)
            all.presence.send(person.account, all.wornBy(person, all.keepWhole(person, ChooseWhole([Ground.matches, Ground.missions][i], choice.dup))));
}

private ubyte keepWhole(Whereabouts all, Person person, in ChooseWhole m)
{
    const character = all.characters.of(person.account), class_ = all.playing(person);
    const choice = m.talents.map!(id => TalentId(id)).array;
    if (m.ground > Ground.max)
        return SetFailure.unknown;
    const ground = cast(Ground) m.ground;
    const failure = all.maker.whyNotWear(character, class_, ground, choice);
    if (failure == SetFailure.none)
    {
        all.characters.wear(person.account, wearing(character.worn, class_, ground, choice));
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
    const character = all.characters.of(person.account), class_ = all.playing(person);
    uint[] kept(Ground ground) { return wornFor(character.worn, class_, ground).map!(id => uint(id.value)).array; }
    return WholeKept(failure, kept(Ground.matches), kept(Ground.missions));
}
