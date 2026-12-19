/// The tables that are rehearsed with: the first set of data/content_sets.txt.
module engine.apps.rehearse.files;

import engine.assets.content : Content;
import engine.game.defs : Tables;
import engine.game.mapdata : MapTables;
import engine.server.area : AreaDef;

Tables baseline(string root)
{
    return Content.named(root).load!Tables;
}

MapTables smallArena(string root)
{
    return Content.named(root).load!MapTables;
}

AreaDef[] areas(string root)
{
    struct ServerTables { AreaDef[] areas; }
    return Content.named(root).load!ServerTables.areas;
}
