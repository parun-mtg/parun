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
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CastFrom as CastFrom
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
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
import qualified Parun.Types.NoteTally as NoteTally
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
import qualified Parun.Types.TrackerPlace as TrackerPlace
import qualified Parun.Types.TurnKind as TurnKind
import qualified Parun.Types.TurnTally as TurnTally
import qualified Parun.Types.TurnTrait as TurnTrait
import qualified Parun.Types.TurnsSince as TurnsSince
import qualified Parun.Types.VotesReceived as VotesReceived
import qualified Parun.Types.Zone as Zone

-- | A number that may not be a literal number.
--
-- Deliberately no Num instance: fromInteger would erase the distinction this
-- type draws.
--
-- Arms that say "the object" (Measure, ObjectCounters, HasDesignation, ...)
-- read the one the evaluation is aimed at, most of them through the injected
-- view, which is what lets CR 608.2h last known information answer for an
-- object that is gone; AgainstSlot and AgainstExiledPile aim them elsewhere.
data Quantity
  = Literal Integer
  | -- | CR 202.3 / 208.1: that projected characteristic of the object.
    Measure Measure.Measure
  | -- | Alchemy's intensity of the object, which no CR rule names.
    Intensity
  | -- | CR 107.4 / 202.1: how many symbols of that kind the object's mana cost holds.
    ManaSymbolCount ManaSymbolKind.ManaSymbolKind
  | -- | CR 107.4b: how much generic mana the object's mana cost holds, an announced X counting.
    GenericMana
  | -- | A number this resolution bound at that slot, or CR 601.2b's X; Nothing when it holds none.
    InSlot SlotName.SlotName
  | -- | CR 601.2d / 608.2d: the recipient's part of that slot's division; Nothing if given none.
    Share SlotName.SlotName
  | -- | CR 701.4b: 1 if that slot's binding names an object, gone or not, or an amount, else 0.
    WasBound SlotName.SlotName
  | -- | CR 608.2i: how many objects and players that slot's binding names, gone or not.
    BoundCount SlotName.SlotName
  | -- | CR 123.6e: the unique vowels on the sticker that slot holds; 0 when it holds none.
    UniqueVowelsOnSticker SlotName.SlotName
  | -- | CR 701.38a: the votes a player received in the slot's tally; 0 where it does not hold them.
    VotesReceived VotesReceived.VotesReceived
  | -- | CR 123.6d: how many of these letters, either case, are on the object's name stickers.
    LettersOnNameStickers Text.Text
  | -- | CR 201.1: how many of these letters, either case, or of the source's chosen one, are in its names.
    LettersInName (Maybe Text.Text)
  | -- | How many cards and tokens of that printed name the object is made of (CR 731.2); made of one, 1.
    ComponentsNamed CardName.CardName
  | -- | CR 123.6: how many name stickers passing the test are on the object.
    NameStickers NameStickerTest.NameStickerTest
  | -- | CR 123.8a: the printed power on the object's P/T stickers, summed.
    PowerOfStickers
  | -- | CR 123.8a: the printed toughness on them, summed.
    ToughnessOfStickers
  | -- | CR 208.2 / 208.2a: the printed star, substituted by the projection; evaluate says Nothing.
    Star
  | -- | CR 107.1: a calculation over inner quantities; see Parun.Types.Arithmetic.
    Arithmetic (Arithmetic.Arithmetic Quantity)
  | -- | CR 107.1: the value, lowered to each limit that names a number.
    AtMost (AtMost.AtMost Quantity)
  | -- | A quantity that counts game state (CR 208.2a, CR 608.2h).
    Count (Count.Count Quantity)
  | -- | CR 106.4: a count of a mana pool; see Parun.Types.ManaCount.
    ManaCount ManaCount.ManaCount
  | -- | CR 119.1: that player's life total.
    LifeTotal PlayerRef.PlayerRef
  | -- | CR 103.4 / 119.1: that player's life total as the game or the turn began.
    StartingLifeTotal StartingLifeTotal.StartingLifeTotal
  | -- | CR 103.2a: how many cards that player's starting deck held, commander too (CR 903.6).
    StartingDeckSize PlayerRef.PlayerRef
  | -- | CR 100.2: the fewest cards that player's deck could have, in the format played.
    MinimumDeckSize PlayerRef.PlayerRef
  | -- | CR 702.179: that player's speed; no speed reads 0 (CR 702.179f).
    Speed PlayerRef.PlayerRef
  | -- | CR 726.1 / 727.1: 1 if that player holds, or began the turn with, the designation, else 0.
    IsMonarch CrownHeld.CrownHeld
  | -- | How many boons with a use left that player has (DelayedKind.Boon).
    Boons PlayerRef.PlayerRef
  | -- | CR 732.1: 1 if the game has that designation, else 0; neither reads 0.
    HasDaytime Daytime.Daytime
  | -- | CR 702.131c \/ 702.195b: 1 if that player has that rest-of-game mark, else 0.
    HasPlayerDesignation PlayerDesignationTally.PlayerDesignationTally
  | -- | CR 103.1 \/ 103.1a: 1 if that player, or under shared turns their team, starts, else 0.
    IsStartingPlayer PlayerRef.PlayerRef
  | -- | CR 905.1d: 1 if that player's whole card pool started in library or command zone, else 0.
    PlayedWholePool PlayerRef.PlayerRef
  | -- | CR 400.11 / 400.11a: how many cards with that name those players own outside the game.
    NamedOutsideTheGame CardName.CardName PlayerRef.PlayerRef
  | -- | CR 102.1: 1 if that player is the active player, else 0.
    IsActivePlayer PlayerRef.PlayerRef
  | -- | CR 500.7: how many turns of that kind that player has begun since then.
    TurnsBegun TurnKind.TurnKind TurnsSince.TurnsSince PlayerRef.PlayerRef
  | -- | CR 103.8 \/ 500.7: 1 if the turn has that trait (Turn.hasTrait), else 0.
    TurnIs TurnTrait.TurnTrait
  | -- | CR 700.5: that player's devotion to the payload's colours.
    Devotion Devotion.Devotion
  | -- | CR 700.8a: how many creatures are in that player's party, 0 to 4.
    PartySize PlayerRef.PlayerRef
  | -- | CR 122.1: how many counters of that kind, or of every kind summed, that player has.
    PlayerCounters PlayerCounterTally.PlayerCounterTally
  | -- | CR 122.1: how many counters of that kind are on the object.
    ObjectCounters (CounterKind.CounterKind Keyword.Keyword)
  | -- | CR 122.1: how many counters of every kind, summed, are on the object.
    ObjectCountersOfAnyKind
  | -- | CR 122.6: how many counters of that kind, or any for Nothing, so moved on it this turn.
    CountersMovedThisTurn CounterMotion.CounterMotion (Maybe (CounterKind.CounterKind Keyword.Keyword))
  | -- | CR 702.112a: 1 if the object has that designation, else 0.
    HasDesignation Designation.Designation
  | -- | CR 701.37c: the value the object became designated with; none reads 0, or 1 for a stage.
    DesignationValue Designation.Designation
  | -- | CR 706.8a: the most stored results on the object sharing one value, whatever their dice.
    StoredResultsOfSameValue
  | -- | The result the die the object IS shows (Parun.Types.ShownDie); no die reads 0.
    ItsDieResult
  | -- | CR 717.2b: the object's level; no level reads 1 (CR 717.2d).
    ClassLevel
  | -- | CR 702.143c: 1 if the spell was foretold before it was cast, for whatever cost, else 0.
    WasForetold
  | -- | CR 702.104b: 1 if tribute was paid for the object, else 0, never read off its counters.
    TributeWasPaid
  | -- | CR 601.2b / 400.7d: how many times those keywords' costs were declared for the spell.
    TimesPaid (KeywordDesignator.KeywordDesignator Keyword.Keyword)
  | -- | CR 601.2b / 400.7d: 1 if the spell was cast for the cost that keyword offers, else 0.
    CastUsing (KeywordDesignator.KeywordDesignator Keyword.Keyword)
  | -- | CR 702.51c / 400.7d: how many creatures convoked the spell.
    Convokers
  | -- | CR 107.4h: 1 if mana with that production tag, of any colour, was spent on it, else 0.
    TagWasSpent ProductionTag.ProductionTag
  | -- | CR 107.4h \/ 202.2: 1 if ONE unit spent on it had that tag and one of its colors, else 0.
    TagWasSpentOfOwnColor ProductionTag.ProductionTag
  | -- | CR 105.2 / 607.2d: how many of the source's chosen colours the object is; 0 if unfilled.
    ChosenColorsItIs
  | -- | CR 607.2d / 607.2g: a number chosen, or life paid, for the source; or that player's last.
    --
    -- Unprinted: a player's number at an ordinal. Parun.Codec.Quantity refuses it.
    ChosenNumber ChoiceOrdinal.ChoiceOrdinal (Maybe PlayerRef.PlayerRef)
  | -- | CR 607.2d / 607.2e: how many subtypes the object has had chosen or noted for it.
    ChosenSubtypes
  | -- | CR 607.2e: a number noted for the source; see Parun.Types.NoteReading.
    NotedNumber NoteReading.NoteReading
  | -- | The number at that place of the source's own tracker; an unmarked place reads 0.
    Tracked (TrackerPlace.TrackerPlace PlayerRef.PlayerRef Quantity)
  | -- | CR 601.2h \/ 702.191a: how many mana were spent on the object, or on its X alone.
    ManaSpent ManaSpent.ManaSpent
  | -- | CR 111.6 / 608.2h: 1 if the object was a token, else 0.
    WasToken
  | -- | CR 508.1k / 506.5: 1 if the object was attacking, and with Just, alone among those, else 0.
    WasAttacking (Maybe AloneAmong.AloneAmong)
  | -- | CR 509.1g / 506.5: 1 if the object was blocking, in that company, else 0.
    WasBlocking BlockCompany.BlockCompany
  | -- | CR 509.1h \/ 608.2i: 1 if it became blocked this turn, else 0 (Parun.ConditionSpec).
    WasBlockedThisTurn
  | -- | CR 702.30a / 608.2h: 1 if that player gained control of it within that window, else 0.
    ControlGained ControlWindow.ControlWindow PlayerRef.PlayerRef
  | -- | CR 305.1 / 601.2a: 1 if that player played the object, else 0.
    PlayedBy PlayerRef.PlayerRef
  | -- | Keyword.Motivate: 1 if that player has paid the object's motivate cost, else 0.
    MotivatedBy PlayerRef.PlayerRef
  | -- | CR 116.2c: how many of this object's Parun.Types.LaterPayment offers still stand.
    LaterPaymentsOffered
  | -- | CR 508.3b: how many opponents that player alone (CR 805.10a) attacked in that window.
    OpponentsAttacked AttackWindow.AttackWindow PlayerRef.PlayerRef
  | -- | CR 508.1a / 608.2i: how many distinct creatures that player declared attacking this turn.
    --
    -- (search-party-captain-counts-a-creature-that-attacked-in-two-combats-once)
    AttackersDeclaredThisTurn PlayerRef.PlayerRef
  | -- | CR 508.1a: how many creatures, of anyone, were declared attacking this combat, gone or not.
    AttackersDeclaredThisCombat
  | -- | CR 508.1a / 509.1a / 509.1h: 1 if it took one of these parts in that player's window.
    DeclaredDuring AttackedDuring.AttackedDuring (Set.Set CombatPart.CombatPart) PlayerRef.PlayerRef
  | -- | CR 508.1b / 800.4i: how many of the first players attacked the second in their last turn.
    AttackersInTheirLastTurn PlayerRef.PlayerRef PlayerRef.PlayerRef
  | -- | CR 608.2i / 800.4i: how many times the players named did that in that turn, summed.
    Tallied TurnTally.TurnTally PlayerRef.PlayerRef
  | -- | CR 119.3 / 608.2i: how much life that player gained or lost in the turn the tally names.
    LifeChanged LifeTally.LifeTally
  | -- | CR 120.1 / 608.2i: how many of the tally's players, not events, were dealt its damage.
    PlayersDealtDamage DamageTally.DamageTally
  | -- | CR 120.1 / 608.2i: the total of that damage dealt this turn to those players.
    DamageDealtToPlayersThisTurn (DealtDamage.DealtDamage PlayerRef.PlayerRef)
  | -- | CR 120.1 / 608.2i: the damage dealt this turn to, or by, the object.
    DamageDealtThisTurn ObjectDamage.ObjectDamage
  | -- | CR 601.2i / 608.2i: how many spells that player cast during the turn the tally names.
    SpellsCast SpellTally.SpellTally
  | -- | CR 608.2i: how many times that happening befell the object during those turns.
    --
    -- Happening.BecameTapped, Attacked, Mutated and Regenerated count by
    -- ObjectId, so CR 400.7's new object starts again at 0
    -- (data/scenarios/moraug-fury-of-akoum-pumps-each-attack-and-adds-an-untapping-combat-on-landfall,
    -- data/scenarios/mutate's Porcuparrot case,
    -- data/scenarios/spiny-starfish-makes-a-starfish-for-each-regeneration-at-that-end-step-only).
    --
    -- Happening.ToAbility must be aimed at the ability's own object on the
    -- stack, through AgainstSlot over the reserved "thisAbility" slot; anything
    -- else reads 0. AbilityAct.Resolved (CR 608.2n) counts the resolution
    -- asking, and AbilityAct.Activated (CR 602.2) every activation this turn,
    -- those still on the stack included. A copy of the ability counts toward
    -- the same total (CR 707.10b; Parun.ConditionSpec's Ashling the Pilgrim
    -- group, data/scenarios/copy's CR 707.10b cases).
    --
    -- Happening.CastFromCommandZone is keyed by the commander's card
    -- (CR 903.3), so the count survives CR 400.7 (data/scenarios/commander's
    -- Opal Palace case).
    --
    -- Unprinted: any window but this turn for a happening other than Attacked,
    -- Mutated and CastFromCommandZone, any but this turn and this game for the
    -- first, and any but this game for the other two;
    -- Parun.EffectLintSpec's "no card writes a tally window nothing prints"
    -- keeps them out of card data.
    TimesHappened TimesHappened.TimesHappened
  | -- | CR 602.2 / 608.2i: how many of the turn's activations by that player match.
    ActivationsThisTurn ActivationsThisTurn.ActivationsThisTurn
  | -- | CR 706.1 / 608.2i: how many of the turn's totals in its other resolutions equal this one.
    RollTotalsThisTurn (RollTotalsThisTurn.RollTotalsThisTurn Quantity)
  | -- | CR 700.4 \/ 608.2i: how many permanents, of any player, died this turn (CR 702.69a).
    PermanentsDiedThisTurn
  | -- | CR 405.1 / 608.2i: TurnRegisters.mostOnStack, the stack's fullest moment this turn.
    MostSourcesOnStack
  | -- | CR 608.2i: 1 if that player was way behind at any point this turn (TurnRegisters.wayBehind), else 0.
    WasWayBehind PlayerRef.PlayerRef
  | -- | CR 702.185c \/ 608.2i: how many spells, by any player, were cast this turn for that cost.
    SpellsCastUsingThisTurn KeywordFamily.KeywordFamily
  | -- | CR 608.2i: how many spells and abilities had any player do any of these this turn.
    InstructedThisTurn (Set.Set InstructedAct.InstructedAct)
  | -- | CR 500.1 \/ 608.2i: how many times this step or phase has begun this turn.
    PhasesBegunThisTurn PhaseSelector.PhaseSelector
  | -- | CR 100.6a \/ 730.1a: how many subgames have begun this match, one in progress included.
    SubgamesThisMatch
  | -- | CR 309.7 / 903.3 / 903.8 / 701.54c / 702.139a: the number of that player's the record names.
    Recorded PlayerRecord.PlayerRecord PlayerRef.PlayerRef
  | -- | CR 903.4 / 702.124c: how many of those colours are in their commanders' combined identity.
    CommanderColors CommanderColors.CommanderColors
  | -- | CR 309.7: 1 if that player has completed a dungeon with this name, else 0.
    CompletedDungeon CompletedDungeon.CompletedDungeon
  | -- | CR 905.2b: that list of that player's notes, folded into a number; an empty one is 0.
    NoteTally NoteTally.NoteTally
  | -- | CR 400.7 / 608.2i: 1 if the object entered the battlefield this turn, else 0.
    EnteredThisTurn
  | -- | CR 901.11b / 608.2i: 1 if that player planeswalked to the object this turn, else 0.
    PlaneswalkedTo PlayerRef.PlayerRef
  | -- | CR 615.5: how much damage the source's own prevention effect has stopped.
    DamagePreventedThisWay
  | -- | CR 400.7 / 400.3: 1 if the object entered from that player's copy of that zone, else 0.
    EnteredFrom InZone.InZone
  | -- | CR 601.2a / 400.3: 1 if the object entered as a spell cast as the payload says, else 0.
    WasCastFrom CastFrom.CastFrom
  | -- | CR 509.1g: how many creatures block the object, beyond the first N; unblocked reads 0.
    BlockersBeyond Natural.Natural
  | -- | CR 113.7: the inner quantity read against that slot's object; Nothing when it names none.
    AgainstSlot (AgainstSlot.AgainstSlot Quantity)
  | -- | CR 607.2a: the inner quantity over each matching card in one of the source's piles, summed.
    AgainstExiledPile (AgainstExiledPile.AgainstExiledPile Quantity)
  | -- | CR 607.2a / 613.7d: the inner quantity of the matching card exiled LAST, or Nothing.
    AgainstLastCardExiledWith (AgainstLastCardExiledWith.AgainstLastCardExiledWith Quantity)
  | -- | CR 607.2a: how many cards the source has exiled, those that have since left exile included.
    CardsExiledWithSource
  | -- | CR 702.184c: what station counts of the tapped creature. Engine-only, never authored.
    StationMeasure
  | -- | CR 702.179d: 1 if "you" has that grant, else 0. Engine-only: no card should author it.
    ControllerGranted ControllerGrant.ControllerGrant
  | -- | CR 601.2i: the inner quantity as the spell became cast (CR 400.7d); 0 if it never was.
    AsCast Quantity
  | -- | CR 400.7 / 608.2h: the inner quantity of the card it was in that zone, before it moved; else 0.
    --
    -- Seen through the spell a permanent was (CR 400.7d), no further back.
    AsLastIn Zone.Zone Quantity
  deriving (Eq, Ord, Show)
