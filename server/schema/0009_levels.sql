-- How well somebody knows each class. docs/PLANS.md, section 70.
-- Classes and sources are numbers of data/. Whoever has no row for a class is at its beginning.

create table class_levels (
    account bigint not null references characters (account),
    class integer not null,
    experience integer not null check (experience >= 0),
    rest integer not null check (rest >= 0),        -- what rest still adds, as it was at that time
    at timestamptz not null default now(),          -- when it last changed: from then on they rest
    primary key (account, class)
);

-- Each match or mission once for each account: the receipt, and what it came to. Also of whoever got nothing.
create table experience_gained (
    run integer not null references server_runs,
    area integer not null,
    account bigint not null references characters (account),
    source integer not null,
    class integer not null,
    side smallint not null,
    won boolean not null,
    base integer not null,
    less smallint not null,                         -- 1: stood still, 2: the same people again and again, 3: the same mission, 4: left before the end
    second integer not null,                        -- what was added, and why
    rested integer not null,
    rival integer not null,
    helping integer not null,
    before integer not null,
    after integer not null,
    rest integer not null,
    at timestamptz not null default now(),
    primary key (run, area, account)
);

create index experience_gained_by_account on experience_gained (account, at);
