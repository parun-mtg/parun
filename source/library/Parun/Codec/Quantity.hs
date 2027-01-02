{-# LANGUAGE Safe #-}

module Parun.Codec.Quantity where

import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Codec.ActivationsThisTurn as ActivationsThisTurn
import qualified Parun.Codec.AgainstExiledPile as AgainstExiledPile
import qualified Parun.Codec.AgainstLastCardExiledWith as AgainstLastCardExiledWith
import qualified Parun.Codec.AgainstSlot as AgainstSlot
import qualified Parun.Codec.AloneAmong as AloneAmong
import qualified Parun.Codec.AtMost as AtMost
import qualified Parun.Codec.AttackedDuring as AttackedDuring
import qualified Parun.Codec.BlockCompany as BlockCompany
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.CardType as CardType
import qualified Parun.Codec.CastFrom as CastFrom
import qualified Parun.Codec.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Codec.CombatPart as CombatPart
import qualified Parun.Codec.CommanderColors as CommanderColors
import qualified Parun.Codec.Comparison as Comparison
import qualified Parun.Codec.CompletedDungeon as CompletedDungeon
import qualified Parun.Codec.ControllerGrant as ControllerGrant
import qualified Parun.Codec.Count as Count
import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.CrownHeld as CrownHeld
import qualified Parun.Codec.DamageTally as DamageTally
import qualified Parun.Codec.Daytime as Daytime
import qualified Parun.Codec.DealtDamage as DealtDamage
import qualified Parun.Codec.Designation as Designation
import qualified Parun.Codec.Devotion as Devotion
import qualified Parun.Codec.DiscardWay as DiscardWay
import qualified Parun.Codec.Exponentiation as Exponentiation
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.InZone as InZone
import qualified Parun.Codec.InstructedAct as InstructedAct
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.KeywordDesignator as KeywordDesignator
import qualified Parun.Codec.KeywordFamily as KeywordFamily
import qualified Parun.Codec.LifeTally as LifeTally
import qualified Parun.Codec.ManaCount as ManaCount
import qualified Parun.Codec.ManaSpent as ManaSpent
import qualified Parun.Codec.ManaSymbolKind as ManaSymbolKind
import qualified Parun.Codec.Measure as Measure
import qualified Parun.Codec.NameStickerTest as NameStickerTest
import qualified Parun.Codec.NoteReading as NoteReading
import qualified Parun.Codec.NoteTally as NoteTally
import qualified Parun.Codec.ObjectDamage as ObjectDamage
import qualified Parun.Codec.PhaseSelector as PhaseSelector
import qualified Parun.Codec.PlayerAction as PlayerAction
import qualified Parun.Codec.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Codec.PlayerCounterTally as PlayerCounterTally
import qualified Parun.Codec.PlayerDesignationTally as PlayerDesignationTally
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Plus as Plus
import qualified Parun.Codec.ProductionTag as ProductionTag
import qualified Parun.Codec.Quotient as Quotient
import qualified Parun.Codec.RollTotalsThisTurn as RollTotalsThisTurn
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.Codec.SpellTally as SpellTally
import qualified Parun.Codec.SquareRoot as SquareRoot
import qualified Parun.Codec.StartingLifeTotal as StartingLifeTotal
import qualified Parun.Codec.Times as Times
import qualified Parun.Codec.TimesHappened as TimesHappened
import qualified Parun.Codec.TrackerPlace as TrackerPlace
import qualified Parun.Codec.VotesReceived as VotesReceived
import qualified Parun.Codec.WhichTurn as WhichTurn
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.AttackedDuring as AttackedDuringType
import qualified Parun.Types.BlockCompany as BlockCompanyType
import qualified Parun.Types.CardName as CardNameType
import qualified Parun.Types.CardType as CardTypeType
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal.Type
import qualified Parun.Types.CombatPart as CombatPartType
import qualified Parun.Types.Comparison as ComparisonType
import qualified Parun.Types.ControlWindow as ControlWindow
import qualified Parun.Types.DiscardTally as DiscardTally
import qualified Parun.Types.DiscardWay as DiscardWayType
import qualified Parun.Types.Filter as FilterType
import qualified Parun.Types.PlayerAction as PlayerActionType
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKindType
import qualified Parun.Types.PlayerRecord as PlayerRecord
import qualified Parun.Types.PlayerRef as PlayerRefType
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.TurnKind as TurnKind
import qualified Parun.Types.TurnTally as TurnTally
import qualified Parun.Types.TurnTrait as TurnTrait
import qualified Parun.Types.TurnsSince as TurnsSince
import qualified Parun.Types.WhichTurn as WhichTurnType
import qualified Parun.Types.Zone as ZoneType

-- | Recursive: @Negate@ names 'codec' itself, and the parametric payload codecs
-- take it. Parun.JsonSchema.Define.define breaks the knot at the schema level
-- by registering the name before running the body, so the schema emits a
-- @$ref@ on re-entry rather than diverging.
--
-- Quantity.Count's arm is tagged here, because Parun.Codec.Count writes a bare
-- object.
codec :: Codec.Codec Quantity.Quantity
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Literal" Common.integer Quantity.Literal (\x -> case x of Quantity.Literal y -> Just y; _ -> Nothing),
      Arm.payload "Measure" Measure.codec Quantity.Measure (\x -> case x of Quantity.Measure y -> Just y; _ -> Nothing),
      Arm.nullary "Intensity" Quantity.Intensity,
      Arm.payload "ManaSymbolCount" ManaSymbolKind.codec Quantity.ManaSymbolCount (\x -> case x of Quantity.ManaSymbolCount y -> Just y; _ -> Nothing),
      Arm.nullary "GenericMana" Quantity.GenericMana,
      Arm.payload "InSlot" SlotName.codec Quantity.InSlot (\x -> case x of Quantity.InSlot y -> Just y; _ -> Nothing),
      Arm.payload "Share" SlotName.codec Quantity.Share (\x -> case x of Quantity.Share y -> Just y; _ -> Nothing),
      Arm.payload "WasBound" SlotName.codec Quantity.WasBound (\x -> case x of Quantity.WasBound y -> Just y; _ -> Nothing),
      Arm.payload "BoundCount" SlotName.codec Quantity.BoundCount (\x -> case x of Quantity.BoundCount y -> Just y; _ -> Nothing),
      Arm.payload "LettersOnNameStickers" Common.text Quantity.LettersOnNameStickers (\x -> case x of Quantity.LettersOnNameStickers y -> Just y; _ -> Nothing),
      Arm.payload "ComponentsNamed" CardName.codec Quantity.ComponentsNamed (\x -> case x of Quantity.ComponentsNamed y -> Just y; _ -> Nothing),
      Arm.optionalPayload "LettersInName" Common.text Quantity.LettersInName (\x -> case x of Quantity.LettersInName y -> Just y; _ -> Nothing),
      Arm.payload "NameStickers" NameStickerTest.codec Quantity.NameStickers (\x -> case x of Quantity.NameStickers y -> Just y; _ -> Nothing),
      Arm.nullary "PowerOfStickers" Quantity.PowerOfStickers,
      Arm.nullary "ToughnessOfStickers" Quantity.ToughnessOfStickers,
      Arm.payload "UniqueVowelsOnSticker" SlotName.codec Quantity.UniqueVowelsOnSticker (\x -> case x of Quantity.UniqueVowelsOnSticker y -> Just y; _ -> Nothing),
      Arm.payload "VotesReceived" VotesReceived.codec Quantity.VotesReceived (\x -> case x of Quantity.VotesReceived y -> Just y; _ -> Nothing),
      Arm.nullary "Star" Quantity.Star,
      Arm.payload "Plus" (Plus.codec codec) (Quantity.Arithmetic . Arithmetic.Plus) (\x -> case x of Quantity.Arithmetic (Arithmetic.Plus y) -> Just y; _ -> Nothing),
      -- CR 107.1a's rounding, the dividend and the divisor: the direction is the
      -- card's word and the operands are the values it applies to.
      Arm.payload "Quotient" (Quotient.codec codec) (Quantity.Arithmetic . Arithmetic.Quotient) (\x -> case x of Quantity.Arithmetic (Arithmetic.Quotient y) -> Just y; _ -> Nothing),
      -- CR 107.1: the factor first, then what it multiplies.
      Arm.payload "Times" (Times.codec codec) (Quantity.Arithmetic . Arithmetic.Times) (\x -> case x of Quantity.Arithmetic (Arithmetic.Times y) -> Just y; _ -> Nothing),
      -- CR 107.1: the base, then the exponent it is raised to.
      Arm.payload "Exponentiation" (Exponentiation.codec codec) (Quantity.Arithmetic . Arithmetic.Exponentiation) (\x -> case x of Quantity.Arithmetic (Arithmetic.Exponentiation y) -> Just y; _ -> Nothing),
      -- CR 107.1a: a square root, rounded.
      Arm.payload "SquareRoot" (SquareRoot.codec codec) (Quantity.Arithmetic . Arithmetic.SquareRoot) (\x -> case x of Quantity.Arithmetic (Arithmetic.SquareRoot y) -> Just y; _ -> Nothing),
      -- CR 107.1b's negative game value: one whole Quantity on the wire, since a
      -- minus sign carries nothing of its own.
      Arm.payload "Negate" codec (Quantity.Arithmetic . Arithmetic.Negate) (\x -> case x of Quantity.Arithmetic (Arithmetic.Negate y) -> Just y; _ -> Nothing),
      -- CR 107.1b's floor, Negate's shape: one whole Quantity on the wire.
      Arm.payload "NonNegative" codec (Quantity.Arithmetic . Arithmetic.NonNegative) (\x -> case x of Quantity.Arithmetic (Arithmetic.NonNegative y) -> Just y; _ -> Nothing),
      Arm.payload "AtMost" (AtMost.codec codec) Quantity.AtMost (\x -> case x of Quantity.AtMost y -> Just y; _ -> Nothing),
      Arm.payload "Count" (Count.codec codec) Quantity.Count (\x -> case x of Quantity.Count y -> Just y; _ -> Nothing),
      Arm.payload "ManaCount" ManaCount.codec Quantity.ManaCount (\x -> case x of Quantity.ManaCount y -> Just y; _ -> Nothing),
      Arm.payload "LifeTotal" PlayerRef.codec Quantity.LifeTotal (\x -> case x of Quantity.LifeTotal y -> Just y; _ -> Nothing),
      Arm.payload "StartingLifeTotal" StartingLifeTotal.codec Quantity.StartingLifeTotal (\x -> case x of Quantity.StartingLifeTotal y -> Just y; _ -> Nothing),
      Arm.payload "StartingDeckSize" PlayerRef.codec Quantity.StartingDeckSize (\x -> case x of Quantity.StartingDeckSize y -> Just y; _ -> Nothing),
      Arm.payload "MinimumDeckSize" PlayerRef.codec Quantity.MinimumDeckSize (\x -> case x of Quantity.MinimumDeckSize y -> Just y; _ -> Nothing),
      Arm.payload "Speed" PlayerRef.codec Quantity.Speed (\x -> case x of Quantity.Speed y -> Just y; _ -> Nothing),
      -- CR 726.1's designation, with only a PlayerRef on the wire: the answer is
      -- a 0/1 rather than a stored number, so there is nothing beside the
      -- reference.
      Arm.payload "IsMonarch" CrownHeld.codec Quantity.IsMonarch (\x -> case x of Quantity.IsMonarch y -> Just y; _ -> Nothing),
      Arm.payload "Boons" PlayerRef.codec Quantity.Boons (\x -> case x of Quantity.Boons y -> Just y; _ -> Nothing),
      Arm.payload "HasDaytime" Daytime.codec Quantity.HasDaytime (\x -> case x of Quantity.HasDaytime y -> Just y; _ -> Nothing),
      -- CR 702.131c / 702.195b's marks, IsMonarch's 0/1 answer with the mark
      -- beside the reference, since a player may hold either or both.
      Arm.payload "HasPlayerDesignation" PlayerDesignationTally.codec Quantity.HasPlayerDesignation (\x -> case x of Quantity.HasPlayerDesignation y -> Just y; _ -> Nothing),
      Arm.payload "IsStartingPlayer" PlayerRef.codec Quantity.IsStartingPlayer (\x -> case x of Quantity.IsStartingPlayer y -> Just y; _ -> Nothing),
      Arm.payload "PlayedWholePool" PlayerRef.codec Quantity.PlayedWholePool (\x -> case x of Quantity.PlayedWholePool y -> Just y; _ -> Nothing),
      Arm.payload "WasWayBehind" PlayerRef.codec Quantity.WasWayBehind (\x -> case x of Quantity.WasWayBehind y -> Just y; _ -> Nothing),
      Arm.payload "NamedOutsideTheGame" namedOutsideCodec (uncurry Quantity.NamedOutsideTheGame) (\x -> case x of Quantity.NamedOutsideTheGame name ref -> Just (name, ref); _ -> Nothing),
      Arm.payload "IsActivePlayer" PlayerRef.codec Quantity.IsActivePlayer (\x -> case x of Quantity.IsActivePlayer y -> Just y; _ -> Nothing),
      -- CR 500.7's count, flat as Parun.Codec.SkipWindow's whole turns: one tag
      -- per TurnKind.
      Arm.payload "TurnsBegun" PlayerRef.codec (Quantity.TurnsBegun TurnKind.AnyTurn TurnsSince.GameBegan) (\x -> case x of Quantity.TurnsBegun TurnKind.AnyTurn TurnsSince.GameBegan y -> Just y; _ -> Nothing),
      Arm.payload "ExtraTurnsBegun" PlayerRef.codec (Quantity.TurnsBegun TurnKind.ExtraTurn TurnsSince.GameBegan) (\x -> case x of Quantity.TurnsBegun TurnKind.ExtraTurn TurnsSince.GameBegan y -> Just y; _ -> Nothing),
      Arm.payload "TurnsBegunSinceForetold" sinceForetold (\(kind, who) -> Quantity.TurnsBegun kind TurnsSince.BecameForetold who) (\x -> case x of Quantity.TurnsBegun kind TurnsSince.BecameForetold who -> Just (kind, who); _ -> Nothing),
      Arm.nullary "IsFirstTurnOfGame" (Quantity.TurnIs TurnTrait.FirstOfGame),
      Arm.nullary "IsExtraTurn" (Quantity.TurnIs TurnTrait.Extra),
      Arm.payload "PlayerCounters" PlayerCounterTally.codec Quantity.PlayerCounters (\x -> case x of Quantity.PlayerCounters y -> Just y; _ -> Nothing),
      -- CR 700.5's number: a PlayerRef and the colours it is measured to, which
      -- Parun.Types.Devotion holds as a SET so "to black and green" is one reading
      -- rather than two summed.
      Arm.payload "Devotion" Devotion.codec Quantity.Devotion (\x -> case x of Quantity.Devotion y -> Just y; _ -> Nothing),
      Arm.payload "PartySize" PlayerRef.codec Quantity.PartySize (\x -> case x of Quantity.PartySize y -> Just y; _ -> Nothing),
      -- CR 122.1's OBJECT reading: only a kind on the wire, since the object is
      -- whichever one the quantity is evaluated against (Parun.Types.Quantity).
      Arm.payload "ObjectCounters" (CounterKind.codec Keyword.codec) Quantity.ObjectCounters (\x -> case x of Quantity.ObjectCounters y -> Just y; _ -> Nothing),
      Arm.nullary "ObjectCountersOfAnyKind" Quantity.ObjectCountersOfAnyKind,
      -- CR 122.6: Filter.CountersMovedThisTurn's payload, the same wire spelling.
      Arm.payload "CountersMovedThisTurn" (Filter.countersMovedThisTurn Keyword.codec) (uncurry Quantity.CountersMovedThisTurn) (\x -> case x of Quantity.CountersMovedThisTurn m k -> Just (m, k); _ -> Nothing),
      -- CR 702.112b's designation, read against the object the quantity is aimed
      -- at, so only the designation is on the wire.
      Arm.payload "HasDesignation" Designation.codec Quantity.HasDesignation (\x -> case x of Quantity.HasDesignation y -> Just y; _ -> Nothing),
      -- CR 701.37c's number, with the same designation on the wire that
      -- HasDesignation above carries: which mark's value is asked is a value.
      Arm.nullary "StoredResultsOfSameValue" Quantity.StoredResultsOfSameValue,
      Arm.payload "Tracked" (TrackerPlace.codec PlayerRef.codec codec) Quantity.Tracked (\x -> case x of Quantity.Tracked y -> Just y; _ -> Nothing),
      Arm.nullary "ItsDieResult" Quantity.ItsDieResult,
      Arm.payload "DesignationValue" Designation.codec Quantity.DesignationValue (\x -> case x of Quantity.DesignationValue y -> Just y; _ -> Nothing),
      -- CR 702.143c, nothing on the wire: the object is whichever one the
      -- quantity is evaluated against.
      Arm.nullary "WasForetold" Quantity.WasForetold,
      -- CR 702.104b's yes-or-no, with nothing on the wire for WasForetold's reason.
      Arm.nullary "TributeWasPaid" Quantity.TributeWasPaid,
      -- CR 702.33f's "kicked with its [A] kicker", with the KEYWORDS on the wire
      -- and the object still implicit: which abilities' costs are asked about is
      -- the whole of what the card names (Parun.Types.Quantity).
      Arm.payload "TimesPaid" (KeywordDesignator.codec Keyword.codec) Quantity.TimesPaid (\x -> case x of Quantity.TimesPaid y -> Just y; _ -> Nothing),
      -- CR 601.2b's candidate, with the keyword FAMILY on the wire: "if its evoke
      -- cost was paid" names the ability and never its cost.
      Arm.payload "CastUsing" (KeywordDesignator.codec Keyword.codec) Quantity.CastUsing (\x -> case x of Quantity.CastUsing y -> Just y; _ -> Nothing),
      -- CR 107.4h's third sentence, with the TAG on the wire and the object
      -- still implicit: which production tag is asked about is the whole of what
      -- the card names, and the object is whichever one the quantity is
      -- evaluated against.
      Arm.payload "TagWasSpent" ProductionTag.codec Quantity.TagWasSpent (\x -> case x of Quantity.TagWasSpent y -> Just y; _ -> Nothing),
      Arm.payload "TagWasSpentOfOwnColor" ProductionTag.codec Quantity.TagWasSpentOfOwnColor (\x -> case x of Quantity.TagWasSpentOfOwnColor y -> Just y; _ -> Nothing),
      Arm.nullary "ChosenColorsItIs" Quantity.ChosenColorsItIs,
      Arm.nullary "ChosenSubtypes" Quantity.ChosenSubtypes,
      Arm.optionalPayload "ChosenNumber" chosenNumberCodec (maybe (Quantity.ChosenNumber ChoiceOrdinal.Type.Latest Nothing) (uncurry Quantity.ChosenNumber)) (\x -> case x of Quantity.ChosenNumber ChoiceOrdinal.Type.Latest Nothing -> Just Nothing; Quantity.ChosenNumber ordinal player -> Just (Just (ordinal, player)); _ -> Nothing),
      Arm.payload "NotedNumber" NoteReading.codec Quantity.NotedNumber (\x -> case x of Quantity.NotedNumber y -> Just y; _ -> Nothing),
      -- CR 702.191a's amount, nothing on the wire for the same reason: the object is
      -- whichever one the quantity is evaluated against.
      Arm.payload "ManaSpent" ManaSpent.codec Quantity.ManaSpent (\x -> case x of Quantity.ManaSpent y -> Just y; _ -> Nothing),
      -- CR 111.6's status and CR 508.1k / 509.1g's two combat facts, all with
      -- nothing on the wire for WasForetold's reason: the object is whichever one the
      -- quantity is evaluated against.
      Arm.nullary "WasToken" Quantity.WasToken,
      Arm.nullary "LaterPaymentsOffered" Quantity.LaterPaymentsOffered,
      Arm.optionalPayload "WasAttacking" AloneAmong.codec Quantity.WasAttacking (\x -> case x of Quantity.WasAttacking y -> Just y; _ -> Nothing),
      Arm.optionalPayload "WasBlocking" BlockCompany.codec (Quantity.WasBlocking . Maybe.fromMaybe BlockCompanyType.AnyCompany) projectWasBlocking,
      -- CR 509.1h's status read as a look-back, nullary for the same reason and
      -- one zone wider: the object is the one the quantity is evaluated against,
      -- and the answer comes off the log rather than off that object.
      Arm.nullary "WasBlockedThisTurn" Quantity.WasBlockedThisTurn,
      Arm.nullary "Convokers" Quantity.Convokers,
      -- The window is the tag, Parun.Codec.Scope's OverBound posture.
      Arm.payload "ControlGainedSinceLastUpkeep" PlayerRef.codec (Quantity.ControlGained ControlWindow.SinceLastUpkeep) (\x -> case x of Quantity.ControlGained ControlWindow.SinceLastUpkeep y -> Just y; _ -> Nothing),
      Arm.payload "ControlGainedThisTurn" PlayerRef.codec (Quantity.ControlGained ControlWindow.ThisTurn) (\x -> case x of Quantity.ControlGained ControlWindow.ThisTurn y -> Just y; _ -> Nothing),
      Arm.payload "PlayedBy" PlayerRef.codec Quantity.PlayedBy (\x -> case x of Quantity.PlayedBy y -> Just y; _ -> Nothing),
      Arm.payload "MotivatedBy" PlayerRef.codec Quantity.MotivatedBy (\x -> case x of Quantity.MotivatedBy y -> Just y; _ -> Nothing),
      Arm.nullary "ClassLevel" Quantity.ClassLevel,
      -- CR 508.3b's record, with only a PlayerRef on the wire: what is counted
      -- comes from the combat record rather than from anything the card names.
      Arm.payload "OpponentsAttackedThisCombat" PlayerRef.codec (Quantity.OpponentsAttacked AttackWindow.ThisCombat) (\x -> case x of Quantity.OpponentsAttacked AttackWindow.ThisCombat y -> Just y; _ -> Nothing),
      Arm.payload "OpponentsAttackedThisTurn" PlayerRef.codec (Quantity.OpponentsAttacked AttackWindow.ThisTurn) (\x -> case x of Quantity.OpponentsAttacked AttackWindow.ThisTurn y -> Just y; _ -> Nothing),
      -- CR 508.1a's declaration tally, with only a PlayerRef on the wire for the
      -- arm above's reason: what is counted comes from the event log rather than
      -- from anything the card names, and the turn is the log's extent rather than
      -- a window a card could state. Rule 207.2c's raid is this against 1.
      Arm.payload "AttackersDeclaredThisTurn" PlayerRef.codec Quantity.AttackersDeclaredThisTurn (\x -> case x of Quantity.AttackersDeclaredThisTurn y -> Just y; _ -> Nothing),
      Arm.nullary "AttackersDeclaredThisCombat" Quantity.AttackersDeclaredThisCombat,
      Arm.payload "DeclaredDuring" declaredDuringCodec (\(during, declarations, ref) -> Quantity.DeclaredDuring during declarations ref) (\x -> case x of Quantity.DeclaredDuring during declarations ref -> Just (during, declarations, ref); _ -> Nothing),
      Arm.payload "AttackersInTheirLastTurn" attackersInTheirLastTurnCodec (uncurry Quantity.AttackersInTheirLastTurn) (\x -> case x of Quantity.AttackersInTheirLastTurn attackers attacked -> Just (attackers, attacked); _ -> Nothing),
      -- The tally is the tag: CR 603.1b's bending verbs, CR 700.17's dilemmas,
      -- CR 700.13's crimes and CR 305.2a's land plays, with only a PlayerRef on
      -- the wire (beside the acts done and the origins a land play is not
      -- counted from), since what is counted comes from the turn's record. CR
      -- 701.9a's discards name the way, the card and the turns as well.
      Arm.payload "CardsDiscarded" cardsDiscardedCodec (uncurry (Quantity.Tallied . TurnTally.CardsDiscarded)) (\x -> case x of Quantity.Tallied (TurnTally.CardsDiscarded tally) ref -> Just (tally, ref); _ -> Nothing),
      -- CR 121.1's draws name the turn as well, SpellsCast's way.
      Arm.payload "CardsDrawn" cardsDrawnCodec (\(which, ref) -> Quantity.Tallied (TurnTally.CardsDrawn which) ref) (\x -> case x of Quantity.Tallied (TurnTally.CardsDrawn which) ref -> Just (which, ref); _ -> Nothing),
      Arm.payload "ActionsDoneThisTurn" actionsDoneCodec (\(acts, ref) -> Quantity.Tallied (TurnTally.ActionsDone acts) ref) (\x -> case x of Quantity.Tallied (TurnTally.ActionsDone acts) ref -> Just (acts, ref); _ -> Nothing),
      Arm.payload "DilemmasFacedThisTurn" PlayerRef.codec (Quantity.Tallied TurnTally.DilemmasFaced) (\x -> case x of Quantity.Tallied TurnTally.DilemmasFaced y -> Just y; _ -> Nothing),
      Arm.payload "CrimesCommittedThisTurn" PlayerRef.codec (Quantity.Tallied TurnTally.CrimesCommitted) (\x -> case x of Quantity.Tallied TurnTally.CrimesCommitted y -> Just y; _ -> Nothing),
      Arm.payload "PlanarDieRollsThisTurn" PlayerRef.codec (Quantity.Tallied TurnTally.PlanarDieRolls) (\x -> case x of Quantity.Tallied TurnTally.PlanarDieRolls y -> Just y; _ -> Nothing),
      Arm.payload "DiceRolledThisTurn" diceRolledCodec (\(rolled, ref) -> Quantity.Tallied (TurnTally.DiceRolled rolled) ref) (\x -> case x of Quantity.Tallied (TurnTally.DiceRolled rolled) ref -> Just (rolled, ref); _ -> Nothing),
      Arm.payload "AttractionsVisitedThisTurn" PlayerRef.codec (Quantity.Tallied TurnTally.AttractionsVisited) (\x -> case x of Quantity.Tallied TurnTally.AttractionsVisited y -> Just y; _ -> Nothing),
      Arm.payload "LandsPlayedThisTurn" landsPlayedCodec (\(excluding, ref) -> Quantity.Tallied (TurnTally.LandsPlayed excluding) ref) (\x -> case x of Quantity.Tallied (TurnTally.LandsPlayed excluding) ref -> Just (excluding, ref); _ -> Nothing),
      Arm.payload "PermanentsTappedThisTurn" permanentsTappedCodec (\(excluding, ref) -> Quantity.Tallied (TurnTally.PermanentsTapped excluding) ref) (\x -> case x of Quantity.Tallied (TurnTally.PermanentsTapped excluding) ref -> Just (excluding, ref); _ -> Nothing),
      Arm.payload "LifeGainsThisTurn" PlayerRef.codec (Quantity.Tallied TurnTally.LifeGains) (\x -> case x of Quantity.Tallied TurnTally.LifeGains y -> Just y; _ -> Nothing),
      Arm.payload "CountersLostThisTurn" countersLostCodec (\(kind, ref) -> Quantity.Tallied (TurnTally.CountersLost kind) ref) (\x -> case x of Quantity.Tallied (TurnTally.CountersLost kind) ref -> Just (kind, ref); _ -> Nothing),
      -- CR 119.3's life gained, with only a PlayerRef on the wire for
      -- DilemmasFacedThisTurn's reason above. What is SUMMED is the amounts and
      -- not the events, which is the arm's own reading rather than anything on
      -- the wire.
      Arm.payload "LifeChanged" LifeTally.codec Quantity.LifeChanged (\x -> case x of Quantity.LifeChanged y -> Just y; _ -> Nothing),
      -- CR 120.1's damage: a PlayerRef, a kind, and the turn. The threshold that
      -- turns the count into "an opponent was dealt damage" is the Comparison's,
      -- not this arm's.
      Arm.payload "PlayersDealtDamage" DamageTally.codec Quantity.PlayersDealtDamage (\x -> case x of Quantity.PlayersDealtDamage y -> Just y; _ -> Nothing),
      -- CR 120.1's damage as a TOTAL, PlayersDealtDamage's dealt: rule
      -- 702.54b's "your opponents" is the reference rather than anything here.
      Arm.payload "DamageDealtToPlayersThisTurn" (DealtDamage.codec PlayerRef.codec) Quantity.DamageDealtToPlayersThisTurn (\x -> case x of Quantity.DamageDealtToPlayersThisTurn y -> Just y; _ -> Nothing),
      -- CR 120.1's damage again, with only the event's end on the wire for
      -- WasToken's reason: the object it is measured against is whichever one
      -- the quantity is evaluated against, and the turn is the log's extent.
      Arm.payload "DamageDealtThisTurn" ObjectDamage.codec Quantity.DamageDealtThisTurn (\x -> case x of Quantity.DamageDealtThisTurn y -> Just y; _ -> Nothing),
      -- CR 601.2i's tally, with only a PlayerRef on the wire for
      -- DilemmasFacedThisTurn's reason above -- but read off the handoff snapshot
      -- rather than the log, since "last turn" outlives the log it was folded
      -- from. The thresholds that turn the count into "no spells were cast" and
      -- "a player cast two or more" are the Comparison's, not this arm's.
      Arm.payload "SpellsCast" SpellTally.codec Quantity.SpellsCast (\x -> case x of Quantity.SpellsCast y -> Just y; _ -> Nothing),
      -- CR 608.2i with the happening and the turns on the wire: the object is the
      -- one the quantity is evaluated against, which a card names through
      -- AgainstSlot (CR 602.2a's reserved "thisAbility" slot, for an ability's
      -- count). The threshold that turns the count into "the third time" is the
      -- Comparison's.
      Arm.payload "TimesHappened" TimesHappened.codec Quantity.TimesHappened (\x -> case x of Quantity.TimesHappened y -> Just y; _ -> Nothing),
      Arm.payload "ActivationsThisTurn" ActivationsThisTurn.codec Quantity.ActivationsThisTurn (\x -> case x of Quantity.ActivationsThisTurn y -> Just y; _ -> Nothing),
      Arm.payload "RollTotalsThisTurn" (RollTotalsThisTurn.codec codec) Quantity.RollTotalsThisTurn (\x -> case x of Quantity.RollTotalsThisTurn y -> Just y; _ -> Nothing),
      Arm.nullary "PermanentsDiedThisTurn" Quantity.PermanentsDiedThisTurn,
      Arm.nullary "MostSourcesOnStack" Quantity.MostSourcesOnStack,
      Arm.nullary "DamagePreventedThisWay" Quantity.DamagePreventedThisWay,
      Arm.nullary "CardsExiledWithSource" Quantity.CardsExiledWithSource,
      Arm.payload "SpellsCastUsingThisTurn" KeywordFamily.codec Quantity.SpellsCastUsingThisTurn (\x -> case x of Quantity.SpellsCastUsingThisTurn y -> Just y; _ -> Nothing),
      Arm.payload "InstructedThisTurn" (Common.set InstructedAct.codec) Quantity.InstructedThisTurn (\x -> case x of Quantity.InstructedThisTurn y -> Just y; _ -> Nothing),
      Arm.payload "PhasesBegunThisTurn" PhaseSelector.codec Quantity.PhasesBegunThisTurn (\x -> case x of Quantity.PhasesBegunThisTurn y -> Just y; _ -> Nothing),
      Arm.nullary "SubgamesThisMatch" Quantity.SubgamesThisMatch,
      -- The game-long tallies, one spelling per record and only a PlayerRef on
      -- the wire for DilemmasFacedThisTurn's reason above -- read off the player
      -- rather than the log, since each outlives the turn it grew in. The
      -- threshold that turns a count into "you've completed a dungeon" is the
      -- Comparison's, not this arm's.
      Arm.payload "DungeonsCompleted" PlayerRef.codec (Quantity.Recorded PlayerRecord.DungeonsCompleted) (\x -> case x of Quantity.Recorded PlayerRecord.DungeonsCompleted y -> Just y; _ -> Nothing),
      Arm.payload "Commanders" PlayerRef.codec (Quantity.Recorded PlayerRecord.Commanders) (\x -> case x of Quantity.Recorded PlayerRecord.Commanders y -> Just y; _ -> Nothing),
      Arm.payload "CommanderCasts" PlayerRef.codec (Quantity.Recorded PlayerRecord.CommanderCasts) (\x -> case x of Quantity.Recorded PlayerRecord.CommanderCasts y -> Just y; _ -> Nothing),
      Arm.payload "CommanderTax" PlayerRef.codec (Quantity.Recorded PlayerRecord.CommanderTax) (\x -> case x of Quantity.Recorded PlayerRecord.CommanderTax y -> Just y; _ -> Nothing),
      Arm.payload "SecretCommanders" PlayerRef.codec (Quantity.Recorded PlayerRecord.SecretCommanders) (\x -> case x of Quantity.Recorded PlayerRecord.SecretCommanders y -> Just y; _ -> Nothing),
      Arm.payload "RingTemptations" PlayerRef.codec (Quantity.Recorded PlayerRecord.RingTemptations) (\x -> case x of Quantity.Recorded PlayerRecord.RingTemptations y -> Just y; _ -> Nothing),
      Arm.payload "CompanionsAdded" PlayerRef.codec (Quantity.Recorded PlayerRecord.CompanionsAdded) (\x -> case x of Quantity.Recorded PlayerRecord.CompanionsAdded y -> Just y; _ -> Nothing),
      Arm.payload "Coolness" PlayerRef.codec (Quantity.Recorded PlayerRecord.Coolness) (\x -> case x of Quantity.Recorded PlayerRecord.Coolness y -> Just y; _ -> Nothing),
      Arm.payload "GamesLost" PlayerRef.codec (Quantity.Recorded PlayerRecord.GamesLost) (\x -> case x of Quantity.Recorded PlayerRecord.GamesLost y -> Just y; _ -> Nothing),
      Arm.payload "CommanderColors" CommanderColors.codec Quantity.CommanderColors (\x -> case x of Quantity.CommanderColors y -> Just y; _ -> Nothing),
      -- CR 309.7 asked of ONE dungeon, so a player and a printed name go on the
      -- wire together -- PlayerCounters' payload shape. The threshold that turns
      -- the 0\/1 into "you haven't completed it" is the Comparison's.
      Arm.payload "CompletedDungeon" CompletedDungeon.codec Quantity.CompletedDungeon (\x -> case x of Quantity.CompletedDungeon y -> Just y; _ -> Nothing),
      Arm.payload "NoteTally" NoteTally.codec Quantity.NoteTally (\x -> case x of Quantity.NoteTally y -> Just y; _ -> Nothing),
      -- CR 400.7's entry read against the object the quantity is aimed at, so
      -- there is nothing on the wire: the turn is the log's extent rather than a
      -- window a card could state, as for DilemmasFacedThisTurn above.
      Arm.nullary "EnteredThisTurn" Quantity.EnteredThisTurn,
      Arm.payload "PlaneswalkedTo" PlayerRef.codec Quantity.PlaneswalkedTo (\x -> case x of Quantity.PlaneswalkedTo y -> Just y; _ -> Nothing),
      -- CR 400.7's origin zone with the InZone a Count's scope carries -- so
      -- Parun.Codec.InZone.undividedShared rejects a shared zone scoped to one
      -- player here exactly as it does there.
      Arm.payload "EnteredFrom" InZone.codec Quantity.EnteredFrom (\x -> case x of Quantity.EnteredFrom y -> Just y; _ -> Nothing),
      -- CR 601.2a's cast wraps that same InZone in a record, the caster being a
      -- reference of its own; Parun.Codec.CastFrom defaults it to CR 109.5's
      -- "you", so a card writing this arm states the zone alone unless its
      -- clause is agentless.
      Arm.payload "AsCast" codec Quantity.AsCast (\x -> case x of Quantity.AsCast y -> Just y; _ -> Nothing),
      Arm.payload "AsLastIn" asLastInCodec (uncurry Quantity.AsLastIn) (\x -> case x of Quantity.AsLastIn zone inner -> Just (zone, inner); _ -> Nothing),
      Arm.payload "WasCastFrom" CastFrom.codec Quantity.WasCastFrom (\x -> case x of Quantity.WasCastFrom y -> Just y; _ -> Nothing),
      -- CR 509.1g's declaration read against the object the quantity is aimed at,
      -- so only the number of blockers skipped is on the wire.
      Arm.payload "BlockersBeyond" Common.natural Quantity.BlockersBeyond (\x -> case x of Quantity.BlockersBeyond y -> Just y; _ -> Nothing),
      -- A slot and a whole Quantity, in that order: which object to aim at, then
      -- what to read off it.
      Arm.payload "AgainstSlot" (AgainstSlot.codec codec) Quantity.AgainstSlot (\x -> case x of Quantity.AgainstSlot y -> Just y; _ -> Nothing),
      -- CR 607.2a: a pile and a whole Quantity, in that order: which linked
      -- cards to aim at, then what to read off each.
      Arm.payload "AgainstExiledPile" (AgainstExiledPile.codec codec) Quantity.AgainstExiledPile (\x -> case x of Quantity.AgainstExiledPile y -> Just y; _ -> Nothing),
      -- CR 607.2a / 613.7d: which linked card to aim at, then what to read off it.
      Arm.payload "AgainstLastCardExiledWith" (AgainstLastCardExiledWith.codec codec) Quantity.AgainstLastCardExiledWith (\x -> case x of Quantity.AgainstLastCardExiledWith y -> Just y; _ -> Nothing),
      -- CR 702.184c, engine-only: Intensity's shape, nothing on the wire.
      Arm.nullary "StationMeasure" Quantity.StationMeasure,
      Arm.payload "ControllerGranted" ControllerGrant.codec Quantity.ControllerGranted (\x -> case x of Quantity.ControllerGranted y -> Just y; _ -> Nothing)
    ]

-- Quantity.ChosenNumber's payload: which of the source's numbers, the newest
-- when absent, or which player's.
chosenNumberCodec :: Codec.Codec (ChoiceOrdinal.Type.ChoiceOrdinal, Maybe PlayerRefType.PlayerRef)
chosenNumberCodec =
  let printed (ordinal, player)
        | Maybe.isJust player && ordinal /= ChoiceOrdinal.Type.Latest = Left (Text.pack "ChosenNumber: a player's number at an ordinal is unprinted and not supported")
        | otherwise = Right (ordinal, player)
   in Fields.objectWith printed $
        (,)
          <$> Fields.defaulted "ordinal" ChoiceOrdinal.Type.Latest ChoiceOrdinal.codec fst
          <*> Fields.defaulted "player" Nothing (Common.maybe PlayerRef.codec) snd

-- TurnTally.LandsPlayed's payload: the origins not counted, empty (Fastbond)
-- when absent, and whose plays.
landsPlayedCodec :: Codec.Codec (Set.Set ZoneType.Zone, PlayerRefType.PlayerRef)
landsPlayedCodec =
  Fields.object $
    (,)
      <$> Fields.defaulted "excluding" Set.empty (Common.set Zone.codec) fst
      <*> Fields.required "player" PlayerRef.codec snd

-- TurnTally.PermanentsTapped's payload, as landsPlayedCodec's: the card types not
-- counted, and who tapped.
permanentsTappedCodec :: Codec.Codec (Set.Set CardTypeType.CardType, PlayerRefType.PlayerRef)
permanentsTappedCodec =
  Fields.object $
    (,)
      <$> Fields.defaulted "excluding" Set.empty (Common.set CardType.codec) fst
      <*> Fields.required "player" PlayerRef.codec snd

-- TurnTally.DiceRolled's payload, beside whose rolls they are. No result is any,
-- whatever comparison is written.
diceRolledCodec :: Codec.Codec (Maybe (ComparisonType.Comparison, Natural.Natural), PlayerRefType.PlayerRef)
diceRolledCodec =
  Fields.object $
    (\comparison number ref -> (fmap ((,) comparison) number, ref))
      <$> Fields.defaulted "comparison" ComparisonType.Exactly Comparison.codec (maybe ComparisonType.Exactly fst . fst)
      <*> Fields.optional "result" Common.natural (fmap snd . fst)
      <*> Fields.required "player" PlayerRef.codec snd

-- Quantity.DeclaredDuring's payload: which window, which combat parts, and
-- whose window it is.
declaredDuringCodec :: Codec.Codec (AttackedDuringType.AttackedDuring, Set.Set CombatPartType.CombatPart, PlayerRefType.PlayerRef)
declaredDuringCodec =
  Fields.object $
    (,,)
      <$> Fields.required "during" AttackedDuring.codec (\(during, _, _) -> during)
      <*> Fields.required "parts" (Common.set CombatPart.codec) (\(_, parts, _) -> parts)
      <*> Fields.required "player" PlayerRef.codec (\(_, _, ref) -> ref)

-- Quantity.AttackersInTheirLastTurn's payload: which players are asked about,
-- and whom they attacked.
attackersInTheirLastTurnCodec :: Codec.Codec (PlayerRefType.PlayerRef, PlayerRefType.PlayerRef)
attackersInTheirLastTurnCodec =
  Fields.object $
    (,)
      <$> Fields.required "attackers" PlayerRef.codec fst
      <*> Fields.required "attacked" PlayerRef.codec snd

-- TurnTally.CardsDiscarded's payload: any discard of any card this turn
-- unless the card names more, and whose discards.
cardsDiscardedCodec :: Codec.Codec (DiscardTally.DiscardTally, PlayerRefType.PlayerRef)
cardsDiscardedCodec =
  Fields.object $
    (\ref way f which -> (DiscardTally.MkDiscardTally way f which, ref))
      <$> Fields.required "player" PlayerRef.codec snd
      <*> Fields.defaulted "way" DiscardWayType.AnyDiscard DiscardWay.codec (DiscardTally.way . fst)
      <*> Fields.defaulted "filter" (FilterType.And []) (Filter.codec Keyword.codec) (DiscardTally.filter . fst)
      <*> Fields.defaulted "turn" WhichTurnType.ThisTurn WhichTurn.codec (DiscardTally.turn . fst)

-- TurnTally.CardsDrawn's payload: which turn, this one unless the card names
-- another, and whose draws.
cardsDrawnCodec :: Codec.Codec (WhichTurnType.WhichTurn, PlayerRefType.PlayerRef)
cardsDrawnCodec =
  Fields.object $
    flip (,)
      <$> Fields.required "player" PlayerRef.codec snd
      <*> Fields.defaulted "turn" WhichTurnType.ThisTurn WhichTurn.codec fst

-- TurnTally.CountersLost's payload: which kind, and whose.
countersLostCodec :: Codec.Codec (PlayerCounterKindType.PlayerCounterKind, PlayerRefType.PlayerRef)
countersLostCodec =
  Fields.object $
    flip (,)
      <$> Fields.required "player" PlayerRef.codec snd
      <*> Fields.required "kind" PlayerCounterKind.codec fst

-- TurnTally.ActionsDone's payload: which acts, and whose.
actionsDoneCodec :: Codec.Codec (Set.Set PlayerActionType.PlayerAction, PlayerRefType.PlayerRef)
actionsDoneCodec =
  Fields.object $
    (,)
      <$> Fields.required "actions" (Common.set PlayerAction.codec) fst
      <*> Fields.required "player" PlayerRef.codec snd

-- AsLastIn's payload: the zone, and what is read of the card there.
asLastInCodec :: Codec.Codec (ZoneType.Zone, Quantity.Quantity)
asLastInCodec =
  Fields.object $
    (,)
      <$> Fields.required "zone" Zone.codec fst
      <*> Fields.required "quantity" codec snd

-- NamedOutsideTheGame's payload: the name, and whose cards.
namedOutsideCodec :: Codec.Codec (CardNameType.CardName, PlayerRefType.PlayerRef)
namedOutsideCodec =
  Fields.object $
    (,)
      <$> Fields.required "name" CardName.codec fst
      <*> Fields.required "player" PlayerRef.codec snd

-- Exhaustive, not over Parun.Engine.Children: the codec is an interpreter, every arm a tag of its own.
tagOf :: Quantity.Quantity -> String
tagOf x = case x of
  Quantity.Literal {} -> "Literal"
  Quantity.Measure {} -> "Measure"
  Quantity.Intensity {} -> "Intensity"
  Quantity.ManaSymbolCount {} -> "ManaSymbolCount"
  Quantity.GenericMana -> "GenericMana"
  Quantity.InSlot {} -> "InSlot"
  Quantity.Share {} -> "Share"
  Quantity.WasBound {} -> "WasBound"
  Quantity.BoundCount {} -> "BoundCount"
  Quantity.UniqueVowelsOnSticker {} -> "UniqueVowelsOnSticker"
  Quantity.VotesReceived {} -> "VotesReceived"
  Quantity.LettersOnNameStickers {} -> "LettersOnNameStickers"
  Quantity.LettersInName {} -> "LettersInName"
  Quantity.ComponentsNamed {} -> "ComponentsNamed"
  Quantity.NameStickers {} -> "NameStickers"
  Quantity.PowerOfStickers {} -> "PowerOfStickers"
  Quantity.ToughnessOfStickers {} -> "ToughnessOfStickers"
  Quantity.Star {} -> "Star"
  Quantity.Arithmetic a -> case a of
    Arithmetic.Plus {} -> "Plus"
    Arithmetic.Quotient {} -> "Quotient"
    Arithmetic.Times {} -> "Times"
    Arithmetic.Exponentiation {} -> "Exponentiation"
    Arithmetic.SquareRoot {} -> "SquareRoot"
    Arithmetic.Negate {} -> "Negate"
    Arithmetic.NonNegative {} -> "NonNegative"
  Quantity.AtMost {} -> "AtMost"
  Quantity.Count {} -> "Count"
  Quantity.ManaCount {} -> "ManaCount"
  Quantity.LifeTotal {} -> "LifeTotal"
  Quantity.StartingLifeTotal {} -> "StartingLifeTotal"
  Quantity.StartingDeckSize {} -> "StartingDeckSize"
  Quantity.MinimumDeckSize {} -> "MinimumDeckSize"
  Quantity.Speed {} -> "Speed"
  Quantity.IsMonarch {} -> "IsMonarch"
  Quantity.Boons {} -> "Boons"
  Quantity.HasDaytime {} -> "HasDaytime"
  Quantity.HasPlayerDesignation {} -> "HasPlayerDesignation"
  Quantity.IsStartingPlayer {} -> "IsStartingPlayer"
  Quantity.PlayedWholePool {} -> "PlayedWholePool"
  Quantity.WasWayBehind {} -> "WasWayBehind"
  Quantity.NamedOutsideTheGame {} -> "NamedOutsideTheGame"
  Quantity.IsActivePlayer {} -> "IsActivePlayer"
  Quantity.TurnsBegun _ TurnsSince.BecameForetold _ -> "TurnsBegunSinceForetold"
  Quantity.TurnsBegun TurnKind.AnyTurn TurnsSince.GameBegan _ -> "TurnsBegun"
  Quantity.TurnsBegun TurnKind.ExtraTurn TurnsSince.GameBegan _ -> "ExtraTurnsBegun"
  Quantity.TurnIs TurnTrait.FirstOfGame -> "IsFirstTurnOfGame"
  Quantity.TurnIs TurnTrait.Extra -> "IsExtraTurn"
  Quantity.PlayerCounters {} -> "PlayerCounters"
  Quantity.Devotion {} -> "Devotion"
  Quantity.PartySize {} -> "PartySize"
  Quantity.ObjectCounters {} -> "ObjectCounters"
  Quantity.ObjectCountersOfAnyKind {} -> "ObjectCountersOfAnyKind"
  Quantity.CountersMovedThisTurn {} -> "CountersMovedThisTurn"
  Quantity.HasDesignation {} -> "HasDesignation"
  Quantity.DesignationValue {} -> "DesignationValue"
  Quantity.StoredResultsOfSameValue {} -> "StoredResultsOfSameValue"
  Quantity.Tracked {} -> "Tracked"
  Quantity.ItsDieResult {} -> "ItsDieResult"
  Quantity.WasForetold {} -> "WasForetold"
  Quantity.TributeWasPaid {} -> "TributeWasPaid"
  Quantity.TimesPaid {} -> "TimesPaid"
  Quantity.CastUsing {} -> "CastUsing"
  Quantity.TagWasSpent {} -> "TagWasSpent"
  Quantity.TagWasSpentOfOwnColor {} -> "TagWasSpentOfOwnColor"
  Quantity.ChosenColorsItIs {} -> "ChosenColorsItIs"
  Quantity.ChosenSubtypes {} -> "ChosenSubtypes"
  Quantity.ChosenNumber {} -> "ChosenNumber"
  Quantity.NotedNumber {} -> "NotedNumber"
  Quantity.ManaSpent {} -> "ManaSpent"
  Quantity.WasToken {} -> "WasToken"
  Quantity.LaterPaymentsOffered {} -> "LaterPaymentsOffered"
  Quantity.WasAttacking {} -> "WasAttacking"
  Quantity.WasBlocking {} -> "WasBlocking"
  Quantity.WasBlockedThisTurn {} -> "WasBlockedThisTurn"
  Quantity.Convokers {} -> "Convokers"
  Quantity.ControlGained ControlWindow.SinceLastUpkeep _ -> "ControlGainedSinceLastUpkeep"
  Quantity.ControlGained ControlWindow.ThisTurn _ -> "ControlGainedThisTurn"
  Quantity.PlayedBy {} -> "PlayedBy"
  Quantity.MotivatedBy {} -> "MotivatedBy"
  Quantity.ClassLevel {} -> "ClassLevel"
  Quantity.OpponentsAttacked AttackWindow.ThisCombat _ -> "OpponentsAttackedThisCombat"
  Quantity.OpponentsAttacked AttackWindow.ThisTurn _ -> "OpponentsAttackedThisTurn"
  Quantity.AttackersDeclaredThisTurn {} -> "AttackersDeclaredThisTurn"
  Quantity.AttackersDeclaredThisCombat {} -> "AttackersDeclaredThisCombat"
  Quantity.DeclaredDuring {} -> "DeclaredDuring"
  Quantity.AttackersInTheirLastTurn {} -> "AttackersInTheirLastTurn"
  Quantity.Tallied TurnTally.CardsDiscarded {} _ -> "CardsDiscarded"
  Quantity.Tallied TurnTally.CardsDrawn {} _ -> "CardsDrawn"
  Quantity.Tallied TurnTally.ActionsDone {} _ -> "ActionsDoneThisTurn"
  Quantity.Tallied TurnTally.DilemmasFaced _ -> "DilemmasFacedThisTurn"
  Quantity.Tallied TurnTally.CrimesCommitted _ -> "CrimesCommittedThisTurn"
  Quantity.Tallied TurnTally.PlanarDieRolls _ -> "PlanarDieRollsThisTurn"
  Quantity.Tallied (TurnTally.DiceRolled _) _ -> "DiceRolledThisTurn"
  Quantity.Tallied TurnTally.AttractionsVisited _ -> "AttractionsVisitedThisTurn"
  Quantity.Tallied TurnTally.LandsPlayed {} _ -> "LandsPlayedThisTurn"
  Quantity.Tallied TurnTally.CountersLost {} _ -> "CountersLostThisTurn"
  Quantity.Tallied TurnTally.PermanentsTapped {} _ -> "PermanentsTappedThisTurn"
  Quantity.Tallied TurnTally.LifeGains _ -> "LifeGainsThisTurn"
  Quantity.LifeChanged {} -> "LifeChanged"
  Quantity.PlayersDealtDamage {} -> "PlayersDealtDamage"
  Quantity.DamageDealtToPlayersThisTurn {} -> "DamageDealtToPlayersThisTurn"
  Quantity.DamageDealtThisTurn {} -> "DamageDealtThisTurn"
  Quantity.SpellsCast {} -> "SpellsCast"
  Quantity.TimesHappened {} -> "TimesHappened"
  Quantity.ActivationsThisTurn {} -> "ActivationsThisTurn"
  Quantity.RollTotalsThisTurn {} -> "RollTotalsThisTurn"
  Quantity.PermanentsDiedThisTurn {} -> "PermanentsDiedThisTurn"
  Quantity.MostSourcesOnStack {} -> "MostSourcesOnStack"
  Quantity.DamagePreventedThisWay {} -> "DamagePreventedThisWay"
  Quantity.CardsExiledWithSource {} -> "CardsExiledWithSource"
  Quantity.SpellsCastUsingThisTurn {} -> "SpellsCastUsingThisTurn"
  Quantity.InstructedThisTurn {} -> "InstructedThisTurn"
  Quantity.PhasesBegunThisTurn {} -> "PhasesBegunThisTurn"
  Quantity.SubgamesThisMatch {} -> "SubgamesThisMatch"
  Quantity.Recorded PlayerRecord.DungeonsCompleted _ -> "DungeonsCompleted"
  Quantity.Recorded PlayerRecord.Commanders _ -> "Commanders"
  Quantity.Recorded PlayerRecord.CommanderCasts _ -> "CommanderCasts"
  Quantity.Recorded PlayerRecord.CommanderTax _ -> "CommanderTax"
  Quantity.Recorded PlayerRecord.SecretCommanders _ -> "SecretCommanders"
  Quantity.Recorded PlayerRecord.RingTemptations _ -> "RingTemptations"
  Quantity.Recorded PlayerRecord.CompanionsAdded _ -> "CompanionsAdded"
  Quantity.Recorded PlayerRecord.Coolness _ -> "Coolness"
  Quantity.Recorded PlayerRecord.GamesLost _ -> "GamesLost"
  Quantity.CommanderColors {} -> "CommanderColors"
  Quantity.CompletedDungeon {} -> "CompletedDungeon"
  Quantity.NoteTally {} -> "NoteTally"
  Quantity.EnteredThisTurn {} -> "EnteredThisTurn"
  Quantity.PlaneswalkedTo {} -> "PlaneswalkedTo"
  Quantity.EnteredFrom {} -> "EnteredFrom"
  Quantity.WasCastFrom {} -> "WasCastFrom"
  Quantity.BlockersBeyond {} -> "BlockersBeyond"
  Quantity.AgainstSlot {} -> "AgainstSlot"
  Quantity.AgainstExiledPile {} -> "AgainstExiledPile"
  Quantity.AgainstLastCardExiledWith {} -> "AgainstLastCardExiledWith"
  Quantity.StationMeasure {} -> "StationMeasure"
  Quantity.ControllerGranted {} -> "ControllerGranted"
  Quantity.AsCast {} -> "AsCast"
  Quantity.AsLastIn {} -> "AsLastIn"

-- | CR 509.1g's bare "was blocking" is the bare tag; CR 506.5's "alone" carries
-- its value.
projectWasBlocking :: Quantity.Quantity -> Maybe (Maybe BlockCompanyType.BlockCompany)
projectWasBlocking x = case x of
  Quantity.WasBlocking BlockCompanyType.AnyCompany -> Just Nothing
  Quantity.WasBlocking company -> Just (Just company)
  _ -> Nothing

-- The kind is named only for turns not of every kind.
sinceForetold :: Codec.Codec (TurnKind.TurnKind, PlayerRefType.PlayerRef)
sinceForetold =
  Fields.object $
    (,)
      <$> Fields.defaulted "kind" TurnKind.AnyTurn Arm.enum fst
      <*> Fields.required "player" PlayerRef.codec snd
