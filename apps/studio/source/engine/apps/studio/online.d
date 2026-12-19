/// The local gate, its development certificate and Studio's simulated line.
module engine.apps.studio.online;

import engine.net : Connection, connectTls, Endpoint, gateAlpn, LinkSimulation, simulate, TlsTrust;

Connection localServer(ushort port, bool loss, string ticket)
{
    import engine.core.hash : stableHash;
    import engine.platform.files : readTextFile;
    import std.string : strip;

    const trust = TlsTrust.pin(readTextFile("local/server/fingerprint.txt").strip);
    auto link = connectTls(Endpoint("127.0.0.1", port), trust, gateAlpn);
    // The same delayed line and retry time as the Step 2 rehearsals, independently seeded per player.
    return loss ? simulate(link, LinkSimulation(100, 0, 2, 100), stableHash(ticket)) : link;
}
