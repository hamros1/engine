-- One row for each time that a mission was won, not only for the first. docs/PLANS.md, section 50.
-- The first time is the earliest row. (run, area) is still the receipt, so the same news twice is the same row.

alter table missions_done drop constraint missions_done_pkey;
alter table missions_done add primary key (account, mission, run, area);
