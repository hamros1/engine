-- What a character has chosen in calm: its vow, and a technique for each spec. docs/PLANS.md, section 43.
-- Which row of talents one belongs to is in data/, so a choice is saved as a whole.

create table talents_kept (
    account bigint not null references characters (account),
    talent integer not null,
    primary key (account, talent)
);

insert into talents_kept (account, talent) select account, vow from characters where vow <> 0;

alter table characters drop column vow;
