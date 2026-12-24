-- Which missions a character has done. docs/PLANS.md, section 40.
-- The row is the receipt too: (run, area) names the area in which it was done, so the same news twice is the same row.

create table missions_done (
    account bigint not null references players,
    mission integer not null,
    run integer not null references server_runs,
    area integer not null,
    at timestamptz not null default now(),
    primary key (account, mission)
);
