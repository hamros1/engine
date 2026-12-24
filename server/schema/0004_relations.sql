-- Who knows whom, and what was reported. docs/PLANS.md, section 38.
-- One row in each direction. Friends have both, whoever asks or ignores has one.

create table relations (
    account bigint not null references players,
    other bigint not null references players,
    kind smallint not null check (kind between 1 and 3),    -- 1 asks, 2 friend, 3 ignores
    since timestamptz not null default now(),
    primary key (account, other),
    check (account <> other)
);

create index relations_other on relations (other);

-- The lines are those that the server sent to whoever reports, never their own words for them.
create table reports (
    id bigint generated always as identity primary key,
    account bigint not null references players,
    other bigint not null references players,
    at timestamptz not null default now(),
    lines text not null,
    run integer not null,                                   -- with the request, the receipt: asked twice it is one report
    request bigint not null,
    unique (run, request)
);
