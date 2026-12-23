-- Players are who auth says they are. docs/PLANS.md, section 34.
-- Those from before had a name on the command line and no account, so nobody could ever come back as one of them. The user agreed that they go.
delete from receipts;
delete from characters;
delete from players;
alter table players
    drop column development_name,
    add column auth_account bigint not null unique;     -- the number in the database of auth
