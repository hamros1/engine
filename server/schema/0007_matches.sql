-- Every match that was played to its end, who was in it, and how strong everybody is. docs/PLANS.md, section 51.
-- All of one match is written in the same transaction as its receipts.

create table matches (
    run integer not null references server_runs,
    area integer not null,                          -- the number of this one area in its run
    size smallint not null,                         -- people on a side
    rated boolean not null,
    winner smallint,                                -- a side, or null when nobody won
    ended_at timestamptz not null default now(),
    primary key (run, area)
);

create table match_players (
    run integer not null,
    area integer not null,
    account bigint not null references players,
    side smallint not null,
    class integer not null,
    rating_before double precision,                 -- null when it was for practice
    rating_after double precision,
    primary key (run, area, account),
    foreign key (run, area) references matches
);

create index match_players_account on match_players (account);

-- One for each person and size, from the first rated match on that somebody won.
create table ratings (
    account bigint not null references players,
    size smallint not null,
    rating double precision not null,
    deviation double precision not null,
    played integer not null,
    won integer not null,
    primary key (account, size)
);
