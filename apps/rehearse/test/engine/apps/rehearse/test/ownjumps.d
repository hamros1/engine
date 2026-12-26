/// Our own rows on a poor line: rounds with a break before each, a shorter jump and a second one in the air.
module engine.apps.rehearse.test.ownjumps;

import engine.apps.rehearse.line : Quality;
import engine.apps.rehearse.play : play;
import engine.assets.content : Content;
import engine.game.defs : Tables;
import engine.game.mapdata : MapTables;
import std.conv : text;

unittest // In the break before the first round, 480 steps, nobody walks on either side. After it no answer moves one's own unit by a yard,
// and on a line that loses nothing none does by more than what counts as a correction, 0.011
{
    const content = Content.named("../..", "free");
    const tables = content.load!Tables;
    assert(tables.matchModes[0].breakMs == 8000 && tables.movement[0].airJumpSpeed > 0);
    foreach (map; ["court", "old_crossing"])
        foreach (ulong seed; 1 .. 6)
        {
            const poor = play(content.load!Tables, content.at(map).load!MapTables, Quality("", 200, 60, 5), 60, true, seed);
            // ours: 0.49 is the most in 40 seeds
            assert(poor.largestNet < 1 && poor.travelled > 150, text(map, " ", seed, " ", poor));
            const clean = play(content.load!Tables, content.at(map).load!MapTables, Quality("", 200), 60, true, seed);
            assert(clean.corrections == 0 && clean.travelled > 150, text(map, " ", seed, " ", clean));
        }
}
