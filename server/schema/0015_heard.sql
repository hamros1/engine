-- What somebody has said to a character once and for ever, such as a short scene. docs/PLANS.md, section 65.

create table talks_heard (
    account bigint not null references characters (account),
    talk integer not null,                                  -- a number of data/
    primary key (account, talk)
);
