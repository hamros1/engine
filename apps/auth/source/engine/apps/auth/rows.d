/// What auth reads of data.
module engine.apps.auth.rows;

import engine.auth : LimitsDef;

struct AuthTables
{
    LimitsDef[] limits;
}

/// One in each line, the most used first.
enum commonPasswords = import("common_passwords.txt");
