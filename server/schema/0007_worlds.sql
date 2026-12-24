-- Worlds that players have built, and pieces that they keep together. docs/PLANS.md, section 60.
-- Places are in hundredths of a yard, sizes in hundredths, and turnings as engine.core.placing says. What a thing or a mood is stands in data/.

create table worlds (
    account bigint primary key references characters (account),     -- the owner
    mood integer not null,
    visitors smallint not null check (visitors between 0 and 2),    -- 0 nobody, 1 friends, 2 only those in world_builders
    last_piece bigint not null,                                     -- the last number given. None is given twice
    changed_at timestamptz not null default now()
);

create table world_pieces (
    account bigint not null references worlds,
    number bigint not null,
    thing integer not null,
    x integer not null,
    y integer not null,
    z integer not null,
    turn_x smallint not null,
    turn_y smallint not null,
    turn_z smallint not null,
    size integer not null,
    colour smallint not null,
    solid boolean not null,
    primary key (account, number)
);

-- Friends of the owner with a right of their own: to visit, or also to build.
create table world_builders (
    account bigint not null references worlds,
    other bigint not null references players,
    builds boolean not null,
    primary key (account, other)
);

create table blueprints (
    account bigint not null references characters (account),        -- whoever keeps it
    place smallint not null,
    name text not null,
    primary key (account, place)
);

create table blueprint_pieces (
    account bigint not null,
    place smallint not null,
    number smallint not null,                                       -- their order
    thing integer not null,
    x integer not null,
    y integer not null,
    z integer not null,
    turn_x smallint not null,
    turn_y smallint not null,
    turn_z smallint not null,
    size integer not null,
    colour smallint not null,
    solid boolean not null,
    primary key (account, place, number),
    foreign key (account, place) references blueprints on delete cascade
);
