-- Pieces that somebody forged. docs/PLANS.md, section 70. The material that one may use follows from missions_done and forms_won.

create table forged (
    item_id bigint primary key references items on delete cascade,
    maker bigint not null references characters (account),
    shape integer not null,                                 -- these five are numbers of data/
    material integer not null,
    cloth integer not null,
    edge integer not null,
    sign integer not null,                                  -- 0: none
    name text not null,                                     -- empty: an administrator took it away
    worn boolean not null                                   -- once: then it has its colours
);

-- item_transactions.reason: 5 forged or forged anew, 6 melted. Both happen as often as one likes.
drop index item_gifts;
create unique index item_gifts on item_transactions (account, reason, cause) where reason not in (1, 3, 4, 5, 6);
