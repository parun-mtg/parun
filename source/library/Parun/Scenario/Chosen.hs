{-# LANGUAGE Safe #-}

-- | What a player chose, as a shortcut's steps tell it (CR 733.2a).
module Parun.Scenario.Chosen where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Codec.CardName as Codec.CardName
import qualified Parun.Codec.CardType as Codec.CardType
import qualified Parun.Codec.CoinFace as Codec.CoinFace
import qualified Parun.Codec.Color as Codec.Color
import qualified Parun.Codec.Cost as Codec.Cost
import qualified Parun.Codec.CounterKind as Codec.CounterKind
import qualified Parun.Codec.Designation as Codec.Designation
import qualified Parun.Codec.Keyword as Codec.Keyword
import qualified Parun.Codec.ManaCost as Codec.ManaCost
import qualified Parun.Codec.ManaSymbol as Codec.ManaSymbol
import qualified Parun.Codec.ManaType as Codec.ManaType
import qualified Parun.Codec.Measure as Codec.Measure
import qualified Parun.Codec.OptionalDecision as Codec.OptionalDecision
import qualified Parun.Codec.PaymentDecision as Codec.PaymentDecision
import qualified Parun.Codec.PlayerCounterKind as Codec.PlayerCounterKind
import qualified Parun.Codec.SlotName as Codec.SlotName
import qualified Parun.Codec.StickerRef as Codec.StickerRef
import qualified Parun.Codec.Subtype as Codec.Subtype
import qualified Parun.Codec.TextWord as Codec.TextWord
import qualified Parun.Engine.Production as Production
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Scenario.Reply as Reply
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.BallotChoice as BallotChoice
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.KickerDecision as KickerDecision
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Reply as R
import qualified Parun.Types.RerolledDie as RerolledDie
import qualified Parun.Types.Response as Response
import qualified Parun.Types.RoomIndex as RoomIndex
import qualified Parun.Types.XDecision as XDecision

-- | An answer, its objects spelled by `thing`. Nothing where `thing` spells
-- none of an object it names; for a card outside the game, which its owner
-- alone may see (CR 400.11); for an index, told by its pick
-- (Parun.Types.ShortcutPick); for a throw by its place; and for what no repeat
-- holds: a look, a random result, or an answer given before the game's first
-- turn.
--
-- Unprinted: a loop asking which event triggers a delayed ability (CR 603.7b)
-- would need that event in words.
chosen :: Reply.Namer -> (ObjectId.ObjectId -> Maybe R.Reply) -> Response.Response -> Maybe R.Reply
chosen namer thing response =
  let seat = Just . player namer
      things = fmap R.Array . traverse thing
      word :: Codec.Codec a -> a -> Maybe R.Reply
      word codec = Just . Reply.encode (Reply.viaCodec codec) namer
      -- As its prompt's reply names it (Reply.named).
      shown :: (Show a) => a -> Maybe R.Reply
      shown = Just . R.Text . Text.pack . show
      counter = word (Codec.CounterKind.codec Codec.Keyword.codec)
      units = fmap R.Array . traverse (word Codec.ManaType.codec . ManaUnit.manaType)
      -- How many of each kind for each.
      kinds :: (k -> Maybe R.Reply) -> (c -> Maybe R.Reply) -> Map.Map k (Map.Map c Natural.Natural) -> Maybe R.Reply
      kinds spelled kind = fmap (R.Array . Foldable.fold) . traverse (\(to, each) -> traverse (\(c, n) -> (\a b m -> R.Object [(Text.pack "to", a), (Text.pack "as", b), (Text.pack "amount", m)]) <$> spelled to <*> kind c <*> number n) (Map.toList each)) . Map.toList
      -- An object with others beside it.
      beside :: (ObjectId.ObjectId, [ObjectId.ObjectId]) -> Maybe R.Reply
      beside (oid, others) = (\to as -> R.Object [(Text.pack "to", to), (Text.pack "as", as)]) <$> thing oid <*> things others
      number :: Natural.Natural -> Maybe R.Reply
      number = Just . R.Number . toInteger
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
        Response.PrintedInTable {} -> Nothing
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
        Response.ChoseRollSwap {} -> Nothing
        Response.ChoseRollModifier {} -> Nothing
        Response.ChoseDefender x -> seat x
        Response.ChoseManaSource x -> maybe (Just R.Null) thing x
        Response.ChoseExtraManaSource x -> maybe (Just R.Null) thing x
        Response.ChoseManaYield x -> units (Production.yieldUnits x)
        Response.ChoseManaToSpend x -> word Codec.ManaType.codec (ManaUnit.manaType x)
        Response.ChoseManaSpentOnX x -> units (Foldable.toList (Mana.unwrap x))
        Response.ChoseProliferation x -> (\oids pids -> R.Array (oids <> pids)) <$> traverse thing (Set.toList (fst x)) <*> traverse seat (Set.toList (snd x))
        Response.ChoseRedistribution x -> R.Array <$> traverse (\(to, from) -> (\a b -> R.Object [(Text.pack "to", a), (Text.pack "as", b)]) <$> seat to <*> seat from) (Map.toList x)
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
        Response.ChoseDivision x -> shares (recipient namer thing) x
        Response.ChoseMixedCounterRemoval x -> kinds thing counter x
        Response.ChosePlayerCounterRemoval x -> kinds seat (word Codec.PlayerCounterKind.codec) x
        Response.ChoseVote x -> case x of
          Nothing -> Just R.Null
          Just (BallotChoice.ForObject oid) -> thing oid
          Just (BallotChoice.ForWord slot) -> word Codec.SlotName.codec slot
          Just (BallotChoice.ForPlayer pid) -> seat pid
        Response.ChosePaidEnergy x -> number x
        Response.ChoseNumber x -> number x
        Response.ChoseReadAheadChapter x -> number x
        Response.ChoseDamageSource x -> thing x
        Response.ChoseDelayedTriggerEvent {} -> Nothing
        Response.ChoseTurnEffect {} -> Nothing
        Response.ChoseTriggeredAbility {} -> Nothing
        Response.ChoseActivatedAbility {} -> Nothing
        Response.ChoseDieResult {} -> Nothing
        Response.ChoseStoredRerolls {} -> Nothing
        Response.ChoseMovedCounter x -> counter x
        Response.ChoseEntryCounter x -> counter x
        Response.ChoseAnotherCounter x -> counter x
        Response.ChoseAnotherPlayerCounter x -> word Codec.PlayerCounterKind.codec x
        Response.ChosePlacedCounter x -> counter x
        Response.ChoseCopiedCounter x -> counter x
        Response.ChoseNamedCounter x -> counter x
        Response.ChoseMovedCounters x -> shares counter x
        Response.ChoseMovedCountersAtLeastOne x -> shares counter x
        Response.ChoseDistributedMovedCounters _ x -> kinds thing counter x
        Response.ChoseMovedCounterOrNone x -> maybe (Just R.Null) counter x
        Response.ChosePlacedCounterOrNone x -> maybe (Just R.Null) counter x
        Response.ChoseCardInGraveyard x -> thing x
        Response.ChoseCardInHand x -> thing x
        Response.ChoseCardFromAmong x -> thing x
        Response.ChoseCardsFromAmong x -> things (Set.toList x)
        Response.ChoseCardsInHand x -> things (Set.toList x)
        Response.ChoseCardsInGraveyards x -> things (Set.toList x)
        Response.ChoseDungeon {} -> Nothing
        Response.ChoseSticker x -> word Codec.StickerRef.codec x
        Response.ChoseStickerOrNone x -> maybe (Just R.Null) (word Codec.StickerRef.codec) x
        Response.ChoseNamePosition x -> number x
        Response.ChoseHostAbility x -> number x
        Response.ChoseCompanion {} -> Nothing
        Response.SelectedStickerSheetAtRandom {} -> Nothing
        Response.ChoseFromOutsideTheGame {} -> Nothing
        Response.ChoseRoom x -> number (RoomIndex.unwrap x)
        Response.ChoseHalf x -> word Codec.CardName.codec x
        Response.ChoseLegend x -> thing x
        Response.DeclaredAttackers x -> things x
        Response.ChoseAttackTarget x -> case x of
          AttackTarget.OfPlayer pid -> seat pid
          AttackTarget.OfPlaneswalker oid -> thing oid
          AttackTarget.OfBattle oid -> thing oid
        Response.DeclaredBands x -> R.Array <$> traverse beside (Maybe.mapMaybe (List.uncons . Set.toList) x)
        Response.ChoseExert x -> word Codec.OptionalDecision.codec x
        -- A creature blocking nothing is no block.
        Response.DeclaredBlockers x -> R.Array <$> traverse beside (Map.toList (fmap Set.toList (Map.filter (not . Set.null) x)))
        Response.DividedPiles {} -> Nothing
        Response.AssignedCombatDamage x -> shares (recipient namer thing) x
        Response.ChoseTargets x -> recipients namer thing (foldMap Set.toList x)
        Response.AnnouncedTargets x -> R.Array <$> traverse number (Map.elems x)
        Response.ChoseWordSwap x -> R.Array <$> traverse (word Codec.TextWord.codec) [fst x, snd x]
        Response.ChoseSubtype x -> word Codec.Subtype.codec x
        Response.ChoseSearchZones {} -> Nothing
        Response.Searched x -> things x
        Response.CastWhileSearched {} -> Nothing
        Response.ActivatedWhileSearching x -> maybe (Just R.Null) thing x
        Response.ChoseX x -> case x of
          XDecision.Announces n -> number n
          XDecision.Withdraws -> Nothing
        Response.ChoseModes {} -> Nothing
        Response.ChoseCopyTarget x -> maybe (Just R.Null) thing x
        Response.ChoseEntryOption {} -> Nothing
        Response.ChoseRiot x -> word Codec.OptionalDecision.codec x
        Response.ChoseUnleash x -> word Codec.OptionalDecision.codec x
        Response.ChoseTribute x -> word Codec.OptionalDecision.codec x
        Response.ChoseDredge x -> maybe (Just R.Null) (thing . fst) x
        Response.ChoseLandOrNonland x -> maybe (Just R.Null) shown x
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
        Response.ChoseRerolledDie x -> case x of
          Nothing -> Just R.Null
          Just (RerolledDie.Shown oid) -> thing oid
          Just (RerolledDie.FurtherOut _ _) -> Nothing
        Response.ChoseTurnUpAttachment x -> word Codec.OptionalDecision.codec x
        Response.ChoseColor x -> word Codec.Color.codec x
        Response.ChoseDesignation x -> word Codec.Designation.codec x
        Response.ChoseManaType x -> word Codec.ManaType.codec x
        Response.ChoseCombatDamageMeasure x -> word Codec.Measure.codec x
        Response.ChoseCardType x -> word Codec.CardType.codec x
        Response.ChoseKeyword x -> word Codec.Keyword.codec x
        Response.ChoseCardName x -> word Codec.CardName.codec x
        Response.NamedToken x -> word Codec.CardName.codec x
        Response.ChoseGuess x -> shown x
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
        Response.ChoseLoopMembers x -> recipients namer thing (Set.toList x)
        Response.ChoseRepeat x -> word Codec.OptionalDecision.codec x
        Response.ChosePreventionRider x -> word Codec.OptionalDecision.codec x
        Response.ChosePrevention x -> word Codec.OptionalDecision.codec x
        Response.OrderedTimestamps {} -> Nothing
        Response.OrderedActivations {} -> Nothing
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
        Response.ChoseCost x -> word (Codec.Cost.codec Codec.Keyword.codec) (CandidateCost.cost x)
        Response.ChosePlayPermission x -> maybe (Just R.Null) (thing . fst) x
        Response.ChoseHeldPermission x -> maybe (Just R.Null) (thing . ExilePlayPermission.source) x
        Response.KeptHand {} -> Nothing
        Response.DeclaredMulligan {} -> Nothing
        Response.PutOnBottom x -> things x
        Response.TookMulliganAction {} -> Nothing
        Response.TookOpeningHandAction {} -> Nothing
        Response.TookDeckAction {} -> Nothing
        Response.ChoseOptional x -> word Codec.OptionalDecision.codec x
        Response.ChoseClause {} -> Nothing
        Response.ChoseOfferedCast x -> word Codec.OptionalDecision.codec x
        Response.ChoseOfferedTokenCopy x -> word Codec.OptionalDecision.codec x
        Response.ChoseOfferedCastSpell x -> case x of (oid, _, _) -> thing oid
        Response.ChoseMiracleReveal x -> word Codec.OptionalDecision.codec x
        Response.ChoseExtra x -> word Codec.OptionalDecision.codec x
        Response.ChoseToPay x -> word Codec.PaymentDecision.codec x
        Response.AnnouncedPhyrexianPayment x -> shown x
        Response.AnnouncedHybridPayment x -> shown x
        Response.AnnouncedHybridHalf x -> word Codec.ManaType.codec x
        Response.ChoseHybridHalf x -> word Codec.ManaSymbol.codec x
        Response.ChoseReducedCost x -> word Codec.ManaCost.codec x
        Response.AnnouncedEntwine x -> shown x
        Response.AnnouncedKicker x -> case x of
          KickerDecision.Pays n -> number n
          KickerDecision.Withdraws -> Nothing
        Response.AnnouncedBuyback x -> shown x
        Response.AnnouncedSplice x -> things x
        Response.ChoseAssistant x -> maybe (Just R.Null) seat x
        Response.ChoseAssistAmount x -> number x
        Response.ReturnedCommander x -> shown x
        Response.ChoseCommandZoneOfferFirst x -> word Codec.OptionalDecision.codec x
        Response.ChoseLibraryEnd x -> shown x
        Response.ArrangedLibraryArrivals {} -> Nothing
        Response.ArrangedLibraryCards {} -> Nothing
        Response.ArrangedHandCards {} -> Nothing
        Response.ArrangedGraveyardCards {} -> Nothing
        Response.ChoseMutateSide x -> shown x
        Response.ChoseSide x -> shown x
        Response.ChoseForage x -> shown x
        Response.ChoseParity x -> shown x
        Response.ChoseWord x -> Just (R.Text x)
        Response.ChoseLearn x -> maybe (Just R.Null) shown x
        Response.ChoseClash {} -> Nothing
        Response.ChoseTimeTravel x -> R.Array <$> traverse (\(oid, act) -> (\to as -> R.Object [(Text.pack "to", to), (Text.pack "as", as)]) <$> thing oid <*> shown act) (Map.toList x)

-- | A player, tagged as a recipient is.
player :: Reply.Namer -> PlayerId.PlayerId -> R.Reply
player namer = Reply.tagged "Player" . Reply.encode Reply.player namer

-- | A player or an object, by `chosen`'s spelling.
recipient :: Reply.Namer -> (ObjectId.ObjectId -> Maybe R.Reply) -> Recipient.Recipient -> Maybe R.Reply
recipient namer thing to = case to of
  Recipient.ToCreature oid -> thing oid
  Recipient.ToPlaneswalker oid -> thing oid
  Recipient.ToBattle oid -> thing oid
  Recipient.ToPlayer pid -> Just (player namer pid)
  Recipient.ToObject oid -> thing oid
  Recipient.ToPile _ -> Nothing
  Recipient.ToTracker _ -> Nothing

recipients :: Reply.Namer -> (ObjectId.ObjectId -> Maybe R.Reply) -> [Recipient.Recipient] -> Maybe R.Reply
recipients namer thing = fmap R.Array . traverse (recipient namer thing)
