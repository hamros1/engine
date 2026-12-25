/// Whatever plays a unit in a person's place. It gives the same commands as a player.
module engine.game.mind;

import engine.game.rules : Rules;
import engine.game.step : Command;
import engine.game.unit : UnitId;
import engine.game.world : World;

interface Mind
{
    /// Whether its rows still fit the rules.
    void check(const Rules rules) const;

    /// For the next match. Never an old plan.
    void reset() @safe;

    /// So late it knows what others do. 0: nothing in its rows says so.
    uint reactMs() const @safe;

    /// What it does in this step against this enemy. Unless it fights it only stands there.
    Command[] think(const World world, UnitId self, UnitId enemy, bool fights);
}
