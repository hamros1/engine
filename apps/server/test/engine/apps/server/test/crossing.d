/// Six against six over one place, from the rows to the end of the match.
module engine.apps.server.test.crossing;

import core.thread : Thread;
import core.time : msecs;
import engine.apps.server.house : House, MindTables, opponentsOf, plansOf;
import engine.apps.server.test.booth : Booth;
import engine.apps.server.test.playing : curseMelee, Player;
import engine.assets.content : Content;
import engine.core.random : Random;
import engine.game.defs : ClassId, ModeId, Tables, TalentId;
import engine.game.events : UnitDied;
import engine.game.practiceways : anyVow;
import engine.game.rules : Rules;
import engine.game.spirits : mostOf, SetFailure, whyNotWear;
import engine.game.unit : UnitId;
import engine.net : certificateFingerprint, developmentIdentity, Endpoint;
import engine.platform.securefiles : TemporaryDirectory;
import engine.protocol;
import engine.server.area : Area, Seat;
import engine.server.areamaker : AreaMaker, beside;
import engine.server.characters.memory : Memory;
import std.algorithm : canFind, filter, find, max;
import std.array : array;
import std.conv : text;
import std.sumtype : match;

private enum hold = ModeId(4);

/// A vow, as many spirits as fit, a nature and perhaps what it leans to: whatever the dice give and one may wear together.
private TalentId[] anyWhole(const Rules rules, ClassId class_, ref Random dice)
{
    TalentId[] all, from;
    foreach (ref row; rules.tables.talents)
        if (mostOf(rules, row.row))
            from ~= row.id;
    foreach (turn; 0 .. 2)              // what leans needs its nature first
    {
        auto left = from.dup;
        while (left.length)
        {
            const at = dice.below(cast(uint) left.length);
            if (!all.canFind(left[at]) && whyNotWear(rules, class_, all ~ left[at]) == SetFailure.none)
                all ~= left[at];
            left = left[0 .. at] ~ left[at + 1 .. $];
        }
    }
    return all;
}

unittest // twelve computers play it to its end, and all twelve are told everything as people are. They fall, come back, and take the place. In the last two everybody wears all they can
{
    const content = Content.named("../..", "free");
    const rules = new Rules(content.load!Tables), rows = content.load!MindTables;
    const plan = plansOf(content).find!(one => one.area.mode == hold)[0];
    const minds = opponentsOf(rows, rules).filter!(one => !one.isCreature).array;
    foreach (seed; 1 .. 5)
    {
        auto dice = Random(seed);
        Seat[] seats;
        size_t[] chosen;
        foreach (i; 0 .. 12)
        {
            chosen ~= (i + seed * 5) % minds.length;
            const class_ = minds[chosen[$ - 1]].class_;
            auto wears = seed < 3 ? [anyVow(rules, dice)] : anyWhole(rules, class_, dice);
            seats ~= Seat("Computer", class_, 80, cast(ubyte)(i % 2), beside(plan.starts[i % 2], i / 2), wears);
        }
        auto area = new Area(plan.kind, rules, plan.map, plan.area.mode, 1, 8, seats, seed, plan.area.map, plan.held);
        foreach (i, which; chosen)
            area.seat(UnitId(cast(uint) i + 1), minds[which].made(Random(seed, cast(uint) i)));
        foreach (i; 0 .. 12)
            area.enter(UnitId(i + 1));
        foreach (i, ref seat; seats)
            assert(seed < 3 || seat.kept.length >= 3 && area.state.unit(UnitId(cast(uint) i + 1)).talents == seat.kept, text(seat.kept));
        size_t[12] bytes;
        size_t falls, returns, steps, held, most;
        while (!area.isOver)
        {
            area.advance();
            size_t now;
            foreach (i; 0 .. 12)
                foreach (ref message; area.take(UnitId(i + 1)))
                {
                    bytes[i] += message.body_.length + 4;
                    if (!i)
                        now += message.body_.length + 4;
                }
            most = max(most, now);
            steps++;
            foreach (ref event; area.state.events)
                event.match!((const UnitDied _) { falls++; }, (const _) {});
            returns += area.state.returned.length;
            held += area.state.holding.holder != 255;
            assert(steps <= 72_000 + 1, "no end");
        }
        // Measured on 24 December 2026: 6.2 KB a second for one, and 2 KB in the largest step
        assert(bytes[0] / (steps / 60) < 8 * 1024 && most < 4 * 1024, text(bytes[0] / (steps / 60), " ", most));
        assert(falls > 12 && returns > 6 && held > steps / 4, text(falls, " ", returns, " ", held));
        assert(area.state.rounds.won.length, "nobody ever won a round");
    }
}

unittest // Whoever seeks this mode is led to the one place where it is played, never for a rating, and nobody who seeks another comes there
{
    const content = Content.named("../..", "free");
    const rules = new Rules(content.load!Tables);
    const maker = new AreaMaker(rules, 8, plansOf(content), 1, opponentsOf(content.load!MindTables, rules));
    foreach (size; 1 .. 8)
        foreach (rated; [false, true])
            assert((maker.arenaFor(hold, size, rated) !is null) == (size == 6 && !rated), text(size, rated));
    const plan = maker.arenaFor(hold, 6, false);
    assert(plan.area.mode == hold && plan.area.perSide == 6 && plan.kind.readyMs == 60_000 && plan.kind.aloneMs == 15_000);
    assert(!maker.arenaFor(ModeId(99), 1, false));
    foreach (size; [1, 2, 3, 5])
        assert(maker.arenaFor(ModeId(1), size, false).area.mode != hold);
}

unittest // One person seeks this mode, the computers take the other eleven seats, and then the line is lost for good. A minute later nobody is left, and the match is over and counts for nobody
{
    const content = Content.named("../..", "free");
    auto folder = TemporaryDirectory.create;
    const identity = developmentIdentity(folder.path);
    const booth = Booth.opened;
    auto records = new Memory;
    auto house = new House(Endpoint("127.0.0.1", 0), identity, 3, content, records, booth.checker);
    const pin = certificateFingerprint(identity.certificatePem);
    auto one = Player(house.port, pin, booth.ticket(1), "Erna", curseMelee);
    double time = 0;
    uint enters;
    bool sought;
    foreach (i; 0 .. 60 * 60)
    {
        house.step(time += 1 / 60.0);
        one.read();
        if (i % 120 == 0)
            one.send(Ping(i, 0));
        if (!sought && one.got(Opcode.snapshot))
        {
            sought = true;
            one.send(SeekMatch(true, hold.value, 6));
        }
        if (one.got(Opcode.pointState))
            break;
        Thread.sleep(1.msecs);
    }
    assert(house.running == 1 && one.got(Opcode.enterArea) == 2 && one.got(Opcode.pointState) && time > 15);
    one.link.close();
    const lost = time;
    while (house.running && time < lost + 21 * 60)
        house.step(time += 1 / 60.0);
    assert(time > lost + 59 && time < lost + 75 && !house.running, text(time - lost));     // and the moment until the loss is known
    foreach (_; 0 .. 600)
        house.step(time += 1 / 60.0);
    auto again = Player(house.port, pin, booth.ticket(1), "Erna", curseMelee);
    uint played = uint.max;
    foreach (i; 0 .. 60 * 20)
    {
        house.step(time += 1 / 60.0);
        again.read();
        if (again.last.op == Opcode.characters && played == uint.max)
            played = decode!Characters(again.last.body_).all[0].played;
        Thread.sleep(1.msecs);
        if (again.got(Opcode.snapshot))
            break;
    }
    assert(played == 0, text(played));
}
