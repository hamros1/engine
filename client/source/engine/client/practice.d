/// What the player has done to a training post: so much in all, so much a second, and the biggest blow. WoW 3.3.5a has none, its players use addons. Ours.
module engine.client.practice;

import engine.client.figures : figure;
import engine.client.ink;
import engine.client.looks : Looks;
import engine.client.view.moves : Moves;
import engine.core.math : Vec4;
import engine.core.time : fromMs, Tick, ticksPerSecond;
import engine.game.defs : SpellId;
import engine.game.events : Damaged, GameEvent;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : PracticeView;
import std.algorithm : max;
import std.sumtype : match;

/// Counts for each post, from the first blow until the player has not struck for as long as a fight lasts. Then the next blow begins anew.
package struct Practice
{
    private static struct Tally
    {
        long total;
        int biggest;
        SpellId with_;
        Tick began, last;
        Tick struck;                        /// last, and not by what only goes on by itself
    }

    private Tally[uint] tallies;            /// by unit
    private Tick until;                     /// the player fights: the server tells nobody, so what they see of blows says it

@safe:

    /// Somebody came or left.
    void arrange(const Moves moves)
    {
        Tally[uint] kept;
        foreach (unit, tally; tallies)
            if (const now = moves.now(UnitId(unit)))
                kept[now.value] = tally;
        tallies = kept;
    }

    /// Only the player's own blows count, also what a shield took and what went beyond its last health.
    void heard(const World world, UnitId own, const GameEvent[] events)
    {
        if (world.mode)
            return;
        foreach (ref event; events)
            event.match!(
                (const Damaged blow) {
                    const dealt = blow.amount + blow.absorbed + blow.overkill;
                    if (dealt > 0 && blow.source != blow.target && (blow.source == own || blow.target == own))
                        until = world.now + fromMs(world.rules.combat.pvpCombatMs);
                    if (blow.source != own || blow.target == own || dealt <= 0)
                        return;
                    auto tally = &tallies.require(blow.target.value, Tally.init);
                    if (!tally.total || !blow.periodic && world.now - tally.struck >= fromMs(world.rules.combat.pvpCombatMs))
                        *tally = Tally(0, 0, SpellId.init, world.now);
                    if (!blow.periodic)
                        tally.struck = world.now;
                    tally.last = world.now;
                    tally.total += dealt;
                    if (dealt > tally.biggest)
                    {
                        tally.biggest = dealt;
                        tally.with_ = blow.spell;
                    }
                },
                (const _) {},
            );
    }

    /// Where there is no match. For as long after a blow as a fight lasts.
    bool fights(const World world) const
    {
        return !world.mode && world.now < until && until <= world.now + fromMs(world.rules.combat.pvpCombatMs);     // in another place the time is another one
    }

    /// From the first blow to the last, and at least a second: standing about afterwards makes nobody weaker.
    PracticeView of(const World world, const Looks looks, UnitId unit) const
    {
        const tally = unit.value in tallies;
        if (world.mode || !tally)
            return PracticeView.init;
        PracticeView view = {there: true, total: tally.total, biggest: tally.biggest};
        view.perSecond = cast(long)(tally.total / max(1.0, (tally.last - tally.began).count / double(ticksPerSecond)));
        if (const look = looks.spell(tally.with_))
            view.title = look.title;
        return view;
    }
}

/// The narrow panel under the frame of the target.
package struct PracticePanel
{
    private WidgetId root, total, second, biggest;
    private string perSecond, attack;       /// how the row in the table puts it

    this(Ui ui, WidgetId frame)
    {
        root = ui.create("practice", frame);
        static foreach (part; ["total", "second", "biggest"])
            mixin(part) = ui.part(root, part);
        perSecond = ui[second].text.idup;
        attack = ui[ui.part(root, "attack")].text.idup;
    }

    void show(Ui ui, const ref PracticeView view)
    {
        import std.array : replace;
        ui[root].shown = view.there;
        if (!view.there)
            return;
        ui[total].text = figure(view.total);
        ui[second].text = perSecond.replace("{amount}", figure(view.perSecond));
        ui[biggest].text = (view.title.length ? view.title : attack) ~ " " ~ figure(view.biggest);
    }

    void draw(Ui ui, ref FlatVertex[] paint) const
    {
        if (!ui[root].shown)
            return;
        const box = ui.placeOf(root), one = (box.w - box.y) / ui[root].size.y;
        const strip = Strip(box, -leans * (box.w - box.y));
        strip.draw(paint, black, 0, 1, 1.5f * one);
        strip.draw(paint, Vec4(0.10f, 0.08f, 0.13f, 1));
    }
}
