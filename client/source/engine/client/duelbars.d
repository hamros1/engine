/// Two wide bars at the top for whoever looks on at a duel: who fights, and how much is left of each. All ours.
module engine.client.duelbars;

import engine.client.health : Health;
import engine.client.ink;
import engine.client.state : Picture;
import engine.client.view.matchview : MatchView;
import engine.core.math : Vec2, Vec4;
import engine.game.space : distance;
import engine.protocol.duels : watchedFrom;
import engine.protocol.flags : crowdFrom, watchedEach;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : DuelView, ScreenView;
import std.algorithm : clamp, max;

/// From how far away one looks on, in yards. Ours: the ring is 40 across, and the path to it as long.
private enum float looksOn = 60;

/// Those who fight nearest to the player, in a ring or at a flag, if one stands near enough to either. Whoever hides leaves their place empty.
void tellDuel(ref ScreenView screen, const ref Picture world, const MatchView view)
{
    const own = view.local(world.area.you);
    if (!own || world.hasMatch)
        return;
    float nearest = looksOn;
    for (uint first = watchedFrom; first < crowdFrom; first += watchedEach)
    {
        DuelView duel;
        foreach (i, ref side; duel.sides)
        {
            const id = cast(ushort)(first + 1 + i), who = view.local(id);
            if (!who)
                continue;
            const unit = id in world.units, away = distance(view.world.unit(own), view.world.unit(who));
            side = DuelView.Side(who.value, unit.name, clamp(float(unit.vitals.health) / max(1, unit.maxHealth), 0, 1));
            if (away <= nearest)
            {
                nearest = away;
                duel.there = true;
            }
        }
        if (duel.there)
            screen.duel = duel;
    }
}

package struct DuelBars
{
    private WidgetId root;
    private DuelView view;
    private Health[2] health;

    this(Ui ui)
    {
        root = ui.create("duelBars");
    }

    void show(Ui ui, const ref DuelView now, float seconds)
    {
        view = now;
        ui[root].shown = view.there;
        foreach (i, ref one; health)
            if (view.there && view.sides[i].unit)
                one.feel(view.sides[i].unit, view.sides[i].health, seconds);
            else
                one = Health.init;
    }

    /// The first grows from the left, and the second is its mirror: both end where they meet.
    void draw(Ui ui, ref FlatVertex[] paint, const Vec4[2] colours, float unquiet) const
    {
        if (!view.there)
            return;
        const box = ui.placeOf(root), one = (box.w - box.y) / ui[root].size.y;
        const middle = (box.x + box.z) / 2, gap = 30 * one;
        foreach (i; 0 .. view.sides.length)
        {
            if (!view.sides[i].unit)
                continue;
            const place = i ? Vec4(middle + gap, box.y, box.z, box.w) : Vec4(box.x, box.y, middle - gap, box.w);
            health[i].draw(paint, place, i == 0, colours[i], one, unquiet);
            write(paint, view.sides[i].name, Vec2(i ? place.z - 4 * one : place.x + 4 * one, place.w + 13 * one), 15 * one, i ? 1 : -1, paper, 7);
        }
        const centre = Vec2(middle, (box.y + box.w) / 2);
        star(paint, centre, Vec2(27, 23) * one, 11, 31, black);
        star(paint, centre, Vec2(22, 18) * one, 11, 31, paper);
        write(paint, "VS", centre, 14 * one, 0, black, 7);
    }
}
