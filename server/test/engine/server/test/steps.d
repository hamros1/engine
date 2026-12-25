/// Steps of the schema that change what was saved before them.
module engine.server.test.steps;

import engine.game.talks : MissionId;
import engine.server.characters;
import engine.server.test.ends : endOf;
import engine.server.test.records;
import engine.server.test.tables : InTables, withTables;
import engine.store;
import std.conv : text;

unittest // The step to one row for each win, on a database from before it with two missions done: both are kept with their receipts, and the next win is a second row
{
    import engine.game.talks : MissionDone;
    import engine.server.characters.tables : schema;

    withTables((InTables shelf) {
        {
            auto before = new Database(shelf.made.address);
            scope (exit)
                before.close();
            bringUp(before, schema[0 .. 7]);
            before.run("insert into server_runs default values");
            before.run("insert into players (auth_account) values (700)");
            before.run("insert into missions_done (account, mission, run, area, at) select account, 2, 1, 5, now() - interval '2 days' from players");
            before.run("insert into missions_done (account, mission, run, area, at) select account, 1, 1, 8, now() - interval '1 day' from players");
        }
        auto asker = Asker(shelf);
        const run = asker.run;
        assert(asker.answer(named(700, "Erna")).made == Made.done);
        assert(asker.look(700).done == [MissionDone(MissionId(2), 1), MissionDone(MissionId(1), 1)], text(asker.look(700)));
        Request again = {kind: Request.Kind.missionWon, end: endOf(run, 5, [700]), mission: MissionId(2)};
        const won = asker.answer(again);
        assert(won.isNew == [false] && won.times == [2]);
        assert(asker.look(700).done == [MissionDone(MissionId(2), 2), MissionDone(MissionId(1), 1)]);
    });
}
