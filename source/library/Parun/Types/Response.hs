{-# LANGUAGE Safe #-}

module Parun.Types.Response where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Action as Action
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.BallotChoice as BallotChoice
import qualified Parun.Types.BuybackDecision as BuybackDecision
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.CoinFace as CoinFace
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CommandZoneDecision as CommandZoneDecision
import qualified Parun.Types.Concession as Concession
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.EntwineDecision as EntwineDecision
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.ForageMode as ForageMode
import qualified Parun.Types.GraveyardArrangement as GraveyardArrangement
import qualified Parun.Types.GuessAnswer as GuessAnswer
import qualified Parun.Types.HandActionIndex as HandActionIndex
import qualified Parun.Types.HybridPayment as HybridPayment
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KickerDecision as KickerDecision
import qualified Parun.Types.LandOrNonland as LandOrNonland
import qualified Parun.Types.LearnMode as LearnMode
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaOption as ManaOption
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.MoveSpread as MoveSpread
import qualified Parun.Types.MulliganDecision as MulliganDecision
import qualified Parun.Types.MutateSide as MutateSide
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.OutsideCard as OutsideCard
import qualified Parun.Types.Parity as Parity
import qualified Parun.Types.PaymentDecision as PaymentDecision
import qualified Parun.Types.PhyrexianPayment as PhyrexianPayment
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RerolledDie as RerolledDie
import qualified Parun.Types.RollAdjustment as RollAdjustment
import qualified Parun.Types.RoomIndex as RoomIndex
import qualified Parun.Types.SearchPlace as SearchPlace
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.ShortcutPoint as ShortcutPoint
import qualified Parun.Types.ShortcutRepeat as ShortcutRepeat
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StickerRef as StickerRef
import qualified Parun.Types.StoredResult as StoredResult
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TextWord as TextWord
import qualified Parun.Types.TimeTravelChoice as TimeTravelChoice
import qualified Parun.Types.XDecision as XDecision

-- | One answer to a prompt, recorded so Parun.Engine.Replay can give the same
-- answer to the same prompt again.
--
-- Every prompt gets its OWN constructor, even where two share a payload shape:
-- decode's job is to return Nothing for a response that does not match the
-- prompt being asked, and two prompts sharing a constructor cannot do that.
data Response
  = ChoseAction Action.Action
  | -- | CR 104.3a: whether a player conceded when asked.
    Conceded Concession.Concession
  | Shuffled [ObjectId.ObjectId]
  | -- | CR 730.2: the player randomness picked to go first in a subgame.
    DeterminedFirstPlayer PlayerId.PlayerId
  | -- | CR 701.9b: the object randomness named.
    SelectedAtRandom ObjectId.ObjectId
  | -- | CR 701.9b: the player randomness named.
    SelectedPlayerAtRandom PlayerId.PlayerId
  | -- | The branch of a CR 608.2d group randomness drew.
    SelectedClauseAtRandom ClauseIndex.ClauseIndex
  | -- | The target randomness named for a slot filled at random.
    SelectedTargetAtRandom Recipient.Recipient
  | -- | CR 701.9b: the card randomness named out of a printed spellbook.
    SelectedCardAtRandom CardName.CardName
  | -- | The card a player chose out of a printed spellbook.
    ChoseConjuredCard CardName.CardName
  | -- | CR 706.1a: the face a die came up.
    RolledDie Natural.Natural
  | -- | The number randomness named where no die is rolled.
    PickedRandomNumber Natural.Natural
  | -- | CR 108.1: the card the Oracle card reference answered a name with.
    LookedUpCard (Maybe Card.Card)
  | -- | CR 108.1: the names the Oracle card reference answered a filter with.
    ReferenceCardNames [CardName.CardName]
  | -- | Answers ReferencePrinted.
    PrintedInTable (Map.Map Text.Text Text.Text)
  | -- | CR 705.1: the face a flipped coin came up.
    FlippedCoin CoinFace.CoinFace
  | -- | CR 705.2: the face the flipping player called.
    CalledCoin CoinFace.CoinFace
  | -- | CR 705.1 / 614.1a: the face the flipper kept out of a replaced flip's coins.
    ChoseCoinResult CoinFace.CoinFace
  | ChoseDiscard [ObjectId.ObjectId]
  | -- | CR 701.22a: the cards going to the bottom, then the ones staying on top, each in order.
    ChoseScry ([ObjectId.ObjectId], [ObjectId.ObjectId])
  | -- | CR 701.25a: the cards going to the graveyard, then the ones staying on top, each in order.
    ChoseSurveil ([ObjectId.ObjectId], [ObjectId.ObjectId])
  | -- | CR 701.29a: an opponent's cards going to the bottom, then those staying on top, in order.
    ChoseFateseal ([ObjectId.ObjectId], [ObjectId.ObjectId])
  | -- | CR 701.44a: whether the explorer's controller binned the revealed nonland card.
    ChoseExplore OptionalDecision.OptionalDecision
  | -- | CR 706.2b: whether the modifier's "you" (CR 109.5) took a reroll it offered.
    ChoseRethrow OptionalDecision.OptionalDecision
  | -- | CR 706.2b: the indices of the dice a reroll modifier was taken on, empty for declining it.
    ChoseRerolledDice (Set.Set Natural.Natural)
  | -- | CR 706.2b: the die adjusted and in which direction, or Nothing for declining.
    ChoseRollAdjustment (Maybe (Natural.Natural, RollAdjustment.RollAdjustment))
  | -- | Answers SwapDieRoll.
    ChoseRollSwap (Maybe (Natural.Natural, Natural.Natural))
  | -- | CR 706.2b: the index of the die-roll modifier the roller chose to apply next.
    ChoseRollModifier Natural.Natural
  | -- | CR 507.1: the opponent the active player chose to attack.
    ChoseDefender PlayerId.PlayerId
  | -- | CR 601.2g: the mana source the player chose to tap, or Nothing for none (CR 118.3c).
    ChoseManaSource (Maybe ObjectId.ObjectId)
  | -- | CR 605.3a: a further source tapped once the cost is covered, or Nothing to finish.
    ChoseExtraManaSource (Maybe ObjectId.ObjectId)
  | -- | CR 605.3b / 105.4: one activation's whole yield, beside what CR 602.2b charged for it.
    ChoseManaYield ManaOption.ManaOption
  | -- | CR 601.2h: the one mana the payer chose to spend on the symbol being paid.
    ChoseManaToSpend ManaUnit.ManaUnit
  | -- | CR 601.2h: the mana the payer says paid the object's X.
    ChoseManaSpentOnX Mana.Mana
  | -- | CR 701.34a: the permanents and players a proliferating player chose.
    ChoseProliferation (Set.Set ObjectId.ObjectId, Set.Set PlayerId.PlayerId)
  | -- | CR 119.7-8: each player chosen, beside the player whose previous life total they take.
    ChoseRedistribution (Map.Map PlayerId.PlayerId PlayerId.PlayerId)
  | -- | CR 701.54a: the creature a tempted player chose as their Ring-bearer.
    ChoseRingBearer ObjectId.ObjectId
  | -- | CR 701.39a: the creature a bolstering player chose.
    ChoseBolster ObjectId.ObjectId
  | -- | CR 701.47a: the Army creature an amassing player chose.
    ChoseAmass ObjectId.ObjectId
  | -- | CR 701.68a: the creature a blighting player chose.
    ChoseBlight ObjectId.ObjectId
  | -- | CR 701.4a: the object a paying player beheld.
    ChoseBehold ObjectId.ObjectId
  | -- | CR 118.1: the permanent a paying player chose to take the counters of one kind off.
    ChoseCounterRemoval ObjectId.ObjectId
  | -- | CR 601.2h / 608.2d: how many counters of one kind a player took off each permanent.
    ChoseCounterRemovalAmong (Map.Map ObjectId.ObjectId Natural.Natural)
  | -- | CR 601.2h: that division where the count is a floor, an answer above it being legal.
    ChoseCounterRemovalAtLeast (Map.Map ObjectId.ObjectId Natural.Natural)
  | -- | CR 608.2d: that division where the count is a cap, an answer below it being legal.
    ChoseCounterRemovalUpTo (Map.Map ObjectId.ObjectId Natural.Natural)
  | -- | CR 608.2d: the division among untargeted objects a resolving player chose.
    ChoseDistribution (Map.Map ObjectId.ObjectId Natural.Natural)
  | -- | CR 601.2d: the division among its targets a casting player announced.
    ChoseDivision (Map.Map Recipient.Recipient Natural.Natural)
  | -- | CR 122.1: the division by permanent AND kind, where the removal names no kind.
    ChoseMixedCounterRemoval (Map.Map ObjectId.ObjectId (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural))
  | -- | CR 122.1: ChoseMixedCounterRemoval by player rather than permanent.
    ChosePlayerCounterRemoval (Map.Map PlayerId.PlayerId (Map.Map PlayerCounterKind.PlayerCounterKind Natural.Natural))
  | -- | CR 701.38a / 701.38b: what one player voted for, Nothing for no ballot.
    ChoseVote (Maybe (BallotChoice.BallotChoice ObjectId.ObjectId))
  | -- | CR 107.14: how much {E} a player chose to pay.
    ChosePaidEnergy Natural.Natural
  | -- | CR 107.1c / 608.2d: the number a player chose for an Effect.ChooseNumber.
    ChoseNumber Natural.Natural
  | -- | CR 702.155b / 715.3b: the chapter a player chose for an entering Saga with read ahead.
    ChoseReadAheadChapter Natural.Natural
  | -- | CR 609.7a: the damage source a player chose for a prevention effect that names one.
    ChoseDamageSource ObjectId.ObjectId
  | -- | CR 603.7b: which simultaneous occurrence was chosen, as a position in those offered.
    ChoseDelayedTriggerEvent Natural.Natural
  | -- | CR 608.2d: which stored effect was chosen, as a position in those offered.
    ChoseTurnEffect Natural.Natural
  | -- | CR 608.2d: which triggered ability was chosen, as a position in those offered.
    ChoseTriggeredAbility Natural.Natural
  | -- | CR 608.2d: which activated ability was chosen, as a position in those offered.
    ChoseActivatedAbility Natural.Natural
  | -- | CR 706.4: which result the roller chose, as a position in the offered results.
    ChoseDieResult Natural.Natural
  | -- | CR 706.8b: how many of each stored result a player chose to reroll.
    ChoseStoredRerolls (Map.Map StoredResult.StoredResult Natural.Natural)
  | -- | CR 122.5: the KIND of counter a player chose to move off the first object.
    ChoseMovedCounter (CounterKind.CounterKind Keyword.Keyword)
  | -- | CR 614.1c: the counter kind chosen for one card an as-enters exile took.
    ChoseEntryCounter (CounterKind.CounterKind Keyword.Keyword)
  | -- | CR 122.1: the kind among an object's counters chosen to give it one more of.
    ChoseAnotherCounter (CounterKind.CounterKind Keyword.Keyword)
  | -- | CR 122.1: the kind among a player's counters chosen to give them one more of.
    ChoseAnotherPlayerCounter PlayerCounterKind.PlayerCounterKind
  | -- | CR 608.2d: the kind chosen for one permanent of a placement offering a choice of kinds.
    ChosePlacedCounter (CounterKind.CounterKind Keyword.Keyword)
  | -- | CR 608.2d: the kind chosen among those on permanents to put elsewhere.
    ChoseCopiedCounter (CounterKind.CounterKind Keyword.Keyword)
  | -- | CR 608.2d: the kind an Effect.ChooseCounterKind had a player choose.
    ChoseNamedCounter (CounterKind.CounterKind Keyword.Keyword)
  | -- | CR 122.5: how many counters of each kind a player chose to move off the first object.
    ChoseMovedCounters (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural)
  | -- | CR 122.5: the same under a card that states a floor, where an empty answer is illegal.
    ChoseMovedCountersAtLeastOne (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural)
  | -- | CR 122.5: how many of each kind to move onto EACH destination, under the prompt's spread.
    ChoseDistributedMovedCounters MoveSpread.MoveSpread (Map.Map ObjectId.ObjectId (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural))
  | -- | CR 122.5: the KIND of counter a player chose to move off the first object, or none at all.
    ChoseMovedCounterOrNone (Maybe (CounterKind.CounterKind Keyword.Keyword))
  | -- | CR 608.2d: the kind chosen for one permanent of a placement that may be declined, or none.
    ChosePlacedCounterOrNone (Maybe (CounterKind.CounterKind Keyword.Keyword))
  | -- | CR 608.2d: the graveyard card a player chose, one response per card picked.
    ChoseCardInGraveyard ObjectId.ObjectId
  | -- | CR 608.2d / 118.12: the card a player chose from their own hand, one response per pick.
    ChoseCardInHand ObjectId.ObjectId
  | -- | CR 608.2d: the card a player chose out of a bound group.
    ChoseCardFromAmong ObjectId.ObjectId
  | -- | CR 608.2d: the cards a player chose out of a bound group for an "up to".
    ChoseCardsFromAmong (Set.Set ObjectId.ObjectId)
  | -- | CR 608.2d: the cards a player chose out of their own hand for an "up to".
    ChoseCardsInHand (Set.Set ObjectId.ObjectId)
  | -- | CR 608.2d: the graveyard cards a player chose for an "up to".
    ChoseCardsInGraveyards (Set.Set ObjectId.ObjectId)
  | -- | CR 309.2a \/ 701.49a: the dungeon CARD a venturing player chose to bring in.
    ChoseDungeon PrintingId.PrintingId
  | -- | CR 123.3: the sticker a player put on an object.
    ChoseSticker StickerRef.StickerRef
  | -- | CR 702.33h: the sticker a player put on their spell, or none.
    ChoseStickerOrNone (Maybe StickerRef.StickerRef)
  | -- | CR 123.6b: the position a controller chose.
    ChoseNamePosition Natural.Natural
  | -- | Answers @ChooseHostAbility@.
    ChoseHostAbility Natural.Natural
  | -- | CR 103.2b \/ 702.139a: the companion a player revealed, or Nothing for revealing none.
    ChoseCompanion (Maybe OutsideCard.OutsideCard)
  | -- | CR 103.2d: the sheet position randomness drew.
    SelectedStickerSheetAtRandom Natural.Natural
  | -- | CR 400.11c \/ 730.4: the cards a player chose to bring in from outside the game.
    ChoseFromOutsideTheGame [OutsideCard.OutsideCard]
  | -- | CR 309.5a: the room a venturing player chose to move their marker into.
    ChoseRoom RoomIndex.RoomIndex
  | -- | CR 709.5f \/ 709.5g: the half of a permanent a player chose to unlock or lock.
    ChoseHalf CardName.CardName
  | -- | CR 704.5j: the legendary permanent its controller kept.
    ChoseLegend ObjectId.ObjectId
  | DeclaredAttackers [ObjectId.ObjectId]
  | -- | CR 508.1b / CR 508.4: what one creature was announced as attacking, a permanent included.
    ChoseAttackTarget AttackTarget.AttackTarget
  | -- | CR 508.1e: the attacking bands announced.
    DeclaredBands [Set.Set ObjectId.ObjectId]
  | -- | CR 508.1g / 701.43d: whether one chosen attacker with exert was exerted.
    ChoseExert OptionalDecision.OptionalDecision
  | DeclaredBlockers (Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId))
  | -- | CR 700.3: the piles a defending player divided their creatures into (Camouflage).
    DividedPiles [Set.Set ObjectId.ObjectId]
  | AssignedCombatDamage (Map.Map Recipient.Recipient Natural.Natural)
  | ChoseTargets (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient))
  | -- | CR 601.2c / 115.6: how many targets a caster announced for each slot of variable count.
    AnnouncedTargets (Map.Map SlotName.SlotName Natural.Natural)
  | -- | CR 612: the (from, to) words a text-changer's caster chose.
    ChoseWordSwap (TextWord.TextWord, TextWord.TextWord)
  | -- | CR 205.3: the subtype a player chose (Prompt.ChooseSubtype).
    ChoseSubtype Subtype.Subtype
  | -- | CR 701.23: which of the places a search named the searcher chose to look through.
    ChoseSearchZones (Set.Set SearchPlace.SearchPlace)
  | -- | CR 701.23: the cards a search found, whichever zones held them (empty = failed to find).
    Searched [ObjectId.ObjectId]
  | -- | CR 601.3 / 709.3 / 708.4: the card, half and facing cast while searching, if any.
    CastWhileSearched (Maybe (ObjectId.ObjectId, CardName.CardName, Facing.Facing))
  | -- | CR 602.2: the card whose ability was activated while searching, if any.
    ActivatedWhileSearching (Maybe ObjectId.ObjectId)
  | -- | CR 601.2b: the value of X a caster chose.
    ChoseX XDecision.XDecision
  | -- | CR 601.2b / 700.2d: the modes a caster chose, one index repeating where the card allows it.
    ChoseModes (Seq.Seq ModeIndex.ModeIndex)
  | -- | CR 707.5: the permanent a copy chose to copy (Nothing = declined).
    ChoseCopyTarget (Maybe ObjectId.ObjectId)
  | -- | CR 208.2b: the index of the entry shape a player chose as an object entered.
    ChoseEntryOption Natural.Natural
  | -- | CR 702.136a: whether riot gave the additional +1/+1 counter, or haste (Declines).
    ChoseRiot OptionalDecision.OptionalDecision
  | -- | CR 702.98a: whether an unleash permanent took the additional +1/+1 counter.
    ChoseUnleash OptionalDecision.OptionalDecision
  | -- | CR 702.104a: whether the chosen opponent had a tribute creature enter with the counters.
    ChoseTribute OptionalDecision.OptionalDecision
  | -- | CR 702.52a: the card dredged in place of a draw and how many it milled, or Nothing for the draw.
    ChoseDredge (Maybe (ObjectId.ObjectId, Natural.Natural))
  | -- | CR 614.1a: the kind Abundance reveals down to, or Nothing for the draw left standing.
    ChoseLandOrNonland (Maybe LandOrNonland.LandOrNonland)
  | -- | CR 614.1a: whether an optional redirect applied (Exercises) or the move stood (Declines).
    ChoseRedirect OptionalDecision.OptionalDecision
  | -- | CR 510.1b-c: whether a creature assigned its combat damage as its option allows.
    ChoseCombatDamageOption OptionalDecision.OptionalDecision
  | -- | CR 510.1a: the measure a creature assigned combat damage equal to.
    ChoseCombatDamageMeasure Measure.Measure
  | -- | CR 614.1a: whether an optional substitution applied, or the flip or roll stood (Declines).
    ChoseSubstitute OptionalDecision.OptionalDecision
  | -- | CR 614.1a: the index of the token kind a token replacement's controller substituted.
    ChoseTokenKind Natural.Natural
  | -- | CR 734.1: whether the payer reversed their mana abilities, or kept the mana (Declines).
    ReversedManaAbilities OptionalDecision.OptionalDecision
  | -- | Prompt.PayLifeForMana.
    PaidLifeForMana OptionalDecision.OptionalDecision
  | -- | CR 614.1c / 119.4: whether the life was paid (Exercises) or the permanent entered tapped.
    ChosePayLifeOnEntry OptionalDecision.OptionalDecision
  | -- | CR 614.1c / 406.4: whether the exiled cards were put into their owners' graveyards.
    ChosePutExiledOnEntry OptionalDecision.OptionalDecision
  | -- | CR 614.1c / 701.20a: the card revealed from hand (Nothing = declined, entering tapped).
    ChoseRevealOnEntry (Maybe ObjectId.ObjectId)
  | -- | CR 508.1g / 702.154a: the creature an attacker with enlist tapped (Nothing = declined).
    ChoseEnlist (Maybe ObjectId.ObjectId)
  | -- | CR 702.99a: the creature a spell with cipher was encoded on (Nothing = declined).
    ChoseEncode (Maybe ObjectId.ObjectId)
  | -- | CR 706.2b: the other die or coin a reroll inside a roll took (Nothing = the throw under way).
    ChoseRerolledDie (Maybe RerolledDie.RerolledDie)
  | -- | CR 303.4k: whether an Aura being turned face up attached itself.
    ChoseTurnUpAttachment OptionalDecision.OptionalDecision
  | -- | CR 614.1c: the colour a player chose as an object entered.
    ChoseColor Color.Color
  | -- | CR 702.158b: the sector a player chose, or the Unstable FAQ's sprocket.
    ChoseDesignation Designation.Designation
  | -- | CR 105.4 / 106.3: the type of mana a player chose to add.
    ChoseManaType ManaType.ManaType
  | -- | CR 205.2a: the card type a player chose.
    ChoseCardType CardType.CardType
  | -- | CR 607.2d: the keyword ability a player chose.
    ChoseKeyword Keyword.Keyword
  | -- | CR 201.4 / 614.1c: the card name a player chose as an object entered.
    ChoseCardName CardName.CardName
  | -- | CR 111.4: the name a player made up for a token, as they gave it.
    NamedToken CardName.CardName
  | -- | CR 608.2c: a guesser's answer to a Parun.Types.Guess.
    ChoseGuess GuessAnswer.GuessAnswer
  | -- | CR 614.12a / 702.174a: the opponent chosen for an as-enters choice, or promised a gift.
    ChoseOpponent PlayerId.PlayerId
  | -- | CR 310.9a / 704.5x / 704.5y: the player chosen to protect a battle, perhaps its controller.
    ChoseProtector PlayerId.PlayerId
  | -- | CR 614.12a / 608.2d: the player chosen, any seat, the chooser included.
    ChosePlayer PlayerId.PlayerId
  | -- | CR 726.4 / 727.4 / 805.2: the active player who takes a departing holder's designation.
    ChoseActivePlayer PlayerId.PlayerId
  | -- | CR 603.3b: the order for simultaneous triggers, a permutation of the offered indices.
    OrderedTriggers [Natural.Natural]
  | -- | CR 615.7: a counted shield's points divided among the damage events, one entry per event.
    AllocatedDamage [Natural.Natural]
  | -- | CR 601.2h / 508.1j / 509.1f: the order to pay a cost's parts in, as the indices permuted.
    OrderedCostComponents [Natural.Natural]
  | -- | CR 713.8a: the order for a melded permanent's two cards, a permutation of the indices.
    OrderedComponentCards [Natural.Natural]
  | -- | CR 807.5b: the turn marker whose stack a player with priority for several acts on.
    ChoseTurnMarker Natural.Natural
  | -- | CR 733.2a: the pass proposed for repeating and how many times, or Nothing to take it back.
    ProposedShortcut (Maybe ShortcutRepeat.ShortcutRepeat)
  | -- | CR 733.2b: where a player stopped a proposed shortcut, or Nothing for accepting it.
    ReviewedShortcut (Maybe ShortcutPoint.ShortcutPoint)
  | -- | CR 123.5c: the index of the object the owner chose to keep the stickers.
    ChoseStickerKeeper Natural.Natural
  | -- | CR 608.2f: the order a per-object body walks one APNAP group in, as the indices permuted.
    OrderedForEach [Natural.Natural]
  | -- | CR 608.2d: the members of a per-member loop chosen for its body to run for.
    ChoseLoopMembers (Set.Set Recipient.Recipient)
  | -- | CR 608.2d: whether an Effect.Repeat's chooser ran its body again.
    ChoseRepeat OptionalDecision.OptionalDecision
  | -- | CR 615.5 / 608.2d: whether a shield's optional additional effect ran.
    ChosePreventionRider OptionalDecision.OptionalDecision
  | -- | CR 615.1a: whether an optional prevention applied.
    ChosePrevention OptionalDecision.OptionalDecision
  | -- | CR 613.7m: the order one moment's timestamps are received in, a permutation of the indices.
    OrderedTimestamps [Natural.Natural]
  | -- | CR 605.3: the order to activate a batch of mana abilities in, a permutation of the indices.
    OrderedActivations [Natural.Natural]
  | -- | CR 616.1 / 101.4c: the order entering permanents' replacements apply in, a permutation.
    OrderedEntries [Natural.Natural]
  | -- | CR 616.1: the index of the replacement effect a player chose to apply next.
    ChoseReplacement Natural.Natural
  | -- | CR 701.21a: the permanents a player chose to sacrifice to pay a cost.
    ChoseSacrifices (Set.Set ObjectId.ObjectId)
  | -- | CR 406.2: the graveyard cards exiled to pay a cost, by Prompt.ChooseExilesTotalling too.
    ChoseExilesFromGraveyard (Set.Set ObjectId.ObjectId)
  | -- | CR 702.167a: the permanents and graveyard cards exiled as a craft ability's [materials].
    ChoseMaterials (Set.Set ObjectId.ObjectId)
  | -- | CR 702.122a / 603.2d: the permanents TAPPED to pay a cost, or for additional triggers.
    ChoseTaps (Set.Set ObjectId.ObjectId)
  | -- | CR 118.1: the permanents RETURNED to their owners\' hands to pay a cost.
    ChoseReturns (Set.Set ObjectId.ObjectId)
  | -- | CR 406.2: the permanents EXILED to pay a cost.
    ChoseExiles (Set.Set ObjectId.ObjectId)
  | -- | CR 608.2d: the permanents a player chose where the effect stated no count.
    ChoseAnyNumberOfPermanents (Set.Set ObjectId.ObjectId)
  | -- | CR 701.9b / 107.1c: the cards a player chose to discard where the effect stated no count.
    ChoseAnyNumberToDiscard (Set.Set ObjectId.ObjectId)
  | -- | The Unstable FAQ: the Contraptions a player cranked.
    ChoseCranks (Set.Set ObjectId.ObjectId)
  | -- | CR 700.3: the permanents or cards a player put into one of two piles.
    ChosePileSplit (Set.Set ObjectId.ObjectId)
  | -- | CR 502.3: the permanents a player chose to untap of the ones they may leave tapped.
    ChoseUntaps (Set.Set ObjectId.ObjectId)
  | -- | CR 700.3: the pile a player chose, named by its members.
    ChosePile (Set.Set ObjectId.ObjectId)
  | -- | CR 701.20a: the cards a player revealed from hand as a permanent entered (CR 702.38a).
    ChoseReveals (Set.Set ObjectId.ObjectId)
  | -- | CR 608.2d: the ONE permanent a player chose where the effect named exactly one.
    ChosePermanent ObjectId.ObjectId
  | -- | CR 701.3a: the object a player chose to attach a moving permanent to.
    ChoseAttachment ObjectId.ObjectId
  | -- | CR 601.2b: the cost a caster announced they would pay.
    ChoseCost CandidateCost.CandidateCost
  | -- | CR 601.3 / 305.1: the permission a play was made under (Nothing = none of those offered).
    ChosePlayPermission (Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone))
  | -- | CR 601.3 / 305.1: the permission the card itself held (Nothing = the card's own ability).
    ChoseHeldPermission (Maybe ExilePlayPermission.ExilePlayPermission)
  | -- | CR 315.5a: the index of the hand a player kept of those they drew.
    KeptHand Natural.Natural
  | -- | CR 103.5: a player's mulligan declaration.
    DeclaredMulligan MulliganDecision.MulliganDecision
  | -- | CR 103.5: the cards put on the bottom after a mulligan, in chosen order.
    PutOnBottom [ObjectId.ObjectId]
  | -- | CR 103.5b: the hand card and which of its mulligan actions was taken (Nothing = declined).
    TookMulliganAction (Maybe (ObjectId.ObjectId, HandActionIndex.HandActionIndex))
  | -- | CR 103.6: the hand card and which of its opening-hand actions was taken, if any.
    TookOpeningHandAction (Maybe (ObjectId.ObjectId, HandActionIndex.HandActionIndex))
  | -- | CR 103.3: the deck card and which of its game-start actions was taken, if any.
    TookDeckAction (Maybe (ObjectId.ObjectId, HandActionIndex.HandActionIndex))
  | -- | CR 603.5: whether a player a printed "may" asked exercised it, one answer per seat asked.
    ChoseOptional OptionalDecision.OptionalDecision
  | -- | CR 608.2d: which either-or branch a player announced, one per seat; Nothing is neither.
    ChoseClause (Maybe ClauseIndex.ClauseIndex)
  | -- | CR 608.2g: whether a player took a cast a resolving effect offered them.
    ChoseOfferedCast OptionalDecision.OptionalDecision
  | -- | CR 111.1: whether a player took the token copy a resolving effect offered them.
    ChoseOfferedTokenCopy OptionalDecision.OptionalDecision
  | -- | CR 601.3 / 709.3 / 712.8b / 716.3: which of several offered casts, before ChoseOfferedCast.
    ChoseOfferedCastSpell (ObjectId.ObjectId, CardName.CardName, Facing.Facing)
  | -- | CR 702.94a / CR 121.9: whether a player revealed the card as they drew it.
    ChoseMiracleReveal OptionalDecision.OptionalDecision
  | -- | CR 701.25b / 701.38d: whether a player took up the extra cards or votes offered.
    ChoseExtra OptionalDecision.OptionalDecision
  | -- | CR 118.12a: whether the player offered a cost on resolution chose to pay it.
    ChoseToPay PaymentDecision.PaymentDecision
  | -- | CR 118.13a / 601.2b: how the payer announced they would pay a Phyrexian mana symbol.
    AnnouncedPhyrexianPayment PhyrexianPayment.PhyrexianPayment
  | -- | CR 118.13a / 601.2b: how the payer announced they would pay a monocolored hybrid symbol.
    AnnouncedHybridPayment HybridPayment.HybridPayment
  | -- | CR 118.13a / 601.2b: which half of a colour/colour hybrid symbol, as its mana type.
    AnnouncedHybridHalf ManaType.ManaType
  | -- | CR 118.7e / 106.8: the half of a hybrid symbol a reduction applied as, or an effect added.
    ChoseHybridHalf ManaSymbol.ManaSymbol
  | -- | CR 601.2f: the order cost reductions were applied in, written as the total it reached.
    ChoseReducedCost ManaCost.ManaCost
  | -- | CR 702.42a / 601.2b: whether a caster used a modal spell's entwine ability.
    AnnouncedEntwine EntwineDecision.EntwineDecision
  | -- | CR 601.2b: how many times a kicker, squad, offspring, replicate or casualty was declared.
    AnnouncedKicker KickerDecision.KickerDecision
  | -- | CR 702.27a / 601.2b: whether a caster declared the intention to pay a buyback cost.
    AnnouncedBuyback BuybackDecision.BuybackDecision
  | -- | CR 702.47a / 601.2b: the cards spliced onto a spell, in the order chosen (CR 702.47b).
    AnnouncedSplice [ObjectId.ObjectId]
  | -- | CR 702.132a: which other player the caster chose to assist, Nothing for nobody.
    ChoseAssistant (Maybe PlayerId.PlayerId)
  | -- | CR 702.132a: how much of the total cost's generic mana the assisting player paid.
    ChoseAssistAmount Natural.Natural
  | -- | CR 903.9a's answer: whether the commander goes to the command zone.
    ReturnedCommander CommandZoneDecision.CommandZoneDecision
  | -- | CR 616.1e's answer: whether the controller applies CR 903.9b's offer first.
    ChoseCommandZoneOfferFirst OptionalDecision.OptionalDecision
  | -- | CR 608.2d's answer: the end of their library an owner picked for one card.
    ChoseLibraryEnd LibraryPosition.LibraryPosition
  | -- | CR 401.4: the order for cards arriving at one end of a library, as the indices permuted.
    ArrangedLibraryArrivals [Natural.Natural]
  | -- | CR 401.4: the same for cards put back that never left the library.
    ArrangedLibraryCards [Natural.Natural]
  | -- | CR 608.2d: the same for cards ordered in a hand.
    ArrangedHandCards [Natural.Natural]
  | -- | CR 404.3 / 404.2's answer for a graveyard: the order chosen, or any.
    ArrangedGraveyardCards GraveyardArrangement.GraveyardArrangement
  | -- | CR 702.140c: which side of the target creature a mutating spell was put on.
    ChoseMutateSide MutateSide.MutateSide
  | -- | Which side of a permanent a creature was put to (Problematic Volcano).
    ChoseSide SeatSide.SeatSide
  | -- | CR 701.61a's answer: which half of forage the forager took.
    ChoseForage ForageMode.ForageMode
  | -- | CR 607.2d's answer to Prompt.ChooseParity: odd or even.
    ChoseParity Parity.Parity
  | -- | CR 607.2f / 123.6d's answer to Prompt.ChooseWord: one of the offered words or letters.
    ChoseWord Text.Text
  | -- | CR 701.48a: which branch of learning the learner took, or Nothing for neither.
    ChoseLearn (Maybe LearnMode.LearnMode)
  | -- | CR 701.30c: which end of their library the clashing player put the revealed card on.
    ChoseClash LibraryPosition.LibraryPosition
  | -- | CR 701.56a: which objects the time traveller chose, and which way each goes.
    ChoseTimeTravel (Map.Map ObjectId.ObjectId TimeTravelChoice.TimeTravelChoice)
  deriving (Eq, Ord, Show)
