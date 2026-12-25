/// Every message of the gate protocol. All wire values are ours, from audit 8 §4.5. A message lives in the file of its subject.
module engine.protocol.messages;

public import engine.protocol.areas;
public import engine.protocol.casting;
public import engine.protocol.characters;
public import engine.protocol.combat;
public import engine.protocol.matches;
public import engine.protocol.movement;
public import engine.protocol.session;
public import engine.protocol.spawns;
public import engine.protocol.talks;
import engine.protocol.deeds : DeedMessages;
import engine.protocol.duels;
import engine.protocol.errands;
import engine.protocol.items;
import engine.protocol.levels : LevelMessages;
import engine.protocol.party;
import engine.protocol.social;
import std.meta : AliasSeq;

/// The order is part of the hash: a new one goes to the end.
alias Messages = AliasSeq!(Hello, Refused, Welcome, Ping, Pong, Goodbye, MoveInput, CastSpell, StopCasting,
    SetAttack, CancelAura, SetTarget, EnterArea, SpawnUnit, RemoveUnit, Snapshot, Vitals, CastStarted,
    CastEnded, CastAnswer, CombatHit, AuraChanged, MatchState, CastDelayed, Cooldowns, AreaReady, JumpResult, TravelPoint, ForcedOwner, ZoneAppeared, ZoneGone, ChooseTalent, Talents, ControlState, OpenCooldowns, SeekMatch, Talk, TalkPage,
    Characters, CreateCharacter, CharacterAnswer, PlayCharacter,
    Speak, Spoken, Relate, Report, Relations, RelationChanged, SocialNotice,
    PartyWish, AnswerQuestion, Question, QuestionGone, PartyState, PartyNews, SeekState,
    AnswerTalk, PlaceList, ChoosePlace, LeaveArea, MissionState, Rewarded, UnitLooks, Attention, Challenge, WatchedMoves,
    Belongings, KnownLooks, EquipmentSets, MoveItem, UseItem, SortBags, ShowLook, SaveSet, WearSet, ItemAnswer, DeedMessages, LevelMessages);
