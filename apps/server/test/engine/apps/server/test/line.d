/// A line to PostgreSQL that can go silent: what is sent on it goes nowhere, and nobody closes it.
module engine.apps.server.test.line;

import core.atomic : atomicLoad, atomicStore;
import core.thread : Thread;
import core.time : msecs;
import engine.store : Address, Database;
import engine.store.testing : TestDatabase;
import std.conv : text;
import std.process : environment;
import std.socket;

final class Line
{
    const Address address;              /// goes to the database through this line

    private static struct Pair
    {
        Socket here, there;             /// the program's side, and PostgreSQL's
        bool over;
    }

    private Socket door;
    private const string behind;
    private Pair[] pairs, silent;       /// silent: nobody reads or closes them any more
    private Thread thread;
    private shared bool frozen, isFrozen, ends;

    /// With a folder the program connects to a socket in it, and else over TCP. PostgreSQL itself only ever hears of its local socket.
    this(const TestDatabase made, string folder = null)
    {
        auto database = new Database(made.address);
        scope (exit)
            database.close();
        const port = database.run("show port").get(0, 0);
        behind = text(environment.get("PGHOST", "/var/run/postgresql"), "/.s.PGSQL.", port);       // where Debian's libpq looks too. Only an administrator may ask PostgreSQL
        if (folder.length)
        {
            door = new Socket(AddressFamily.UNIX, SocketType.STREAM);
            door.bind(new UnixAddress(text(folder, "/.s.PGSQL.", port)));
        }
        else
        {
            door = new TcpSocket;
            door.bind(new InternetAddress("127.0.0.1", InternetAddress.PORT_ANY));
        }
        address = Address(folder.length ? text("host=", folder, " port=", port) : text("host=127.0.0.1 port=", door.localAddress.toPortString), made.address.name);
        door.listen(10);
        thread = new Thread(&run);
        thread.start();
    }

    /// Every connection there is stays silent for ever, and new ones until it is taken back.
    void freeze(bool on)
    {
        atomicStore(frozen, on);
        while (atomicLoad(isFrozen) != on)
            Thread.sleep(1.msecs);
    }

    void close()
    {
        atomicStore(ends, true);
        thread.join();
        foreach (pair; pairs ~ silent)
        {
            pair.here.close();
            pair.there.close();
        }
        door.close();
    }

    private void run()
    {
        while (!atomicLoad(ends))
        {
            const now = atomicLoad(frozen);
            if (now)
            {
                silent ~= pairs;
                pairs = null;
            }
            atomicStore(isFrozen, now);
            if (now)
            {
                Thread.sleep(1.msecs);
                continue;
            }
            auto ready = new SocketSet;
            ready.add(door);
            foreach (pair; pairs)
            {
                ready.add(pair.here);
                ready.add(pair.there);
            }
            if (Socket.select(ready, null, null, 5.msecs) <= 0)
                continue;
            foreach (ref pair; pairs)
                pair.over = ready.isSet(pair.here) && !passed(pair.here, pair.there) || ready.isSet(pair.there) && !passed(pair.there, pair.here);
            Pair[] left;
            foreach (pair; pairs)
                if (pair.over)
                {
                    pair.here.close();
                    pair.there.close();
                }
                else
                    left ~= pair;
            pairs = left;
            if (ready.isSet(door))
            {
                auto pair = Pair(door.accept, new Socket(AddressFamily.UNIX, SocketType.STREAM));
                pair.there.connect(new UnixAddress(behind));
                pairs ~= pair;
            }
        }
    }

    private static bool passed(Socket from, Socket to)
    {
        ubyte[4096] bytes;
        const count = from.receive(bytes[]);
        for (ptrdiff_t sent; sent < count;)
        {
            const more = to.send(bytes[sent .. count]);
            if (more <= 0)
                return false;
            sent += more;
        }
        return count > 0;
    }
}
