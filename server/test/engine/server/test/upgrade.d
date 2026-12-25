/// The database of somebody who has played before all of this was joined: it stands at step 6, with something in every table, and comes to the last step without losing any of it.
module engine.server.test.upgrade;

import engine.game.defs : ClassId, TalentId;
import engine.game.spiritdefs : Ground;
import engine.game.spirits : Worn;
import engine.game.talks : MissionDone, MissionId;
import engine.server.characters;
import engine.server.characters.tables : schema;
import engine.server.test.ends : endOf, ratedEnd;
import engine.server.test.records : Asker;
import engine.server.test.support : mage, rogue;
import engine.server.test.tables : InTables, withTables;
import engine.store;
import std.conv : text;

private immutable string[] rowsAtSix = [
    "insert into server_runs default values", "insert into server_runs default values",
    "insert into players (auth_account) values (700), (701), (702)",
    "insert into characters (account, name, name_key, class, matches_played) select account, 'Erna', 'erna', 1, 5 from players where auth_account = 700",
    "insert into characters (account, name, name_key, class, matches_played) select account, 'Bo', 'bo', 2, 3 from players where auth_account = 701",
    "insert into receipts (run, area, account) select 1, 4, account from players where auth_account < 702",
    "insert into relations (account, other, kind) select a.account, b.account, 2 from players a, players b where a.auth_account + b.auth_account = 1401",
    "insert into reports (account, other, lines, run, request) select a.account, b.account, 'a line', 1, 9 from players a, players b where a.auth_account = 700 and b.auth_account = 701",
    "insert into missions_done (account, mission, run, area) select account, 1, 1, 5 from players where auth_account < 702",
    "insert into missions_done (account, mission, run, area, at) select account, 2, 2, 6, now() + interval '1 minute' from players where auth_account = 700",
    "insert into talents_kept (account, talent) select account, talent from players, (values (13), (77)) as chosen (talent) where auth_account = 700",
];

unittest // from step 6 to the last, in one row without gaps. Two people, what they have played, chosen and done, and whom they know
{
    foreach (i, ref one; schema)
        assert(one.number == i + 1, text(i));
    withTables((InTables shelf) {
        {
            auto before = new Database(shelf.made.address);
            scope (exit)
                before.close();
            bringUp(before, schema[0 .. 6]);
            foreach (line; rowsAtSix)
                before.run(line);
        }
        foreach (start; 0 .. 2)                     // the second start finds everything done
        {
            auto asker = Asker(shelf);
            const run = asker.run;
            assert(run == 3 + start);
            const erna = asker.look(700), bo = asker.look(701);
            assert(erna.name == "Erna" && erna.class_ == mage && erna.played == 5 + 2 * start && erna.kept == [TalentId(13), TalentId(77)], text(erna));
            assert(bo.name == "Bo" && bo.class_ == rogue && bo.played == 3 + 2 * start && !bo.kept.length, text(bo));
            assert(erna.done == [MissionDone(MissionId(1), 1 + start), MissionDone(MissionId(2), 1)] && bo.done == [MissionDone(MissionId(1), 1 + start)], text(erna.done, bo.done));
            assert(!asker.look(702).number);

            Request look = {kind: Request.Kind.look, account: 700};
            const known = asker.answer(look).known;
            assert(known.length == 1 && known[0].account == 701 && known[0].tie != Tie.init);

            // and what is new can be written beside it
            if (start)
            {
                assert(erna.worn == [Worn(mage, Ground.matches, [TalentId(14), TalentId(121)])], text(erna.worn));
                continue;
            }
            assert(!erna.worn.length);
            Request keep = {kind: Request.Kind.keep, account: 700, kept: erna.kept, worn: [Worn(mage, Ground.matches, [TalentId(14), TalentId(121)])]};
            assert(!asker.answer(keep).fault.length);
            Request won = {kind: Request.Kind.missionWon, end: endOf(run, 7, [700, 701]), mission: MissionId(1)};
            assert(asker.answer(won).times == [2, 2]);
            foreach (area; 8 .. 10)
                assert(!asker.ended(endOf(run, area, [700, 701])).fault.length);
        }
        auto after = new Database(shelf.made.address);
        scope (exit)
            after.close();
        assert(after.run("select count(*) from receipts").get!uint(0, 0) == 6 && after.run("select count(*) from reports").get!uint(0, 0) == 1);
    });
}
