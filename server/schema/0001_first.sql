-- Accounts, characters and the matches that they have played. docs/PLANS.md, section 31.
-- A file that has been used is never edited: the server compares its checksum. What is missing comes in the next one.

-- One row for each start of the server. (run, area) names one area for ever.
create table server_runs (
    run integer generated always as identity primary key,
    started_at timestamptz not null default now()
);

create table players (
    account bigint generated always as identity primary key,
    development_name text not null unique,          -- until there are logins
    created_at timestamptz not null default now()
);

create table characters (
    id bigint generated always as identity primary key,
    account bigint not null unique references players,
    name text not null,                             -- as it was first written
    name_key text not null unique,                  -- in small letters
    class integer not null,                         -- the one that was played last, 0 before the first time
    matches_played integer not null default 0,
    created_at timestamptz not null default now(),
    last_seen_at timestamptz not null default now()
);

-- The match in this area was counted for this account. Written in the same transaction as the count.
create table receipts (
    run integer not null references server_runs,
    area integer not null,
    account bigint not null references players,
    at timestamptz not null default now(),
    primary key (run, area, account)
);
