-- Who may log in. Nothing of the game, and nothing of this is readable for it. docs/PLANS.md, section 34.
-- A file that has been used is never edited: the program compares its checksum. What is missing comes in the next one.
-- email_key is the address in small letters. Codes and mistakes are kept by it and not by the account, so that an address without one behaves the same.

create table accounts (
    id bigint generated always as identity primary key,
    email text not null,                            -- as it was written
    email_key text not null unique,
    created_at timestamptz not null default now()
);

create table passwords (
    account bigint primary key references accounts on delete cascade,
    hash text not null,                             -- Argon2id, with its salt and its cost
    changed_at timestamptz not null default now()
);

create table sessions (
    token_hash text primary key,
    previous_hash text,                             -- still good until the newer one is used: its answer may have been lost on the way
    account bigint not null references accounts on delete cascade,
    created_at timestamptz not null default now(),
    used_at timestamptz not null default now(),
    expires_at timestamptz not null
);
create index on sessions (account);
create index on sessions (previous_hash);

create table mail_codes (
    id bigint generated always as identity primary key,
    email_key text not null,
    purpose text not null check (purpose in ('confirm', 'password')),
    code_hash text not null,
    password_hash text,                             -- of the account that this code makes
    email text not null,
    made_at timestamptz not null default now(),
    tries integer not null default 0,
    used_at timestamptz
);
create index on mail_codes (email_key, made_at);

create table failed_logins (
    email_key text primary key,
    mistakes integer not null default 0,
    free_at timestamptz not null default now()      -- before this nobody can try
);

create table audit_log (
    id bigint generated always as identity primary key,
    at timestamptz not null default now(),
    account bigint,                                 -- null when there is none
    what text not null,
    address text not null                           -- from where. Gone after 30 days with the whole line
);
create index on audit_log (at);
