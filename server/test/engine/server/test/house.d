/// A whole server for tests, with guests who speak to it in bytes.
module engine.server.test.house;

import engine.core.bytes : ByteWriter;
import engine.core.log : Log;
import engine.core.math : Vec3;
import engine.core.flags : Flags;
import engine.game.defs : AuraKind, ChoiceMoment, ClassId, EffectId, EffectKind, MatchEnd, MatchModeDef, ModeId, SpellDef, SpellEffectDef, SpellFlag, SpellId, TalentDef, TalentId, TalentRowDef, TalentRowId;
import engine.game.rules : Rules;
import engine.game.unit : Body;
import engine.net : Connection, LinkSimulation, LinkState, memoryPair, NetChannel = Channel, Packet, simulate;
import engine.protocol;
import engine.server.areamaker : AreaMaker;
import engine.server.arearows : AreaPlan, GatePlan;
import engine.server.characters : Characters, Request;
import engine.server.characters.memory : Memory;
import engine.server.computers : Opponent;
import engine.server.entrants : Entrants, ReservedNamesDef;
import engine.server.gate;
import engine.server.honourrows : HonourRows;
import engine.server.items.bags : ItemRules;
import engine.server.levelrows : LevelRows;
import engine.server.people : PersonPlan;
import engine.server.test.bad : Bad, Watched;
import engine.server.test.late : Fault, Late;
import engine.server.test.support;
import engine.server.whereabouts;
import std.algorithm : canFind;
import std.math : PI;

/// How many steps every House waits for each answer about accounts and characters.
uint lateness = 1;

/// And what goes wrong with each of them.
Fault fault;

/// Instead of both: a line that breaks by this seed. 0: none.
ulong badSeed;

/// A server and its clients, with a clock that the test moves.
struct House
{
    Watched records;
    Memory memory;                  /// behind them
    Characters characters;
    Gate gate;
    Whereabouts matches;
    double now = 0;
    size_t stood;                   /// steps in which the clock stood
    private double*[] clocks;
    ClassId[ulong] chosen;          /// instead of mage for odd accounts and rogue for even ones

    /// Accounts from 1 to 255 are there: Erna has the odd ones and Bo the even ones. Without a yard everybody goes straight to a match.
    static House open(GateRules rules = GateRules.init, bool yard = false, const(PersonPlan)[] people = null, bool countdown = false,
        const Opponent[] opponents = null, const string[] names = null, const AreaPlan[] beyond = null, const GatePlan[] gates = null, const ItemRules items = null,
        const HonourRows honours = HonourRows.init, const LevelRows levels = LevelRows.init)
    {
        House house;
        auto memory = new Memory;
        foreach (account; 1 .. 256)
            memory.add(account, account <= names.length ? names[account - 1] : account % 2 ? "Erna" : "Bo", account % 2 ? mage : rogue);
        house.memory = memory;
        house.records = badSeed ? new Bad(memory, badSeed) : new Late(memory, lateness, fault);
        house.characters = new Characters(house.records, 80, savingRow, Log.init, ratingRow);
        house.gate = new Gate(rules, (const(ubyte)[] ticket) {
            // two bytes: somebody without a character
            if (ticket.length == 2 && ticket[1] == 0)
                return Admission(true, 1000 + ticket[0]);
            return ticket.length == 1 ? Admission(true, ticket[0]) : Admission(false, 0, RefusedReason.oldTicket);
        });
        auto tables = withoutLuck;
        tables.matchModes ~= MatchModeDef(ModeId(2), 1_200_000, MatchEnd.goals);        // that of a mission
        foreach (ref row; honours.goldenVows)       // the baseline has no vows, so these are like those of the classes: a passive, with the row standing_vow_2
        {
            SpellDef sworn = {id: SpellId(190), flags: Flags!SpellFlag(SpellFlag.passive)};
            TalentRowDef inCalm = {id: TalentRowId(4), moment: ChoiceMoment.inCalm};
            TalentDef vow = {id: row.talent, row: inCalm.id, spell: sworn.id};
            SpellEffectDef heals = {id: EffectId(cast(uint) tables.effects.length + 1), spell: sworn.id, kind: EffectKind.applyAura, aura: AuraKind.modHealingDonePercent, min: 20, max: 20};
            tables.spells ~= sworn;
            tables.effects ~= heals;
            tables.talentRows ~= inCalm;
            tables.talents ~= vow;
        }
        tables.talentRows ~= TalentRowDef(TalentRowId(1), 3_600_000, ChoiceMoment.once);    // the only one of the class, and it opens after everything here
        tables.talents ~= TalentDef(TalentId(5), rogue, TalentRowId(1), SpellId(spell("ice_lance")));
        auto rows = areaRows;
        if (!countdown)
            rows.kinds[0].startMs = 0;      // it begins at once
        const plan = AreaPlan(rows.areas[0], rows.kinds[0], flatGround, [Body(Vec3(0, 0, 0), 0), Body(Vec3(20, 0, 0), PI)]);
        const quiet = AreaPlan(rows.areas[1], rows.kinds[1], flatGround, [Body(Vec3(0, 0, 0), 0), Body(Vec3(5, 0, 0), 0)], people);
        const pairs = AreaPlan(rows.areas[2], rows.kinds[0], flatGround, plan.starts);
        AreaPlan[] rated;                       // for a rating, where there is one
        foreach (kind; rows.kinds)
            foreach (area; rows.areas)
                if (kind.rated && area.kind == kind.id && area.perSide <= 2)
                {
                    rated ~= AreaPlan(area, kind, flatGround, plan.starts);
                    rated[$ - 1].kind.startMs = rows.kinds[0].startMs;
                }
        house.matches = new Whereabouts(new AreaMaker(new Rules(tables), 8, yard ? [plan, quiet, pairs] ~ rated ~ beyond : [plan], 1, opponents, gates, items, honours, levels), house.characters, Entrants([mage, rogue], [ReservedNamesDef(1, ["Computer"])], itemTitles), partyRow, worldRows);
        return house;
    }

    /// Slow: a tenth of a second each way, and one packet in fifty lost.
    Guest connect(bool slow = false)
    {
        auto pair = memoryPair;
        gate.connected(pair.server);
        // a clock of its own, since this struct may move
        auto time = new double;
        *time = now;
        clocks ~= time;
        return Guest(slow ? simulate(pair.client, LinkSimulation(100, 0, 2, 100), 40 + clocks.length, () => *time) : pair.client);
    }

    /// Straight into the world, without waiting to hear whom they have.
    Guest login(ubyte account, bool slow = false)
    {
        auto guest = connect(slow);
        guest.send(Hello(protocolHash, 1, [account]));
        guest.send(PlayCharacter(1, chosen.get(account, account % 2 ? mage : rogue).value));
        return guest;
    }

    /// These read in every step, as a client does. While answers are more than a step late the clock stands, but the server goes on stepping:
    /// a test counts its time from when everybody is there. Tests that count the waiting itself use step.
    void run(double seconds, Guest*[] between...)
    {
        foreach (_; 0 .. cast(int)(seconds * 60 + 0.5))
        {
            now += 1 / 60.0;
            foreach (clock; clocks)
                *clock = now;
            foreach (guest; between)
                guest.read();
            step();
            while ((lateness > 1 || fault || badSeed) && characters.open.canFind!(one => one.kind != Request.Kind.play && one.kind != Request.Kind.keep))     // nobody waits for that
            {
                step();
                stood++;
            }
        }
    }

    /// One, and the clock stands.
    void step()
    {
        matches.step(gate, gate.poll(now, &matches.tickOf), now);
        gate.flush();
    }
}

struct Guest
{
    Connection link;
    ushort[] ops;
    Packet last;
    EnterArea area;                 /// the last one
    MatchState match;               /// the same
    CharacterAnswer answer;         /// the same
    bool loads;                     /// does not say that it has the place
    bool hesitates;                 /// is asked whether they are ready for a match, and does not say yes at once
    RatingRow[] ratings;            /// all that was ever told, in order
    SpawnUnit[ushort] units;        /// that are known there
    TalkPage[] pages;               /// all that was said to them alone
    PersonActs[] acts;
    BookRow[] book;
    MarkRow[] marks;
    size_t places;                  /// how many others the last snapshot had
    Spoken[] heard;
    SocialNotice[] notices;
    Relation[string] others;        /// whom they know, by name
    PartyState party;
    PartyNews news;
    Question[] questions;           /// that wait for an answer
    SeekState seeks;
    SeatNews seat;
    PlaceRow[] gate;                /// where the map in front of them leads
    MissionState mission;
    Rewarded[] rewards;
    FormsKnown forms;
    FormWon[] formsWon;
    FirstWins wins;
    Deeds[ushort] shown;            /// of those units, whatever they were told
    uint[][ushort] looks;           /// of those units, whatever they were told
    Belongings own;
    KnownLooks known;
    EquipmentSets sets;
    ItemAnswer[] itemAnswers;
    ForgeKnown[] materials;         /// all that was told
    ForgeOffer[] offers;            /// likewise
    UnitLooks[] dressed;            /// likewise
    CombatHit[] hits;
    Vitals[ushort] vitals;
    WatchedMoves moves;             /// the last ones
    DuelFlag[uint] flags;           /// that they see now, by number
    DuelBorder[] borders;           /// all that they were told of their own
    float[3] self;                  /// where they stand
    CastResult answered;            /// the last one
    uint steps;                     /// of theirs, for MoveInput
    Packet[] built;                 /// about worlds that players build, as they came
    Progress progress;
    ExperienceGained[] gained;

    void send(T)(const T message)
    {
        ByteWriter writer;
        encode(writer, message);
        link.send(cast(NetChannel) messageInfoFor!T.channel, messageInfoFor!T.op, writer.bytes);
        link.flush();
    }

    void sendRaw(ushort op, const(ubyte)[] body_)
    {
        link.send(NetChannel.reliable, op, body_);
        link.flush();
    }

    void read()
    {
        Packet packet;
        for (;;)
        {
            // a slow line can take a packet without giving one yet
            const before = link.statistics.receivedPackets;
            if (!link.receive(packet))
            {
                if (before == link.statistics.receivedPackets)
                    break;
                continue;
            }
            if (packet.op == Opcode.enterArea)
            {
                area = decode!EnterArea(packet.body_);
                units = null;
                looks = null;
                hits = null;
                vitals = null;
                flags = null;
                borders = null;
                steps = 0;
                match = MatchState.init;
                mission = MissionState.init;
                if (!loads)
                    send(AreaReady(area.matchId));
            }
            if (packet.op == Opcode.characterAnswer)
                answer = decode!CharacterAnswer(packet.body_);
            if (packet.op == Opcode.matchState)
                match = decode!MatchState(packet.body_);
            if (packet.op == Opcode.talkPage)
                pages ~= decode!TalkPage(packet.body_);
            if (packet.op == Opcode.personActs)
                acts ~= decode!PersonActs(packet.body_);
            if (packet.op == Opcode.missionBook)
                book = decode!MissionBook(packet.body_).all;
            if (packet.op == Opcode.marks)
                marks = decode!Marks(packet.body_).all;
            if (packet.op == Opcode.spoken)
                heard ~= decode!Spoken(packet.body_);
            if (packet.op == Opcode.socialNotice)
                notices ~= decode!SocialNotice(packet.body_);
            if (packet.op == Opcode.partyState)
                party = decode!PartyState(packet.body_);
            if (packet.op == Opcode.partyNews)
                news = decode!PartyNews(packet.body_);
            if (packet.op == Opcode.seekState)
                seeks = decode!SeekState(packet.body_);
            if (packet.op == Opcode.seatNews)
                seat = decode!SeatNews(packet.body_);
            if (packet.op == Opcode.placeList)
                gate = decode!PlaceList(packet.body_).all;
            if (packet.op == Opcode.missionState)
                mission = decode!MissionState(packet.body_);
            if (packet.op == Opcode.rewarded)
                rewards ~= decode!Rewarded(packet.body_);
            if (packet.op == Opcode.formsKnown)
                forms = decode!FormsKnown(packet.body_);
            if (packet.op == Opcode.formWon)
                formsWon ~= decode!FormWon(packet.body_);
            if (packet.op == Opcode.firstWins)
                wins = decode!FirstWins(packet.body_);
            if (packet.op == Opcode.deeds)
                shown[decode!Deeds(packet.body_).unit] = decode!Deeds(packet.body_);
            if (packet.op == Opcode.spawnUnit && decode!SpawnUnit(packet.body_).looks.length)
                looks[decode!SpawnUnit(packet.body_).unit] = decode!SpawnUnit(packet.body_).looks;
            if (packet.op == Opcode.unitLooks)
            {
                dressed ~= decode!UnitLooks(packet.body_);
                looks[dressed[$ - 1].unit] = dressed[$ - 1].looks;
            }
            if (packet.op == Opcode.forgeKnown)
                materials ~= decode!ForgeKnown(packet.body_);
            if (packet.op == Opcode.forgeOffer)
                offers ~= decode!ForgeOffer(packet.body_);
            if (packet.op == Opcode.belongings)
                own = decode!Belongings(packet.body_);
            if (packet.op == Opcode.knownLooks)
                known = decode!KnownLooks(packet.body_);
            if (packet.op == Opcode.equipmentSets)
                sets = decode!EquipmentSets(packet.body_);
            if (packet.op == Opcode.itemAnswer)
                itemAnswers ~= decode!ItemAnswer(packet.body_);
            if (packet.op == Opcode.combatHit)
                hits ~= decode!CombatHit(packet.body_);
            if (packet.op == Opcode.vitals)
                vitals[decode!Vitals(packet.body_).unit] = decode!Vitals(packet.body_);
            if (packet.op == Opcode.watchedMoves)
                moves = decode!WatchedMoves(packet.body_);
            if (packet.op == Opcode.progress)
                progress = decode!Progress(packet.body_);
            if (packet.op == Opcode.experienceGained)
                gained ~= decode!ExperienceGained(packet.body_);
            if (packet.op == Opcode.question)
            {
                const asked = decode!Question(packet.body_);
                if (asked.kind == QuestionKind.match && !hesitates)
                    send(AnswerQuestion(asked.number, true));
                else
                    questions ~= asked;
            }
            if (packet.op == Opcode.ratings)
                ratings ~= decode!Ratings(packet.body_).all;
            if (packet.op == Opcode.questionGone)
            {
                import std.algorithm : remove;
                const gone = decode!QuestionGone(packet.body_).number;
                questions = questions.remove!(one => one.number == gone);
            }
            if (packet.op == Opcode.relations)
            {
                others = null;
                foreach (one; decode!Relations(packet.body_).all)
                    others[one.name] = one;
            }
            if (packet.op == Opcode.relationChanged)
            {
                const one = decode!RelationChanged(packet.body_).one;
                others[one.name] = one;
                if (one.kind == RelationKind.none)
                    others.remove(one.name);
            }
            if (packet.op == Opcode.spawnUnit)
                units[decode!SpawnUnit(packet.body_).unit] = decode!SpawnUnit(packet.body_);
            if (packet.op == Opcode.renamed)
                units[decode!Renamed(packet.body_).unit].name = decode!Renamed(packet.body_).name;
            if (packet.op == Opcode.removeUnit)
                units.remove(decode!RemoveUnit(packet.body_).unit);
            if (packet.op == Opcode.snapshot)
            {
                const now = decode!Snapshot(packet.body_);
                places = now.movers.length;
                self = now.self.position;
            }
            if (packet.op == Opcode.castAnswer)
                answered = decode!CastAnswer(packet.body_).result;
            if (packet.op == Opcode.duelBorder)
                borders ~= decode!DuelBorder(packet.body_);
            if (packet.op == Opcode.duelFlag)
            {
                const flag = decode!DuelFlag(packet.body_);
                if (flag.state == FlagState.gone)
                    flags.remove(flag.number);
                else
                    flags[flag.number] = DuelFlag(flag.number, flag.state, flag.end, flag.yours, flag.position, flag.facing, flag.sides.dup);
            }
            if (packet.op >= Opcode.placePieces && packet.op <= Opcode.blueprints)
                built ~= packet;
            ops ~= packet.op;
            last = packet;
        }
        link.flush();
    }

    size_t got(ushort op) const
    {
        import std.algorithm : count;

        return ops.count(op);
    }

    /// The last message, which must be of this kind.
    T final_(T)()
    {
        read();
        assert(last.op == messageInfoFor!T.op);
        return decode!T(last.body_);
    }
}
