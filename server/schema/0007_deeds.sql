-- What players have won in the forms of missions, and what they show of it. docs/PLANS.md, section 57.
-- Missions, titles, shadows, signs and items are numbers of data/. A form is its number within its mission.

create table forms_won (
    account bigint not null references characters (account),
    mission integer not null,
    form smallint not null,
    golden boolean not null,                        -- also with a vow
    best_ms integer check (best_ms > 0),            -- alone. Null: never
    friends smallint not null,                      -- that were with them the first time
    run integer not null references server_runs,    -- the first time
    area integer not null,
    at timestamptz not null default now(),
    primary key (account, mission, form)
);

create table deed_marks (
    account bigint not null references characters (account),
    mission integer not null,
    form smallint not null,
    marks integer not null check (marks >= 0),
    primary key (account, mission, form)
);

create table titles_known (
    account bigint not null references characters (account),
    title integer not null,
    mission integer not null,                       -- what it was won for
    form smallint not null,
    friends smallint not null,                      -- that were with them
    at timestamptz not null default now(),
    primary key (account, title)
);

-- Every vow of limits with which somebody has won a title. With any of them it is golden.
create table title_vows (
    account bigint not null,
    title integer not null,
    vow integer not null,                           -- a talent
    friends smallint not null,
    run integer not null references server_runs,
    area integer not null,
    at timestamptz not null default now(),
    primary key (account, title, vow),
    foreign key (account, title) references titles_known
);

-- What they show. 0: nothing.
create table deeds_worn (
    account bigint primary key references characters (account),
    title integer not null,
    vow integer not null,                           -- whose sign stands beside a golden title
    shadow integer not null,
    sign integer not null
);

-- Pieces that a deed gave, or marks: with the fight, or with the request that bought it. Where a piece lies is a matter of items.
create table deed_items (
    account bigint not null references characters (account),
    item integer not null,
    run integer not null references server_runs,
    area integer,
    request bigint,
    at timestamptz not null default now(),
    primary key (account, item),
    check ((area is null) <> (request is null))
);

-- Each fight once for each account: the receipt, and what it came to.
create table form_fights (
    run integer not null references server_runs,
    area integer not null,
    account bigint not null references characters (account),
    mission integer not null,
    form smallint not null,
    won boolean not null,
    took_ms integer not null,
    players smallint not null,
    marks integer not null,
    for_helping integer not null,
    is_new boolean not null,
    is_golden boolean not null,
    is_better boolean not null,
    is_best boolean not null,
    is_first boolean not null,
    is_done boolean not null,
    loser bigint references characters (account),   -- whose the pieces of the fastest were until then
    at timestamptz not null default now(),
    primary key (run, area, account)
);

-- The first group ever to win a form. The primary key lets nobody else be it.
create table first_wins (
    mission integer not null,
    form smallint not null,
    run integer not null references server_runs,
    area integer not null,
    at timestamptz not null default now(),
    primary key (mission, form)
);

create table first_winners (
    mission integer not null,
    form smallint not null,
    account bigint not null references characters (account),
    primary key (mission, form, account),
    foreign key (mission, form) references first_wins
);

-- Whoever was the fastest alone, and has the one piece that goes with it. One row for each form, so there is never a second holder.
create table sole_holders (
    mission integer not null,
    form smallint not null,
    account bigint not null references characters (account),
    ms integer not null check (ms > 0),
    run integer not null references server_runs,
    area integer not null,
    at timestamptz not null default now(),
    primary key (mission, form)
);
