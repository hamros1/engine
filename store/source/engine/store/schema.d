/// Numbered steps that bring the tables of a database to what the program needs.
module engine.store.schema;

import engine.store.database;
import std.conv : text;

struct SchemaStep
{
    uint number;                    /// 1, 2, 3 and so on
    string sql;                     /// statements, without begin and commit
}

/// Runs the steps that are missing, each in one transaction with its line in schema_steps. Whoever calls it holds the lock. It refuses a database
/// whose steps are not the first ones of these, word for word.
void bringUp(Database database, const SchemaStep[] steps)
{
    database.run("create table if not exists schema_steps (number integer primary key, checksum text not null, applied_at timestamptz not null default now())");
    const done = database.run("select number, checksum from schema_steps order by number");
    if (done.length > steps.length)
        throw new StoreException(Trouble.refused, text("the database is newer than this program: it has ", done.length, " steps of the schema, and the program knows ", steps.length));
    foreach (i, ref step; steps)
    {
        assert(step.number == i + 1, "steps are numbered without gaps");
        const checksum = checksumOf(step.sql);
        if (i < done.length)
        {
            if (done.get!uint(i, 0) != step.number)
                throw new StoreException(Trouble.refused, text("step ", step.number, " of the schema is missing in the database, but a later one is there"));
            if (done.get(i, 1) != checksum)
                throw new StoreException(Trouble.refused, text("step ", step.number, " of the schema was changed after this database had used it"));
            continue;
        }
        database.transaction({
            database.script(step.sql);
            database.run("insert into schema_steps (number, checksum) values ($1, $2)", step.number, checksum);
        });
    }
}

private string checksumOf(string sql) pure @safe
{
    import std.digest : LetterCase, toHexString;
    import std.digest.sha : sha256Of;

    return sha256Of(sql).toHexString!(LetterCase.lower).idup;
}
