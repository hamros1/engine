/// What the server says about duels around a flag. Handlers of ClientState, which mixes them in.
module engine.client.flagnews;

import engine.protocol;

package mixin template FlagNews()
{
    @Handles(State.inArea) void on(in DuelFlag m)
    {
        if (m.state == FlagState.gone)
        {
            world.flags.remove(m.number);
            return;
        }
        DuelFlag flag = {m.number, m.state, m.end, m.yours, m.position, m.facing};
        foreach (ref side; m.sides)
            flag.sides ~= DuelSide(side.name.idup, side.class_);
        const known = m.number in world.flags;
        if (known && known.state == FlagState.standing && flag.state == FlagState.fallen)
            said ~= Heard(flag);
        world.flags[m.number] = flag;
    }

    @Handles(State.inArea) void on(in DuelBorder m)
    {
        world.fledAt = m.leftMs ? nowMs + m.leftMs : 0;
    }
}
