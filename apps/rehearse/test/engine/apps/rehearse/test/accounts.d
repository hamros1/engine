/// Whoever plays in a rehearsal, as the server keeps them.
module engine.apps.rehearse.test.accounts;

import engine.server.characters : Characters;
import engine.server.characters.memory : Memory;
import std.conv : to;

/// Accounts from 1 on, named Player1 and so on.
Characters playersNamed(size_t count)
{
    auto memory = new Memory;
    foreach (account; 1 .. count + 1)
        memory.add(account, "Player" ~ account.to!string);
    return new Characters(memory, 80);
}
