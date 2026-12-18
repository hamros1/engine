module engine.apps.cook.main;

import engine.formats.client : clientFiles;
import engine.formats.map : readMap;
import engine.platform.files : localSetting, OpenFile;
import std.stdio : stderr, writeln;

/// For now only reads a map and says what is in it.
int main(string[] arguments)
{
    if (arguments.length != 3)
    {
        stderr.writeln("cook ROOT MAP, for example: cook . pvpzone05");
        return 2;
    }
    const folder = localSetting(arguments[1], "wow");
    if (folder == "")
    {
        stderr.writeln("write the folder of your 3.3.5a client into local/wow.txt");
        return 1;
    }
    const map = readMap(clientFiles(name => &new OpenFile(folder ~ "/" ~ name).readAt), arguments[2]);
    writeln(map.tiles.length, " tiles, ", map.placements.length, " placements of ", map.models.length, " models, ", map.textures.length, " textures");
    return 0;
}
