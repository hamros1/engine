/// The gate and the matches behind one address, with development tickets.
module engine.apps.server.house;

import engine.core.hash : stableHash;
import engine.core.table : Table;
import engine.core.tabletext : loadTables, rowNames;
import engine.game.defs : ClassId, Tables;
import engine.game.mapdata : buildCollision, MapTables, standingAt;
import engine.game.rules : Rules;
import engine.net : Endpoint, gateAlpn, TlsIdentity, TlsListener;
import engine.protocol.messages : RefusedReason;
import engine.server.area : AreaDef;
import engine.server.gate : Admission, Gate, GateRules;
import engine.server.matches : Character, Matches, MatchPlan;
import std.algorithm : all, countUntil, findSplit;
import std.ascii : isAlpha;
import std.file : exists, readText;
import std.path : buildPath;
import std.traits : getUDAs;

private struct ServerTables
{
    AreaDef[] areas;
}

final class House
{
    private enum ubyte highest = 80;

    private TlsListener listener;
    private Gate gate;
    private Matches matches;
    private string[] classes;
    private const Tables tables;
    private Character[ulong] characters;    /// of everybody who has been here

    /// Root is the folder of the repository. Only this machine can connect, since the tickets prove nothing.
    this(string root, ushort port, TlsIdentity identity, ulong seed, bool trial = false)
    {
        string all;
        auto folders = ["data/baseline", "data/tuning"];
        if (trial)
            folders ~= "data/trial/rules";
        auto rows = load!Tables(root, folders, all);
        const places = load!MapTables(root, [trial ? "data/trial/map" : "data/maps/small_arena"], all);
        const areas = load!ServerTables(root, ["data/server"], all).areas;
        classes = rowNames("classes", readText(buildPath(root, trial ? "data/trial/rules" : "data/baseline", "classes.txt")));
        tables = rows;
        MatchPlan plan = {area: areas[0], rules: new Rules(rows), map: buildCollision(places), mode: rows.matchModes[0].id,
            rulesNumber: cast(uint) stableHash(all), starts: [standingAt(places, places.markers[0].name), standingAt(places, places.markers[1].name)]};
        listener = new TlsListener(Endpoint("127.0.0.1", port), identity, gateAlpn);
        gate = new Gate(GateRules.init, &check);
        matches = new Matches(plan, account => characters[account], seed);
    }

    ushort port() const
    {
        return listener.port;
    }

    size_t connections() const
    {
        return gate.count;
    }

    size_t running() const
    {
        return matches.count;
    }

    /// Call it 60 times a second.
    void step(double now)
    {
        while (auto link = listener.receive())
            gate.connected(link);
        matches.step(gate, gate.poll(now, &matches.tickOf), now);
        gate.flush();
    }

    /// Tells everybody. Go on calling step for a second.
    void close()
    {
        gate.close();
        listener.close();
    }

    /// NAME/CLASS, such as Erna/mage in data/baseline/classes.txt. Whoever gives the same name is the same account.
    private Admission check(const(ubyte)[] ticket)
    {
        const parts = (cast(const(char)[]) ticket).findSplit("/");
        const class_ = classes.countUntil(parts[2]);
        if (parts[0].length < 2 || parts[0].length > 12 || !parts[0].all!isAlpha || class_ < 0)
            return Admission(false, 0, RefusedReason.badTicket);
        const account = stableHash(parts[0]);
        characters[account] = Character(parts[0].idup, tables.classes[class_].id, highest);
        return Admission(true, account);
    }
}

private T load(T)(string root, string[] folders, ref string all)
{
    string[string] files;
    static foreach (i; 0 .. T.tupleof.length)
    {{
        enum name = getUDAs!(typeof(T.tupleof[i][0]), Table)[0].name;
        foreach_reverse (folder; folders)
        {
            const path = buildPath(root, folder, name ~ ".txt");
            if (exists(path))
            {
                all ~= files[name] = readText(path);
                break;
            }
        }
    }}
    return loadTables!T(files);
}
