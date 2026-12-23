-- The vow that a character has sworn: a number of data/classes/talents.txt, 0 before the first. docs/PLANS.md, section 37.
alter table characters add column vow integer not null default 0;
