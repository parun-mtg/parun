{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}

-- | What kind of prompt a prompt is.
module Parun.Engine.KindOf where

import qualified Parun.Types.AnyNumberOf as AnyNumberOf
import qualified Parun.Types.CounterKindFor as CounterKindFor
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.PromptKind as PromptKind
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TotalPowerAct as TotalPowerAct

promptKindOf :: Prompt.Prompt r -> PromptKind.PromptKind
promptKindOf prompt = case prompt of
  Prompt.ChooseAction {} -> PromptKind.ChooseAction
  Prompt.Concede {} -> PromptKind.Concede
  Prompt.ChooseTurnMarker {} -> PromptKind.ChooseTurnMarker
  Prompt.ProposeShortcut {} -> PromptKind.ProposeShortcut
  Prompt.ReviewShortcut {} -> PromptKind.ReviewShortcut
  Prompt.Shuffle {} -> PromptKind.Shuffle
  Prompt.RandomFirstPlayer {} -> PromptKind.RandomFirstPlayer
  Prompt.RandomObject {} -> PromptKind.RandomObject
  Prompt.RandomStickerSheet {} -> PromptKind.RandomStickerSheet
  Prompt.RandomPlayer {} -> PromptKind.RandomPlayer
  Prompt.RandomTarget {} -> PromptKind.RandomTarget
  Prompt.RandomClause {} -> PromptKind.RandomClause
  Prompt.RandomCard {} -> PromptKind.RandomCard
  Prompt.ChooseConjuredCard {} -> PromptKind.ChooseConjuredCard
  Prompt.RollDie {} -> PromptKind.RollDie
  Prompt.RandomNumber {} -> PromptKind.RandomNumber
  Prompt.LookUpCard {} -> PromptKind.LookUpCard
  Prompt.ReferenceCards {} -> PromptKind.ReferenceCards
  Prompt.ReferenceNames {} -> PromptKind.ReferenceNames
  Prompt.ReferenceWatermarks -> PromptKind.ReferenceWatermarks
  Prompt.ChooseDieResult {} -> PromptKind.ChooseDieResult
  Prompt.FlipCoin {} -> PromptKind.FlipCoin
  Prompt.CallCoin {} -> PromptKind.CallCoin
  Prompt.ChooseCoinResult {} -> PromptKind.ChooseCoinResult
  Prompt.ChooseDiscard {} -> PromptKind.ChooseDiscard
  Prompt.ChooseScry {} -> PromptKind.ChooseScry
  Prompt.ChooseSurveil {} -> PromptKind.ChooseSurveil
  Prompt.ChooseFateseal {} -> PromptKind.ChooseFateseal
  Prompt.ChooseExplore {} -> PromptKind.ChooseExplore
  Prompt.Rethrow {} -> PromptKind.Rethrow
  Prompt.RerollDice {} -> PromptKind.RerollDice
  Prompt.AdjustDieRoll {} -> PromptKind.AdjustDieRoll
  Prompt.SwapDieRoll {} -> PromptKind.SwapDieRoll
  Prompt.ChooseRollModifier {} -> PromptKind.ChooseRollModifier
  Prompt.ChooseDefender {} -> PromptKind.ChooseDefender
  Prompt.ChooseManaSource {} -> PromptKind.ChooseManaSource
  Prompt.ChooseExtraManaSource {} -> PromptKind.ChooseExtraManaSource
  Prompt.ReverseManaAbilities {} -> PromptKind.ReverseManaAbilities
  Prompt.PayLifeForMana {} -> PromptKind.PayLifeForMana
  Prompt.ChooseManaYield {} -> PromptKind.ChooseManaYield
  Prompt.ChooseManaToSpend {} -> PromptKind.ChooseManaToSpend
  Prompt.ChooseManaSpentOnX {} -> PromptKind.ChooseManaSpentOnX
  Prompt.ChooseProliferate {} -> PromptKind.ChooseProliferate
  Prompt.ChooseRedistribution {} -> PromptKind.ChooseRedistribution
  Prompt.ChooseRingBearer {} -> PromptKind.ChooseRingBearer
  Prompt.ChooseBolster {} -> PromptKind.ChooseBolster
  Prompt.ChooseAmass {} -> PromptKind.ChooseAmass
  Prompt.ChooseBlight {} -> PromptKind.ChooseBlight
  Prompt.ChooseBehold {} -> PromptKind.ChooseBehold
  Prompt.ChooseCounterRemoval {} -> PromptKind.ChooseCounterRemoval
  Prompt.ChooseCounterRemovalAmong {} -> PromptKind.ChooseCounterRemovalAmong
  Prompt.ChooseCounterRemovalAtLeast {} -> PromptKind.ChooseCounterRemovalAtLeast
  Prompt.ChooseCounterRemovalUpTo {} -> PromptKind.ChooseCounterRemovalUpTo
  Prompt.ChooseDistribution {} -> PromptKind.ChooseDistribution
  Prompt.ChooseDivision {} -> PromptKind.ChooseDivision
  Prompt.ChooseMixedCounterRemoval {} -> PromptKind.ChooseMixedCounterRemoval
  Prompt.ChoosePlayerCounterRemoval {} -> PromptKind.ChoosePlayerCounterRemoval
  Prompt.ChooseVote {} -> PromptKind.ChooseVote
  -- The names scenario files answer these by, one per choice: an object's
  -- and a player's another counter share one, the kind telling them apart.
  Prompt.ChooseCounterKind _ _ for _ -> case for of
    CounterKindFor.MovedBetween _ _ -> PromptKind.ChooseMovedCounter
    CounterKindFor.EnteringWith _ -> PromptKind.ChooseEntryCounter
    CounterKindFor.AnotherOn _ -> PromptKind.ChooseAnotherCounter
    CounterKindFor.AnotherOnPlayer _ -> PromptKind.ChooseAnotherCounter
    CounterKindFor.PlacedOn _ -> PromptKind.ChoosePlacedCounter
    CounterKindFor.CopiedBy _ -> PromptKind.ChooseCopiedCounter
    CounterKindFor.NamedFor _ -> PromptKind.ChooseNamedCounter
  Prompt.ChooseMovedCounters {} -> PromptKind.ChooseMovedCounters
  Prompt.ChooseStoredRerolls {} -> PromptKind.ChooseStoredRerolls
  Prompt.ChooseMovedCountersAtLeastOne {} -> PromptKind.ChooseMovedCountersAtLeastOne
  Prompt.ChooseDistributedMovedCounters {} -> PromptKind.ChooseDistributedMovedCounters
  Prompt.ChooseCounterOrNone _ _ off _ _ -> maybe PromptKind.ChoosePlacedCounterOrNone (const PromptKind.ChooseMovedCounterOrNone) off
  Prompt.ChoosePaidEnergy {} -> PromptKind.ChoosePaidEnergy
  Prompt.ChooseNumber {} -> PromptKind.ChooseNumber
  Prompt.ChooseReadAheadChapter {} -> PromptKind.ChooseReadAheadChapter
  Prompt.ChooseDamageSource {} -> PromptKind.ChooseDamageSource
  Prompt.ChooseDelayedTriggerEvent {} -> PromptKind.ChooseDelayedTriggerEvent
  Prompt.ChooseTurnEffect {} -> PromptKind.ChooseTurnEffect
  Prompt.ChooseTriggeredAbility {} -> PromptKind.ChooseTriggeredAbility
  Prompt.ChooseActivatedAbility {} -> PromptKind.ChooseActivatedAbility
  Prompt.ChooseCardInGraveyard {} -> PromptKind.ChooseCardInGraveyard
  Prompt.ChooseCardInHand {} -> PromptKind.ChooseCardInHand
  Prompt.ChooseCardFromAmong {} -> PromptKind.ChooseCardFromAmong
  -- The names scenario files answer these by, one per AnyNumberOf.
  Prompt.ChooseAnyNumber _ _ _ purpose _ _ _ -> case purpose of
    AnyNumberOf.Permanents -> PromptKind.ChooseAnyNumberOfPermanents
    AnyNumberOf.CardsFromAmong -> PromptKind.ChooseCardsFromAmong
    AnyNumberOf.CardsInHand -> PromptKind.ChooseCardsInHand
    AnyNumberOf.CardsInGraveyards -> PromptKind.ChooseCardsInGraveyards
    AnyNumberOf.ToSacrifice -> PromptKind.ChooseAnyNumberToSacrifice
    AnyNumberOf.ToReveal -> PromptKind.ChooseAnyNumberToReveal
    AnyNumberOf.ToExile -> PromptKind.ChooseAnyNumberToExile
    AnyNumberOf.ToDiscard -> PromptKind.ChooseAnyNumberToDiscard
    AnyNumberOf.ToCrank -> PromptKind.ChooseAnyNumberToCrank
    AnyNumberOf.IntoPile -> PromptKind.ChooseAnyNumberIntoPile
    AnyNumberOf.ToUntap -> PromptKind.ChooseAnyNumberToUntap
    AnyNumberOf.ToTap -> PromptKind.ChooseAnyNumberToTap
  Prompt.ChooseDungeon {} -> PromptKind.ChooseDungeon
  Prompt.ChooseSticker {} -> PromptKind.ChooseSticker
  Prompt.ChooseStickerOrNone {} -> PromptKind.ChooseStickerOrNone
  Prompt.ChooseNamePosition {} -> PromptKind.ChooseNamePosition
  Prompt.ChooseHostAbility {} -> PromptKind.ChooseHostAbility
  Prompt.ChooseCompanion {} -> PromptKind.ChooseCompanion
  Prompt.ChooseFromOutsideTheGame {} -> PromptKind.ChooseFromOutsideTheGame
  Prompt.ChooseRoom {} -> PromptKind.ChooseRoom
  Prompt.ChooseHalf {} -> PromptKind.ChooseHalf
  Prompt.ChooseLegend {} -> PromptKind.ChooseLegend
  Prompt.DeclareAttackers {} -> PromptKind.DeclareAttackers
  Prompt.ChooseAttackTarget {} -> PromptKind.ChooseAttackTarget
  Prompt.DeclareBands {} -> PromptKind.DeclareBands
  Prompt.ChooseExert {} -> PromptKind.ChooseExert
  Prompt.DeclareBlockers {} -> PromptKind.DeclareBlockers
  Prompt.DividePiles {} -> PromptKind.DividePiles
  Prompt.AssignCombatDamage {} -> PromptKind.AssignCombatDamage
  Prompt.ChooseTargets {} -> PromptKind.ChooseTargets
  Prompt.AnnounceTargets {} -> PromptKind.AnnounceTargets
  Prompt.ChooseWordSwap {} -> PromptKind.ChooseWordSwap
  Prompt.ChooseSubtype _ _ _ family _ -> case family of
    SubtypeFamily.BasicLandType -> PromptKind.ChooseBasicLandType
    SubtypeFamily.LandType -> PromptKind.ChooseLandType
    SubtypeFamily.NonbasicLandType -> PromptKind.ChooseNonbasicLandType
    SubtypeFamily.CreatureType -> PromptKind.ChooseCreatureType
    SubtypeFamily.PlaneswalkerType -> PromptKind.ChoosePlaneswalkerType
  Prompt.ChooseParity {} -> PromptKind.ChooseParity
  Prompt.ChooseWord {} -> PromptKind.ChooseWord
  Prompt.ChooseSearchZones {} -> PromptKind.ChooseSearchZones
  Prompt.Search {} -> PromptKind.Search
  Prompt.CastWhileSearching {} -> PromptKind.CastWhileSearching
  Prompt.ActivateWhileSearching {} -> PromptKind.ActivateWhileSearching
  Prompt.ChooseX {} -> PromptKind.ChooseX
  Prompt.ChooseMutateSide {} -> PromptKind.ChooseMutateSide
  Prompt.ChooseSide {} -> PromptKind.ChooseSide
  Prompt.ChooseForage {} -> PromptKind.ChooseForage
  Prompt.ChooseLearn {} -> PromptKind.ChooseLearn
  Prompt.ChooseTimeTravel {} -> PromptKind.ChooseTimeTravel
  Prompt.ChooseClash {} -> PromptKind.ChooseClash
  Prompt.ChooseEntwine {} -> PromptKind.ChooseEntwine
  Prompt.ChooseBuyback {} -> PromptKind.ChooseBuyback
  Prompt.ChooseSplice {} -> PromptKind.ChooseSplice
  Prompt.ChooseAssistant {} -> PromptKind.ChooseAssistant
  Prompt.ChooseAssistAmount {} -> PromptKind.ChooseAssistAmount
  Prompt.ChooseKicker {} -> PromptKind.ChooseKicker
  Prompt.ReturnCommander {} -> PromptKind.ReturnCommander
  Prompt.ChooseCommandZoneOfferFirst {} -> PromptKind.ChooseCommandZoneOfferFirst
  Prompt.ChooseLibraryEnd {} -> PromptKind.ChooseLibraryEnd
  Prompt.ArrangeLibraryArrivals {} -> PromptKind.ArrangeLibraryArrivals
  Prompt.ArrangeLibraryCards {} -> PromptKind.ArrangeLibraryCards
  Prompt.ArrangeHandCards {} -> PromptKind.ArrangeHandCards
  Prompt.ArrangeGraveyardCards {} -> PromptKind.ArrangeGraveyardCards
  Prompt.ChooseModes {} -> PromptKind.ChooseModes
  Prompt.ChooseCopyTarget {} -> PromptKind.ChooseCopyTarget
  Prompt.ChooseEntryOption {} -> PromptKind.ChooseEntryOption
  Prompt.ChooseRiot {} -> PromptKind.ChooseRiot
  Prompt.ChooseUnleash {} -> PromptKind.ChooseUnleash
  Prompt.ChooseTribute {} -> PromptKind.ChooseTribute
  Prompt.ChooseDredge {} -> PromptKind.ChooseDredge
  Prompt.ChooseLandOrNonland {} -> PromptKind.ChooseLandOrNonland
  Prompt.ChooseRedirect {} -> PromptKind.ChooseRedirect
  Prompt.ChooseCombatDamageOption {} -> PromptKind.ChooseCombatDamageOption
  Prompt.ChooseCombatDamageMeasure {} -> PromptKind.ChooseCombatDamageMeasure
  Prompt.ChooseSubstitute {} -> PromptKind.ChooseSubstitute
  Prompt.ChoosePayLifeOnEntry {} -> PromptKind.ChoosePayLifeOnEntry
  Prompt.ChoosePutExiledOnEntry {} -> PromptKind.ChoosePutExiledOnEntry
  Prompt.ChooseRevealOnEntry {} -> PromptKind.ChooseRevealOnEntry
  Prompt.ChooseEnlist {} -> PromptKind.ChooseEnlist
  Prompt.ChooseEncode {} -> PromptKind.ChooseEncode
  Prompt.ChooseRerolledDie {} -> PromptKind.ChooseRerolledDie
  Prompt.ChooseColor {} -> PromptKind.ChooseColor
  Prompt.ChooseDesignation {} -> PromptKind.ChooseDesignation
  Prompt.ChooseManaType {} -> PromptKind.ChooseManaType
  Prompt.ChooseCardType {} -> PromptKind.ChooseCardType
  Prompt.ChooseKeyword {} -> PromptKind.ChooseKeyword
  Prompt.ChooseCardName {} -> PromptKind.ChooseCardName
  Prompt.NameToken {} -> PromptKind.NameToken
  Prompt.ChooseGuess {} -> PromptKind.ChooseGuess
  Prompt.ChooseOpponent {} -> PromptKind.ChooseOpponent
  Prompt.ChooseProtector {} -> PromptKind.ChooseProtector
  Prompt.ChoosePlayer {} -> PromptKind.ChoosePlayer
  Prompt.ChooseActivePlayer {} -> PromptKind.ChooseActivePlayer
  Prompt.OrderTriggers {} -> PromptKind.OrderTriggers
  Prompt.AllocateDamage {} -> PromptKind.AllocateDamage
  Prompt.ChooseReplacement {} -> PromptKind.ChooseReplacement
  Prompt.ChooseSacrifices {} -> PromptKind.ChooseSacrifices
  Prompt.ChooseExilesFromGraveyard {} -> PromptKind.ChooseExilesFromGraveyard
  Prompt.ChooseMaterials {} -> PromptKind.ChooseMaterials
  Prompt.ChooseExilesTotalling {} -> PromptKind.ChooseExilesTotalling
  Prompt.ChoosePermanent {} -> PromptKind.ChoosePermanent
  -- The names scenario files answer these by, one per TotalPowerAct.
  Prompt.ChooseForTotalPower _ _ _ act _ _ -> case act of
    TotalPowerAct.Tap -> PromptKind.ChooseTapsForTotalPower
    TotalPowerAct.Sacrifice -> PromptKind.ChooseSacrificesForTotalPower
  -- The names scenario files answer these by, one per TapState.
  Prompt.ChooseTaps _ _ _ becoming _ _ -> case becoming of
    TapState.Tapped -> PromptKind.ChooseTaps
    TapState.Untapped -> PromptKind.ChooseUntaps
  Prompt.ChooseReturns {} -> PromptKind.ChooseReturns
  Prompt.ChooseExiles {} -> PromptKind.ChooseExiles
  Prompt.ChooseAttachment {} -> PromptKind.ChooseAttachment
  Prompt.ChooseTurnUpAttachment {} -> PromptKind.ChooseTurnUpAttachment
  Prompt.ChooseCost {} -> PromptKind.ChooseCost
  Prompt.ChoosePlayPermission {} -> PromptKind.ChoosePlayPermission
  Prompt.ChooseHeldPermission {} -> PromptKind.ChooseHeldPermission
  Prompt.OrderCostComponents {} -> PromptKind.OrderCostComponents
  Prompt.OrderComponentCards {} -> PromptKind.OrderComponentCards
  Prompt.ChooseStickerKeeper {} -> PromptKind.ChooseStickerKeeper
  Prompt.ChooseTokenKind {} -> PromptKind.ChooseTokenKind
  Prompt.OrderForEach {} -> PromptKind.OrderForEach
  Prompt.ChooseLoopMembers {} -> PromptKind.ChooseLoopMembers
  Prompt.ChoosePile {} -> PromptKind.ChoosePile
  Prompt.ChooseRepeat {} -> PromptKind.ChooseRepeat
  Prompt.ChoosePreventionRider {} -> PromptKind.ChoosePreventionRider
  Prompt.ChoosePrevention {} -> PromptKind.ChoosePrevention
  Prompt.OrderTimestamps {} -> PromptKind.OrderTimestamps
  Prompt.OrderActivations {} -> PromptKind.OrderActivations
  Prompt.OrderEntries {} -> PromptKind.OrderEntries
  Prompt.KeepHand {} -> PromptKind.KeepHand
  Prompt.DeclareMulligan {} -> PromptKind.DeclareMulligan
  Prompt.Bottom {} -> PromptKind.Bottom
  Prompt.MulliganAction {} -> PromptKind.MulliganAction
  Prompt.OpeningHandAction {} -> PromptKind.OpeningHandAction
  Prompt.DeckAction {} -> PromptKind.DeckAction
  Prompt.ChooseOptional {} -> PromptKind.ChooseOptional
  Prompt.ChooseClause {} -> PromptKind.ChooseClause
  Prompt.OfferedCast {} -> PromptKind.OfferedCast
  Prompt.OfferedTokenCopy {} -> PromptKind.OfferedTokenCopy
  Prompt.ChooseOfferedCastSpell {} -> PromptKind.ChooseOfferedCastSpell
  Prompt.OfferedMiracleReveal {} -> PromptKind.OfferedMiracleReveal
  Prompt.OfferedExtra {} -> PromptKind.OfferedExtra
  Prompt.ChooseToPay {} -> PromptKind.ChooseToPay
  Prompt.AnnouncePhyrexianPayment {} -> PromptKind.AnnouncePhyrexianPayment
  Prompt.AnnounceHybridPayment {} -> PromptKind.AnnounceHybridPayment
  Prompt.AnnounceHybridHalf {} -> PromptKind.AnnounceHybridHalf
  Prompt.ChooseHybridHalf {} -> PromptKind.ChooseHybridHalf
  Prompt.ChooseReducedCost {} -> PromptKind.ChooseReducedCost
