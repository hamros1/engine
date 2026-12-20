/// rehearse [folder of the repository]
module engine.apps.rehearse.main;

import engine.apps.rehearse.files : baseline, smallArena;
import engine.apps.rehearse.line : Quality;
import engine.apps.rehearse.play : play;
import std.stdio : writefln, writeln;

void main(string[] arguments)
{
    const root = arguments.length > 1 ? arguments[1] : ".";
    auto tables = baseline(root);       // not const, because play changes its own copy
    const places = smallArena(root);
    static immutable lines = [
        Quality("same room"), Quality("good", 40, 5, 0.1), Quality("ordinary", 100, 20, 1),
        Quality("poor", 200, 60, 5), Quality("awful", 300, 150, 15),
    ];
    foreach (inOrder; [false, true])
    foreach (calm; [true, false])
    {
        writeln(inOrder ? "\nTCP. " : "\nUDP. ", calm ? "Nobody interferes, five minutes:" : "An enemy slows and holds the player, five minutes:");
        writefln("%-10s %5s %7s %5s | %-30s %8s %10s | %-37s", "line", "ping", "jitter", "loss", "corrections, largest",
            "net", "roughest", "enemy: age, furthest off, roughest");
        foreach (Quality quality; lines)
        {
            quality.inOrder = inOrder;
            const r = play(tables, places, quality, 300, calm, 1);
            writefln("%-10s %5.0f %7.0f %4.1f%% | %4d of %4d (%4.1f%%), %5.2f yd %5.2f yd %7.2f yd | %4.0f ms, %5.2f yd, %5.2f yd", quality.name,
                quality.pingMs, quality.jitterMs, quality.loss, r.corrections, r.answers, 100.0 * r.corrections / max1(r.answers),
                r.largest, r.largestNet, r.roughest, r.enemyAgeMs, r.enemyOff, r.enemyRoughest);
        }
    }
    writeln("\nLargest is one physical correction. Net is the largest physical correction over all deliveries in one step.");
    writeln("Roughest is the longest distance shown in one step. Running is 0.12 yd, landing after a fall from the ledge 0.22.");
}

private int max1(int value) @safe pure nothrow @nogc
{
    return value > 0 ? value : 1;
}
