{-# LANGUAGE Safe #-}

module Parun.Types.Quantity where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Types.ActivationsThisTurn as ActivationsThisTurn
import qualified Parun.Types.AgainstExiledPile as AgainstExiledPile
import qualified Parun.Types.AgainstLastCardExiledWith as AgainstLastCardExiledWith
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.AloneAmong as AloneAmong
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.AtMost as AtMost
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.AttackedDuring as AttackedDuring
import qualified Parun.Types.BlockCompany as BlockCompany
import qualified Parun.Types.CastFrom as CastFrom
import qualified Parun.Types.CombatPart as CombatPart
import qualified Parun.Types.CommanderColors as CommanderColors
import qualified Parun.Types.CompletedDungeon as CompletedDungeon
import qualified Parun.Types.ControlWindow as ControlWindow
import qualified Parun.Types.ControllerGrant as ControllerGrant
import qualified Parun.Types.Count as Count
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.CrownHeld as CrownHeld
import qualified Parun.Types.DamageTally as DamageTally
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Devotion as Devotion
import qualified Parun.Types.DraftNoteTally as DraftNoteTally
import qualified Parun.Types.EventTeamTally as EventTeamTally
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.InstructedAct as InstructedAct
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LifeTally as LifeTally
import qualified Parun.Types.ManaCount as ManaCount
import qualified Parun.Types.ManaSpent as ManaSpent
import qualified Parun.Types.ManaSymbolKind as ManaSymbolKind
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.NameStickerTest as NameStickerTest
import qualified Parun.Types.NoteReading as NoteReading
import qualified Parun.Types.ObjectDamage as ObjectDamage
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlayerCounterTally as PlayerCounterTally
import qualified Parun.Types.PlayerDesignationTally as PlayerDesignationTally
import qualified Parun.Types.PlayerRecord as PlayerRecord
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.RollTotalsThisTurn as RollTotalsThisTurn
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SpellTally as SpellTally
import qualified Parun.Types.StartingLifeTotal as StartingLifeTotal
import qualified Parun.Types.TimesHappened as TimesHappened
import qualified Parun.Types.TurnKind as TurnKind
import qualified Parun.Types.TurnTally as TurnTally
import qualified Parun.Types.TurnTrait as TurnTrait
import qualified Parun.Types.VotesReceived as VotesReceived

-- | A number that may not be a literal number.
--
-- Deliberately no Num instance: it would be lawless and partial once Star and
-- Infinite exist, and fromInteger would erase the distinction this type draws.
-- Combining is explicit named functions; Arithmetic composes the printed values.
--
-- Arms that name no object (Measure, ObjectCounters, HasDesignation, ...) read
-- the object the evaluation is aimed at, most of them through the injected
-- view, which is what lets CR 608.2h last known information answer for an
-- object that is gone; AgainstSlot and AgainstExiledPile are how a card
-- aims them elsewhere.
data Quantity
  = Literal Integer
  | -- | CR 202.3 / 208.1: that projected characteristic of the object this
    -- quantity is evaluated against.
    Measure Measure.Measure
  | -- | Alchemy's intensity of the object this quantity is evaluated against
    -- (Static Discharge), which no CR rule names; see
    -- Parun.Types.ProjectedCharacteristics.intensity.
    Intensity
  | -- | CR 107.4 / 202.1: how many symbols of that kind the mana cost of the
    -- object this quantity is evaluated against holds (Namor the Sub-Mariner).
    ManaSymbolCount ManaSymbolKind.ManaSymbolKind
  | -- | A number an earlier effect of the same resolution bound at that slot;
    -- Nothing when it holds no amount. CR 601.2b's X is this arm, at
    -- Parun.Engine.Binding.variableX.
    InSlot SlotName.SlotName
  | -- | CR 601.2d / 608.2d: the part of that slot's division given to the
    -- recipient the amount is read for (Parun.Types.TargetSlot's `divided`, an
    -- Effect.Divide's, or the counters an Effect.PutCounters' `slot` settled
    -- on it); Nothing for a recipient it gave nothing.
    Share SlotName.SlotName
  | -- | CR 701.4b: 1 if that slot of the surrounding announcement names at least
    -- one object or holds an amount, else 0 -- Osseous Exhale's "if a Dragon
    -- was beheld", CR 701.59c's "if evidence was collected" (Vitu-Ghazi
    -- Inspector), and a waterbend cost's "if this spell's additional cost was
    -- paid" (Spirit Water Revival).
    --
    -- Reads the BINDING and never the board, which is rule 701.4b's whole point:
    -- a Count over Scope.OverBound asks the same question through CR 400.7j and
    -- so answers no for a beheld permanent bounced in response, and for one
    -- beheld out of a hand at all (CR 400.2). The QUALITY is not re-checked
    -- either, the cost's own Filter having settled it at payment time.
    WasBound SlotName.SlotName
  | -- | CR 608.2i: how many objects and players that slot of the surrounding
    -- announcement names, off the binding as WasBound reads it -- Screaming
    -- Swarm's "mills that many", over the attackers its trigger bound.
    BoundCount SlotName.SlotName
  | -- | CR 123.6e: the unique vowels on the sticker that slot holds; 0 when it
    -- holds none.
    UniqueVowelsOnSticker SlotName.SlotName
  | -- | CR 701.38a: the votes a player received in the player vote whose tally a
    -- slot holds; 0 for a player or slot the tally does not hold.
    VotesReceived VotesReceived.VotesReceived
  | -- | CR 123.6d: how many of these letters, either case, are on the name
    -- stickers on the object this is evaluated against.
    LettersOnNameStickers Text.Text
  | -- | CR 123.6: how many name stickers passing the test are on the object
    -- this is evaluated against.
    NameStickers NameStickerTest.NameStickerTest
  | -- | CR 123.8a: the printed power on the P/T stickers on the object this is
    -- evaluated against, summed (Ambassador Blorpityblorpboop).
    PowerOfStickers
  | -- | CR 123.8a: the printed toughness on them, summed.
    ToughnessOfStickers
  | -- | CR 208.2 / 208.2a: the printed star -- notation, which the projection
    -- seed substitutes (Projection.baseCharacteristics) and evaluate answers
    -- Nothing for.
    Star
  | -- | CR 107.1: a calculation over inner quantities; see Parun.Types.Arithmetic.
    Arithmetic (Arithmetic.Arithmetic Quantity)
  | -- | CR 107.1: the value, lowered to each limit that names a number; see
    -- Parun.Types.AtMost.
    AtMost (AtMost.AtMost Quantity)
  | -- | A quantity that counts game state (CR 208.2a, CR 608.2h); see
    -- Parun.Types.Count. The payload is `Count Quantity` so Aggregation.Greatest
    -- recurses through the data rather than a module cycle.
    Count (Count.Count Quantity)
  | -- | CR 106.4: a count of a mana pool; see Parun.Types.ManaCount.
    ManaCount ManaCount.ManaCount
  | -- | CR 119.1: that player's life total.
    LifeTotal PlayerRef.PlayerRef
  | -- | CR 103.4 / 119.1: that player's life total as the game or the turn began.
    StartingLifeTotal StartingLifeTotal.StartingLifeTotal
  | -- | CR 103.2a: how many cards that player's starting deck held, a
    -- commander included (CR 903.6).
    StartingDeckSize PlayerRef.PlayerRef
  | -- | CR 702.179: that player's speed; no speed reads 0 (CR 702.179f).
    Speed PlayerRef.PlayerRef
  | -- | CR 726.1 / 727.1: 1 if that player holds the designation, or held it
    -- as the turn began, else 0; no holder reads 0 (CR 726.5).
    IsMonarch CrownHeld.CrownHeld
  | -- | How many unfired one-time boons that player has (Tenacious Pup's
    -- ruling): their delayed triggers marked DelayedKind.OneTimeBoon.
    Boons PlayerRef.PlayerRef
  | -- | CR 732.1: 1 if the game has that designation, else 0; neither reads 0.
    HasDaytime Daytime.Daytime
  | -- | CR 702.131c \/ 702.195b: 1 if that player has that rest-of-game mark, else
    -- 0; a player who has never had it reads 0.
    HasPlayerDesignation PlayerDesignationTally.PlayerDesignationTally
  | -- | 1 if that player is on that event team, else 0
    -- (docs/decisions/where-a-players-event-team-comes-from.md).
    OnEventTeam EventTeamTally.EventTeamTally
  | -- | CR 103.1 \/ 103.1c: 1 if that player is the starting player -- the head
    -- of GameState.seating, or anyone on their team under shared team turns (CR
    -- 103.1a) -- else 0.
    IsStartingPlayer PlayerRef.PlayerRef
  | -- | CR 102.1: 1 if that player is the active player, else 0.
    IsActivePlayer PlayerRef.PlayerRef
  | -- | CR 500.7: how many turns of that kind of the game that player has begun.
    TurnsBegun TurnKind.TurnKind PlayerRef.PlayerRef
  | -- | CR 103.8 \/ 500.7: 1 if the turn has that trait (Turn.hasTrait), else 0.
    TurnIs TurnTrait.TurnTrait
  | -- | CR 700.5: that player's devotion to the payload's colours -- how many
    -- mana symbols of any of them appear among the mana costs of the permanents
    -- they control.
    Devotion Devotion.Devotion
  | -- | CR 700.8a: how many creatures are in that player's party, 0 to 4.
    PartySize PlayerRef.PlayerRef
  | -- | CR 122.1: how many counters of that kind, or of every kind summed,
    -- that player has; an absent kind reads 0.
    PlayerCounters PlayerCounterTally.PlayerCounterTally
  | -- | CR 122.1: how many counters of that kind are on the object this
    -- quantity is evaluated against; an absent kind reads 0.
    ObjectCounters (CounterKind.CounterKind Keyword.Keyword)
  | -- | CR 122.1: how many counters of every kind, summed, are on the object
    -- this quantity is evaluated against.
    ObjectCountersOfAnyKind
  | -- | CR 122.6: how many counters of that kind, or of any kind for Nothing,
    -- were moved this way on the object this quantity is evaluated against
    -- this turn; Filter.CountersMovedThisTurn's amount (Iridescent Hornbeetle).
    CountersMovedThisTurn CounterMotion.CounterMotion (Maybe (CounterKind.CounterKind Keyword.Keyword))
  | -- | 1 if the object this quantity is evaluated against has that
    -- designation, else 0 -- CR 702.112a's "if it isn't renowned".
    HasDesignation Designation.Designation
  | -- | CR 701.37c: the value the object this quantity is evaluated against
    -- became designated with -- "monstrosity X", read back by another ability of
    -- the same permanent. A mark set with no number reads 0.
    DesignationValue Designation.Designation
  | -- | CR 706.8a: the greatest number of stored results on the object this
    -- quantity is evaluated against that share one value, whatever their kinds
    -- of die; no stored result reads 0 (Centaur of Attention).
    StoredResultsOfSameValue
  | -- | The result the die the object this quantity is evaluated against IS
    -- shows (Parun.Types.ShownDie); no die reads 0 (Pippa, Duchess of Dice's Die
    -- creature token).
    ItsDieResult
  | -- | CR 717.2b: the level of the object this quantity is evaluated against;
    -- no level reads 1 (CR 717.2d, Parun.Types.ClassLevel.defaulted).
    ClassLevel
  | -- | CR 702.143c: 1 if the spell this quantity is evaluated against was a
    -- foretold card before it was cast, whatever cost it was cast for, else 0.
    WasForetold
  | -- | CR 702.104b: 1 if tribute was paid for the object this quantity is
    -- evaluated against -- the opponent its controller chose had it enter with
    -- rule 702.104a's +1/+1 counters -- else 0.
    --
    -- Off Object.tributePaid rather than off the counters, for the reason that
    -- field gives.
    TributeWasPaid
  | -- | CR 601.2b / 400.7d: how many times the additional costs the keywords
    -- that designator names offer were declared for the spell this quantity is
    -- evaluated against, or the spell that became it -- CR 702.33c/e/f, 702.157a,
    -- 702.175a.
    TimesPaid (KeywordDesignator.KeywordDesignator Keyword.Keyword)
  | -- | CR 601.2b / 400.7d: 1 if the spell this quantity is evaluated against, or
    -- the spell that became it, was cast for the cost that keyword ability
    -- offers -- CR 702.74a's "if its evoke cost was paid", CR 702.138b's
    -- "escaped" -- else 0. The keyword itself where an instance asks only of its
    -- own payment (CR 702.152b).
    CastUsing (KeywordDesignator.KeywordDesignator Keyword.Keyword)
  | -- | CR 702.51c / 400.7d: how many creatures convoked the spell this quantity is evaluated against, or the spell that became it.
    Convokers
  | -- | CR 107.4h: 1 if mana carrying that production tag was spent to pay for
    -- the object this quantity is evaluated against, else 0.
    --
    -- Not the spent mana's COLOUR; TagWasSpentOfOwnColor below is that question.
    TagWasSpent ProductionTag.ProductionTag
  | -- | CR 107.4h \/ 202.2: 1 if mana carrying that production tag AND of one of
    -- the colors of the object this quantity is evaluated against was spent to
    -- pay for it, else 0 -- Boreal Outrider's "if {S} of any of that spell's
    -- colors was spent to cast it".
    --
    -- The arm above's conjunction over ONE unit rather than two of its tests: a
    -- colorless snow mana and a green non-snow mana satisfy TagWasSpent Snow and
    -- HasColor Green between them, and this clause not at all.
    TagWasSpentOfOwnColor ProductionTag.ProductionTag
  | -- | CR 105.2 / 607.2d: how many of the source's chosen colours the object
    -- this quantity is evaluated against is (Tablet of the Guilds). Read off
    -- Filter.Context.sourceChosenColors, so 0 wherever
    -- Parun.Engine.SourceContext did not fill it.
    ChosenColorsItIs
  | -- | CR 607.2d / 607.2g: the number last chosen for the source, or the life paid as it entered or with it, undefined (CR 607.5a) being 0 (CR 107.2). Read off Filter.Context.sourceChosenNumber (Shapeshifter, Phyrexian Processor, Maralen of the Mornsong Avatar); with a reference, CR 608.2d's number the one player it names last chose for the source (ObjectChoices.numberBy; Menacing Ogre).
    ChosenNumber (Maybe PlayerRef.PlayerRef)
  | -- | CR 607.2d / 607.2e: how many subtypes the object this quantity is evaluated against has had chosen or noted for it, none reading 0 (Volo, Itinerant Scholar).
    ChosenSubtypes
  | -- | CR 607.2e: a number noted for the source; see Parun.Types.NoteReading.
    NotedNumber NoteReading.NoteReading
  | -- | CR 601.2h \/ 702.191a: how many mana were spent to pay for the object this
    -- quantity is evaluated against -- rule 702.191a's "the amount of mana spent
    -- to cast that spell".
    --
    -- The COUNT of units where TagWasSpent above asks after one unit's
    -- classification; both read Parun.Types.Object.manaSpent through
    -- Parun.Engine.Filter's view. The payload narrows it to the mana spent on
    -- X (Parun.Types.ManaSpent).
    ManaSpent ManaSpent.ManaSpent
  | -- | CR 111.6 / 608.2h: 1 if the object this quantity is evaluated against
    -- was a token, else 0.
    WasToken
  | -- | CR 508.1k / 608.2h: 1 if the object this quantity is evaluated against
    -- was attacking, and with Just, attacking alone among the attackers the
    -- AloneAmong names (CR 506.5 / 506.6), else 0.
    WasAttacking (Maybe AloneAmong.AloneAmong)
  | -- | CR 509.1g / 608.2h: 1 if the object this quantity is evaluated against
    -- was blocking, in that company (CR 506.5), else 0.
    WasBlocking BlockCompany.BlockCompany
  | -- | CR 509.1h \/ 608.2i: 1 if the object this quantity is evaluated against
    -- became a blocked creature this turn, else 0, folded from the turn-scoped
    -- GameEvent.AttackerBlocked log.
    --
    -- Parun.ConditionSpec's WasBlockedThisTurn group is what proves rule 509.1h's
    -- last sentence here: the blocker leaving combat before the death does not
    -- take the answer away.
    WasBlockedThisTurn
  | -- | CR 702.30a / 110.2 / 608.2h: 1 if the player that reference names came
    -- to control the object this quantity is evaluated against within that
    -- window, else 0.
    ControlGained ControlWindow.ControlWindow PlayerRef.PlayerRef
  | -- | CR 305.1 / 601.2a: 1 if the player that reference names played the
    -- object this quantity is evaluated against, else 0, read off
    -- GameState.cardsPlayed.
    PlayedBy PlayerRef.PlayerRef
  | -- | CR 508.3b: how many of that player's opponents were declared attacked
    -- within that window -- this combat for rule 702.121a's melee
    -- (Combat.declaredAttackedBy), this turn for rule 207.2c's battlefront (the
    -- turn's GameEvent.BecameAttacked log).
    --
    -- That player's own attacks: under the shared team turns option each player
    -- on the active team is an attacking player (CR 805.10a).
    OpponentsAttacked AttackWindow.AttackWindow PlayerRef.PlayerRef
  | -- | CR 508.1a / 608.2i: how many distinct creatures that player declared as
    -- attackers this turn, folded from the turn-scoped GameEvent.AttackerDeclared
    -- log. Proved by search-party-captain-counts-a-creature-that-attacked-in-two-combats-once.
    --
    -- Rule 207.2c's raid is this compared against 1, and it is neither of the two
    -- arms it sits between. OpponentsAttacked counts the OPPONENTS a declaration
    -- reached, so an attack aimed only at a planeswalker (CR 506.3) answers 0;
    -- Filter.DeclaredThisTurn Attacked asks a candidate whether it attacked, so a count
    -- over the battlefield loses an attacker that has since died. Raid asks
    -- neither: it asks whether the DECLARATION happened, which only the log
    -- records.
    --
    -- Only that player's declarations, read off the event: under the shared team
    -- turns option each player on the active team is an attacking player (CR
    -- 805.10a).
    AttackersDeclaredThisTurn PlayerRef.PlayerRef
  | -- | CR 508.1a: how many creatures, of any player, were declared as attackers
    -- this combat, departed ones included (Kytheon, Hero of Akros).
    AttackersDeclaredThisCombat
  | -- | CR 508.1a / 509.1a / 509.1h: 1 if the object this quantity is evaluated
    -- against played one of these parts in combat in that player's window
    -- (Game.declarationWindow), else 0.
    DeclaredDuring AttackedDuring.AttackedDuring (Set.Set CombatPart.CombatPart) PlayerRef.PlayerRef
  | -- | CR 508.1b / 800.4i: how many of the first players attacked the second
    -- during their own most recent turn, a departed one included until their
    -- next turn would have begun.
    AttackersInTheirLastTurn PlayerRef.PlayerRef PlayerRef.PlayerRef
  | -- | CR 608.2i / 800.4i: how many times the players named did what the tally
    -- names, during the turn it names, summed.
    Tallied TurnTally.TurnTally PlayerRef.PlayerRef
  | -- | CR 119.3 / 608.2i: how much life that player gained or lost during the
    -- turn the tally names, summed from that turn's GameEvent.LifeGained or
    -- LifeLost log.
    LifeChanged LifeTally.LifeTally
  | -- | CR 120.1 / 608.2i: how many of the players the tally names were dealt
    -- the damage it names during the turn it names -- players, not events
    -- (rule 702.54a).
    PlayersDealtDamage DamageTally.DamageTally
  | -- | CR 120.1 / 608.2i: the total damage, or combat or noncombat damage alone,
    -- dealt this turn to the players that reference names (rule 702.54b).
    DamageDealtToPlayersThisTurn (DealtDamage.DealtDamage PlayerRef.PlayerRef)
  | -- | CR 120.1 / 608.2i: the damage dealt this turn to, or by, the object
    -- this quantity is evaluated against, read as the payload's extent says.
    DamageDealtThisTurn ObjectDamage.ObjectDamage
  | -- | CR 601.2i / 608.2i: how many spells that player cast during the turn the
    -- tally names (not CR 502.2's active-player count).
    SpellsCast SpellTally.SpellTally
  | -- | CR 608.2i: how many times the happening it names befell the object
    -- this quantity is evaluated against during the turns it names; see
    -- Parun.Types.TimesHappened.
    --
    -- Happening.BecameTapped, Attacked, Mutated and Regenerated fold the
    -- GameEvent.BecameTapped, AttackerDeclared, PermanentActed Mutate and
    -- Regenerated log of those turns (Game.turnLog) by ObjectId, so
    -- CR 400.7's new object starts again at 0 -- Captain America, Living
    -- Legend's "the first time that creature has become tapped this turn", and
    -- Moraug, Fury of Akoum's "for each time it has attacked this turn", which
    -- data/scenarios/moraug-fury-of-akoum-pumps-each-attack-and-adds-an-untapping-combat-on-landfall
    -- proves. A merged permanent is the object it was (CR 731.2c), so this
    -- game's Mutated count is Porcuparrot's "the number of times this creature
    -- has mutated", whatever else merged with it; data/scenarios/mutate's
    -- Porcuparrot and Huntmaster Liger cases prove it. Spiny Starfish's "for
    -- each time it regenerated this turn" is the Regenerated count, which
    -- data/scenarios/spiny-starfish-makes-a-starfish-for-each-regeneration-at-that-end-step-only
    -- proves.
    --
    -- Happening.ToAbility at AbilityAct.Resolved (CR 608.2n) folds the
    -- GameEvent.ActivatedAbilityResolved and TriggeredAbilityResolved log,
    -- counting the resolution asking; at AbilityAct.Activated (CR 602.2) it
    -- reads TurnRegisters.activationsThisTurn, counting the activation resolving
    -- and any still on the stack (Dragon Whelp). Aimed at the ability's own
    -- object on the stack, which a card reaches through AgainstSlot over the
    -- reserved "thisAbility" slot -- Ashling the Pilgrim's "if this is the third
    -- time this ability has resolved this turn". Aimed at anything else it reads
    -- 0, no other object's Source being a key in that log.
    --
    -- Parun.ConditionSpec's Ashling the Pilgrim and Rumor Gatherer groups are
    -- what prove the count, and data/scenarios/copy's CR 707.10b cases what prove
    -- rule 707.10b's third sentence here: a copy of the ability counts toward
    -- the same total, the copy keeping the original's Source.
    --
    -- Happening.CastFromCommandZone reads Player.commanderCasts instead, keyed
    -- by the commander's card (CR 903.3), so the count survives CR 400.7 --
    -- Opal Palace's and Study Hall's "the number of times it's been cast from
    -- the command zone this game"; data/scenarios/commander's Opal Palace and
    -- Study Hall cases prove it.
    --
    -- Unprinted: any window but this turn for a happening other than Mutated
    -- and CastFromCommandZone, and any but this game for those two;
    -- Parun.EffectLintSpec's "no card writes a tally window nothing prints"
    -- keeps them out of card data.
    TimesHappened TimesHappened.TimesHappened
  | -- | CR 602.2 / 608.2i: how many of the turn's activations by that player
    -- match, read off TurnRegisters.activationsThisTurn -- The Chain Veil's "if you
    -- didn't activate a loyalty ability of a planeswalker this turn".
    ActivationsThisTurn ActivationsThisTurn.ActivationsThisTurn
  | -- | CR 706.1 / 608.2i: how many totals that player rolled this turn for the
    -- ability this quantity is evaluated against, in its other resolutions,
    -- equal the total -- Free-Range Chicken's "any other total you have rolled
    -- this turn for this ability", aimed through AgainstSlot over
    -- "thisAbility" as TimesHappened is.
    RollTotalsThisTurn (RollTotalsThisTurn.RollTotalsThisTurn Quantity)
  | -- | CR 700.4 \/ 608.2i: how many permanents, of any player, were put into a
    -- graveyard from the battlefield this turn -- gravestorm's count (CR
    -- 702.69a).
    PermanentsDiedThisTurn
  | -- | CR 702.185c \/ 608.2i: how many spells, by any player, were cast this
    -- turn for the cost that keyword family offers -- "a spell was warped this
    -- turn" is this compared against 1.
    SpellsCastUsingThisTurn KeywordFamily.KeywordFamily
  | -- | CR 608.2i: how many spells and abilities had one or more players do any
    -- of these this turn, each counted once (The Celestial Toymaker).
    InstructedThisTurn (Set.Set InstructedAct.InstructedAct)
  | -- | CR 500.1 \/ 608.2i: how many times this step or phase has begun this
    -- turn -- "if it's the first combat phase of the turn" is CombatPhase's
    -- count compared to 1.
    PhasesBegunThisTurn PhaseSelector.PhaseSelector
  | -- | CR 100.6a \/ 730.1a: how many subgames have begun this match, counting one
    -- in progress -- Shahrazad and Sindbad's "if there haven't been any subgames
    -- this match", which is this compared to 0. Read off
    -- MatchScope.subgamesThisMatch.
    SubgamesThisMatch
  | -- | CR 309.7 / 903.8 / 701.54c: that player's game-long tally the record
    -- names; see Parun.Types.PlayerRecord.
    Recorded PlayerRecord.PlayerRecord PlayerRef.PlayerRef
  | -- | CR 903.4 / 702.124c: how many of the payload's colours are in that
    -- player's commanders' combined colour identity; undefined without a
    -- commander (CR 903.4f).
    CommanderColors CommanderColors.CommanderColors
  | -- | CR 309.7 as a 0\/1: has that player completed a dungeon with this name --
    -- Acererak the Archlich's "if you haven't completed Tomb of Annihilation".
    CompletedDungeon CompletedDungeon.CompletedDungeon
  | -- | CR 905.2b: the numbers that player recorded during the draft for cards
    -- of that name, folded; none reads 0 (Lurking Automaton's ruling of
    -- 2014-05-29).
    DraftNotes DraftNoteTally.DraftNoteTally
  | -- | CR 400.7 / 608.2i: 1 if the object this quantity is evaluated against
    -- entered the battlefield this turn, else 0, read off TurnRegisters.events.
    EnteredThisTurn
  | -- | CR 901.11b / 608.2i: 1 if that player planeswalked to the object this
    -- quantity is evaluated against this turn, else 0, read off TurnRegisters.events.
    PlaneswalkedTo PlayerRef.PlayerRef
  | -- | CR 615.5: how much damage the source's own prevention effect has stopped, read off GameState.damagePreventedBy (Sacred Boon).
    DamagePreventedThisWay
  | -- | CR 400.7 / 400.3: did the object this quantity is evaluated against enter
    -- the battlefield out of that player's copy of that zone? 1 if so and 0 if not.
    EnteredFrom InZone.InZone
  | -- | CR 601.2a / 400.3: did the object this quantity is evaluated against enter
    -- the battlefield as a spell the payload's caster cast, out of the payload's
    -- zone and at its ordinal if it names them? See Parun.Types.CastFrom.
    WasCastFrom CastFrom.CastFrom
  | -- | CR 509.1g: how many creatures block the object this quantity is
    -- evaluated against, beyond the first N (CR 702.23a's rampage skips one, Gang
    -- of Elk none); unblocked reads 0.
    BlockersBeyond Natural.Natural
  | -- | Read the inner quantity against the object that slot names rather than
    -- the effect's source (CR 113.7); Nothing when the slot names no object.
    AgainstSlot (AgainstSlot.AgainstSlot Quantity)
  | -- | CR 607.2a: the inner quantity read against each card the filter matches
    -- in one of this quantity's source's linked piles, summed (CR 607.3); 0
    -- when none does.
    AgainstExiledPile (AgainstExiledPile.AgainstExiledPile Quantity)
  | -- | CR 607.2a / 613.7d: the inner quantity read against the card this
    -- quantity's source exiled LAST among those the filter matches (Duplicant);
    -- Nothing when none does.
    AgainstLastCardExiledWith (AgainstLastCardExiledWith.AgainstLastCardExiledWith Quantity)
  | -- | CR 607.2a: how many cards this quantity's source has exiled, those that
    -- have since left exile included (Colfenor's Urn).
    CardsExiledWithSource
  | -- | CR 702.184c: the tapped creature's power as its station TapsCounting
    -- grants count it, or its toughness where that is greater and the
    -- ability's controller has ControllerGrant.StationsUsingToughness.
    -- Engine-only, a leaf like Measure: Parun.Engine.Keyword.station mints it and
    -- no card should author it.
    StationMeasure
  | -- | CR 702.179d: 1 if CR 109.5's "you" controls a permanent giving them that
    -- grant (Modification.GrantsController), else 0. Engine-only:
    -- Parun.Engine.Speed mints it and no card should author it.
    ControllerGranted ControllerGrant.ControllerGrant
  | -- | CR 601.2i: the inner quantity as this spell, or the spell this
    -- permanent was (CR 400.7d), became cast, read on GameState.snapshots'
    -- boardAsCast; 0 for an object never cast.
    AsCast Quantity
  deriving (Eq, Ord, Show)
