/// Another class and other talents in the middle of a match, on the real rows of our own classes. The first round is fought from step 481.
module engine.apps.server.test.changing;

import engine.assets.content : Content;
import engine.core.math : Vec3;
import engine.game.cast_ : cooldownEnds;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events : CastLaunched;
import engine.game.launch : trigger;
import engine.game.mapdata : buildCollision, MapSolidDef, MapTables, SolidKind;
import engine.game.rules : Rules;
import engine.game.spirits : openIn, Worn;
import engine.game.step;
import engine.game.unit;
import engine.game.uses : mostUses, spendUse, stored;
import engine.game.world : Projectile, World;
import std.algorithm : any, canFind, count;
import std.conv : text;
import std.sumtype : match;

private enum weapon = ClassId(3), machine = ClassId(5), hacker = ClassId(7), narai = ClassId(13);
private enum flying = TalentId(23), vein = TalentId(24), anchor = TalentId(77), stringsKept = TalentId(80);
private enum breakFree = SpellId(93);
private enum one = UnitId(1), enemy = UnitId(2);
private enum elimination = ModeId(1), hold = ModeId(4);

private World between(ClassId class_, ModeId mode = hold, const TalentId[] kept = null, const(Worn)[] wholes = null)
{
    const rules = new Rules(Content.named("../..", "free").load!Tables);
    MapTables flat;
    flat.solids = [MapSolidDef(1, SolidKind.box, Vec3(0, 0, -1), Vec3(400, 400, 1))];
    auto world = new World(rules, buildCollision(flat), mode, 1);
    world.spawn(class_, 80, 0, Body(Vec3(-50, 0, 0), 0), null, kept, wholes);
    world.spawn(weapon, 80, 1, Body(Vec3(50, 0, 0), 3));
    return world;
}

private void pass(World world, uint steps, Command[] commands...)
{
    foreach (_; 0 .. steps)
    {
        step(world, commands);
        commands = null;
    }
}

private Command ask(T)(UnitId who, T action) { return Command(who, typeof(Command.action)(action)); }

private void kill(World world, UnitId who)
{
    Hit hit = {source: who, target: who, schools: Schools(School.fire), amount: 1e8};
    apply(world, hit);
}

private bool isWhole(const World world, UnitId who)
{
    const unit = &world.unit(who);
    return unit.alive && unit.health == cast(int) unit.stat(Stat.maxHealth);
}

unittest // a talent: chosen in the break, another at one's own start, none in the middle of the map, and the one chosen while dead is in force on coming back
{
    auto world = between(weapon);
    pass(world, 1, ask(one, ChooseTalent(flying)));
    pass(world, 480);
    assert(world.unit(one).talents == [flying]);
    pass(world, 1, ask(one, ChooseTalent(vein)));
    assert(world.unit(one).talents == [vein] && !world.unit(one).planned.length);
    assert(!world.unit(one).auras.any!((ref const aura) => aura.spell == world.rules.talent(flying).spell));
    world.unit(one).body_.position = Vec3(-39.9f, 0, 0);            // 10.1 yards from where they began
    pass(world, 1, ask(one, ChooseTalent(flying)));
    assert(world.unit(one).talents == [vein] && !world.unit(one).planned.length);
    kill(world, one);
    pass(world, 1);
    pass(world, 599, ask(one, ChooseTalent(flying)));
    assert(!world.unit(one).alive && world.unit(one).planned == [flying]);
    pass(world, 1);
    assert(isWhole(world, one) && world.unit(one).talents == [flying] && !world.unit(one).planned.length);
}

unittest // a class, chosen while dead: until then the body is what it was. With its own passives and starting power, and the technique of that class
{
    auto world = between(weapon, hold, [anchor, stringsKept]);
    assert(world.unit(one).talents == [anchor] && world.unit(one).shelved == [stringsKept]);
    pass(world, 600);
    kill(world, one);
    pass(world, 1);
    pass(world, 1, ask(one, ChooseClass(machine)), ask(one, ChooseTalent(vein)));       // no longer a talent of theirs
    assert(world.unit(one).class_ == weapon && !world.unit(one).planned.length);
    pass(world, 598);
    assert(!world.unit(one).alive);
    pass(world, 1);
    auto fresh = between(machine);
    pass(fresh, 1);
    const unit = &world.unit(one), other = &fresh.unit(one);
    assert(isWhole(world, one) && unit.class_ == machine && unit.health == other.health && world.returned == [one]);
    assert(unit.auras.length == other.auras.length && unit.powers[Power.strain].whole == other.powers[Power.strain].whole);
    assert(!unit.talents.length && unit.shelved == [anchor, stringsKept]);
    pass(world, 1, ask(one, ChooseClass(weapon)));
    assert(world.unit(one).class_ == weapon && world.unit(one).talents == [anchor] && world.unit(one).shelved == [stringsKept]);
}

unittest // the vow and the spirits go with the class: the other one has its own, and coming back brings the first ones back. An ordinary vow goes along where nothing else is kept
{
    enum standing = TalentId(13), skin = TalentId(121), camouflage = TalentId(122);
    const ground = openIn(new Rules(Content.named("../..", "free").load!Tables), hold).ground;
    void become(World world, ClassId class_)
    {
        kill(world, one);
        pass(world, 1);
        pass(world, 1, ask(one, ChooseClass(class_)));
        foreach (_; 0 .. 1200)
            if (!world.unit(one).alive)
                pass(world, 1);
        assert(world.unit(one).alive && world.unit(one).class_ == class_);
    }
    bool wears(World world, TalentId id)
    {
        const spell = world.rules.talent(id).spell;
        return world.unit(one).talents.canFind(id) && (!world.rules.isPassive(spell) || world.unit(one).auras.any!((ref const aura) => aura.spell == spell));
    }
    auto world = between(weapon, hold, [standing, camouflage], [Worn(hacker, ground, [skin])]);
    assert(world.unit(one).talents == [standing, camouflage]);
    pass(world, 600);
    become(world, hacker);
    assert(world.unit(one).talents == [skin] && wears(world, skin));
    become(world, weapon);
    assert(world.unit(one).talents == [standing, camouflage] && wears(world, standing) && wears(world, camouflage));
    become(world, machine);                                     // which has chosen nothing, and what is whole does not go along
    assert(!world.unit(one).talents.length);
    auto plain = between(weapon, hold, [standing]);
    pass(plain, 600);
    become(plain, hacker);
    assert(plain.unit(one).talents == [standing] && wears(plain, standing));
}

unittest // 40 s for a way out, used 5 s before the end: 25 are left after 10 s, also for whoever comes back as somebody else and is themselves again
{
    foreach (changes; [false, true])
    {
        auto world = between(weapon);
        pass(world, 480);
        pass(world, 1, ask(one, UseSpell(breakFree, one)));
        pass(world, 299);
        kill(world, one);
        pass(world, 1);
        if (changes)
            pass(world, 1, ask(one, ChooseClass(machine)));
        pass(world, changes ? 599 : 600);
        assert(world.unit(one).alive);
        const back = world.now;
        long left() { return (cooldownEnds(world, world.unit(one), world.rules.spell(breakFree)) - back).count; }
        assert(left == 1500, text(left));
        if (changes)
        {
            assert(world.unit(one).class_ == machine);
            pass(world, 1, ask(one, ChooseClass(weapon)));
            assert(world.unit(one).class_ == weapon && left == 1500);
        }
    }
}

unittest // what they left on others and have in the air is gone with the class, and stays when they come back as the same one
{
    foreach (changes; [false, true])
    {
        auto world = between(hacker);
        pass(world, 481);
        world.unit(enemy).body_.position = Vec3(-30, 0, 0);
        SpellId lasting;
        foreach (ref row; world.rules.tables.classSpells)
            if (!lasting && row.class_ == hacker && !world.rules.spell(row.spell).flags.has(SpellFlag.channelled) && world.rules.effectsOf(row.spell).any!(e => e.aura == AuraKind.periodicDamage && e.targets.shape == Shape.target))
                lasting = row.spell;
        assert(lasting);
        trigger(world, world.unit(one), lasting, enemy);
        bool marked() { return world.unit(enemy).auras.any!((ref const aura) => aura.caster == one); }
        foreach (_; 0 .. 60)
            if (!marked)
                pass(world, 1);
        assert(marked);
        foreach (ref aura; world.unit(enemy).auras)
            if (aura.caster == one)
                aura.ends = forever;
        kill(world, one);
        world.projectiles ~= Projectile(one, enemy, lasting);
        world.projectiles[$ - 1].arrives = forever;
        pass(world, 1);
        if (changes)
            pass(world, 1, ask(one, ChooseClass(machine)));
        pass(world, changes ? 599 : 600);
        assert(world.unit(one).alive);
        assert(marked == !changes && world.projectiles.canFind!((ref const shot) => shot.caster == one) == !changes);
    }
}

unittest // nobody becomes a creature or nobody at all, nor anything in the middle, in a fight at the start, or where the fallen stay
{
    auto world = between(weapon);
    pass(world, 481);
    foreach (id; [narai, ClassId(99), ClassId.init, weapon])
        pass(world, 1, ask(one, ChooseClass(id)));
    assert(world.unit(one).class_ == weapon && !world.returned.length);
    world.unit(enemy).body_.position = Vec3(-45, 0, 0);
    Hit hit = {source: enemy, target: one, schools: Schools(School.fire), amount: 100};
    apply(world, hit);
    assert(world.unit(one).inCombat);
    pass(world, 1, ask(one, ChooseClass(machine)));
    assert(world.unit(one).class_ == weapon);
    world.unit(enemy).body_.position = world.unit(one).body_.position = Vec3.init;
    pass(world, 600);
    assert(!world.unit(one).inCombat);
    pass(world, 1, ask(one, ChooseClass(machine)));
    assert(world.unit(one).class_ == weapon);

    auto old = between(weapon, elimination);
    pass(old, 100);
    pass(old, 1, ask(one, ChooseClass(machine)));
    assert(old.unit(one).class_ == weapon);
}

/// A button of which a talent can store one more, and what can be taken instead of that talent.
private struct Store
{
    ClassId class_;
    SpellId button;
    TalentId more, other;
    long refill;                /// steps
}

/// Both Lunges and the healer's in 15 s, and the Chain in 20.
private immutable stores = [
    Store(weapon, SpellId(68), TalentId(5), TalentId(27), 900), Store(ClassId(4), SpellId(69), TalentId(11), TalentId(50), 900),
    Store(ClassId(6), SpellId(114), TalentId(56), TalentId(55), 900), Store(ClassId(8), SpellId(132), TalentId(42), TalentId(41), 1200),
];

private struct Storing
{
    World world;
    Store row;

    /// With the talent, just after its row has opened: 8 s of break and 20 of the match.
    this(Store row)
    {
        this.row = row;
        world = between(row.class_);
        pass(world, 1, ask(one, ChooseTalent(row.more)));
        pass(world, 1700);
        assert(world.unit(one).talents == [row.more] && most == 2 && now == Stored(2), text(now));
    }

    Stored now() { return stored(world.unit(one), world.rules.spell(row.button)); }
    uint most() { return mostUses(world.unit(one), world.rules.spell(row.button)); }
    void spend() { spendUse(world, world.unit(one), world.rules.spell(row.button)); }

    /// Alive it is at once, and whoever is dead comes back as it after 10 s.
    void change(T)(T action, bool dies)
    {
        if (dies)
            kill(world, one);
        pass(world, 1);
        pass(world, 1, ask(one, action));
        if (dies)
            pass(world, 600);
        assert(world.unit(one).alive);
    }
}

unittest // One of two is spent, and then the talent or the class is another: one is all there is, however long one waits. Back again there is no more than before, and the second comes after a whole refill
{
    foreach (row; stores)
        foreach (byClass; [false, true])
            foreach (dies; [false, true])
            {
                const where = text(row.button, " ", byClass, " ", dies);
                auto s = Storing(row);
                s.spend();
                if (byClass)
                    s.change(ChooseClass(machine), dies);
                else
                    s.change(ChooseTalent(row.other), dies);
                assert(s.most == 1 && s.now == Stored(1), text(where, s.now));
                pass(s.world, 5400);
                assert(s.now == Stored(1), text(where, s.now));
                if (byClass)
                    s.change(ChooseClass(row.class_), dies);
                else
                    s.change(ChooseTalent(row.more), dies);
                assert(s.most == 2 && s.now.count == 1, text(where, s.now));
                pass(s.world, 1);
                const left = (s.now.next - s.world.now).count;
                assert(left <= row.refill && left > row.refill - 3, text(where, left));
                pass(s.world, cast(uint) left - 1);
                assert(s.now.count == 1);
                pass(s.world, 1);
                assert(s.now == Stored(2), text(where, s.now));
                pass(s.world, 5400);
                assert(s.now == Stored(2), text(where, s.now));
            }
}

unittest // both spent: the refill that runs goes on, and fills the smaller store
{
    foreach (row; stores)
    {
        auto s = Storing(row);
        s.spend();
        s.spend();
        const due = s.now.next;
        s.change(ChooseTalent(row.other), false);
        assert(s.now == Stored(0, due), text(s.now));
        pass(s.world, cast(uint)(due - s.world.now).count);
        assert(s.now == Stored(1), text(s.now));
        pass(s.world, 5400);
        assert(s.now == Stored(1), text(s.now));
    }
}

unittest // a store from which nothing was ever taken is full, however large it becomes
{
    foreach (row; stores)
    {
        auto s = Storing(row);
        s.change(ChooseTalent(row.other), false);
        assert(s.most == 1 && s.now == Stored(1));
        s.change(ChooseTalent(row.more), false);
        assert(s.most == 2 && s.now == Stored(2));
    }
}

unittest // in the pause after a round whoever is dead chooses a class and a talent of that class, and is both in the next one
{
    auto world = between(weapon);
    pass(world, 481);
    kill(world, one);
    world.holding.holder = 1;
    world.holding.held = [0, 5_999];
    pass(world, 1);
    assert(world.rounds.number == 2);
    pass(world, 1, ask(one, ChooseClass(machine)));
    pass(world, 1, ask(one, ChooseTalent(TalentId(28))));
    assert(world.unit(one).nextClass == machine && world.unit(one).planned == [TalentId(28)]);
    pass(world, 119);
    assert(isWhole(world, one) && world.unit(one).class_ == machine);
    pass(world, 480);
    assert(world.unit(one).talents == [TalentId(28)], text(world.unit(one).talents));
}
