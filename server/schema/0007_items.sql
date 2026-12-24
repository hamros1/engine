-- What somebody owns, how it came to be so, which looks they know, and what they wear together. docs/PLANS.md, section 53.
-- Kinds, looks and spirits are numbers of data/, and what is not there any more stays as it is.

create table items (
    id bigint generated always as identity primary key,
    account bigint not null references characters (account),
    item integer not null,                                  -- the kind
    count integer not null check (count > 0),
    box smallint not null check (box between 1 and 8),      -- 1 worn, 2 where bags hang, 3 backpack, 4 to 7 inside the bags, 8 waits for room
    slot smallint check ((slot is null) = (box = 8)),       -- what waits has no place, and there may be any number of it
    look integer not null default 0,                        -- shown instead of its own
    story integer not null default 0,                       -- how it was earned: a number of data/, and what that says in numbers
    story_a bigint not null default 0,
    story_b bigint not null default 0,
    story_c bigint not null default 0,
    unique (account, box, slot) deferrable initially deferred
);

-- Each change once. It is the log and the receipt.
create table item_transactions (
    id bigint generated always as identity primary key,
    account bigint not null references characters (account),
    reason smallint not null,                               -- 1 moved, 2 what everybody gets once, 3 a deed, 4 lost
    cause bigint not null,                                  -- why, in the numbers of the reason. 0: it was only moved
    run integer not null references server_runs,
    request bigint not null,
    at timestamptz not null default now(),
    unique (run, request, account, reason, cause)           -- the receipt of one step. A request may have several
);

-- What gives once for ever. The others are counted by whoever asks for them. characters.goods.isOnce says the same.
create unique index item_gifts on item_transactions (account, reason, cause) where reason not in (1, 3, 4);

create table item_lines (
    transaction bigint not null references item_transactions,
    item_id bigint not null,                                -- it may be gone
    item integer not null,
    count_before integer not null,                          -- 0: it was not there
    count_after integer not null,                           -- 0: it is gone
    box smallint,                                           -- where it is afterwards
    slot smallint,
    primary key (transaction, item_id)
);

create table looks_known (
    account bigint not null references characters (account),
    look integer not null,
    primary key (account, look)
);

create table equipment_sets (
    account bigint not null references characters (account),
    number smallint not null check (number between 1 and 10),
    name text not null,
    icon integer not null,                                  -- a kind of item whose picture it has, or 0
    class integer not null,                                 -- that of whoever saved it
    primary key (account, number)
);

create table equipment_set_items (
    account bigint not null,
    number smallint not null,
    place smallint not null,
    item_id bigint not null,                                -- it may be gone: then the set is not whole
    look integer not null,
    primary key (account, number, place),
    foreign key (account, number) references equipment_sets on delete cascade
);

create table equipment_set_talents (                         -- one whole choice for each ground. Whoever wears it is asked whether it is allowed
    account bigint not null,
    number smallint not null,
    purpose smallint not null check (purpose in (1, 2)),    -- 1 matches and duels, 2 missions
    position smallint not null,
    talent integer not null,
    primary key (account, number, purpose, position),
    foreign key (account, number) references equipment_sets on delete cascade
);
