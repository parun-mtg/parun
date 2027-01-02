{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}

module Parun.Engine.Replay where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.Target as Target
import qualified Parun.Engine.TextWord as TextWord
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.Action as Action
import qualified Parun.Types.AnyNumberOf as AnyNumberOf
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.BuybackDecision as BuybackDecision
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CoinFace as CoinFace
import qualified Parun.Types.CommandZoneDecision as CommandZoneDecision
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Concession as Concession
import qualified Parun.Types.CounterKindFor as CounterKindFor
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.Desync as Desync
import qualified Parun.Types.EntwineDecision as EntwineDecision
import qualified Parun.Types.ForageMode as ForageMode
import qualified Parun.Types.Game as Game
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GraveyardArrangement as GraveyardArrangement
import qualified Parun.Types.GuessAnswer as GuessAnswer
import qualified Parun.Types.KickerDecision as KickerDecision
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.MoveSpread as MoveSpread
import qualified Parun.Types.MulliganDecision as MulliganDecision
import qualified Parun.Types.MutateSide as MutateSide
import qualified Parun.Types.NewWord as NewWord
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.Parity as Parity
import qualified Parun.Types.PaymentDecision as PaymentDecision
import qualified Parun.Types.Program as Program
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Response as Response
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.TargetCount as TargetCount
import qualified Parun.Types.TextWord as TextWord.Type
import qualified Parun.Types.TotalPowerAct as TotalPowerAct
import qualified Parun.Types.WordFamily as WordFamily
import qualified Parun.Types.XDecision as XDecision

-- | Run `game`, also handing back every answer it was given, in the order it
-- asked. What lets a caller tell an identical repeated answer from a different
-- one (Parun.Engine.Resolve.Common.payAgain) without seeing the prompts.
recording :: Game.Game a -> Game.Game (a, [Response.Response])
recording game =
  let go :: Program.Program (Asked.Asked GameState.GameState) (a, GameState.GameState) -> Program.Program (Asked.Asked GameState.GameState) ((a, [Response.Response]), GameState.GameState)
      go program = case program of
        Program.Return (a, gs) -> Program.Return ((a, []), gs)
        Program.Then asked again k -> Program.Then asked (Program.rerun go again) (\answer -> fmap (\((a, rest), gs) -> ((a, encode (Asked.prompt asked) answer : rest), gs)) (go (k answer)))
   in State.StateT (go . State.runStateT game)

-- | `recording`'s inverse: run `game` answering its questions from `answers`,
-- each answer the next question's for as long as it fits, and ask from there on.
replaying :: [Response.Response] -> Game.Game a -> Game.Game a
replaying answers = fmap fst . replayingRest answers

-- | `replaying`, also handing back the answers `game` did not use, for the rest
-- of the same choice run later (Parun.Engine.Resolve.Effect.payGatePaid).
replayingRest :: [Response.Response] -> Game.Game a -> Game.Game (a, [Response.Response])
replayingRest answers game =
  let go :: [Response.Response] -> Program.Program (Asked.Asked GameState.GameState) (a, GameState.GameState) -> Program.Program (Asked.Asked GameState.GameState) ((a, [Response.Response]), GameState.GameState)
      go remaining program = case program of
        Program.Return (a, gs) -> Program.Return ((a, remaining), gs)
        Program.Then asked again k -> case remaining of
          next : rest | Just answer <- decode (Asked.prompt asked) next -> go rest (k answer)
          _ -> Program.Then asked (Program.rerun (go []) again) (go [] . k)
   in State.StateT (go answers . State.runStateT game)

-- Flatten an answer into the log.
encode :: Prompt.Prompt r -> r -> Response.Response
encode p answer = case p of
  Prompt.Shuffle _ -> Response.Shuffled answer
  Prompt.RandomFirstPlayer _ -> Response.DeterminedFirstPlayer answer
  Prompt.RandomObject _ -> Response.SelectedAtRandom answer
  Prompt.RandomStickerSheet _ -> Response.SelectedStickerSheetAtRandom answer
  Prompt.RandomCard _ -> Response.SelectedCardAtRandom answer
  Prompt.ChooseConjuredCard {} -> Response.ChoseConjuredCard answer
  Prompt.RandomPlayer _ -> Response.SelectedPlayerAtRandom answer
  Prompt.RandomTarget _ -> Response.SelectedTargetAtRandom answer
  Prompt.RandomClause _ -> Response.SelectedClauseAtRandom answer
  Prompt.RollDie _ -> Response.RolledDie answer
  Prompt.RandomNumber {} -> Response.PickedRandomNumber answer
  Prompt.LookUpCard _ -> Response.LookedUpCard answer
  Prompt.ReferenceCards {} -> Response.ReferenceCardNames answer
  Prompt.ReferenceNames _ _ -> Response.ReferenceCardNames answer
  Prompt.ReferencePrinted _ -> Response.PrintedInTable answer
  Prompt.ChooseDieResult {} -> Response.ChoseDieResult answer
  Prompt.Rethrow {} -> Response.ChoseRethrow answer
  Prompt.RerollDice {} -> Response.ChoseRerolledDice answer
  Prompt.AdjustDieRoll {} -> Response.ChoseRollAdjustment answer
  Prompt.SwapDieRoll {} -> Response.ChoseRollSwap answer
  Prompt.ChooseRollModifier {} -> Response.ChoseRollModifier answer
  Prompt.FlipCoin -> Response.FlippedCoin answer
  Prompt.CallCoin {} -> Response.CalledCoin answer
  Prompt.ChooseCoinResult {} -> Response.ChoseCoinResult answer
  Prompt.ChooseAction {} -> Response.ChoseAction answer
  Prompt.Concede _ -> Response.Conceded answer
  Prompt.ChooseTurnMarker {} -> Response.ChoseTurnMarker answer
  Prompt.ProposeShortcut {} -> Response.ProposedShortcut answer
  Prompt.ReviewShortcut {} -> Response.ReviewedShortcut answer
  Prompt.ChooseDiscard {} -> Response.ChoseDiscard answer
  Prompt.ChooseScry {} -> Response.ChoseScry answer
  Prompt.ChooseSurveil {} -> Response.ChoseSurveil answer
  Prompt.ChooseFateseal {} -> Response.ChoseFateseal answer
  Prompt.ChooseExplore {} -> Response.ChoseExplore answer
  Prompt.ChooseDefender {} -> Response.ChoseDefender answer
  Prompt.ChooseManaSource {} -> Response.ChoseManaSource answer
  Prompt.ChooseExtraManaSource {} -> Response.ChoseExtraManaSource answer
  Prompt.ReverseManaAbilities {} -> Response.ReversedManaAbilities answer
  Prompt.PayLifeForMana {} -> Response.PaidLifeForMana answer
  Prompt.ChooseManaYield {} -> Response.ChoseManaYield answer
  Prompt.ChooseManaToSpend {} -> Response.ChoseManaToSpend answer
  Prompt.ChooseManaSpentOnX {} -> Response.ChoseManaSpentOnX answer
  Prompt.ChooseProliferate {} -> Response.ChoseProliferation answer
  Prompt.ChooseRedistribution {} -> Response.ChoseRedistribution answer
  Prompt.ChooseRingBearer {} -> Response.ChoseRingBearer answer
  Prompt.ChooseBolster {} -> Response.ChoseBolster answer
  Prompt.ChooseAmass {} -> Response.ChoseAmass answer
  Prompt.ChooseBlight {} -> Response.ChoseBlight answer
  Prompt.ChooseBehold {} -> Response.ChoseBehold answer
  Prompt.ChooseCounterRemoval {} -> Response.ChoseCounterRemoval answer
  Prompt.ChooseCounterRemovalAmong {} -> Response.ChoseCounterRemovalAmong answer
  Prompt.ChooseCounterRemovalAtLeast {} -> Response.ChoseCounterRemovalAtLeast answer
  Prompt.ChooseCounterRemovalUpTo {} -> Response.ChoseCounterRemovalUpTo answer
  Prompt.ChooseDistribution {} -> Response.ChoseDistribution answer
  Prompt.ChooseDivision {} -> Response.ChoseDivision answer
  Prompt.ChooseMixedCounterRemoval {} -> Response.ChoseMixedCounterRemoval answer
  Prompt.ChoosePlayerCounterRemoval {} -> Response.ChosePlayerCounterRemoval answer
  Prompt.ChooseVote {} -> Response.ChoseVote answer
  Prompt.ChoosePaidEnergy {} -> Response.ChosePaidEnergy answer
  Prompt.ChooseNumber {} -> Response.ChoseNumber answer
  Prompt.ChooseReadAheadChapter {} -> Response.ChoseReadAheadChapter answer
  Prompt.ChooseDamageSource {} -> Response.ChoseDamageSource answer
  Prompt.ChooseDelayedTriggerEvent {} -> Response.ChoseDelayedTriggerEvent answer
  Prompt.ChooseTurnEffect {} -> Response.ChoseTurnEffect answer
  Prompt.ChooseTriggeredAbility {} -> Response.ChoseTriggeredAbility answer
  Prompt.ChooseActivatedAbility {} -> Response.ChoseActivatedAbility answer
  Prompt.ChooseCounterKind _ _ for _ -> case for of
    CounterKindFor.MovedBetween _ _ -> Response.ChoseMovedCounter answer
    CounterKindFor.EnteringWith _ -> Response.ChoseEntryCounter answer
    CounterKindFor.AnotherOn _ -> Response.ChoseAnotherCounter answer
    CounterKindFor.AnotherOnPlayer _ -> Response.ChoseAnotherPlayerCounter answer
    CounterKindFor.PlacedOn _ -> Response.ChosePlacedCounter answer
    CounterKindFor.CopiedBy _ -> Response.ChoseCopiedCounter answer
    CounterKindFor.NamedFor _ -> Response.ChoseNamedCounter answer
  Prompt.ChooseMovedCounters {} -> Response.ChoseMovedCounters answer
  Prompt.ChooseStoredRerolls {} -> Response.ChoseStoredRerolls answer
  Prompt.ChooseMovedCountersAtLeastOne {} -> Response.ChoseMovedCountersAtLeastOne answer
  Prompt.ChooseDistributedMovedCounters _ _ _ spread _ _ -> Response.ChoseDistributedMovedCounters spread answer
  Prompt.ChooseCounterOrNone _ _ off _ _ -> maybe Response.ChosePlacedCounterOrNone (const Response.ChoseMovedCounterOrNone) off answer
  Prompt.ChooseCardInGraveyard {} -> Response.ChoseCardInGraveyard answer
  Prompt.ChooseCardInHand {} -> Response.ChoseCardInHand answer
  Prompt.ChooseCardFromAmong {} -> Response.ChoseCardFromAmong answer
  Prompt.ChooseAnyNumber _ _ _ purpose _ _ _ -> anyNumberResponse purpose answer
  Prompt.ChooseDungeon {} -> Response.ChoseDungeon answer
  Prompt.ChooseSticker {} -> Response.ChoseSticker answer
  Prompt.ChooseStickerOrNone {} -> Response.ChoseStickerOrNone answer
  Prompt.ChooseNamePosition {} -> Response.ChoseNamePosition answer
  Prompt.ChooseHostAbility {} -> Response.ChoseHostAbility answer
  Prompt.ChooseCompanion {} -> Response.ChoseCompanion answer
  Prompt.ChooseFromOutsideTheGame {} -> Response.ChoseFromOutsideTheGame answer
  Prompt.ChooseRoom {} -> Response.ChoseRoom answer
  Prompt.ChooseHalf {} -> Response.ChoseHalf answer
  Prompt.ChooseLegend {} -> Response.ChoseLegend answer
  Prompt.DeclareAttackers {} -> Response.DeclaredAttackers answer
  Prompt.ChooseAttackTarget {} -> Response.ChoseAttackTarget answer
  Prompt.DeclareBands {} -> Response.DeclaredBands answer
  Prompt.ChooseExert {} -> Response.ChoseExert answer
  Prompt.DeclareBlockers {} -> Response.DeclaredBlockers answer
  Prompt.DividePiles {} -> Response.DividedPiles answer
  Prompt.AssignCombatDamage {} -> Response.AssignedCombatDamage answer
  Prompt.ChooseTargets {} -> Response.ChoseTargets answer
  Prompt.AnnounceTargets {} -> Response.AnnouncedTargets answer
  Prompt.ChooseWordSwap {} -> Response.ChoseWordSwap answer
  Prompt.ChooseSearchZones {} -> Response.ChoseSearchZones answer
  Prompt.Search {} -> Response.Searched answer
  Prompt.CastWhileSearching {} -> Response.CastWhileSearched answer
  Prompt.ActivateWhileSearching {} -> Response.ActivatedWhileSearching answer
  Prompt.ChooseX {} -> Response.ChoseX answer
  Prompt.ChooseMutateSide {} -> Response.ChoseMutateSide answer
  Prompt.ChooseSide {} -> Response.ChoseSide answer
  Prompt.ChooseForage {} -> Response.ChoseForage answer
  Prompt.ChooseLearn {} -> Response.ChoseLearn answer
  Prompt.ChooseClash {} -> Response.ChoseClash answer
  Prompt.ChooseTimeTravel {} -> Response.ChoseTimeTravel answer
  Prompt.ChooseEntwine {} -> Response.AnnouncedEntwine answer
  Prompt.ChooseKicker {} -> Response.AnnouncedKicker answer
  Prompt.ChooseBuyback {} -> Response.AnnouncedBuyback answer
  Prompt.ChooseSplice {} -> Response.AnnouncedSplice answer
  Prompt.ChooseAssistant {} -> Response.ChoseAssistant answer
  Prompt.ChooseAssistAmount {} -> Response.ChoseAssistAmount answer
  Prompt.ReturnCommander {} -> Response.ReturnedCommander answer
  Prompt.ChooseCommandZoneOfferFirst {} -> Response.ChoseCommandZoneOfferFirst answer
  Prompt.ChooseLibraryEnd {} -> Response.ChoseLibraryEnd answer
  Prompt.ArrangeLibraryArrivals {} -> Response.ArrangedLibraryArrivals answer
  Prompt.ArrangeLibraryCards {} -> Response.ArrangedLibraryCards answer
  Prompt.ArrangeHandCards {} -> Response.ArrangedHandCards answer
  Prompt.ArrangeGraveyardCards {} -> Response.ArrangedGraveyardCards answer
  Prompt.ChooseModes {} -> Response.ChoseModes answer
  Prompt.ChooseCopyTarget {} -> Response.ChoseCopyTarget answer
  Prompt.ChooseEntryOption {} -> Response.ChoseEntryOption answer
  Prompt.ChooseRiot {} -> Response.ChoseRiot answer
  Prompt.ChooseUnleash {} -> Response.ChoseUnleash answer
  Prompt.ChooseTribute {} -> Response.ChoseTribute answer
  Prompt.ChooseDredge {} -> Response.ChoseDredge answer
  Prompt.ChooseLandOrNonland {} -> Response.ChoseLandOrNonland answer
  Prompt.ChooseRedirect {} -> Response.ChoseRedirect answer
  Prompt.ChooseCombatDamageOption {} -> Response.ChoseCombatDamageOption answer
  Prompt.ChooseCombatDamageMeasure {} -> Response.ChoseCombatDamageMeasure answer
  Prompt.ChooseSubstitute {} -> Response.ChoseSubstitute answer
  Prompt.ChoosePayLifeOnEntry {} -> Response.ChosePayLifeOnEntry answer
  Prompt.ChoosePutExiledOnEntry {} -> Response.ChosePutExiledOnEntry answer
  Prompt.ChooseRevealOnEntry {} -> Response.ChoseRevealOnEntry answer
  Prompt.ChooseEnlist {} -> Response.ChoseEnlist answer
  Prompt.ChooseEncode {} -> Response.ChoseEncode answer
  Prompt.ChooseRerolledDie {} -> Response.ChoseRerolledDie answer
  Prompt.ChooseColor {} -> Response.ChoseColor answer
  Prompt.ChooseDesignation {} -> Response.ChoseDesignation answer
  Prompt.ChooseManaType {} -> Response.ChoseManaType answer
  Prompt.ChooseCardType {} -> Response.ChoseCardType answer
  Prompt.ChooseKeyword {} -> Response.ChoseKeyword answer
  Prompt.ChooseCardName {} -> Response.ChoseCardName answer
  Prompt.NameToken {} -> Response.NamedToken answer
  Prompt.ChooseGuess {} -> Response.ChoseGuess answer
  Prompt.ChooseOpponent {} -> Response.ChoseOpponent answer
  Prompt.ChooseProtector {} -> Response.ChoseProtector answer
  Prompt.ChoosePlayer {} -> Response.ChosePlayer answer
  Prompt.ChooseActivePlayer {} -> Response.ChoseActivePlayer answer
  Prompt.ChooseSubtype {} -> Response.ChoseSubtype answer
  Prompt.ChooseParity {} -> Response.ChoseParity answer
  Prompt.ChooseWord {} -> Response.ChoseWord answer
  Prompt.OrderTriggers {} -> Response.OrderedTriggers answer
  Prompt.AllocateDamage {} -> Response.AllocatedDamage answer
  Prompt.OrderCostComponents {} -> Response.OrderedCostComponents answer
  Prompt.OrderComponentCards {} -> Response.OrderedComponentCards answer
  Prompt.ChooseStickerKeeper {} -> Response.ChoseStickerKeeper answer
  Prompt.ChooseTokenKind {} -> Response.ChoseTokenKind answer
  Prompt.OrderForEach {} -> Response.OrderedForEach answer
  Prompt.ChooseLoopMembers {} -> Response.ChoseLoopMembers answer
  Prompt.ChoosePile {} -> Response.ChosePile answer
  Prompt.ChooseRepeat {} -> Response.ChoseRepeat answer
  Prompt.ChoosePreventionRider {} -> Response.ChosePreventionRider answer
  Prompt.ChoosePrevention {} -> Response.ChosePrevention answer
  Prompt.OrderTimestamps {} -> Response.OrderedTimestamps answer
  Prompt.OrderActivations {} -> Response.OrderedActivations answer
  Prompt.OrderEntries {} -> Response.OrderedEntries answer
  Prompt.ChooseReplacement {} -> Response.ChoseReplacement answer
  Prompt.ChooseSacrifices {} -> Response.ChoseSacrifices answer
  Prompt.ChooseExilesFromGraveyard {} -> Response.ChoseExilesFromGraveyard answer
  Prompt.ChooseExilesTotalling {} -> Response.ChoseExilesFromGraveyard answer
  Prompt.ChooseMaterials {} -> Response.ChoseMaterials answer
  Prompt.ChoosePermanent {} -> Response.ChosePermanent answer
  Prompt.ChooseForTotalPower _ _ _ act _ _ -> case act of
    TotalPowerAct.Tap -> Response.ChoseTaps answer
    TotalPowerAct.Sacrifice -> Response.ChoseSacrifices answer
  Prompt.ChooseTaps {} -> Response.ChoseTaps answer
  Prompt.ChooseReturns {} -> Response.ChoseReturns answer
  Prompt.ChooseExiles {} -> Response.ChoseExiles answer
  Prompt.ChooseAttachment {} -> Response.ChoseAttachment answer
  Prompt.ChooseTurnUpAttachment {} -> Response.ChoseTurnUpAttachment answer
  Prompt.ChooseCost {} -> Response.ChoseCost answer
  Prompt.ChoosePlayPermission {} -> Response.ChosePlayPermission answer
  Prompt.ChooseHeldPermission {} -> Response.ChoseHeldPermission answer
  Prompt.KeepHand {} -> Response.KeptHand answer
  Prompt.DeclareMulligan {} -> Response.DeclaredMulligan answer
  Prompt.Bottom {} -> Response.PutOnBottom answer
  Prompt.MulliganAction {} -> Response.TookMulliganAction answer
  Prompt.OpeningHandAction {} -> Response.TookOpeningHandAction answer
  Prompt.DeckAction {} -> Response.TookDeckAction answer
  Prompt.ChooseOptional {} -> Response.ChoseOptional answer
  Prompt.ChooseClause {} -> Response.ChoseClause answer
  Prompt.OfferedCast {} -> Response.ChoseOfferedCast answer
  Prompt.OfferedTokenCopy {} -> Response.ChoseOfferedTokenCopy answer
  Prompt.ChooseOfferedCastSpell {} -> Response.ChoseOfferedCastSpell answer
  Prompt.OfferedMiracleReveal {} -> Response.ChoseMiracleReveal answer
  Prompt.OfferedExtra {} -> Response.ChoseExtra answer
  Prompt.ChooseToPay {} -> Response.ChoseToPay answer
  Prompt.AnnouncePhyrexianPayment {} -> Response.AnnouncedPhyrexianPayment answer
  Prompt.AnnounceHybridPayment {} -> Response.AnnouncedHybridPayment answer
  Prompt.AnnounceHybridHalf {} -> Response.AnnouncedHybridHalf answer
  Prompt.ChooseHybridHalf {} -> Response.ChoseHybridHalf answer
  Prompt.ChooseReducedCost {} -> Response.ChoseReducedCost answer

-- The inverse of 'encode'. Nothing when the logged response does not match the
-- prompt the engine is actually asking (a stale or foreign transcript).
--
-- The non-matching branches are a wildcard, since writing every (Prompt,
-- Response) pair is quadratic. Exhaustiveness on Prompt still protects us.
decode :: Prompt.Prompt r -> Response.Response -> Maybe r
decode p response = case p of
  Prompt.Shuffle _ -> case response of
    Response.Shuffled ids -> Just ids
    _ -> Nothing
  Prompt.RandomFirstPlayer _ -> case response of
    Response.DeterminedFirstPlayer pid -> Just pid
    _ -> Nothing
  Prompt.RandomObject _ -> case response of
    Response.SelectedAtRandom oid -> Just oid
    _ -> Nothing
  Prompt.RandomStickerSheet _ -> case response of
    Response.SelectedStickerSheetAtRandom n -> Just n
    _ -> Nothing
  Prompt.RandomCard _ -> case response of
    Response.SelectedCardAtRandom name -> Just name
    _ -> Nothing
  Prompt.ChooseConjuredCard {} -> case response of
    Response.ChoseConjuredCard name -> Just name
    _ -> Nothing
  Prompt.RandomPlayer _ -> case response of
    Response.SelectedPlayerAtRandom pid -> Just pid
    _ -> Nothing
  Prompt.RandomTarget _ -> case response of
    Response.SelectedTargetAtRandom recipient -> Just recipient
    _ -> Nothing
  Prompt.RandomClause _ -> case response of
    Response.SelectedClauseAtRandom cIdx -> Just cIdx
    _ -> Nothing
  Prompt.RollDie _ -> case response of
    Response.RolledDie n -> Just n
    _ -> Nothing
  Prompt.RandomNumber {} -> case response of
    Response.PickedRandomNumber n -> Just n
    _ -> Nothing
  Prompt.LookUpCard _ -> case response of
    Response.LookedUpCard card -> Just card
    _ -> Nothing
  Prompt.ReferenceCards {} -> case response of
    Response.ReferenceCardNames names -> Just names
    _ -> Nothing
  Prompt.ReferenceNames _ _ -> case response of
    Response.ReferenceCardNames names -> Just names
    _ -> Nothing
  Prompt.ReferencePrinted _ -> case response of
    Response.PrintedInTable known -> Just known
    _ -> Nothing
  Prompt.ChooseDieResult {} -> case response of
    Response.ChoseDieResult n -> Just n
    _ -> Nothing
  Prompt.Rethrow {} -> case response of
    Response.ChoseRethrow d -> Just d
    _ -> Nothing
  Prompt.RerollDice {} -> case response of
    Response.ChoseRerolledDice d -> Just d
    _ -> Nothing
  Prompt.AdjustDieRoll {} -> case response of
    Response.ChoseRollAdjustment d -> Just d
    _ -> Nothing
  Prompt.SwapDieRoll {} -> case response of
    Response.ChoseRollSwap d -> Just d
    _ -> Nothing
  Prompt.ChooseRollModifier {} -> case response of
    Response.ChoseRollModifier n -> Just n
    _ -> Nothing
  Prompt.FlipCoin -> case response of
    Response.FlippedCoin face -> Just face
    _ -> Nothing
  Prompt.CallCoin {} -> case response of
    Response.CalledCoin face -> Just face
    _ -> Nothing
  Prompt.ChooseCoinResult {} -> case response of
    Response.ChoseCoinResult face -> Just face
    _ -> Nothing
  Prompt.ChooseAction {} -> case response of
    Response.ChoseAction action -> Just action
    _ -> Nothing
  Prompt.Concede _ -> case response of
    Response.Conceded concession -> Just concession
    _ -> Nothing
  Prompt.ProposeShortcut {} -> case response of
    Response.ProposedShortcut proposed -> Just proposed
    _ -> Nothing
  Prompt.ReviewShortcut {} -> case response of
    Response.ReviewedShortcut reviewed -> Just reviewed
    _ -> Nothing
  Prompt.ChooseTurnMarker {} -> case response of
    Response.ChoseTurnMarker marker -> Just marker
    _ -> Nothing
  Prompt.ChooseDiscard {} -> case response of
    Response.ChoseDiscard ids -> Just ids
    _ -> Nothing
  Prompt.ChooseScry {} -> case response of
    Response.ChoseScry split -> Just split
    _ -> Nothing
  Prompt.ChooseSurveil {} -> case response of
    Response.ChoseSurveil split -> Just split
    _ -> Nothing
  Prompt.ChooseFateseal {} -> case response of
    Response.ChoseFateseal split -> Just split
    _ -> Nothing
  Prompt.ChooseExplore {} -> case response of
    Response.ChoseExplore d -> Just d
    _ -> Nothing
  Prompt.ChooseDefender {} -> case response of
    Response.ChoseDefender pid -> Just pid
    _ -> Nothing
  Prompt.ChooseManaSource {} -> case response of
    Response.ChoseManaSource oid -> Just oid
    _ -> Nothing
  Prompt.ChooseExtraManaSource {} -> case response of
    Response.ChoseExtraManaSource oid -> Just oid
    _ -> Nothing
  Prompt.ReverseManaAbilities {} -> case response of
    Response.ReversedManaAbilities d -> Just d
    _ -> Nothing
  Prompt.PayLifeForMana {} -> case response of
    Response.PaidLifeForMana d -> Just d
    _ -> Nothing
  Prompt.ChooseManaToSpend {} -> case response of
    Response.ChoseManaToSpend unit -> Just unit
    _ -> Nothing
  Prompt.ChooseManaSpentOnX {} -> case response of
    Response.ChoseManaSpentOnX mana -> Just mana
    _ -> Nothing
  Prompt.ChooseManaYield {} -> case response of
    Response.ChoseManaYield mana -> Just mana
    _ -> Nothing
  Prompt.ChooseProliferate {} -> case response of
    Response.ChoseProliferation chosen -> Just chosen
    _ -> Nothing
  Prompt.ChooseRedistribution {} -> case response of
    Response.ChoseRedistribution assignment -> Just assignment
    _ -> Nothing
  Prompt.ChooseRingBearer {} -> case response of
    Response.ChoseRingBearer oid -> Just oid
    _ -> Nothing
  Prompt.ChooseBolster {} -> case response of
    Response.ChoseBolster oid -> Just oid
    _ -> Nothing
  Prompt.ChooseAmass {} -> case response of
    Response.ChoseAmass oid -> Just oid
    _ -> Nothing
  Prompt.ChooseBlight {} -> case response of
    Response.ChoseBlight oid -> Just oid
    _ -> Nothing
  Prompt.ChooseBehold {} -> case response of
    Response.ChoseBehold oid -> Just oid
    _ -> Nothing
  Prompt.ChooseCounterRemoval {} -> case response of
    Response.ChoseCounterRemoval oid -> Just oid
    _ -> Nothing
  Prompt.ChooseCounterRemovalAmong {} -> case response of
    Response.ChoseCounterRemovalAmong division -> Just division
    _ -> Nothing
  Prompt.ChooseCounterRemovalAtLeast {} -> case response of
    Response.ChoseCounterRemovalAtLeast division -> Just division
    _ -> Nothing
  Prompt.ChooseCounterRemovalUpTo {} -> case response of
    Response.ChoseCounterRemovalUpTo division -> Just division
    _ -> Nothing
  Prompt.ChooseDistribution {} -> case response of
    Response.ChoseDistribution division -> Just division
    _ -> Nothing
  Prompt.ChooseDivision {} -> case response of
    Response.ChoseDivision division -> Just division
    _ -> Nothing
  Prompt.ChooseMixedCounterRemoval {} -> case response of
    Response.ChoseMixedCounterRemoval division -> Just division
    _ -> Nothing
  Prompt.ChoosePlayerCounterRemoval {} -> case response of
    Response.ChosePlayerCounterRemoval division -> Just division
    _ -> Nothing
  Prompt.ChooseVote {} -> case response of
    Response.ChoseVote choice -> Just choice
    _ -> Nothing
  Prompt.ChoosePaidEnergy {} -> case response of
    Response.ChosePaidEnergy n -> Just n
    _ -> Nothing
  Prompt.ChooseReadAheadChapter {} -> case response of
    Response.ChoseReadAheadChapter n -> Just n
    _ -> Nothing
  Prompt.ChooseDamageSource {} -> case response of
    Response.ChoseDamageSource oid -> Just oid
    _ -> Nothing
  Prompt.ChooseDelayedTriggerEvent {} -> case response of
    Response.ChoseDelayedTriggerEvent n -> Just n
    _ -> Nothing
  Prompt.ChooseTurnEffect {} -> case response of
    Response.ChoseTurnEffect n -> Just n
    _ -> Nothing
  Prompt.ChooseTriggeredAbility {} -> case response of
    Response.ChoseTriggeredAbility n -> Just n
    _ -> Nothing
  Prompt.ChooseActivatedAbility {} -> case response of
    Response.ChoseActivatedAbility n -> Just n
    _ -> Nothing
  Prompt.ChooseCounterKind _ _ for _ -> case (for, response) of
    (CounterKindFor.MovedBetween _ _, Response.ChoseMovedCounter kind) -> Just kind
    (CounterKindFor.EnteringWith _, Response.ChoseEntryCounter kind) -> Just kind
    (CounterKindFor.AnotherOn _, Response.ChoseAnotherCounter kind) -> Just kind
    (CounterKindFor.AnotherOnPlayer _, Response.ChoseAnotherPlayerCounter kind) -> Just kind
    (CounterKindFor.PlacedOn _, Response.ChosePlacedCounter kind) -> Just kind
    (CounterKindFor.CopiedBy _, Response.ChoseCopiedCounter kind) -> Just kind
    (CounterKindFor.NamedFor _, Response.ChoseNamedCounter kind) -> Just kind
    _ -> Nothing
  Prompt.ChooseMovedCounters {} -> case response of
    Response.ChoseMovedCounters counters -> Just counters
    _ -> Nothing
  Prompt.ChooseStoredRerolls {} -> case response of
    Response.ChoseStoredRerolls rerolled -> Just rerolled
    _ -> Nothing
  Prompt.ChooseMovedCountersAtLeastOne {} -> case response of
    Response.ChoseMovedCountersAtLeastOne counters -> Just counters
    _ -> Nothing
  Prompt.ChooseDistributedMovedCounters _ _ _ spread _ _ -> case response of
    Response.ChoseDistributedMovedCounters recorded counters | recorded == spread -> Just counters
    _ -> Nothing
  Prompt.ChooseCounterOrNone _ _ off _ _ -> case (off, response) of
    (Just _, Response.ChoseMovedCounterOrNone kind) -> Just kind
    (Nothing, Response.ChosePlacedCounterOrNone kind) -> Just kind
    _ -> Nothing
  Prompt.ChooseCardInGraveyard {} -> case response of
    Response.ChoseCardInGraveyard oid -> Just oid
    _ -> Nothing
  Prompt.ChooseCardInHand {} -> case response of
    Response.ChoseCardInHand oid -> Just oid
    _ -> Nothing
  Prompt.ChooseCardFromAmong {} -> case response of
    Response.ChoseCardFromAmong oid -> Just oid
    _ -> Nothing
  Prompt.ChooseAnyNumber _ _ _ purpose _ _ _ -> case (purpose, response) of
    (AnyNumberOf.Permanents, Response.ChoseAnyNumberOfPermanents ids) -> Just ids
    (AnyNumberOf.CardsFromAmong, Response.ChoseCardsFromAmong ids) -> Just ids
    (AnyNumberOf.CardsInHand, Response.ChoseCardsInHand ids) -> Just ids
    (AnyNumberOf.CardsInGraveyards, Response.ChoseCardsInGraveyards ids) -> Just ids
    (AnyNumberOf.ToSacrifice, Response.ChoseSacrifices ids) -> Just ids
    (AnyNumberOf.ToReveal, Response.ChoseReveals ids) -> Just ids
    (AnyNumberOf.ToExile, Response.ChoseExilesFromGraveyard ids) -> Just ids
    (AnyNumberOf.ToDiscard, Response.ChoseAnyNumberToDiscard ids) -> Just ids
    (AnyNumberOf.ToCrank, Response.ChoseCranks ids) -> Just ids
    (AnyNumberOf.IntoPile, Response.ChosePileSplit ids) -> Just ids
    (AnyNumberOf.ToUntap, Response.ChoseUntaps ids) -> Just ids
    (AnyNumberOf.ToTap, Response.ChoseTaps ids) -> Just ids
    _ -> Nothing
  Prompt.ChooseDungeon {} -> case response of
    Response.ChoseDungeon printingId -> Just printingId
    _ -> Nothing
  Prompt.ChooseStickerOrNone {} -> case response of
    Response.ChoseStickerOrNone ref -> Just ref
    _ -> Nothing
  Prompt.ChooseSticker {} -> case response of
    Response.ChoseSticker ref -> Just ref
    _ -> Nothing
  Prompt.ChooseNamePosition {} -> case response of
    Response.ChoseNamePosition n -> Just n
    _ -> Nothing
  Prompt.ChooseHostAbility {} -> case response of
    Response.ChoseHostAbility n -> Just n
    _ -> Nothing
  Prompt.ChooseCompanion {} -> case response of
    Response.ChoseCompanion printingId -> Just printingId
    _ -> Nothing
  Prompt.ChooseFromOutsideTheGame {} -> case response of
    Response.ChoseFromOutsideTheGame outsideCards -> Just outsideCards
    _ -> Nothing
  Prompt.ChooseRoom {} -> case response of
    Response.ChoseRoom room -> Just room
    _ -> Nothing
  Prompt.ChooseHalf {} -> case response of
    Response.ChoseHalf half -> Just half
    _ -> Nothing
  Prompt.ChooseLegend {} -> case response of
    Response.ChoseLegend oid -> Just oid
    _ -> Nothing
  Prompt.DeclareAttackers {} -> case response of
    Response.DeclaredAttackers ids -> Just ids
    _ -> Nothing
  Prompt.ChooseAttackTarget {} -> case response of
    Response.ChoseAttackTarget target -> Just target
    _ -> Nothing
  Prompt.DeclareBands {} -> case response of
    Response.DeclaredBands bands -> Just bands
    _ -> Nothing
  Prompt.DividePiles {} -> case response of
    Response.DividedPiles piles -> Just piles
    _ -> Nothing
  Prompt.ChooseExert {} -> case response of
    Response.ChoseExert d -> Just d
    _ -> Nothing
  Prompt.DeclareBlockers {} -> case response of
    Response.DeclaredBlockers assignment -> Just assignment
    _ -> Nothing
  Prompt.AssignCombatDamage {} -> case response of
    Response.AssignedCombatDamage assignment -> Just assignment
    _ -> Nothing
  Prompt.ChooseTargets {} -> case response of
    Response.ChoseTargets chosen -> Just chosen
    _ -> Nothing
  Prompt.AnnounceTargets {} -> case response of
    Response.AnnouncedTargets announced -> Just announced
    _ -> Nothing
  Prompt.ChooseWordSwap {} -> case response of
    Response.ChoseWordSwap pair -> Just pair
    _ -> Nothing
  Prompt.ChooseSearchZones {} -> case response of
    Response.ChoseSearchZones zones -> Just zones
    _ -> Nothing
  Prompt.Search {} -> case response of
    Response.Searched found -> Just found
    _ -> Nothing
  Prompt.ActivateWhileSearching {} -> case response of
    Response.ActivatedWhileSearching found -> Just found
    _ -> Nothing
  Prompt.CastWhileSearching {} -> case response of
    Response.CastWhileSearched found -> Just found
    _ -> Nothing
  Prompt.ChooseX {} -> case response of
    Response.ChoseX n -> Just n
    _ -> Nothing
  Prompt.ChooseModes {} -> case response of
    Response.ChoseModes modes -> Just modes
    _ -> Nothing
  Prompt.ChooseCopyTarget {} -> case response of
    Response.ChoseCopyTarget m -> Just m
    _ -> Nothing
  Prompt.ChooseEntryOption {} -> case response of
    Response.ChoseEntryOption n -> Just n
    _ -> Nothing
  Prompt.ChooseRiot {} -> case response of
    Response.ChoseRiot d -> Just d
    _ -> Nothing
  Prompt.ChooseUnleash {} -> case response of
    Response.ChoseUnleash d -> Just d
    _ -> Nothing
  Prompt.ChooseTribute {} -> case response of
    Response.ChoseTribute d -> Just d
    _ -> Nothing
  Prompt.ChooseDredge {} -> case response of
    Response.ChoseDredge d -> Just d
    _ -> Nothing
  Prompt.ChooseLandOrNonland {} -> case response of
    Response.ChoseLandOrNonland kind -> Just kind
    _ -> Nothing
  Prompt.ChooseRedirect {} -> case response of
    Response.ChoseRedirect d -> Just d
    _ -> Nothing
  Prompt.ChooseCombatDamageOption {} -> case response of
    Response.ChoseCombatDamageOption d -> Just d
    _ -> Nothing
  Prompt.ChooseCombatDamageMeasure {} -> case response of
    Response.ChoseCombatDamageMeasure measure -> Just measure
    _ -> Nothing
  Prompt.ChooseSubstitute {} -> case response of
    Response.ChoseSubstitute d -> Just d
    _ -> Nothing
  Prompt.ChoosePayLifeOnEntry {} -> case response of
    Response.ChosePayLifeOnEntry d -> Just d
    _ -> Nothing
  Prompt.ChoosePutExiledOnEntry {} -> case response of
    Response.ChosePutExiledOnEntry d -> Just d
    _ -> Nothing
  Prompt.ChooseRevealOnEntry {} -> case response of
    Response.ChoseRevealOnEntry m -> Just m
    _ -> Nothing
  Prompt.ChooseEnlist {} -> case response of
    Response.ChoseEnlist m -> Just m
    _ -> Nothing
  Prompt.ChooseEncode {} -> case response of
    Response.ChoseEncode m -> Just m
    _ -> Nothing
  Prompt.ChooseRerolledDie {} -> case response of
    Response.ChoseRerolledDie m -> Just m
    _ -> Nothing
  Prompt.ChooseColor {} -> case response of
    Response.ChoseColor c -> Just c
    _ -> Nothing
  Prompt.ChooseDesignation {} -> case response of
    Response.ChoseDesignation d -> Just d
    _ -> Nothing
  Prompt.ChooseManaType {} -> case response of
    Response.ChoseManaType t -> Just t
    _ -> Nothing
  Prompt.ChooseCardType {} -> case response of
    Response.ChoseCardType t -> Just t
    _ -> Nothing
  Prompt.ChooseKeyword {} -> case response of
    Response.ChoseKeyword k -> Just k
    _ -> Nothing
  Prompt.ChooseCardName {} -> case response of
    Response.ChoseCardName n -> Just n
    _ -> Nothing
  Prompt.NameToken {} -> case response of
    Response.NamedToken n -> Just n
    _ -> Nothing
  Prompt.ChooseGuess {} -> case response of
    Response.ChoseGuess answer -> Just answer
    _ -> Nothing
  Prompt.ChooseOpponent {} -> case response of
    Response.ChoseOpponent pid -> Just pid
    _ -> Nothing
  Prompt.ChooseProtector {} -> case response of
    Response.ChoseProtector pid -> Just pid
    _ -> Nothing
  Prompt.ChoosePlayer {} -> case response of
    Response.ChosePlayer pid -> Just pid
    _ -> Nothing
  Prompt.ChooseActivePlayer {} -> case response of
    Response.ChoseActivePlayer pid -> Just pid
    _ -> Nothing
  Prompt.ChooseSubtype {} -> case response of
    Response.ChoseSubtype t -> Just t
    _ -> Nothing
  Prompt.ChooseParity {} -> case response of
    Response.ChoseParity parity -> Just parity
    _ -> Nothing
  Prompt.ChooseWord {} -> case response of
    Response.ChoseWord word -> Just word
    _ -> Nothing
  Prompt.OrderTriggers {} -> case response of
    Response.OrderedTriggers order -> Just order
    _ -> Nothing
  Prompt.AllocateDamage {} -> case response of
    Response.AllocatedDamage allocation -> Just allocation
    _ -> Nothing
  Prompt.OrderCostComponents {} -> case response of
    Response.OrderedCostComponents order -> Just order
    _ -> Nothing
  Prompt.OrderComponentCards {} -> case response of
    Response.OrderedComponentCards order -> Just order
    _ -> Nothing
  Prompt.ChooseStickerKeeper {} -> case response of
    Response.ChoseStickerKeeper index -> Just index
    _ -> Nothing
  Prompt.ChooseTokenKind {} -> case response of
    Response.ChoseTokenKind index -> Just index
    _ -> Nothing
  Prompt.OrderForEach {} -> case response of
    Response.OrderedForEach order -> Just order
    _ -> Nothing
  Prompt.ChooseLoopMembers {} -> case response of
    Response.ChoseLoopMembers members -> Just members
    _ -> Nothing
  Prompt.ChoosePile {} -> case response of
    Response.ChosePile pile -> Just pile
    _ -> Nothing
  Prompt.ChooseRepeat {} -> case response of
    Response.ChoseRepeat d -> Just d
    _ -> Nothing
  Prompt.ChoosePreventionRider {} -> case response of
    Response.ChosePreventionRider d -> Just d
    _ -> Nothing
  Prompt.ChoosePrevention {} -> case response of
    Response.ChosePrevention d -> Just d
    _ -> Nothing
  Prompt.ChooseNumber {} -> case response of
    Response.ChoseNumber n -> Just n
    _ -> Nothing
  Prompt.OrderTimestamps {} -> case response of
    Response.OrderedTimestamps order -> Just order
    _ -> Nothing
  Prompt.OrderActivations {} -> case response of
    Response.OrderedActivations order -> Just order
    _ -> Nothing
  Prompt.OrderEntries {} -> case response of
    Response.OrderedEntries order -> Just order
    _ -> Nothing
  Prompt.ChooseReplacement {} -> case response of
    Response.ChoseReplacement n -> Just n
    _ -> Nothing
  Prompt.ChooseSacrifices {} -> case response of
    Response.ChoseSacrifices ids -> Just ids
    _ -> Nothing
  Prompt.ChooseExilesFromGraveyard {} -> case response of
    Response.ChoseExilesFromGraveyard ids -> Just ids
    _ -> Nothing
  Prompt.ChooseExilesTotalling {} -> case response of
    Response.ChoseExilesFromGraveyard ids -> Just ids
    _ -> Nothing
  Prompt.ChooseMaterials {} -> case response of
    Response.ChoseMaterials ids -> Just ids
    _ -> Nothing
  Prompt.ChoosePermanent {} -> case response of
    Response.ChosePermanent oid -> Just oid
    _ -> Nothing
  Prompt.ChooseForTotalPower _ _ _ act _ _ -> case (act, response) of
    (TotalPowerAct.Tap, Response.ChoseTaps ids) -> Just ids
    (TotalPowerAct.Sacrifice, Response.ChoseSacrifices ids) -> Just ids
    _ -> Nothing
  Prompt.ChooseTaps {} -> case response of
    Response.ChoseTaps ids -> Just ids
    _ -> Nothing
  Prompt.ChooseReturns {} -> case response of
    Response.ChoseReturns ids -> Just ids
    _ -> Nothing
  Prompt.ChooseExiles {} -> case response of
    Response.ChoseExiles ids -> Just ids
    _ -> Nothing
  Prompt.ChooseAttachment {} -> case response of
    Response.ChoseAttachment oid -> Just oid
    _ -> Nothing
  Prompt.ChooseTurnUpAttachment {} -> case response of
    Response.ChoseTurnUpAttachment d -> Just d
    _ -> Nothing
  Prompt.ChooseCost {} -> case response of
    Response.ChoseCost cost -> Just cost
    _ -> Nothing
  Prompt.ChoosePlayPermission {} -> case response of
    Response.ChosePlayPermission permission -> Just permission
    _ -> Nothing
  Prompt.ChooseHeldPermission {} -> case response of
    Response.ChoseHeldPermission permission -> Just permission
    _ -> Nothing
  Prompt.KeepHand {} -> case response of
    Response.KeptHand index -> Just index
    _ -> Nothing
  Prompt.DeclareMulligan {} -> case response of
    Response.DeclaredMulligan decision -> Just decision
    _ -> Nothing
  Prompt.Bottom {} -> case response of
    Response.PutOnBottom ids -> Just ids
    _ -> Nothing
  Prompt.MulliganAction {} -> case response of
    Response.TookMulliganAction moid -> Just moid
    _ -> Nothing
  Prompt.OpeningHandAction {} -> case response of
    Response.TookOpeningHandAction moid -> Just moid
    _ -> Nothing
  Prompt.DeckAction {} -> case response of
    Response.TookDeckAction moid -> Just moid
    _ -> Nothing
  Prompt.ChooseOptional {} -> case response of
    Response.ChoseOptional decision -> Just decision
    _ -> Nothing
  Prompt.ChooseClause {} -> case response of
    Response.ChoseClause cIdx -> Just cIdx
    _ -> Nothing
  Prompt.OfferedCast {} -> case response of
    Response.ChoseOfferedCast decision -> Just decision
    _ -> Nothing
  Prompt.OfferedTokenCopy {} -> case response of
    Response.ChoseOfferedTokenCopy decision -> Just decision
    _ -> Nothing
  Prompt.ChooseOfferedCastSpell {} -> case response of
    Response.ChoseOfferedCastSpell picked -> Just picked
    _ -> Nothing
  Prompt.OfferedMiracleReveal {} -> case response of
    Response.ChoseMiracleReveal decision -> Just decision
    _ -> Nothing
  Prompt.OfferedExtra {} -> case response of
    Response.ChoseExtra decision -> Just decision
    _ -> Nothing
  Prompt.ChooseToPay {} -> case response of
    Response.ChoseToPay decision -> Just decision
    _ -> Nothing
  Prompt.AnnouncePhyrexianPayment {} -> case response of
    Response.AnnouncedPhyrexianPayment way -> Just way
    _ -> Nothing
  Prompt.AnnounceHybridPayment {} -> case response of
    Response.AnnouncedHybridPayment way -> Just way
    _ -> Nothing
  Prompt.AnnounceHybridHalf {} -> case response of
    Response.AnnouncedHybridHalf half -> Just half
    _ -> Nothing
  Prompt.ChooseHybridHalf {} -> case response of
    Response.ChoseHybridHalf half -> Just half
    _ -> Nothing
  Prompt.ChooseReducedCost {} -> case response of
    Response.ChoseReducedCost total_ -> Just total_
    _ -> Nothing
  Prompt.ChooseMutateSide {} -> case response of
    Response.ChoseMutateSide side -> Just side
    _ -> Nothing
  Prompt.ChooseSide {} -> case response of
    Response.ChoseSide side -> Just side
    _ -> Nothing
  Prompt.ChooseForage {} -> case response of
    Response.ChoseForage mode -> Just mode
    _ -> Nothing
  Prompt.ChooseLearn {} -> case response of
    Response.ChoseLearn mode -> Just mode
    _ -> Nothing
  Prompt.ChooseClash {} -> case response of
    Response.ChoseClash position -> Just position
    _ -> Nothing
  Prompt.ChooseTimeTravel {} -> case response of
    Response.ChoseTimeTravel chosen -> Just chosen
    _ -> Nothing
  Prompt.ChooseEntwine {} -> case response of
    Response.AnnouncedEntwine decision -> Just decision
    _ -> Nothing
  Prompt.ChooseKicker {} -> case response of
    Response.AnnouncedKicker decision -> Just decision
    _ -> Nothing
  Prompt.ChooseBuyback {} -> case response of
    Response.AnnouncedBuyback decision -> Just decision
    _ -> Nothing
  Prompt.ChooseSplice {} -> case response of
    Response.AnnouncedSplice cards -> Just cards
    _ -> Nothing
  Prompt.ChooseAssistant {} -> case response of
    Response.ChoseAssistant helper -> Just helper
    _ -> Nothing
  Prompt.ChooseAssistAmount {} -> case response of
    Response.ChoseAssistAmount amount -> Just amount
    _ -> Nothing
  Prompt.ReturnCommander {} -> case response of
    Response.ReturnedCommander decision -> Just decision
    _ -> Nothing
  Prompt.ChooseCommandZoneOfferFirst {} -> case response of
    Response.ChoseCommandZoneOfferFirst decision -> Just decision
    _ -> Nothing
  Prompt.ChooseLibraryEnd {} -> case response of
    Response.ChoseLibraryEnd position -> Just position
    _ -> Nothing
  Prompt.ArrangeLibraryArrivals {} -> case response of
    Response.ArrangedLibraryArrivals order -> Just order
    _ -> Nothing
  Prompt.ArrangeLibraryCards {} -> case response of
    Response.ArrangedLibraryCards order -> Just order
    _ -> Nothing
  Prompt.ArrangeHandCards {} -> case response of
    Response.ArrangedHandCards order -> Just order
    _ -> Nothing
  Prompt.ArrangeGraveyardCards {} -> case response of
    Response.ArrangedGraveyardCards arrangement -> Just arrangement
    _ -> Nothing

-- The answer used when the transcript is exhausted or does not match. Total, so
-- an over-short log degrades into a deterministic default rather than crashing.
--
-- Every arm below is a legal answer but ChooseCardName's, and most are the
-- LEAST EVENTFUL one, which never promises that the game plays out the same:
-- 'replay' reports the first prompt that reached this function
-- (Parun.Types.Desync), and a caller that ignores the report is reading a
-- different game's final state.
defaultAnswer :: Prompt.Prompt r -> r
defaultAnswer p = case p of
  Prompt.Shuffle ids -> ids
  -- CR 730.2.
  Prompt.RandomFirstPlayer order -> NonEmpty.head order
  -- The head is FIXED, as every random arm here is, so a spec asserting WHICH
  -- card randomness named must supply its own answerer
  -- (Parun.InvestigateSpec's "RandomReveal" group).
  Prompt.RandomObject candidates -> NonEmpty.head candidates
  Prompt.RandomStickerSheet slots -> NonEmpty.head slots
  Prompt.RandomPlayer candidates -> NonEmpty.head candidates
  Prompt.RandomTarget candidates -> NonEmpty.head candidates
  Prompt.RandomClause branches -> NonEmpty.head branches
  Prompt.RandomCard candidates -> NonEmpty.head candidates
  Prompt.ChooseConjuredCard _ _ candidates -> NonEmpty.head candidates
  -- CR 706.1a: in range for any N, even a malformed card's.
  Prompt.RollDie _ -> 1
  Prompt.RandomNumber low _ -> low
  -- A reference holding no such card: the engine then treats the name as it
  -- did before it could ask, known only through the cards the game holds.
  Prompt.LookUpCard _ -> Nothing
  -- A reference holding no such card, LookUpCard's answer: the conjure then
  -- conjures nothing.
  Prompt.ReferenceCards {} -> []
  -- A reference holding no such face: the name grant then reaches only the
  -- faces the game holds (Parun.Engine.Game.referenceFaces).
  Prompt.ReferenceNames _ _ -> []
  -- A table that knows none: none is chosen.
  Prompt.ReferencePrinted _ -> Map.empty
  -- CR 706.4: the first die rolled.
  Prompt.ChooseDieResult {} -> 0
  -- CR 706.2a's "may".
  Prompt.Rethrow {} -> OptionalDecision.Declines
  Prompt.RerollDice {} -> Set.empty
  Prompt.AdjustDieRoll {} -> Nothing
  Prompt.SwapDieRoll {} -> Nothing
  -- CR 706.2b.
  Prompt.ChooseRollModifier {} -> 0
  -- CR 705.1: neither side is the least eventful.
  Prompt.FlipCoin -> CoinFace.Heads
  -- CR 705.2's call always MATCHES the flip above: a transcript that lost its
  -- coin answers replays a won flip.
  Prompt.CallCoin {} -> CoinFace.Heads
  -- CR 705.1 / 614.1a: off the candidates, never a fixed face, which no coin may
  -- have landed on.
  Prompt.ChooseCoinResult _ _ candidates _ _ -> NonEmpty.head candidates
  Prompt.ChooseAction _ _ actions -> case actions of
    h : _ -> h
    [] -> Action.Pass
  -- CR 104.3a. NOT "least eventful", unlike the arms around it: a transcript
  -- whose Concede answer is lost replays to the OTHER winner (CR 104.2a).
  Prompt.Concede _ -> Concession.Continues
  -- CR 807.5b: the stack the scheduler reached, offered first.
  Prompt.ChooseTurnMarker _ _ markers -> NonEmpty.head markers
  Prompt.ProposeShortcut {} -> Nothing
  Prompt.ReviewShortcut {} -> Nothing
  Prompt.ChooseDiscard _ _ ids n _ -> List.genericTake n ids
  -- CR 701.22a: "any number" includes none.
  Prompt.ChooseScry _ _ looked -> ([], looked)
  -- CR 701.25a: "any number" includes none.
  Prompt.ChooseSurveil _ _ looked -> ([], looked)
  Prompt.ChooseFateseal _ _ _ looked -> ([], looked)
  -- CR 701.44a: declining moves nothing.
  Prompt.ChooseExplore {} -> OptionalDecision.Declines
  -- CR 507.1.
  Prompt.ChooseDefender _ _ candidates -> NonEmpty.head candidates
  -- The cost is still short, so CR 118.3c's refusal would fail the payment and
  -- reverse whatever proposed it: taking a source is the only answer that can
  -- still pay. The head, because the prompt carries no board, so this cannot
  -- tell a source that makes a colour the cost still wants from one that does
  -- not. A cost like {G}{U} taps every source sorted ahead of the wanted
  -- colour: legal, but wasteful. Parun.ManaSpec's nine-land case pins it.
  Prompt.ChooseManaSource _ _ _ candidates _ -> Just (NonEmpty.head candidates)
  -- The cost is already covered.
  Prompt.ChooseExtraManaSource {} -> Nothing
  -- CR 734.1: the half that leaves the board as the illegal action found it.
  Prompt.ReverseManaAbilities {} -> OptionalDecision.Exercises
  Prompt.PayLifeForMana {} -> OptionalDecision.Declines
  Prompt.ChooseManaYield _ _ _ candidates -> NonEmpty.head candidates
  Prompt.ChooseManaToSpend _ _ candidates -> NonEmpty.head candidates
  Prompt.ChooseManaSpentOnX _ _ _ candidates -> NonEmpty.head candidates
  -- CR 701.34a: "any number" includes none.
  Prompt.ChooseProliferate {} -> (Set.empty, Set.empty)
  Prompt.ChooseRedistribution {} -> Map.empty
  -- CR 701.54a.
  Prompt.ChooseRingBearer _ _ candidates -> NonEmpty.head candidates
  -- CR 701.39a.
  Prompt.ChooseBolster _ _ _ candidates -> NonEmpty.head candidates
  -- CR 701.47a.
  Prompt.ChooseAmass _ _ _ candidates -> NonEmpty.head candidates
  -- CR 701.68a.
  Prompt.ChooseBlight _ _ _ candidates -> NonEmpty.head candidates
  -- CR 701.4a.
  Prompt.ChooseBehold _ _ _ candidates -> NonEmpty.head candidates
  -- CR 118.1 as a cost.
  Prompt.ChooseCounterRemoval _ _ _ candidates -> NonEmpty.head candidates
  -- CR 118.1 as a cost: the counters come off the candidates in ascending
  -- order, each emptied before the next.
  Prompt.ChooseCounterRemovalAmong _ _ _ total offered -> Cost.fillInOrder total offered
  -- The same, at the floor: the fewest counters the cost allows.
  Prompt.ChooseCounterRemovalAtLeast _ _ _ least offered -> Cost.fillInOrder least offered
  -- Under a cap, removing nothing is an answer.
  Prompt.ChooseCounterRemovalUpTo {} -> Map.empty
  -- CR 608.2d: the whole total on the first candidate, a legal division.
  Prompt.ChooseDistribution _ _ _ _ total candidates -> Map.singleton (NonEmpty.head candidates) total
  -- CR 601.2d / 115.7f: Target.defaultDivision's, a legal division.
  Prompt.ChooseDivision _ _ _ dividing candidates -> Target.defaultDivision dividing candidates
  -- The same by permanent and kind, off the first permanent alone under a
  -- spread FromOne, whose offer holds only permanents carrying the count.
  Prompt.ChooseMixedCounterRemoval _ _ _ spread owed offered _ -> Cost.fillMixedInOrder spread owed offered
  Prompt.ChoosePlayerCounterRemoval _ _ _ spread owed offered -> Cost.fillMixedInOrder spread owed offered
  -- CR 701.38a: every listed choice is a legal vote, and so is none where it
  -- is offered.
  Prompt.ChooseVote _ _ _ candidates abstain -> if abstain then Nothing else Just (NonEmpty.head candidates)
  -- CR 609.7a.
  Prompt.ChooseDamageSource _ _ _ candidates -> NonEmpty.head candidates
  -- CR 603.7b: the earliest, so an answerer that falls through to this cannot
  -- show that the choice was asked.
  Prompt.ChooseDelayedTriggerEvent {} -> 0
  -- CR 608.2d.
  Prompt.ChooseTurnEffect {} -> 0
  Prompt.ChooseTriggeredAbility {} -> 0
  Prompt.ChooseActivatedAbility {} -> 0
  -- CR 122.5 / 614.1c.
  Prompt.ChooseCounterKind _ _ _ candidates -> NonEmpty.head candidates
  -- CR 122.5: "any number" includes none.
  Prompt.ChooseMovedCounters {} -> Map.empty
  -- CR 706.8b's "any number" includes none: reroll nothing.
  Prompt.ChooseStoredRerolls {} -> Map.empty
  -- CR 122.5: "one or more" excludes none, so a single counter of the first kind
  -- offered.
  Prompt.ChooseMovedCountersAtLeastOne _ _ _ _ offered -> case Map.lookupMin offered of
    Nothing -> Map.empty
    Just (kind, _) -> Map.singleton kind 1
  -- CR 122.5: the least-eventful answer the spread allows. A batch the card
  -- settled goes whole onto the first recipient, which the engine repairs if
  -- that one refuses a kind.
  Prompt.ChooseDistributedMovedCounters _ _ _ spread offered candidates -> case spread of
    MoveSpread.AnyNumber -> Map.empty
    MoveSpread.AtLeastOne -> case Map.lookupMin offered of
      Nothing -> Map.empty
      Just (kind, _) -> Map.singleton (NonEmpty.head candidates) (Map.singleton kind 1)
    MoveSpread.Exactly -> Map.singleton (NonEmpty.head candidates) offered
    MoveSpread.OneKind n -> case Map.lookupMin offered of
      Nothing -> Map.empty
      Just (kind, held) -> Map.singleton (NonEmpty.head candidates) (Map.singleton kind (min n held))
    MoveSpread.UpToOne -> Map.empty
  -- CR 122.5: "up to one" includes none.
  Prompt.ChooseCounterOrNone {} -> Nothing
  -- CR 608.2d.
  Prompt.ChooseCardInGraveyard _ _ _ candidates _ -> NonEmpty.head candidates
  Prompt.ChooseCardInHand _ _ _ candidates -> NonEmpty.head candidates
  Prompt.ChooseCardFromAmong _ _ _ candidates -> NonEmpty.head candidates
  -- None for a discard: CR 107.1c admits zero, and discarding spends cards the
  -- fallback has no reason to give up. Otherwise the maximal subset (CR 608.2d,
  -- 614.1c, 702.38a).
  Prompt.ChooseAnyNumber _ _ _ AnyNumberOf.ToDiscard _ _ _ -> Set.empty
  Prompt.ChooseAnyNumber _ _ _ _ candidates atMost _ -> Set.fromList (maybe id (take . Natural.toIntSaturating) atMost candidates)
  -- CR 309.2a.
  Prompt.ChooseDungeon _ _ candidates -> NonEmpty.head candidates
  -- CR 123.3.
  Prompt.ChooseSticker _ _ _ candidates -> NonEmpty.head candidates
  Prompt.ChooseStickerOrNone {} -> Nothing
  -- CR 123.6b: the start of the name.
  Prompt.ChooseNamePosition _ _ _ positions -> NonEmpty.head positions
  Prompt.ChooseHostAbility _ _ _ places -> NonEmpty.head places
  -- CR 103.2b: revealing is optional.
  Prompt.ChooseCompanion {} -> Nothing
  -- CR 400.11c: the fewest it lets them bring; where that asks for more copies
  -- than the distinct offers name, Event.bringInto tops the answer up.
  Prompt.ChooseFromOutsideTheGame _ _ candidates atLeast _ -> List.genericTake atLeast (fmap fst (NonEmpty.toList candidates))
  -- CR 309.5a.
  Prompt.ChooseRoom _ _ _ candidates -> NonEmpty.head candidates
  -- CR 704.5j.
  Prompt.ChooseLegend _ _ _ candidates _ -> NonEmpty.head candidates
  -- Declining to ATTACK is not always legal (CR 508.1d). Still total:
  -- Combat.declareAttackers repairs an illegal declaration to
  -- Combat.forcedAttackDeclaration rather than dropping it.
  Prompt.DeclareAttackers {} -> []
  -- CR 508.1b: the defending player (Combat.attackTargets orders it first). The
  -- same value Combat.announceAttackTarget degrades an out-of-list answer to,
  -- which the two must agree on: neither path can observe the other.
  Prompt.ChooseAttackTarget _ _ _ options -> NonEmpty.head options
  -- CR 508.1g: exerting costs the attacker its next untap step.
  Prompt.ChooseExert {} -> OptionalDecision.Declines
  -- CR 508.1e: no bands.
  Prompt.DeclareBands {} -> []
  -- Declining to BLOCK is not always legal either (CR 509.1c), and stays total
  -- the same way, through Combat.forcedBlockDeclaration.
  Prompt.DeclareBlockers {} -> Map.empty
  -- CR 700.3d: every pile empty, so nothing blocks.
  Prompt.DividePiles {} -> []
  -- Must be a WELL FORMED division (Damage.wellFormedAssignment), or CR 510.1e
  -- asks again. All power onto the first recipient of the first gate -- a
  -- blocker, else the attacked planeswalker or battle, else the player --
  -- totals power and clears CR 702.19b-c's gates by never spilling past one.
  Prompt.AssignCombatDamage _ _ _ thresholds _ _ n ->
    let gate r = case r of
          Recipient.ToCreature _ -> 0 :: Int
          Recipient.ToPlaneswalker _ -> 1
          Recipient.ToBattle _ -> 1
          Recipient.ToPlayer _ -> 2
          Recipient.ToObject _ -> 3
          Recipient.ToPile _ -> 3
          Recipient.ToTracker _ -> 3
     in case List.sortOn gate (Map.keys thresholds) of
          r : _ -> Map.singleton r n
          [] -> Map.empty
  -- As many legal recipients per slot as the announced count asks for, chosen
  -- deterministically (the smallest ones). A slot with too few candidates is
  -- underfilled -- casting rejects that answer.
  Prompt.ChooseTargets _ _ _ sets -> fmap (\(n, rs) -> Set.fromList (take (Natural.toIntSaturating n) (Set.toAscList rs))) sets
  -- CR 601.2c: as MANY as the board allows; a default that declined would leave
  -- every "up to N" card's effect unexercised by the specs that take this answer.
  Prompt.AnnounceTargets _ _ _ offers -> fmap (\(count, rs) -> TargetCount.ceilingOn (Natural.length rs) count) offers
  -- CR 612.2: the swap the engine itself falls back to on an unswappable
  -- answer (Parun.Engine.Resolve.Arms.Damage's ChangeText arm), so the two agree.
  Prompt.ChooseWordSwap _ _ _ _ families newWord -> swapDefault families newWord
  -- Every zone the card named, deliberately the MAXIMAL answer: least-eventful
  -- would be one zone, and there is no principled way to say which.
  Prompt.ChooseSearchZones _ _ offered -> offered
  -- CR 701.23b: an empty answer is legal for a hidden zone stating a quality;
  -- Parun.Engine.Resolve.Arms.Damage completes it where CR 701.23d or a public
  -- zone forces a find.
  Prompt.Search {} -> []
  Prompt.CastWhileSearching {} -> Nothing
  Prompt.ActivateWhileSearching {} -> Nothing
  -- CR 601.2b: the least X the card permits (CR 101.1).
  Prompt.ChooseX _ _ _ _ least _ -> XDecision.Announces least
  -- CR 107.14: "any amount" includes zero.
  Prompt.ChoosePaidEnergy {} -> 0
  -- CR 107.1c: the floor -- zero for "any number", and for a bid the high bid,
  -- which lets it stand -- unless it was chosen before.
  Prompt.ChooseNumber _ _ _ least _ _ except -> until (\n -> Set.notMember n except) (+ 1) least
  -- CR 702.155b's range opens at one, and Parun.Engine.Event.Core never raises
  -- this prompt for a Saga whose final chapter number is 0.
  Prompt.ChooseReadAheadChapter {} -> 1
  -- The first `count` legal modes, and under CR 700.2d's repeats the LEAST legal
  -- mode that many times, since there may be fewer legal modes than the count.
  -- `count` is the FEWEST the instruction allows. Modes that must total a number
  -- are its first selection instead, as no one of them need reach it.
  Prompt.ChooseModes _ _ _ legal selection ->
    let count = Modal.leastOf selection
     in if Modal.leastWorth selection > 0
          then Maybe.fromMaybe Seq.empty (Maybe.listToMaybe (Modal.selections legal selection))
          else
            if Modal.allowsRepeatsIn selection
              then maybe Seq.empty (Seq.replicate (Natural.toIntSaturating count)) (Set.lookupMin legal)
              else Seq.fromList (List.genericTake count (Set.toAscList legal))
  -- Asked only under a printed "you may" (AsCopy.optional), so declining is legal.
  Prompt.ChooseCopyTarget {} -> Nothing
  -- CR 208.2b.
  Prompt.ChooseEntryOption {} -> 0
  -- CR 702.136a: riot's "may" is a real fork, so no answer changes nothing.
  -- Declining is the half that puts no counter on the board.
  Prompt.ChooseRiot {} -> OptionalDecision.Declines
  -- CR 702.98a.
  Prompt.ChooseUnleash {} -> OptionalDecision.Declines
  -- CR 702.104a.
  Prompt.ChooseTribute {} -> OptionalDecision.Declines
  -- CR 702.52a.
  Prompt.ChooseDredge {} -> Nothing
  -- CR 614.1a: the draw stands and nothing is revealed.
  Prompt.ChooseLandOrNonland {} -> Nothing
  -- CR 614.1a: the move the effect proposed stands.
  Prompt.ChooseRedirect {} -> OptionalDecision.Declines
  -- CR 510.1b-c: the creature assigns its damage as those rules say.
  Prompt.ChooseCombatDamageOption {} -> OptionalDecision.Declines
  Prompt.ChooseCombatDamageMeasure _ _ _ measures -> fst (NonEmpty.head measures)
  -- CR 614.1a: the flip or roll the instruction named stands.
  Prompt.ChooseSubstitute {} -> OptionalDecision.Declines
  -- CR 614.1c: the half that spends nothing.
  Prompt.ChoosePayLifeOnEntry {} -> OptionalDecision.Declines
  Prompt.ChoosePutExiledOnEntry {} -> OptionalDecision.Declines
  Prompt.ChooseRevealOnEntry {} -> Nothing
  -- CR 508.1g / 702.154a.
  Prompt.ChooseEnlist {} -> Nothing
  -- CR 702.99a.
  Prompt.ChooseEncode {} -> Nothing
  -- CR 706.2b: the die or coin under way, what the reroll reached before a
  -- Die creature could be chosen.
  Prompt.ChooseRerolledDie {} -> Nothing
  Prompt.ChooseColor _ _ _ colors -> NonEmpty.head colors
  Prompt.ChooseDesignation _ _ _ sectors -> NonEmpty.head sectors
  -- CR 105.4.
  Prompt.ChooseManaType _ _ _ candidates -> NonEmpty.head candidates
  Prompt.ChooseCardType _ _ _ candidates -> NonEmpty.head candidates
  Prompt.ChooseKeyword _ _ _ candidates -> NonEmpty.head candidates
  -- THE ONE ILLEGAL ANSWER, deliberately. No card is called "", so this names
  -- nothing (CR 201.4), and an object with no name has the same name as nothing
  -- (CR 201.2a), so the prompt's asker prohibits nothing. A REAL card's name
  -- would silently prohibit that card in a replay already reported as desynced.
  -- Parun.Interpreter.policingCardNames must not wrap this answerer: it asks
  -- again until rule 201.4 is satisfied, and this answer never satisfies it.
  Prompt.ChooseCardName {} -> CardName.MkCardName Text.empty
  Prompt.NameToken _ _ _ _ suggested -> suggested
  Prompt.ChooseGuess {} -> GuessAnswer.Holds
  Prompt.ChooseOpponent _ _ _ _ opponents -> NonEmpty.head opponents
  -- CR 310.9a.
  Prompt.ChooseProtector _ _ _ candidates _ -> NonEmpty.head candidates
  Prompt.ChoosePlayer _ _ _ candidates -> NonEmpty.head candidates
  -- CR 726.4 / 727.4 / 805.6a.
  Prompt.ChooseActivePlayer _ _ candidates -> NonEmpty.head candidates
  -- CR 305.6 / 205.3i / 205.3m / 205.3j: any member of the family is legal,
  -- so one is conjured from a list the prompt does not offer.
  Prompt.ChooseSubtype _ _ _ family Nothing -> case family of
    SubtypeFamily.BasicLandType -> Subtype.Listed ListedSubtype.Mountain
    SubtypeFamily.LandType -> Subtype.Listed ListedSubtype.Mountain
    SubtypeFamily.NonbasicLandType -> Subtype.Listed ListedSubtype.Desert
    SubtypeFamily.CreatureType -> Subtype.Listed ListedSubtype.Goblin
    SubtypeFamily.PlaneswalkerType -> Subtype.Listed ListedSubtype.Gideon
  Prompt.ChooseSubtype _ _ _ _ (Just listed) -> NonEmpty.head listed
  -- CR 607.2d.
  Prompt.ChooseParity {} -> Parity.Odd
  -- CR 607.2f.
  Prompt.ChooseWord _ _ _ offered -> NonEmpty.head offered
  -- CR 603.3b: the canonical order.
  Prompt.OrderTriggers _ _ entries -> zipWith const [0 ..] entries
  -- CR 615.7: the countdown spent down the batch in its own order.
  Prompt.AllocateDamage _ _ _ events countdown ->
    snd (Traversable.mapAccumL (\left event -> let spend = min left (DamageEvent.amount event) in (left - spend, spend)) countdown events)
  -- CR 601.2h: the cost's PRINTED order.
  Prompt.OrderCostComponents _ _ components -> zipWith const [0 ..] components
  -- CR 713.8a: the order the cards melded in.
  Prompt.OrderComponentCards _ _ _ components -> zipWith const [0 ..] components
  -- CR 123.5c.
  Prompt.ChooseStickerKeeper {} -> 0
  -- CR 614.1a.
  Prompt.ChooseTokenKind {} -> 0
  -- CR 608.2f: the engine's own APNAP-then-ascending sweep order.
  Prompt.OrderForEach _ _ _ members -> zipWith const [0 ..] members
  -- CR 608.2d admits every subset here. The first where one is chosen.
  Prompt.ChooseLoopMembers _ _ _ members candidates -> Set.fromList (case members of LoopMembers.One -> take 1 candidates; _ -> candidates)
  -- CR 700.3.
  Prompt.ChoosePile _ _ _ piles _ -> NonEmpty.head piles
  -- Stopping, so a transcript that ran out cannot loop forever.
  Prompt.ChooseRepeat {} -> OptionalDecision.Declines
  -- CR 608.2d.
  Prompt.ChoosePreventionRider {} -> OptionalDecision.Declines
  -- CR 615.1a.
  Prompt.ChoosePrevention {} -> OptionalDecision.Declines
  -- CR 613.7m: the engine's own APNAP-then-ascending order.
  Prompt.OrderTimestamps _ _ batch -> zipWith const [0 ..] batch
  -- CR 605.3 fixes no order: the engine's own APNAP-then-ascending sweep.
  Prompt.OrderActivations _ _ batch -> zipWith const [0 ..] batch
  -- CR 616.1 / 101.4c: the order the effect gathered the members in.
  Prompt.OrderEntries _ _ batch -> zipWith const [0 ..] batch
  -- CR 616.1.
  Prompt.ChooseReplacement {} -> 0
  Prompt.ChooseSacrifices _ _ _ candidates count _ -> Set.fromList (List.genericTake count candidates)
  -- CR 406.2.
  Prompt.ChooseExilesFromGraveyard _ _ _ candidates count -> Set.fromList (List.genericTake count candidates)
  -- CR 702.167a. The Bool is ignored because `count` is legal under both
  -- readings of it -- exactly the count, and the smallest answer a minimum
  -- admits. The prompt does not carry ExileMaterials' oneEach or sharing, so
  -- under either this answer may not meet them; the payment is then Unpaid and
  -- the action reversed (CR 734.1).
  Prompt.ChooseMaterials _ _ _ candidates count _ -> Set.fromList (List.genericTake count candidates)
  -- CR 701.59a: every candidate where the total is a floor -- no card has a
  -- NEGATIVE mana value (CR 202.3), so the whole pool is a legal answer whenever
  -- the cost is payable at all. Otherwise the first subset meeting it, or none.
  Prompt.ChooseExilesTotalling _ _ _ _ candidates comparison total fewest
    | Foldable.elem comparison [Comparison.AtLeast, Comparison.GreaterThan] -> Set.fromList (fmap fst candidates)
    | otherwise -> Set.fromList (Foldable.concat (take 1 (Filter.meetingSubsets comparison (toInteger total) fewest candidates)))
  -- CR 608.2d.
  Prompt.ChoosePermanent _ _ _ candidates _ _ -> NonEmpty.head candidates
  -- CR 702.122a: for a tap, every candidate. Legal whenever the cost is
  -- payable, save where a candidate with NEGATIVE power drags the total back
  -- under the threshold; the payment then goes Unpaid, which `Cost.pay` turns
  -- into a complete no-op. For a sacrifice (CR 701.21a) none: the payment goes
  -- Unpaid rather than sacrificing every candidate, the source included.
  Prompt.ChooseForTotalPower _ _ _ act candidates _ -> case act of
    TotalPowerAct.Tap -> Set.fromList (fmap fst candidates)
    TotalPowerAct.Sacrifice -> Set.empty
  -- The count is exact here, so the maximal subset would be rejected.
  Prompt.ChooseTaps _ _ _ _ candidates count -> Set.fromList (List.genericTake count candidates)
  Prompt.ChooseReturns _ _ _ candidates count -> Set.fromList (List.genericTake count candidates)
  Prompt.ChooseExiles _ _ _ candidates count -> Set.fromList (List.genericTake count candidates)
  -- CR 701.3a.
  Prompt.ChooseAttachment _ _ _ candidates -> NonEmpty.head candidates
  -- CR 303.4k: the half that moves no permanent.
  Prompt.ChooseTurnUpAttachment {} -> OptionalDecision.Declines
  -- The PRINTED cost for a cast from hand (Cost.costsFor puts it first), so it
  -- sacrifices nothing. Cost.firstOffered keeps this total for the empty list the
  -- engine never produces.
  Prompt.ChooseCost _ _ _ candidates _ _ -> Cost.firstOffered candidates
  -- The head is the permission that spends no budget where one admits the play
  -- (Parun.Engine.PlayerEffect.permissionOptions orders them so).
  Prompt.ChoosePlayPermission _ _ _ options -> NonEmpty.head options
  -- The oldest (Parun.Engine.Expiry.openPermissions orders them so).
  Prompt.ChooseHeldPermission _ _ _ options -> NonEmpty.head options
  -- CR 103.5.
  Prompt.KeepHand {} -> 0
  Prompt.DeclareMulligan {} -> MulliganDecision.Keep
  Prompt.Bottom _ _ hand count -> List.genericTake count hand
  -- CR 103.5b.
  Prompt.MulliganAction {} -> Nothing
  -- CR 103.6.
  Prompt.OpeningHandAction {} -> Nothing
  -- CR 103.3.
  Prompt.DeckAction {} -> Nothing
  -- CR 603.5.
  Prompt.ChooseOptional {} -> OptionalDecision.Declines
  -- CR 603.5 / 118.12. An either-or has no "decline", so its default is the
  -- FIRST branch.
  Prompt.ChooseClause _ _ _ _ _ branches neither _ -> if neither then Nothing else Just (NonEmpty.head branches)
  -- CR 608.2g.
  Prompt.OfferedCast {} -> OptionalDecision.Declines
  -- CR 111.1.
  Prompt.OfferedTokenCopy {} -> OptionalDecision.Declines
  -- CR 601.3 / 709.3a / 712.8c: the earliest surviving half rather than the
  -- front face, which the gate may have dropped.
  Prompt.ChooseOfferedCastSpell _ _ options -> NonEmpty.head options
  -- CR 709.5f / 709.5g.
  Prompt.ChooseHalf _ _ _ halves -> NonEmpty.head halves
  -- CR 702.94a.
  Prompt.OfferedMiracleReveal {} -> OptionalDecision.Declines
  -- CR 701.25b / 701.38d. Exercises keeps a transcript-less run looking at every
  -- card and casting every vote the board allows.
  Prompt.OfferedExtra {} -> OptionalDecision.Exercises
  -- CR 118.12a: declining spends nothing.
  Prompt.ChooseToPay {} -> PaymentDecision.Declines
  -- CR 118.13.
  Prompt.AnnouncePhyrexianPayment _ _ _ _ offers -> NonEmpty.head offers
  -- CR 118.13 / 107.4e.
  Prompt.AnnounceHybridPayment _ _ _ _ offers -> NonEmpty.head offers
  Prompt.AnnounceHybridHalf _ _ _ _ offers -> NonEmpty.head offers
  -- CR 118.7e / 106.8: unlike the announcements above, neither half can make a
  -- cost unpayable, since CR 601.2f floors a reduction at {0} and an addition
  -- pays nothing.
  Prompt.ChooseHybridHalf _ _ _ _ offers -> NonEmpty.head offers
  -- CR 601.2f: the offer is CHEAPEST FIRST, so the head can never strand a
  -- payment a costlier order would have made unpayable.
  Prompt.ChooseReducedCost _ _ _ offers -> NonEmpty.head offers
  -- CR 702.140c.
  Prompt.ChooseMutateSide {} -> MutateSide.Over
  Prompt.ChooseSide {} -> SeatSide.Leftward
  -- CR 701.61a.
  Prompt.ChooseForage {} -> ForageMode.ExileCards
  -- CR 701.48a.
  Prompt.ChooseLearn {} -> Nothing
  -- CR 701.30a.
  Prompt.ChooseClash {} -> LibraryPosition.Top
  -- CR 701.56a: "any number" includes none.
  Prompt.ChooseTimeTravel {} -> Map.empty
  -- CR 702.42a: declining costs no mana.
  Prompt.ChooseEntwine {} -> EntwineDecision.Declines
  -- CR 702.33a / 702.33c.
  Prompt.ChooseKicker {} -> KickerDecision.Pays 0
  -- CR 702.27a.
  Prompt.ChooseBuyback {} -> BuybackDecision.Declines
  -- CR 702.47a.
  Prompt.ChooseSplice {} -> []
  -- CR 702.132a.
  Prompt.ChooseAssistant {} -> Nothing
  Prompt.ChooseAssistAmount {} -> 0
  -- CR 903.9a.
  Prompt.ReturnCommander {} -> CommandZoneDecision.Leaves
  -- CR 616.1e: the owner is still asked once the other effects have applied, if
  -- the event is still headed for a hand or a library.
  Prompt.ChooseCommandZoneOfferFirst {} -> OptionalDecision.Declines
  -- CR 608.2d.
  Prompt.ChooseLibraryEnd {} -> LibraryPosition.defaultValue
  -- CR 401.4: the canonical order.
  Prompt.ArrangeLibraryArrivals _ _ _ oids -> zipWith const [0 ..] oids
  Prompt.ArrangeLibraryCards _ _ oids -> zipWith const [0 ..] oids
  Prompt.ArrangeHandCards _ _ oids -> zipWith const [0 ..] oids
  -- CR 404.3.
  Prompt.ArrangeGraveyardCards {} -> GraveyardArrangement.AnyOrder

-- defaultAnswer's swap: TextWord.firstSwap, or, when the card leaves no legal
-- swap, an identity the engine refuses and so applies nothing for.
swapDefault :: Set.Set WordFamily.WordFamily -> NewWord.NewWord -> (TextWord.Type.TextWord, TextWord.Type.TextWord)
swapDefault families = Maybe.fromMaybe (TextWord.Type.SubtypeWord (Subtype.Listed ListedSubtype.Mountain), TextWord.Type.SubtypeWord (Subtype.Listed ListedSubtype.Mountain)) . TextWord.firstSwap families

-- Run a game under a base interpreter, keeping every answer in order.
--
-- The game each question came from (Asked) is dropped: a transcript is a
-- positional list of ANSWERS, and a subgame's questions (CR 730) are answered
-- from the same list in the order they are asked.
record :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> Game.Game a -> ((a, GameState.GameState), [Response.Response])
record answer gs game =
  let step :: Prompt.Prompt r -> State.State [Response.Response] r
      step p = do
        let value = answer p
        State.modify' (encode p value :)
        pure value
      (outcome, logged) =
        State.runState (Program.foldProgramM (step . Asked.prompt) (State.runStateT game gs)) []
   in (outcome, reverse logged)

-- Re-run a game against a recorded transcript.
--
-- Yields the outcome alongside the first point at which the transcript stopped
-- answering (Nothing when it answered every prompt exactly). The report matters
-- because 'defaultAnswer' is total: a drifted transcript still produces a final
-- state, just not the recorded game's.
--
-- The desync does not stop the run. Positional replay cannot tell a prompt the
-- engine gained from one it lost, so no resync is right in both directions;
-- consuming nothing on a mismatch is the conservative half.
replay :: [Response.Response] -> GameState.GameState -> Game.Game a -> ((a, GameState.GameState), Maybe Desync.Desync)
replay responses gs game =
  let step :: Prompt.Prompt r -> State.State (Natural.Type.Natural, [Response.Response], Maybe Desync.Desync) r
      step p = do
        (asked, remaining, desync) <- State.get
        let stall d = State.put (succ asked, remaining, Foldable.asum [desync, Just d])
        case remaining of
          [] -> do
            stall (Desync.Exhausted asked)
            pure (defaultAnswer p)
          h : t -> case decode p h of
            Just value -> do
              State.put (succ asked, t, desync)
              pure value
            Nothing -> do
              stall (Desync.Mismatched asked h)
              pure (defaultAnswer p)
      (outcome, (_, _, reported)) =
        State.runState (Program.foldProgramM (step . Asked.prompt) (State.runStateT game gs)) (0, responses, Nothing)
   in (outcome, reported)

-- The Response a ChooseAnyNumber answer is recorded as: one constructor per
-- AnyNumberOf, so replaying a transcript against the wrong kind of choice acts on
-- nothing rather than sacrificing what should have been revealed.
anyNumberResponse :: AnyNumberOf.AnyNumberOf -> Set.Set ObjectId.ObjectId -> Response.Response
anyNumberResponse purpose = case purpose of
  AnyNumberOf.Permanents -> Response.ChoseAnyNumberOfPermanents
  AnyNumberOf.CardsFromAmong -> Response.ChoseCardsFromAmong
  AnyNumberOf.CardsInHand -> Response.ChoseCardsInHand
  AnyNumberOf.CardsInGraveyards -> Response.ChoseCardsInGraveyards
  AnyNumberOf.ToSacrifice -> Response.ChoseSacrifices
  AnyNumberOf.ToReveal -> Response.ChoseReveals
  AnyNumberOf.ToExile -> Response.ChoseExilesFromGraveyard
  AnyNumberOf.ToDiscard -> Response.ChoseAnyNumberToDiscard
  AnyNumberOf.ToCrank -> Response.ChoseCranks
  AnyNumberOf.IntoPile -> Response.ChosePileSplit
  AnyNumberOf.ToUntap -> Response.ChoseUntaps
  AnyNumberOf.ToTap -> Response.ChoseTaps
