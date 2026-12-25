/// The worlds that players build: the ways in and out, who is let in, their wishes, and when a world is opened, saved and closed. A world is an area of the kind
/// that is entered by a door, with a map of its own that changes. Everything that a client sends is a wish.
module engine.server.worlds;

import engine.core.bytes : ByteWriter;
import engine.core.placing : NumberedPiece, Piece;
import engine.game.builtmap : BuildChange;
import engine.game.building : BuildFault, GuestRights, Right, Visitors;
import engine.game.defs : MovementDef;
import engine.game.unit : Body, UnitId;
import engine.game.worldrows : WorldTables;
import engine.protocol;
import engine.server.arearows : AreaEntry, AreaPlan;
import engine.server.characters : Blueprint, Known, Storage, WorldAnswer, WorldAsk, WorldState;
import engine.server.gate : Gate;
import engine.server.innerworld;
import engine.server.travel : Person;
import engine.server.whereabouts : Whereabouts;
import engine.server.worldfriends : friendNamed, friendOf;
import std.algorithm : any, canFind, countUntil, filter, min, remove;
import std.array : array;

package final class Worlds
{
    private enum double looksEvery = 0.25;      /// seconds between two looks at who stands at a door and who may still be here. Ours

    /// Somebody who waits for a world to be read.
    private static struct Going
    {
        ulong account, owner;
        bool byDoor;
        Body back;                              /// before the door, where they stand when they return
    }

    private static struct Refusal
    {
        ulong account;
        BuildRefused message;
    }

    /// How much somebody may still do at once.
    private static struct Allowance
    {
        double left = 0, at = 0;
    }

    private Whereabouts all;
    private const WorldTables rows;
    private const MovementDef movement;
    private InnerWorld[] open;
    private InnerWorld[uint] byArea;            /// by the number of its area
    private Going[] goings;
    private Refusal[] refusals;
    private Allowance[ulong] allowances;
    private uint[ulong] outside;                /// in which area this account was seen away from every door. Whoever comes to stand at one does not go back at once
    private bool[ulong] keeps;                  /// their blueprint is on its way to be saved
    private double now = 0, looked = -double.infinity;

    this(Whereabouts all, const WorldTables rows, const MovementDef movement)
    {
        this.all = all;
        this.rows = rows;
        this.movement = movement;
    }

    // ---- once in every step

    /// Before the areas take their step.
    void step(double now)
    {
        this.now = now;
        foreach (ref one; all.characters.ofWorlds)
            answered(one.ask, one.answer, one.fault);
        if (now - looked >= looksEvery)
        {
            looked = now;
            look();
        }
        foreach (world; open)
            world.step(movement);
        foreach (world; open)
        {
            WorldAsk ask;
            if (world.mustSave(now, ask))
                all.characters.askWorld(ask);
        }
    }

    /// After the areas have told what is theirs.
    void tell(Gate gate)
    {
        Person[][ulong] here;
        foreach (person; all.present)
            if (person.where && !person.loading)
                if (const world = worldOf(person))
                    here[world.owner] ~= person;
        foreach (world; open)
            world.tell(gate, here.get(world.owner, null), account => rightIn(world, account), account => friendOf(all.characters, world.owner, account).name);
        foreach (ref one; refusals)
            if (auto person = one.account in all.people)
                if (person.session)
                {
                    ByteWriter writer;
                    encode(writer, one.message);
                    gate.send(person.session, messageInfoFor!BuildRefused.op, messageInfoFor!BuildRefused.channel, writer.bytes);
                }
        refusals = null;
        close();
    }

    /// Nobody has been there for a while, and everything is saved.
    private void close()
    {
        bool[ulong] used;
        foreach (person; all.people)
        {
            if (const world = worldOf(person))
                used[world.owner] = true;
            if (person.goal)
                if (const world = person.goal.number.area in byArea)
                    used[world.owner] = true;
        }
        foreach (world; open)
            if (world.owner in used)
                world.emptySince = double.nan;
            else if (world.emptySince != world.emptySince)
                world.emptySince = now;
        foreach (world; open.filter!(one => (now - one.emptySince) * 1000 >= rows.rules[0].emptyMs && one.isSaved).array)
        {
            byArea.remove(world.where.number.area);
            all.maker.close(one => one is world.where);
            open = open.remove!(one => one is world);
        }
    }

    private void look()
    {
        Person[] unwanted;
        foreach (person; all.people)
            if (const world = worldOf(person))
                if (isUnwanted(world, person))
                    unwanted ~= person;
        foreach (person; unwanted)
            sendHome(person);
        foreach (person; all.present)
        {
            if (!all.errands.isFree(person))
                continue;
            const gate = all.errands.gateOf(person), area = person.where.number.area;
            if (!gate)
            {
                outside[person.account] = area;
                continue;
            }
            if (outside.get(person.account, 0) != area)
                continue;
            if (worldOf(person))
            {
                outside.remove(person.account);
                goHome(person);
            }
            else if (const door = all.maker.first(AreaEntry.door))
                if (door.area.gate == gate.def.id)
                {
                    outside.remove(person.account);
                    seek(person, person.account, true, gate.back);
                }
        }
        foreach (account; outside.keys)
            if (account !in all.people)
            {
                outside.remove(account);
                allowances.remove(account);
            }
    }

    // ---- going there and home

    void visit(Person person, const VisitWorld message)
    {
        const name = tidyName(message.name);
        const owner = name.length ? friendNamed(all.characters, person.account, name) : person.account;
        if (!owner)
            return refuse(person.account, 0, BuildRefusal.notOpen);
        seek(person, owner, false, Body.init);
    }

    /// Home before anybody is sent there. Only from a world.
    void leave(Person person, const LeaveArea message)
    {
        if (worldOf(person) && person.where.number.area == message.matchId)
            goHome(person);
    }

    private void seek(Person person, ulong owner, bool byDoor, Body back)
    {
        if (!all.errands.isFree(person) || !person.home.where || !all.maker.first(AreaEntry.door))
            return refuse(person.account, 0, BuildRefusal.notOpen);
        const now_ = worldOf(person);
        if (now_ && now_.owner == owner)
            return;
        goings = goings.remove!(one => one.account == person.account);      // the last wish counts
        const going = Going(person.account, owner, byDoor, back);
        foreach (world; open)
            if (world.owner == owner)
                return enter(world, going);
        if (all.characters.storage == Storage.away)
            return refuse(person.account, 0, BuildRefusal.cannotSave);
        const isAsked = goings.any!(one => one.owner == owner);
        goings ~= going;
        if (!isAsked)
        {
            // a friend's is read only when it is known that they may come
            WorldAsk ask = {kind: owner == person.account ? WorldAsk.Kind.look : WorldAsk.Kind.rights, owner: owner};
            all.characters.askWorld(ask);
        }
    }

    /// The state of a world is known, and nothing else of it. Whoever may not come hears so. It is read only if somebody is left.
    private void mayCome(ulong owner, const WorldState state, string fault)
    {
        GuestRights rights = {visitors: state.visitors};
        foreach (one; state.named)
            rights.named[one.account] = one.right;
        foreach (going; goings.filter!(one => one.owner == owner).array)
            if (fault || rights.of(owner, going.account, friendOf(all.characters, going.account, owner).account != 0) == Right.none)
            {
                goings = goings.remove!(one => one.account == going.account);
                refuse(going.account, 0, fault ? BuildRefusal.cannotSave : BuildRefusal.notOpen);
            }
        if (!goings.any!(one => one.owner == owner))
            return;
        WorldAsk ask = {kind: WorldAsk.Kind.look, owner: owner};
        all.characters.askWorld(ask);
    }

    /// The world is open. They may have gone somewhere else since they asked.
    private void enter(InnerWorld world, const Going going)
    {
        auto found = going.account in all.people;
        if (!found || !all.errands.isFree(*found) || !found.home.where)
            return;
        auto person = *found;
        if (rightIn(world, person.account) == Right.none)
            return refuse(person.account, 0, BuildRefusal.notOpen);
        if (!hasRoom(world, person.account))
            return refuse(person.account, 0, BuildRefusal.full);
        const character = person.character = all.characters.of(person.account);
        if (!world.where)
        {
            world.where = all.maker.open(world.plan, [character]);
            byArea[world.where.number.area] = world;
            person.seat = UnitId(1);
        }
        else
            person.seat = world.where.area.join(all.maker.seatOf(world.where, character));
        world.where.area.put(person.seat, world.placeNear(movement, world.plan.starts[0].position));
        person.goal = world.where;
        const wasHome = person.where is person.home.where;
        all.travel.letGo(person);
        if (going.byDoor && wasHome)
            person.home.place = going.back;
        all.travel.enter(person);
        WorldAsk ask = {kind: WorldAsk.Kind.blueprints, owner: person.account};
        all.characters.askWorld(ask);
    }

    /// The owner always finds room.
    private bool hasRoom(const InnerWorld world, ulong account)
    {
        const most = world.plan.kind.most;
        if (!most || !world.where || account == world.owner)
            return true;
        uint guests;
        foreach (person; all.people)
            guests += (person.where is world.where || person.goal is world.where) && person.account != world.owner;
        return guests + 1 < most;
    }

    private void goHome(Person person)
    {
        person.character = all.characters.of(person.account);
        all.settle(person);
    }

    /// Whoever has lost the line finds themselves at home when they come back.
    private void sendHome(Person person)
    {
        if (!person.session || person.loading)
            return all.travel.letGo(person);
        goHome(person);
        refuse(person.account, 0, BuildRefusal.notOpen);
    }

    // ---- building

    void wish(T)(Person person, const T message)
    if (is(T == PlacePieces) || is(T == ChangePieces) || is(T == RemovePieces) || is(T == Undo) || is(T == Redo))
    {
        auto world = worldOf(person);
        if (!world)
            return;
        const who = person.account, right = rightIn(world, who);
        if (right < Right.build)
            return refuse(who, message.request, BuildRefusal.noRight);
        if (!isInTime(who))
            return refuse(who, message.request, BuildRefusal.tooFast);
        if (all.characters.storage != Storage.well)
            return refuse(who, message.request, BuildRefusal.cannotSave);
        BuildChange change;
        BuildFault fault;
        static if (is(T == PlacePieces))
            fault = world.building.place(who, message.pieces, change);
        else static if (is(T == ChangePieces))
            fault = world.building.change(who, message.pieces, change);
        else static if (is(T == RemovePieces))
            fault = world.building.remove(who, message.numbers, change);
        else static if (is(T == Redo))
            fault = world.building.redo(who, change);
        else
        {
            const name = tidyName(message.name), whose = name.length ? friendNamed(all.characters, who, name) : who;
            if (whose != who && right != Right.own)
                return refuse(who, message.request, BuildRefusal.noRight);
            if (!whose)
                return refuse(who, message.request, BuildRefusal.badName);
            fault = whose == who ? world.building.undo(who, change) : world.building.undoOf(who, whose, change);
        }
        if (fault)
            return refuse(who, message.request, refusalOf(fault));
        world.changed(change, person.unit, message.request);
    }

    /// So many changes in a second, a group as one.
    private bool isInTime(ulong account)
    {
        const most = rows.rules[0].changes;
        auto one = &allowances.require(account, Allowance(most, now));
        one.left = min(most, one.left + (now - one.at) * most);
        one.at = now;
        if (one.left < 1 - 1e-6)
            return false;
        one.left -= 1;
        return true;
    }

    // ---- the world itself

    void setMood(Person person, const SetMood message)
    {
        if (auto world = ownOf(person))
        {
            if (!rows.moods.canFind!((ref const mood) => mood.id.value == message.mood))
                refuse(person.account, 0, BuildRefusal.unknownThing);
            else if (all.characters.storage != Storage.well)
                refuse(person.account, 0, BuildRefusal.cannotSave);
            else if (world.mood != message.mood)
                world.setMood(message.mood);
        }
    }

    void setRights(Person person, const SetRights message)
    {
        auto world = ownOf(person);
        if (!world)
            return;
        if (all.characters.storage == Storage.away)
            return refuse(person.account, 0, BuildRefusal.cannotSave);
        GuestRights rights = {visitors: cast(Visitors) message.visitors};
        foreach (ref one; message.named)
        {
            const friend = friendNamed(all.characters, person.account, tidyName(one.name));
            if (!friend || one.right != WorldRight.visit && one.right != WorldRight.build)
                return refuse(person.account, 0, BuildRefusal.badName);
            rights.named[friend] = cast(Right) one.right;      // named twice, in whatever letters: the last one counts
        }
        world.setRights(rights);
        Person[] those;
        foreach (other; all.people)
            if (other.where is world.where && other !is person && (message.sendHome || isUnwanted(world, other)))
                those ~= other;
        foreach (other; those)
            sendHome(other);
    }

    void saveBlueprint(Person person, const SaveBlueprint message)
    {
        const world = worldOf(person);
        if (!world)
            return;
        const who = person.account;
        if (rightIn(world, who) < Right.build || !message.place || message.place > rows.rules[0].blueprints)
            return refuse(who, 0, BuildRefusal.noRight);
        if (all.characters.storage != Storage.well)
            return refuse(who, 0, BuildRefusal.cannotSave);
        if (who in keeps)
            return refuse(who, 0, BuildRefusal.tooFast);
        const name = tidyLine(message.name);
        if (message.numbers.length && (!name.length || name.length > 48))
            return refuse(who, 0, BuildRefusal.badName);
        const pieces = world.building.together(message.numbers);
        if (message.numbers.length && !pieces.length)
            return refuse(who, 0, BuildRefusal.unknownPiece);
        keeps[who] = true;
        WorldAsk ask = {kind: WorldAsk.Kind.keepBlueprint, owner: who, blueprint: Blueprint(message.place, pieces.length ? name : null, pieces)};
        all.characters.askWorld(ask);
    }

    // ---- answers

    private void answered(const WorldAsk ask, const WorldAnswer answer, string fault)
    {
        final switch (ask.kind)
        {
        case WorldAsk.Kind.rights:
            mayCome(ask.owner, answer.state, fault);
            break;
        case WorldAsk.Kind.look:
            const those = goings.filter!(one => one.owner == ask.owner).array;
            goings = goings.remove!(one => one.owner == ask.owner);
            if (fault)
            {
                foreach (going; those)
                    refuse(going.account, 0, BuildRefusal.cannotSave);
                return;
            }
            const name = nameOf(ask.owner, those);
            auto world = new InnerWorld(rows, all.maker.first(AreaEntry.door), ask.owner, name, answer);
            foreach (going; those)
                enter(world, going);
            if (world.where)
                open ~= world;
            break;
        case WorldAsk.Kind.keep:
            foreach (world; open)
                if (world.owner == ask.owner)
                    world.saved(!fault);
            break;
        case WorldAsk.Kind.blueprints:
        case WorldAsk.Kind.keepBlueprint:
            const isKept = ask.kind == WorldAsk.Kind.keepBlueprint;
            if (isKept)
                keeps.remove(ask.owner);
            if (fault)
            {
                if (isKept)
                    refuse(ask.owner, 0, BuildRefusal.cannotSave);
                return;
            }
            if (auto person = ask.owner in all.people)
                if (auto world = worldOf(*person))
                    world.tellPrints(person.session, isKept ? [ask.blueprint] : answer.blueprints);
            break;
        }
    }

    // ---- who is who

    private void refuse(ulong account, uint request, BuildRefusal why)
    {
        refusals ~= Refusal(account, BuildRefused(request, why));
    }

    private inout(InnerWorld) worldOf(const Person person) inout
    {
        const where = person.where;
        if (!where || where.row.kind.entry != AreaEntry.door)
            return null;
        auto found = where.number.area in byArea;
        return found ? *found : null;
    }

    /// The world where they stand, if it is theirs. Else they hear that it is not.
    private InnerWorld ownOf(Person person)
    {
        auto world = worldOf(person);
        if (!world || world.owner == person.account)
            return world;
        refuse(person.account, 0, BuildRefusal.noRight);
        return null;
    }

    private Right rightIn(const InnerWorld world, ulong account) const
    {
        return world.rights.of(world.owner, account, account != world.owner && friendOf(all.characters, account, world.owner).account != 0);
    }

    /// May no longer be here. Of whoever is just being loaded again that is not known yet.
    private bool isUnwanted(const InnerWorld world, const Person person) const
    {
        return all.characters.isLoaded(person.account) && rightIn(world, person.account) == Right.none;
    }

    /// The owner's name, also when only a friend of theirs is here.
    private string nameOf(ulong owner, const Going[] those) const
    {
        if (all.characters.isLoaded(owner))
            return all.characters.of(owner).name;
        foreach (going; those)
            if (const name = friendOf(all.characters, going.account, owner).name)
                return name;
        return null;
    }
}