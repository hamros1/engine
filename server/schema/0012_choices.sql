-- What a character has chosen in calm as a whole: spirits and the vow that pays for them, for each spec and ground. docs/PLANS.md, section 54.
-- Ground 0 is for matches and 1 for missions. Whether the choice fits together is asked by the rules in data/, not here.

create table choices_kept (
    account bigint not null references characters (account),
    class integer not null,
    ground integer not null check (ground between 0 and 1),
    talent integer not null,
    primary key (account, class, ground, talent)
);
