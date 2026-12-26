/// Only for tests: databases that come and go with them.
module engine.store.testing;

import engine.platform.files : testSetting;
import engine.store.database;

/// A new and empty database, beside the one that local/test-database.txt names. Nothing else is ever touched or dropped.
final class TestDatabase
{
    const Address address;
    private Database beside;

    private this(const Address address, Database beside)
    {
        this.address = address;
        this.beside = beside;
    }

    /// Null without the setting, and then a line says SKIPPED.
    static TestDatabase made(string root)
    {
        import std.format : format;
        import std.random : unpredictableSeed;

        const where = testSetting(root, "test-database", "the tests with a database");
        if (!where.length)
            return null;
        auto beside = new Database(Address(where));
        const name = format!"engine_test_%016x"(unpredictableSeed!ulong);
        beside.script("create database " ~ name);       // refused if there is one
        return new TestDatabase(Address(where, name), beside);
    }

    /// Ends whoever is still connected to it, also when somebody connects at that very moment.
    void drop()
    {
        foreach_reverse (left; 0 .. 100)
            try
            {
                // "with (force)" is refused while PostgreSQL's own cleaning is in it, which ends by itself without that
                beside.run("select pg_terminate_backend(pid) from pg_stat_activity where datname = $1 and backend_type = 'client backend'", address.name);
                beside.script("drop database " ~ address.name);
                break;
            }
            catch (StoreException problem)
                if (problem.trouble != Trouble.busy || !left)
                    throw problem;
        beside.close();
    }

    /// Ends the connection to this database that this process serves, and waits until it is gone. Its number alone could be somebody else's by now.
    void cut(int process)
    {
        beside.run("select pg_terminate_backend(pid) from pg_stat_activity where pid = $1 and datname = $2", process, address.name);
        while (beside.run("select 1 from pg_stat_activity where pid = $1 and datname = $2", process, address.name).length) {}
    }
}
