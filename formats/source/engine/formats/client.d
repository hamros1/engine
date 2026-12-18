/// Which of a client's archives belong to 3.3.5a, and in which order.
module engine.formats.client;

import engine.assets.files : FileSource, LayeredSource;
import engine.formats.mpq : Mpq, ReadAt;

/// A later archive replaces files of an earlier one. Archives that others added to a client are left out.
private immutable archives = [
    "common.MPQ", "common-2.MPQ", "expansion.MPQ", "lichking.MPQ", "enUS/locale-enUS.MPQ", "enUS/expansion-locale-enUS.MPQ",
    "enUS/lichking-locale-enUS.MPQ", "patch.MPQ", "patch-2.MPQ", "patch-3.MPQ", "enUS/patch-enUS.MPQ", "enUS/patch-enUS-2.MPQ",
    "enUS/patch-enUS-3.MPQ",
];

/// The argument opens an archive by its name below the client's folder.
FileSource clientFiles(scope ReadAt delegate(string name) open)
{
    FileSource[] layers;
    foreach (name; archives)
        layers ~= new Mpq(open("Data/" ~ name));
    return new LayeredSource(layers);
}
