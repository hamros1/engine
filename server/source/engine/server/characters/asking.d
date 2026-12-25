/// What is asked about the things that people own and the worlds that they build. Mixed into Characters, which gives each question its number and hears the answer.
module engine.server.characters.asking;

package mixin template Asking()
{
    /// About the world of its owner, who need not be here. A later step gives the answer. Those about one owner come in the order of their questions.
    void askWorld(const WorldAsk ask_)
    {
        Request request = {kind: Request.Kind.world, account: ask_.owner, world: ask_};
        ask(request);
    }

    /// What was answered about worlds, told once in the step in which it is so.
    const(OfWorld)[] ofWorlds() const
    {
        return ofWorlds_;
    }

    /// All of it or nothing. A later step says what came of it, and until then what they own is what it was. Gives the number of the request.
    ulong change(ulong account, const ItemChange change)
    in (of(account).number && !problemOf(change))
    {
        Request request = {kind: Request.Kind.items, account: account, change: change};
        return ask(request);
    }

    /// For an account that has a character, whether they are here or not. It waits for room in their bags. Asked for again with the same reason and cause it gives nothing.
    ulong give(ulong account, const ItemChange gift)
    in (gift.cause && !problemOf(gift))
    {
        Request request = {kind: Request.Kind.items, account: account, change: gift};
        return ask(request);
    }

    /// For several people at once, whether they are here or not: all of it or nothing. A later step says so of each of them.
    ulong deal(const ItemDeal[] deals)
    {
        Request request = {kind: Request.Kind.deal, deals: deals};
        return ask(request);
    }

    /// Likewise: this set as it is from now on.
    ulong change(ulong account, const EquipmentSet set)
    in (of(account).number)
    {
        Request request = {kind: Request.Kind.set, account: account, set: set};
        return ask(request);
    }

    /// Something of theirs is in no table any more. It stays as it is, and nobody can move it.
    void warn(ulong account, const Item item) const
    {
        log.warning!"item %s of account %s is of kind %s, which does not exist"(item.id, account, item.type.value);
    }

    /// Changes that were answered, told once in the step in which it is so.
    const(Changed)[] changed() const
    {
        return changed_;
    }
}
