{-# LANGUAGE Safe #-}

-- | What a player chose, as a shortcut's steps tell it (CR 733.2a).
module Parun.Scenario.Chosen where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Codec.CardName as Codec.CardName
import qualified Parun.Codec.CardType as Codec.CardType
import qualified Parun.Codec.CoinFace as Codec.CoinFace
import qualified Parun.Codec.Color as Codec.Color
import qualified Parun.Codec.CounterKind as Codec.CounterKind
import qualified Parun.Codec.Keyword as Codec.Keyword
import qualified Parun.Codec.ManaType as Codec.ManaType
import qualified Parun.Codec.OptionalDecision as Codec.OptionalDecision
import qualified Parun.Codec.PaymentDecision as Codec.PaymentDecision
import qualified Parun.Codec.Subtype as Codec.Subtype
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Scenario.Reply as Reply
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Reply as R
import qualified Parun.Types.Response as Response
import qualified Parun.Types.XDecision as XDecision

-- | An answer, its objects spelled by `thing`: a player as a recipient, an
-- amount beside what it is for, and a decision or a word as its prompt's reply.
-- Nothing where `thing` spells none of an object it names.
--
-- Saying any other answer, most meaning something only beside their offer (an
-- index, an order, a payment), is not implemented (#16300).
chosen :: Reply.Namer -> (ObjectId.ObjectId -> Maybe R.Reply) -> Response.Response -> Maybe R.Reply
chosen namer thing response =
  let seat :: PlayerId.PlayerId -> Maybe R.Reply
      seat pid = Just (Reply.tagged "Player" (Reply.encode Reply.player namer pid))
      things = fmap R.Array . traverse thing
      word :: Codec.Codec a -> a -> Maybe R.Reply
      word codec = Just . Reply.encode (Reply.viaCodec codec) namer
      number :: Natural.Natural -> Maybe R.Reply
      number = Just . R.Number . toInteger
      recipient to = case to of
        Recipient.ToCreature oid -> thing oid
        Recipient.ToPlaneswalker oid -> thing oid
        Recipient.ToBattle oid -> thing oid
        Recipient.ToPlayer pid -> seat pid
        Recipient.ToObject oid -> thing oid
        Recipient.ToPile _ -> Nothing
      recipients = fmap R.Array . traverse recipient
      shares :: (k -> Maybe R.Reply) -> Map.Map k Natural.Natural -> Maybe R.Reply
      shares spelled = fmap R.Array . traverse (\(to, n) -> fmap (\x -> R.Object [(Text.pack "to", x), (Text.pack "amount", R.Number (toInteger n))]) (spelled to)) . Map.toList
   in case response of
        Response.ChoseAction {} -> Nothing
        Response.Conceded {} -> Nothing
        Response.Shuffled {} -> Nothing
        Response.DeterminedFirstPlayer {} -> Nothing
        Response.SelectedAtRandom {} -> Nothing
        Response.SelectedPlayerAtRandom {} -> Nothing
        Response.SelectedClauseAtRandom {} -> Nothing
        Response.SelectedTargetAtRandom {} -> Nothing
        Response.SelectedCardAtRandom {} -> Nothing
        Response.ChoseConjuredCard x -> word Codec.CardName.codec x
        Response.RolledDie {} -> Nothing
        Response.PickedRandomNumber {} -> Nothing
        Response.LookedUpCard {} -> Nothing
        Response.ReferenceCardNames {} -> Nothing
        Response.FlippedCoin {} -> Nothing
        Response.CalledCoin x -> word Codec.CoinFace.codec x
        Response.ChoseCoinResult x -> word Codec.CoinFace.codec x
        Response.ChoseDiscard x -> things x
        Response.ChoseScry {} -> Nothing
        Response.ChoseSurveil {} -> Nothing
        Response.ChoseFateseal {} -> Nothing
        Response.ChoseExplore x -> word Codec.OptionalDecision.codec x
        Response.ChoseRethrow x -> word Codec.OptionalDecision.codec x
        Response.ChoseRerolledDice {} -> Nothing
        Response.ChoseRollAdjustment {} -> Nothing
        Response.ChoseRollModifier {} -> Nothing
        Response.ChoseDefender x -> seat x
        Response.ChoseManaSource x -> maybe (Just R.Null) thing x
        Response.ChoseExtraManaSource x -> maybe (Just R.Null) thing x
        Response.ChoseManaYield {} -> Nothing
        Response.ChoseManaToSpend {} -> Nothing
        Response.ChoseManaSpentOnX {} -> Nothing
        Response.ChoseProliferation x -> (\oids pids -> R.Array (oids <> pids)) <$> traverse thing (Set.toList (fst x)) <*> traverse seat (Set.toList (snd x))
        Response.ChoseRedistribution {} -> Nothing
        Response.ChoseRingBearer x -> thing x
        Response.ChoseBolster x -> thing x
        Response.ChoseAmass x -> thing x
        Response.ChoseBlight x -> thing x
        Response.ChoseBehold x -> thing x
        Response.ChoseCounterRemoval x -> thing x
        Response.ChoseCounterRemovalAmong x -> shares thing x
        Response.ChoseCounterRemovalAtLeast x -> shares thing x
        Response.ChoseCounterRemovalUpTo x -> shares thing x
        Response.ChoseDistribution x -> shares thing x
        Response.ChoseDivision x -> shares recipient x
        Response.ChoseMixedCounterRemoval {} -> Nothing
        Response.ChosePlayerCounterRemoval {} -> Nothing
        Response.ChoseVote {} -> Nothing
        Response.ChosePaidEnergy x -> number x
        Response.ChoseNumber x -> number x
        Response.ChoseReadAheadChapter x -> number x
        Response.ChoseDamageSource x -> thing x
        Response.ChoseDelayedTriggerEvent {} -> Nothing
        Response.ChoseDieResult {} -> Nothing
        Response.ChoseStoredRerolls {} -> Nothing
        Response.ChoseMovedCounter x -> word (Codec.CounterKind.codec Codec.Keyword.codec) x
        Response.ChoseEntryCounter x -> word (Codec.CounterKind.codec Codec.Keyword.codec) x
        Response.ChoseAnotherCounter x -> word (Codec.CounterKind.codec Codec.Keyword.codec) x
        Response.ChoseAnotherPlayerCounter {} -> Nothing
        Response.ChosePlacedCounter x -> word (Codec.CounterKind.codec Codec.Keyword.codec) x
        Response.ChoseCopiedCounter x -> word (Codec.CounterKind.codec Codec.Keyword.codec) x
        Response.ChoseMovedCounters {} -> Nothing
        Response.ChoseMovedCountersAtLeastOne {} -> Nothing
        Response.ChoseDistributedMovedCounters {} -> Nothing
        Response.ChoseMovedCounterOrNone {} -> Nothing
        Response.ChosePlacedCounterOrNone {} -> Nothing
        Response.ChoseCardInGraveyard x -> thing x
        Response.ChoseCardInHand x -> thing x
        Response.ChoseCardFromAmong x -> thing x
        Response.ChoseCardsFromAmong x -> things (Set.toList x)
        Response.ChoseCardsInHand x -> things (Set.toList x)
        Response.ChoseCardsInGraveyards x -> things (Set.toList x)
        Response.ChoseDungeon {} -> Nothing
        Response.ChoseSticker {} -> Nothing
        Response.ChoseStickerOrNone {} -> Nothing
        Response.ChoseNamePosition {} -> Nothing
        Response.ChoseCompanion {} -> Nothing
        Response.SelectedStickerSheetAtRandom {} -> Nothing
        Response.ChoseFromOutsideTheGame {} -> Nothing
        Response.ChoseRoom {} -> Nothing
        Response.ChoseHalf x -> word Codec.CardName.codec x
        Response.ChoseLegend x -> thing x
        Response.DeclaredAttackers x -> things x
        Response.ChoseAttackTarget x -> case x of
          AttackTarget.OfPlayer pid -> seat pid
          AttackTarget.OfPlaneswalker oid -> thing oid
          AttackTarget.OfBattle oid -> thing oid
        Response.DeclaredBands {} -> Nothing
        Response.ChoseExert x -> word Codec.OptionalDecision.codec x
        Response.DeclaredBlockers {} -> Nothing
        Response.DividedPiles {} -> Nothing
        Response.AssignedCombatDamage x -> shares recipient x
        Response.ChoseTargets x -> recipients (foldMap Set.toList x)
        Response.AnnouncedTargets {} -> Nothing
        Response.ChoseWordSwap {} -> Nothing
        Response.ChoseSubtype x -> word Codec.Subtype.codec x
        Response.ChoseSearchZones {} -> Nothing
        Response.Searched x -> things x
        Response.CastWhileSearched {} -> Nothing
        Response.ChoseX x -> case x of
          XDecision.Announces n -> number n
          XDecision.Withdraws -> Nothing
        Response.ChoseModes {} -> Nothing
        Response.ChoseCopyTarget x -> maybe (Just R.Null) thing x
        Response.ChoseEntryOption {} -> Nothing
        Response.ChoseRiot x -> word Codec.OptionalDecision.codec x
        Response.ChoseUnleash x -> word Codec.OptionalDecision.codec x
        Response.ChoseTribute x -> word Codec.OptionalDecision.codec x
        Response.ChoseDredge x -> word Codec.OptionalDecision.codec x
        Response.ChoseLandOrNonland {} -> Nothing
        Response.ChoseRedirect x -> word Codec.OptionalDecision.codec x
        Response.ChoseCombatDamageOption x -> word Codec.OptionalDecision.codec x
        Response.ChoseSubstitute x -> word Codec.OptionalDecision.codec x
        Response.ChoseTokenKind {} -> Nothing
        Response.ReversedManaAbilities x -> word Codec.OptionalDecision.codec x
        Response.PaidLifeForMana x -> word Codec.OptionalDecision.codec x
        Response.ChosePayLifeOnEntry x -> word Codec.OptionalDecision.codec x
        Response.ChosePutExiledOnEntry x -> word Codec.OptionalDecision.codec x
        Response.ChoseRevealOnEntry x -> maybe (Just R.Null) thing x
        Response.ChoseEnlist x -> maybe (Just R.Null) thing x
        Response.ChoseEncode x -> maybe (Just R.Null) thing x
        Response.ChoseRerolledDie x -> maybe (Just R.Null) thing x
        Response.ChoseTurnUpAttachment x -> word Codec.OptionalDecision.codec x
        Response.ChoseColor x -> word Codec.Color.codec x
        Response.ChoseDesignation {} -> Nothing
        Response.ChoseManaType x -> word Codec.ManaType.codec x
        Response.ChoseCardType x -> word Codec.CardType.codec x
        Response.ChoseCardName x -> word Codec.CardName.codec x
        Response.ChoseGuess {} -> Nothing
        Response.ChoseOpponent x -> seat x
        Response.ChoseProtector x -> seat x
        Response.ChosePlayer x -> seat x
        Response.ChoseActivePlayer x -> seat x
        Response.OrderedTriggers {} -> Nothing
        Response.AllocatedDamage {} -> Nothing
        Response.OrderedCostComponents {} -> Nothing
        Response.OrderedComponentCards {} -> Nothing
        Response.ChoseTurnMarker {} -> Nothing
        Response.ProposedShortcut {} -> Nothing
        Response.ReviewedShortcut {} -> Nothing
        Response.ChoseStickerKeeper {} -> Nothing
        Response.OrderedForEach {} -> Nothing
        Response.ChoseLoopMembers x -> recipients (Set.toList x)
        Response.ChoseRepeat x -> word Codec.OptionalDecision.codec x
        Response.ChosePreventionRider x -> word Codec.OptionalDecision.codec x
        Response.ChosePrevention x -> word Codec.OptionalDecision.codec x
        Response.OrderedTimestamps {} -> Nothing
        Response.OrderedManaActivations {} -> Nothing
        Response.OrderedEntries {} -> Nothing
        Response.ChoseReplacement {} -> Nothing
        Response.ChoseSacrifices x -> things (Set.toList x)
        Response.ChoseExilesFromGraveyard x -> things (Set.toList x)
        Response.ChoseMaterials x -> things (Set.toList x)
        Response.ChoseTaps x -> things (Set.toList x)
        Response.ChoseReturns x -> things (Set.toList x)
        Response.ChoseExiles x -> things (Set.toList x)
        Response.ChoseAnyNumberOfPermanents x -> things (Set.toList x)
        Response.ChoseAnyNumberToDiscard x -> things (Set.toList x)
        Response.ChoseCranks x -> things (Set.toList x)
        Response.ChosePileSplit x -> things (Set.toList x)
        Response.ChoseUntaps x -> things (Set.toList x)
        Response.ChosePile x -> things (Set.toList x)
        Response.ChoseReveals x -> things (Set.toList x)
        Response.ChosePermanent x -> thing x
        Response.ChoseAttachment x -> thing x
        Response.ChoseCost {} -> Nothing
        Response.ChosePlayPermission {} -> Nothing
        Response.ChoseHeldPermission {} -> Nothing
        Response.KeptHand {} -> Nothing
        Response.DeclaredMulligan {} -> Nothing
        Response.PutOnBottom x -> things x
        Response.TookMulliganAction {} -> Nothing
        Response.TookOpeningHandAction {} -> Nothing
        Response.ChoseOptional x -> word Codec.OptionalDecision.codec x
        Response.ChoseClause {} -> Nothing
        Response.ChoseOfferedCast x -> word Codec.OptionalDecision.codec x
        Response.ChoseOfferedTokenCopy x -> word Codec.OptionalDecision.codec x
        Response.ChoseOfferedCastSpell {} -> Nothing
        Response.ChoseMiracleReveal x -> word Codec.OptionalDecision.codec x
        Response.ChoseExtra x -> word Codec.OptionalDecision.codec x
        Response.ChoseToPay x -> word Codec.PaymentDecision.codec x
        Response.AnnouncedPhyrexianPayment {} -> Nothing
        Response.AnnouncedHybridPayment {} -> Nothing
        Response.AnnouncedHybridHalf x -> word Codec.ManaType.codec x
        Response.ChoseHybridHalf {} -> Nothing
        Response.ChoseReducedCost {} -> Nothing
        Response.AnnouncedEntwine {} -> Nothing
        Response.AnnouncedKicker {} -> Nothing
        Response.AnnouncedBuyback {} -> Nothing
        Response.AnnouncedSplice x -> things x
        Response.ChoseAssistant x -> maybe (Just R.Null) seat x
        Response.ChoseAssistAmount x -> number x
        Response.ReturnedCommander {} -> Nothing
        Response.ChoseCommandZoneOfferFirst x -> word Codec.OptionalDecision.codec x
        Response.ChoseLibraryEnd {} -> Nothing
        Response.ArrangedLibraryArrivals {} -> Nothing
        Response.ArrangedLibraryCards {} -> Nothing
        Response.ArrangedGraveyardCards {} -> Nothing
        Response.ChoseMutateSide {} -> Nothing
        Response.ChoseForage {} -> Nothing
        Response.ChoseParity {} -> Nothing
        Response.ChoseWord x -> Just (R.Text x)
        Response.ChoseLearn {} -> Nothing
        Response.ChoseClash {} -> Nothing
        Response.ChoseTimeTravel {} -> Nothing
