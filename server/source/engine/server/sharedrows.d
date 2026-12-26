/// The rows that the server and every client must have alike. A client that lacks one of them would stop at the first message that names it.
module engine.server.sharedrows;

import engine.game.defs : Tables;
import engine.game.forging : ForgeTables;
import engine.game.mission : MissionTables;
import engine.game.worldrows : WorldTables;
import engine.server.people : PeopleTables;
import std.meta : AliasSeq;

/// Those of every place. What stands on each map belongs to them too: engine.game.mapdata.MapTables.
alias SharedRows = AliasSeq!(Tables, ForgeTables, MissionTables, PeopleTables, WorldTables);
