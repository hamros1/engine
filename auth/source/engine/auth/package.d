/// Who may log in, and the tickets that say so. What reads passwords is here, and contains no game.
module engine.auth;

public import engine.auth.desk : Desk;
public import engine.auth.door : Door;
public import engine.auth.limits : LimitsDef;
public import engine.auth.requests : Mail;
public import engine.auth.tickets : newTicketKey, publicHalf, TicketSigner;
