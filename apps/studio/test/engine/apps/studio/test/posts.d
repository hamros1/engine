/// The three training posts of the village, through a real window and the real rows. They stand at -44, 48 to 64, and look east.
module engine.apps.studio.test.posts;

import engine.apps.studio.fight : Fight;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.talking : everyBody;
import engine.apps.studio.test.yard : Yard;
import engine.assets.content : Content;
import engine.core.input : Key;
import engine.core.math : length, Vec3;
import engine.game.auras : hasAura;
import engine.game.defs : AuraKind, ClassId;
import engine.game.events : CastStarted, CastStopped, Damaged;
import engine.game.unit : UnitId;
import engine.game.world : World;
import std.conv : text;
import std.sumtype : match;

private enum whole = 450_000;

private struct Ground
{
    Pair pair;
    World world;                    /// the server's
    UnitId left, chanting, right;
    private Damaged[] own;          /// blows of the first player since the last look
    private uint[] chants;          /// steps at which one began
    private uint stopped;

    /// The first player stands so many yards before a post, and looks at it.
    static Ground open(ClassId first)
    {
        Ground ground;
        const content = Content.named("../..", "free");
        ground.pair = new Pair(false, first, ClassId(4), 32, "free", everyBody(content, content.load!LookTables), yard: Yard.lived);
        ground.pair.run(40);
        ground.world = cast(World) ground.pair.matches.stateOf(ground.pair.connections[0].client.welcome.session);
        foreach (ref unit; ground.world.units)
            if (unit.class_ == ClassId(14))
                (unit.body_.position.y < 50 ? ground.left : unit.body_.position.y < 60 ? ground.chanting : ground.right) = unit.id;
        return ground;
    }

    void run(uint steps)
    {
        foreach (_; 0 .. steps)
        {
            pair.run(1);
            foreach (ref event; world.events)
                event.match!(
                    (const Damaged e) { if (e.source == UnitId(1)) own ~= e; },
                    (const CastStarted e) { assert(e.caster == chanting || e.caster.value < 3); if (e.caster == chanting) chants ~= cast(uint) world.now.number; },
                    (const CastStopped e) { stopped += e.caster == chanting; },
                    (const _) {},
                );
        }
    }

    void stand(UnitId post, float yards)
    {
        import std.math : PI;
        world.unit(UnitId(1)).body_.position = world.unit(post).body_.position + Vec3(yards, 0, 0);
        run(40);
        select(this, post);
        run(20);
    }

    void press(Key key)
    {
        pair.key(0, key);
        pair.key(0, key, false);
    }

    long dealt() const
    {
        long all;
        foreach (ref blow; own)
            all += blow.amount + blow.absorbed + blow.overkill;
        return all;
    }
}

/// The window numbers the units it sees by itself.
private void select(ref Ground ground, UnitId post)
{
    auto pair = ground.pair;
    Fight window = pair.windows[0];
    // Tab takes whoever is before the player, who has to look there first.
    window.play.actions.controls.facing = 3.14159f;
    foreach (_; 0 .. 6)
    {
        pair.key(0, Key.tab);
        pair.key(0, Key.tab, false);
        ground.run(4);
        const seen = window.play.targeting.target;
        if (seen && length(pair.connections[0].view.world.unit(seen).body_.position - ground.world.unit(post).body_.position) < 1)
            return;
    }
    assert(0, "tab never reaches it");
}

unittest // They stand there whole and on the other side, and only the middle one casts: 2.5 s, and again after 6 s
{
    auto ground = Ground.open(ClassId(5));
    auto world = ground.world;
    foreach (i, post; [ground.left, ground.chanting, ground.right])
    {
        assert(post && world.unit(post).side == 1 && world.unit(post).health == whole, text(post));
        assert(length(world.unit(post).body_.position - Vec3(-44, 48 + 8 * cast(int) i, 0)) < 0.01f);
    }
    ground.run(60 * 25);
    assert(ground.chants.length >= 4, text(ground.chants));
    foreach (i; 1 .. ground.chants.length)
        assert(ground.chants[i] - ground.chants[i - 1] == 360, text(ground.chants));
    assert(!world.unit(UnitId(1)).inCombat && !world.unit(ground.chanting).inCombat && !ground.stopped);
    assert(!ground.pair.windows[0].screen.boss.there && !ground.pair.windows[0].screen.hasMatch);
}

unittest // Blows take health, the panel counts them, and 5 s after the last one the post is whole and in its place again
{
    auto ground = Ground.open(ClassId(5));
    auto world = ground.world;
    ground.stand(ground.left, 3);
    foreach (_; 0 .. 3)
    {
        ground.pair.key(0, Key.digit1);
        ground.pair.key(0, Key.digit1, false);
        ground.run(66);
    }
    const post = &world.unit(ground.left);
    assert(ground.dealt > 0 && post.health == whole - ground.dealt && post.inCombat, text(post.health, " ", ground.dealt));
    int biggest;
    foreach (ref blow; ground.own)
        biggest = blow.amount > biggest ? blow.amount : biggest;
    world.unit(UnitId(1)).attacking = UnitId.init;          // it would strike on by itself
    ground.run(30);
    const dealt = ground.dealt;
    auto window = ground.pair.windows[0];
    /// What both windows were told: whoever sees the two sees that they fight.
    void told(bool fight)
    {
        foreach (ref one; ground.pair.connections)
        {
            foreach (who; [UnitId(1), ground.left])
                assert(one.view.world.unit(one.view.local(cast(ushort) who.value)).inCombat == fight, text(who, fight));
            assert(!one.view.world.unit(one.view.local(cast(ushort) ground.right.value)).inCombat);
        }
        assert(window.screen.calm != fight && window.screen.advance.waits == fight && ground.pair.windows[1].screen.calm);
    }
    told(true);
    // Carried away in the fight, it stays there until that is over.
    world.unit(ground.left).body_.position = Vec3(-30, 50, 0);
    ground.run(120);
    assert(ground.dealt == dealt && length(post.body_.position - Vec3(-30, 50, 0)) < 0.5f && post.health == whole - dealt);
    ground.run(60 * 5);
    assert(!post.inCombat && post.health == whole && length(post.body_.position - Vec3(-44, 48, 0)) < 0.01f, text(post.health, " ", post.body_.position));
    ground.run(30);
    told(false);
    select(ground, ground.left);
    ground.run(5);
    const view = window.screen.target.practice;
    assert(view.there && view.total == dealt && view.biggest == biggest && view.title.length, text(view, " ", dealt, " ", biggest));
    // The next first blow begins anew.
    ground.own = null;
    ground.stand(ground.left, 3);
    ground.pair.key(0, Key.digit1);
    ground.pair.key(0, Key.digit1, false);
    ground.run(20);
    assert(ground.dealt && window.screen.target.practice.total == ground.dealt, text(window.screen.target.practice, " ", ground.dealt));
}

unittest // It never dies: the blow that would fell it makes it whole, again and again, and the fight goes on
{
    auto ground = Ground.open(ClassId(5));
    auto world = ground.world;
    ground.stand(ground.left, 3);
    foreach (_; 0 .. 3)
    {
        world.unit(ground.left).health = 1;
        ground.own = null;
        while (!ground.own.length)
        {
            ground.pair.key(0, Key.digit1);
            ground.pair.key(0, Key.digit1, false);
            ground.run(1);
        }
        assert(world.unit(ground.left).alive && world.unit(ground.left).inCombat && hasAura(world, world.unit(ground.left), AuraKind.savesFromDeath));
        assert(world.unit(ground.left).health > whole / 2, text(world.unit(ground.left).health));
    }
    // What the last blow would have done counts in full, not only the one point that was there.
    ground.run(30);
    const view = ground.pair.windows[0].screen.target.practice;
    assert(ground.own[0].overkill > 1000 && view.biggest >= ground.own[0].overkill, text(view, " ", ground.own[0]));
}

unittest // Damage over time alone does not go on with the fight: 5 s after Infest it is off, the post whole, and the player out of the fight. It would last 18 s
{
    auto ground = Ground.open(ClassId(4));
    auto world = ground.world;
    ground.stand(ground.left, 20);
    const post = &world.unit(ground.left), player = &world.unit(UnitId(1));
    ground.press(Key.digit2);
    while (post.health == whole)                            // the first tick
        ground.run(1);
    assert(post.inCombat && player.inCombat && post.auras.length == 2);
    ground.run(5 * 60);
    assert(!post.inCombat && !player.inCombat && post.health == whole && post.auras.length == 1, text(post.auras.length, " ", post.health));
}

unittest // Whoever casts at it while it becomes whole loses nothing: Shard, 4 s of nothing, and then Beam, 2 s
{
    auto ground = Ground.open(ClassId(4));
    auto world = ground.world;
    ground.stand(ground.left, 20);
    const post = &world.unit(ground.left);
    ground.press(Key.digit1);
    while (post.health == whole)
        ground.run(1);
    ground.run(4 * 60);
    assert(post.health < whole);
    ground.own = null;
    ground.press(Key.digit3);
    ground.run(80);
    assert(post.health == whole && world.unit(UnitId(1)).isCasting);
    ground.run(80);
    assert(ground.own.length && post.health == whole - ground.dealt, text(post.health, " ", ground.dealt));
    const view = ground.pair.windows[0].screen.target.practice;
    assert(view.total == ground.dealt, text(view, " ", ground.dealt));                 // counted from the Beam on
}

unittest // Straw Doll while it chants stops the chant and locks its school, as with any spell. The next one begins at its time
{
    auto ground = Ground.open(ClassId(8));
    auto world = ground.world;
    ground.stand(ground.chanting, 3);
    const post = &world.unit(ground.chanting);
    ground.pair.key(0, Key.digit1);                         // Cut leaves the mark that the doll needs
    ground.pair.key(0, Key.digit1, false);
    ground.run(90);
    ground.chants = null;
    while (!ground.chants.length)
        ground.run(1);
    ground.run(30);
    const before = ground.chants[$ - 1];
    ground.pair.key(0, Key.digit5);
    ground.pair.key(0, Key.digit5, false);
    ground.run(20);
    assert(ground.stopped == 1 && !post.isCasting, text(ground.stopped));
    const locked = post.lockedUntil;
    ground.run(60 * 14);
    bool again;
    foreach (at; ground.chants)
        if (at > before)
        {
            again = true;
            assert(at >= before + 360, text(ground.chants));
        }
    assert(again, text(ground.chants, " ", locked));
}
