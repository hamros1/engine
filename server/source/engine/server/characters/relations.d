/// Who knows whom: one row in each direction, and what a wish makes of the two. The rules are here once, for memory and for the database.
module engine.server.characters.relations;

import engine.protocol.social : RelationKind, SocialResult, Wish;

/// What one account holds of another. The numbers are kept.
enum Bond : ubyte { none = 0, asks = 1, friend = 2, ignores = 3 }

/// Between two accounts, seen from the first.
struct Tie
{
    Bond mine, theirs;

    Tie turned() const @safe
    {
        return Tie(theirs, mine);
    }

    /// As the first one reads it. That somebody ignores them is only said when they speak to them.
    RelationKind kind() const @safe
    {
        final switch (mine)
        {
        case Bond.ignores:
            return RelationKind.ignored;
        case Bond.friend:
            return RelationKind.friend;
        case Bond.asks:
            return RelationKind.asked;
        case Bond.none:
            return theirs == Bond.asks ? RelationKind.asks : RelationKind.none;
        }
    }
}

/// Another account, with the name of its character.
struct Known
{
    ulong account;
    string name;
    Tie tie;
}

/// How many there are already.
struct Crowd
{
    ulong friends;                  /// mine, with those whom I ask
    ulong ignored;                  /// mine
    ulong waiting;                  /// who ask the other one
}

/// SocialMgr.h: SOCIALMGR_FRIEND_LIMIT and SOCIALMGR_IGNORE_LIMIT. How many can wait for one answer is ours.
enum mostFriends = 50, mostIgnored = 50, mostWaiting = 50;

/// Changes the tie, or says why not. That a friend has to accept is ours.
SocialResult decide(Wish wish, ref Tie tie, const Crowd crowd) @safe
{
    void part()
    {
        if (tie.mine != Bond.ignores)
            tie.mine = Bond.none;
        if (tie.theirs != Bond.ignores)
            tie.theirs = Bond.none;
    }
    final switch (wish)
    {
    case Wish.ask:
        final switch (tie.mine)
        {
        case Bond.ignores:
            return SocialResult.youIgnore;
        case Bond.friend:
            return SocialResult.alreadyFriend;
        case Bond.asks:
            return SocialResult.alreadyAsked;
        case Bond.none:
            break;
        }
        if (tie.theirs == Bond.ignores)
            return SocialResult.ignoresYou;
        if (crowd.friends >= mostFriends)
            return SocialResult.full;
        if (tie.theirs == Bond.asks)
        {
            tie = Tie(Bond.friend, Bond.friend);
            return SocialResult.friend;
        }
        if (crowd.waiting >= mostWaiting)
            return SocialResult.theirsFull;
        tie.mine = Bond.asks;
        return SocialResult.asked;
    case Wish.part:
        const kind = tie.kind;
        if (kind == RelationKind.none || kind == RelationKind.ignored)
            return SocialResult.notKnown;
        part();
        return SocialResult.parted;
    case Wish.ignore:
        if (tie.mine == Bond.ignores)
            return SocialResult.alreadyIgnored;
        if (crowd.ignored >= mostIgnored)
            return SocialResult.full;
        part();
        tie.mine = Bond.ignores;
        return SocialResult.ignored;
    case Wish.unignore:
        if (tie.mine != Bond.ignores)
            return SocialResult.notKnown;
        tie.mine = Bond.none;
        return SocialResult.unignored;
    }
}

/// What a wish came to when it changed the tie. Asked a second time after an answer got lost, decide only says that it is so already.
SocialResult became(Wish wish, const Tie after) @safe
{
    final switch (wish)
    {
    case Wish.ask:
        return after.mine == Bond.friend ? SocialResult.friend : SocialResult.asked;
    case Wish.part:
        return SocialResult.parted;
    case Wish.ignore:
        return SocialResult.ignored;
    case Wish.unignore:
        return SocialResult.unignored;
    }
}

@safe unittest // both have to want it, either can end it, and whoever is ignored cannot ask
{
    Tie tie;
    assert(decide(Wish.ask, tie, Crowd()) == SocialResult.asked && tie == Tie(Bond.asks, Bond.none) && tie.kind == RelationKind.asked && tie.turned.kind == RelationKind.asks);
    assert(decide(Wish.ask, tie, Crowd()) == SocialResult.alreadyAsked);
    tie = tie.turned;
    assert(decide(Wish.ask, tie, Crowd()) == SocialResult.friend && tie == Tie(Bond.friend, Bond.friend));
    assert(decide(Wish.ask, tie, Crowd()) == SocialResult.alreadyFriend);
    assert(decide(Wish.ignore, tie, Crowd()) == SocialResult.ignored && tie == Tie(Bond.ignores, Bond.none) && tie.turned.kind == RelationKind.none);
    assert(decide(Wish.part, tie, Crowd()) == SocialResult.notKnown && decide(Wish.ask, tie, Crowd()) == SocialResult.youIgnore);
    tie = tie.turned;
    assert(decide(Wish.ask, tie, Crowd()) == SocialResult.ignoresYou && decide(Wish.part, tie, Crowd()) == SocialResult.notKnown);
    assert(decide(Wish.ignore, tie, Crowd()) == SocialResult.ignored && tie == Tie(Bond.ignores, Bond.ignores));
    assert(decide(Wish.unignore, tie, Crowd()) == SocialResult.unignored && tie == Tie(Bond.none, Bond.ignores));
    // no, and taking it back
    tie = Tie(Bond.none, Bond.asks);
    assert(decide(Wish.part, tie, Crowd()) == SocialResult.parted && tie == Tie.init);
    tie = Tie(Bond.asks, Bond.none);
    assert(decide(Wish.part, tie, Crowd()) == SocialResult.parted && tie == Tie.init);
}

@safe unittest // 50 friends and 50 ignored, and 50 who wait. An answer to somebody who waits needs room only among one's own
{
    Tie tie;
    assert(decide(Wish.ask, tie, Crowd(50, 0, 0)) == SocialResult.full && decide(Wish.ask, tie, Crowd(0, 0, 50)) == SocialResult.theirsFull);
    assert(decide(Wish.ignore, tie, Crowd(0, 50, 0)) == SocialResult.full && tie == Tie.init);
    tie = Tie(Bond.none, Bond.asks);
    assert(decide(Wish.ask, tie, Crowd(50, 0, 0)) == SocialResult.full && decide(Wish.ask, tie, Crowd(49, 50, 50)) == SocialResult.friend);
}
