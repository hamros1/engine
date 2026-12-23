/// How the server bears with a database that is slow or gone. In data/server.
module engine.server.characters.saving;

import engine.core.log : Log;
import engine.core.table : Key, Table;

@Table("saving") struct SavingDef
{
    @Key uint id;
    uint slowMs;                    /// the oldest open request is so old: a line in the log. 0: never
    uint awayMs;                    /// so old: who logs in is told at once that the server cannot save, and no match begins. 0: never
    uint stopMs;                    /// at its end the server goes on saving for so long at the most
    uint mostOpen;                  /// more open requests at once are an alarm. 0: never
}

struct SavingTables
{
    SavingDef[] saving;
}

/// Told by nothing but how old the oldest open request is.
enum Storage { well, slow, away }

/// Watches that age, and writes in the log when something changes.
package struct Watch
{
    private const SavingDef rules;
    private const Log log;
    private Storage storage_;
    private bool crowded;

    Storage storage() const @safe
    {
        return storage_;
    }

    /// Once in every step: how many are open, and how old the oldest of them is.
    void look(size_t open, double oldestMs) @safe
    {
        const now = !open ? Storage.well : rules.awayMs && oldestMs >= rules.awayMs ? Storage.away
            : rules.slowMs && oldestMs >= rules.slowMs ? Storage.slow : Storage.well;
        if (now != storage_)
            final switch (now)
            {
            case Storage.well:
                log.info!"saving works again, %s requests are open"(open);
                break;
            case Storage.slow:
                log.warning!"saving is slow: the oldest of %s open requests has waited for %.1f s"(open, oldestMs / 1000);
                break;
            case Storage.away:
                log.error!"saving does not work: the oldest of %s open requests has waited for %.1f s"(open, oldestMs / 1000);
                break;
            }
        storage_ = now;
        const many = rules.mostOpen && open > rules.mostOpen;
        if (many && !crowded)
            log.error!"%s requests wait to be saved, more than %s"(open, rules.mostOpen);
        crowded = many;
    }
}
