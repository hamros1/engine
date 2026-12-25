/// Makes areas from the rows. Gives each player a side and a place to start, and each area a number and a seed.
module engine.server.areamaker;

import engine.game.defs : ClassId, MapId, ModeId, MovementDef, TalentId;
import engine.game.itemdefs : ItemTables;
import engine.game.mind : Mind;
import engine.game.mission : MissionPlan, Task;
import engine.game.practiceways : anyVow;
import engine.game.rules : Rules;
import engine.game.spiritdefs : Ground;
import engine.game.spirits : alreadyWorn, bringing, onlyWhole, openIn, othersOf, SetFailure, sworn, wearing, whyNotWear, Worn, wornFor;
import engine.game.talents : isKept, isVow, keeping;
import engine.game.talks : MissionDone;
import engine.game.unit : Body, UnitId;
import engine.server.area : Area, Seat;
import engine.server.arearows : AreaEntry, AreaPlan, GateId, GatePlan;
public import engine.server.characters.records : Character, RunArea;
import engine.server.computers : Opponent;
import engine.server.honourrows;
import engine.server.items.bags : ItemRules;
import engine.server.items.forging : coloursOf;
import engine.server.levelrows : levelProblem = problemOf, LevelRows;
import engine.core.random : Random;
import std.algorithm : any, canFind, filter, find, remove;
import std.array : array;
import std.conv : text;

/// An area while it exists.
final class Running
{
    package const(AreaPlan)* plan;
    package Area area;
    package RunArea number;
    package double endedAt;         /// not a number while it goes on
    package uint kept;              /// so many people belong here, also those who are away
    package ubyte form = 1;         /// of its mission
    package ubyte players;          /// who went there together. Not counted where one comes and goes
    package bool isPaid;            /// its mission is over, and everybody who was there has what it gave
    package bool isNeeded;          /// somebody is in it, or may come back
    private uint came;              /// for the next place to start
    package Running around;         /// of a duel, the place where it is fought. Whoever is there looks on

    const(AreaPlan) row() const { return *plan; }
    package bool isAtFlag() const { return plan.kind.entry == AreaEntry.flag; }
}

/// Whom a computer plays has no name until there are names for them. The client calls them by what they play.
package enum computerName = "";

final class AreaMaker
{
    private const Rules rules;
    private const uint rulesNumber;
    private const(AreaPlan)*[] plans;
    package const(AreaPlan)*[] arenas;      /// those where sides are matched
    private ulong seed;
    private uint last, handed;
    package uint run;               /// of the server, before the first area opens
    private const Opponent[] opponents;     /// everybody whom a computer can play
    private const(Opponent)*[] fillers;     /// those of them who take empty seats
    package const GatePlan[] gates;
    package const ItemRules items;
    package const HonourRows honours;       /// what a deed gives
    package const LevelRows levels;         /// and what anything gives that ends
    Running[] running;

    this(const Rules rules, uint rulesNumber, const AreaPlan[] plans, ulong seed, const Opponent[] opponents = null, const GatePlan[] gates = null, const ItemRules items = null,
        const HonourRows honours = HonourRows.init, const LevelRows levels = LevelRows.init)
    {
        this.items = items ? items : new const ItemRules(ItemTables.init);
        this.honours = honours;
        this.levels = levels;
        this.gates = gates;
        this.opponents = opponents;
        foreach (ref one; opponents)
            if (!one.isCreature)
                fillers ~= &one;
        this.rules = rules;
        this.rulesNumber = rulesNumber;
        this.seed = seed;
        foreach (ref plan; plans)
        {
            if (const wrong = plan.problem)
                throw new Exception(wrong);
            if (plan.kind.ends == (plan.kind.entry == AreaEntry.login || plan.kind.entry == AreaEntry.door))
                throw new Exception(text("area kind ", plan.kind.id.value, ": it never ends exactly where one logs in or goes through a door"));
            if (plan.mission)
                foreach (ref row; plan.mission.units)
                    if (row.task == Task.fight && !opponents.any!((ref const one) => one.class_ == plan.mission.person(row.person).class_))
                        throw new Exception(text("no computer can play person ", row.person.value));
            if (plan.mission)
                foreach (ref row; plan.mission.forms)
                    if (row.spell && !rules.isPassive(row.spell))
                        throw new Exception(text("mission form ", row.id.value, ": one is born only with a passive"));
            this.plans ~= &plan;
            if (plan.kind.entry != AreaEntry.queue)
                continue;
            if (arenaFor(plan.area.mode, plan.area.perSide, plan.kind.rated))
                throw new Exception(text("area ", plan.area.id.value, " is not the only one of its mode and size for a rating or for practice"));
            arenas ~= &plan;
        }
        if (const wrong = honours.problemOf(missions, this.items))
            throw new Exception(wrong);
        if (const wrong = levelProblem(levels))
            throw new Exception(wrong);
    }

    /// The first one that is entered so. Null if there is none.
    const(AreaPlan)* first(AreaEntry entry) const
    {
        foreach (plan; plans)
            if (plan.kind.entry == entry)
                return plan;
        return null;
    }

    /// The one in this mode for so many on a side, for a rating or for practice. There are no two. Null if there is none.
    const(AreaPlan)* arenaFor(ModeId mode, size_t size, bool rated) const
    {
        foreach (plan; arenas)
            if (plan.area.mode == mode && plan.area.perSide == size && plan.kind.rated == rated)
                return plan;
        return null;
    }

    /// The place for a duel on whose ground both of them stand. Null if there is none.
    const(AreaPlan)* ringOn(MapId map, const Body one, const Body other) const
    {
        foreach (plan; plans)
            if (plan.kind.entry == AreaEntry.challenge && plan.area.map == map && plan.duel.holds(one) && plan.duel.holds(other))
                return plan;
        return null;
    }

    /// Those to which this gate leads.
    const(AreaPlan)*[] behind(GateId gate) const
    {
        const(AreaPlan)*[] found;
        foreach (plan; plans)
            if (plan.mission && plan.area.gate == gate)
                found ~= plan;
        return found;
    }

    /// All that one can go to.
    package const(MissionPlan)*[] missions() const
    {
        const(MissionPlan)*[] all;
        foreach (plan; plans)
            if (plan.mission)
                all ~= plan.mission;
        return all;
    }

    /// What others see of somebody: what their missions gave, and what they wear.
    const(uint)[] looksOf(const Character character) const
    {
        return looksOf(character.done) ~ items.wornLooks(character.goods);
    }

    /// What somebody owns who has done these missions.
    const(uint)[] looksOf(const MissionDone[] done) const
    {
        uint[] looks;
        foreach (plan; plans)
            if (plan.mission && plan.mission.def.look && done.any!((ref const one) => one.mission == plan.mission.def.id) && !looks.canFind(plan.mission.def.look.value))
                looks ~= plan.mission.def.look.value;
        return looks;
    }

    ref const(MovementDef) movement() const { return rules.movement; }

    /// Chosen in calm by itself. What is part of a whole choice goes another way.
    bool isKept(TalentId id) const { return .isKept(rules, id) && !onlyWhole(rules, id); }

    /// Chosen for matches, in a row that opens there.
    bool isWish(TalentId id) const { return rules.findTalent(id) && !.isKept(rules, id); }

    /// What they keep once they have chosen this too.
    TalentId[] keeping(const TalentId[] kept, TalentId id) const { return .keeping(rules, kept, id); }

    /// The vow among them, or none.
    TalentId vowOf(const TalentId[] kept) const
    {
        foreach (id; kept)
            if (isVow(rules, id))
                return id;
        return TalentId.init;
    }

    /// Their whole choices once they have sworn this by itself as this class: it counts on every ground, in each choice that it fits into.
    const(Worn)[] swearing(const Character character, ClassId class_, TalentId id) const
    {
        const(Worn)[] next = character.worn;
        if (isVow(rules, id))
            foreach (ref one; character.worn)
                if (one.class_ == class_)
                    next = wearing(next, one.class_, one.ground, sworn(rules, one.class_, one.all, id));
        return next;
    }

    /// What they keep beside this whole choice for the ground where they are: the same ordinary vow, or none if nothing at all was chosen. Otherwise an older one
    /// that nobody sees any more would come back.
    TalentId[] keepingBeside(const TalentId[] kept, const TalentId[] all) const
    {
        const vow = vowOf(all);
        return vow && !onlyWhole(rules, vow) ? keeping(kept, vow) : all.length ? kept.dup : kept.filter!(id => !isVow(rules, id)).array.dup;
    }

    /// Nobody has earned any yet: that comes with what missions give.
    SetFailure whyNotWear(const Character character, ClassId class_, Ground ground, const TalentId[] all) const
    {
        return .whyNotWear(rules, class_, ground, all, null, character.kept);
    }

    /// Do they wear a spirit as the class whose technique this is, on whichever ground, that does the same as this technique? Then it cannot be theirs too.
    bool isWornAsSpirit(const Character character, TalentId technique) const
    {
        return character.worn.any!(one => one.class_ == rules.talent(technique).class_ && alreadyWorn(rules, one.all, technique));
    }

    Ground groundOf(const Running where) const { return openIn(rules, where.plan.area.mode).ground; }

    bool hasOpponents() const { return fillers.length > 0; }

    /// For people who come one by one. The units are numbered from 1, in this order.
    Running open(const(AreaPlan)* plan, const Character[] characters)
    {
        const(Character)*[] order;
        foreach (ref one; characters)
            order ~= &one;
        return openFor(plan, order);
    }

    /// For sides that have been matched. Seats that nobody takes are for computers, if there are any. Seats gives everybody's unit.
    /// Form: in which its enemies show themselves, where a mission has more than one. Whoever asks has made sure that it is open.
    Running open(const(AreaPlan)* plan, const Character[][] sides, out UnitId[][] seats, ubyte form = 1)
    in (sides.length == plan.starts.length)
    {
        const(Character)*[] order;
        seats = new UnitId[][](sides.length);
        foreach (i; 0 .. plan.area.perSide)
            foreach (side, characters; sides)
            {
                const isTaken = i < characters.length;
                if (!isTaken && (!hasOpponents || plan.kind.entry != AreaEntry.queue))
                    continue;
                order ~= isTaken ? &characters[i] : null;
                if (isTaken)
                    seats[side] ~= UnitId(cast(uint) order.length);
            }
        return openFor(plan, order, form);
    }

    /// A computer beside these. Two who heal, or one alone, make a match that nobody can end. Ours: WoW's arena has no computers.
    private const(Opponent)* fillerFor(const ClassId[] beside, ref Random random)
    {
        const mayHeal = beside.length && !fillers.any!(one => one.heals && beside.canFind(one.class_));
        auto these = fillers.filter!(one => mayHeal || !one.heals).array;
        if (!these.length)
            these = fillers;
        return these[random.below(cast(uint) these.length)];
    }

    /// For the seat of somebody who has left. Null for a class that no computer knows: that one walks up and tries what it has.
    package Mind mindFor(ClassId class_)
    {
        foreach (one; fillers)
            if (one.class_ == class_)
                return one.made(Random(seed, uint.max - 1 - handed++));
        return null;
    }

    /// Null is a computer. The sides take turns.
    private Running openFor(const(AreaPlan)* plan, const(Character)*[] order, ubyte form = 1)
    in (run && order.length && order[0])
    {
        auto made = new Running;
        made.plan = plan;
        made.form = form;
        made.players = cast(ubyte) order.length;
        Seat[] seats;
        last++;
        made.number = RunArea(run, last);
        auto random = Random(seed + last);
        auto oaths = Random(seed + last, uint.max);     // dice of their own, so nobody else comes because of a vow
        const(Opponent)*[] computers;                   // for each seat, or null
        auto fighters = new ClassId[][](plan.starts.length);
        foreach (i, character; order)
        {
            const side = i % fighters.length;
            computers ~= character ? null : fillerFor(fighters[side], random);
            fighters[side] ~= character ? character.class_ : computers[$ - 1].class_;
            Character computer = {name: computerName, level: order[0].level};
            if (!character)
            {
                computer.class_ = computers[$ - 1].class_;
                computer.kept = [anyVow(rules, oaths)];
            }
            seats ~= seatOf(made, character ? *character : computer);
        }
        made.area = new Area(plan.kind, rules, plan.map, plan.area.mode, last, rulesNumber, seats, seed + last, plan.area.map, plan.held);
        uint computer;
        foreach (i, one; computers)
            if (one)
                made.area.seat(UnitId(cast(uint) i + 1), one.made(Random(seed + last, 1 + computer++)));
        foreach (ref person; plan.people)
            made.area.add(&person);
        if (plan.things.all.length)
            made.area.furnish(plan.things);
        if (plan.mission)
        {
            const from = seed + last;
            uint others;
            made.area.begin(*plan.mission, (ClassId class_) @trusted => opponents.find!((ref const one) => one.class_ == class_)[0].made(Random(from, 1 + others++)), form, &honours);
        }
        running ~= made;
        return made;
    }

    /// The first of these areas where not everybody's place is taken or kept, or null.
    package Running withRoom(const(AreaPlan)* plan)
    {
        foreach (one; running)
            if (one.plan is plan && (!plan.kind.most || one.kept < plan.kind.most))
                return one;
        return null;
    }

    void close(scope bool delegate(Running) isDone)
    {
        running = running.remove!(one => isDone(one));
    }

    /// The first of its rows is always kept, also when nobody is there.
    bool isSpare(const Running one) const
    {
        foreach (other; running)
            if (other.plan == one.plan)
                return other !is one;
        return false;
    }

    /// The next place to start, and its side.
    package Seat seatOf(Running where, const Character character)
    {
        const plan = where.plan;
        const start = where.came % plan.starts.length, before = where.came / plan.starts.length;
        where.came++;
        const place = plan.starts[start];
        return seatAt(where, character, plan.kind.oneSide ? 0 : cast(ubyte) start, plan.kind.ends ? beside(place, before) : place);
    }

    /// The only place where the server makes a seat: whatever a character brings into an area goes through here.
    package Seat seatAt(const Running where, const Character character, ubyte side, Body start) const
    {
        const ground = groundOf(where), brings = bringing(rules, character.kept, wornFor(character.worn, character.class_, ground));
        return Seat(character.name, character.class_, character.level, side, start, brings, looksOf(character),
            othersOf(rules, character.kept, character.worn, character.class_, ground), honours.shownOf(character.deeds), coloursOf(character.goods));
    }
}

/// Of one side the first stands in the middle, and the others to its left and right in turn.
Body beside(Body place, size_t before) @safe
{
    import engine.core.math : Vec3;
    import std.math : cos, sin;

    enum float apart = 2;               // yards. Ours
    const steps = (before + 1) / 2 * (before % 2 ? apart : -apart);
    place.position = place.position + Vec3(-sin(place.facing), cos(place.facing), 0) * steps;
    return place;
}

@safe unittest // who looks along x has the second to the left at y 2, the third at -2, the fourth at 4
{
    foreach (i, y; [0.0f, 2, -2, 4, -4])
        assert(beside(Body.init, i).position.y == y && beside(Body.init, i).position.x == 0);
}
