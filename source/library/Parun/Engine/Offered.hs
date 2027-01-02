{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}

-- Whether an answer is one its prompt offers, for whoever passes on an answer
-- the engine did not just ask for: a client's reply, a scenario's script.
module Parun.Engine.Offered where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Damage as Damage
import qualified Parun.Engine.MadeUpName as MadeUpName
import qualified Parun.Engine.Resolve.Common as Common
import qualified Parun.Engine.Subtype as Subtype
import qualified Parun.Engine.Target as Target
import qualified Parun.Engine.TextWord as TextWord
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.CounterKindFor as CounterKindFor
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.ShortcutPass as ShortcutPass
import qualified Parun.Types.ShortcutRepeat as ShortcutRepeat
import qualified Parun.Types.XDecision as XDecision

-- | Whether an answer names only what its prompt offers, or stays within its
-- bounds. One outside is no choice the player was given: the engine reads it
-- with a fallback of its own.
--
-- An arm answering True outright is a prompt whose every answer is on offer, or
-- whose answer the engine judges whole; the groups below say which.
withinOffer :: Prompt.Prompt r -> r -> Bool
withinOffer prompt chosen = case prompt of
  Prompt.RandomCard names -> Foldable.elem chosen names
  Prompt.ChooseConjuredCard _ _ names -> Foldable.elem chosen names
  Prompt.RandomPlayer players -> Foldable.elem chosen players
  Prompt.RandomTarget targets -> Foldable.elem chosen targets
  Prompt.RandomClause clauses -> Foldable.elem chosen clauses
  Prompt.ChooseOpponent _ _ _ _ players -> Foldable.elem chosen players
  Prompt.ChoosePlayer _ _ _ players -> Foldable.elem chosen players
  Prompt.ChooseProliferate _ _ objects players ->
    Foldable.all (\y -> Foldable.elem y objects) (fst chosen) && Foldable.all (\y -> Foldable.elem y players) (snd chosen)
  Prompt.ChooseCardInGraveyard _ _ _ cards _ -> Foldable.elem chosen cards
  Prompt.ChooseCardFromAmong _ _ _ cards -> Foldable.elem chosen cards
  Prompt.Search _ _ cards _ -> Foldable.all (\y -> Foldable.elem y cards) chosen
  Prompt.CastWhileSearching _ _ offers -> Foldable.all (\y -> Foldable.elem y offers) chosen
  Prompt.ActivateWhileSearching _ _ offers -> Foldable.all (\y -> Foldable.elem y offers) chosen
  Prompt.ChooseTimeTravel _ _ _ objects -> Foldable.all (\y -> Foldable.elem y objects) (Map.keys chosen)
  Prompt.ChooseSacrifices _ _ _ objects _ _ -> Foldable.all (\y -> Foldable.elem y objects) chosen
  Prompt.ChooseOfferedCastSpell _ _ offers -> Foldable.elem chosen offers
  Prompt.RollDie sides -> 1 <= chosen && chosen <= sides
  Prompt.RandomNumber low high -> low <= chosen && chosen <= high
  Prompt.ChooseMixedCounterRemoval _ _ _ _ _ bearers _ -> Map.isSubmapOfBy (Map.isSubmapOfBy (<=)) chosen bearers
  Prompt.ChoosePlayerCounterRemoval _ _ _ _ _ bearers -> Map.isSubmapOfBy (Map.isSubmapOfBy (<=)) chosen bearers
  Prompt.ChooseWordSwap _ _ _ _ families newWord -> TextWord.swappable families newWord chosen
  Prompt.RandomFirstPlayer players -> Foldable.elem chosen players
  Prompt.RandomObject objects -> Foldable.elem chosen objects
  Prompt.RandomStickerSheet slots -> Foldable.elem chosen slots
  Prompt.ChooseDieResult _ _ _ _ results -> toInteger chosen < toInteger (Foldable.length results)
  Prompt.ChooseCoinResult _ _ faces _ _ -> Foldable.elem chosen faces
  Prompt.ChooseDiscard _ _ cards _ _ -> Foldable.all (\y -> Foldable.elem y cards) chosen
  Prompt.ChooseScry _ _ cards -> Foldable.all (\y -> Foldable.elem y cards) (uncurry (<>) chosen)
  Prompt.ChooseSurveil _ _ cards -> Foldable.all (\y -> Foldable.elem y cards) (uncurry (<>) chosen)
  Prompt.ChooseFateseal _ _ _ cards -> Foldable.all (\y -> Foldable.elem y cards) (uncurry (<>) chosen)
  Prompt.ChooseDefender _ _ players -> Foldable.elem chosen players
  Prompt.ChooseRingBearer _ _ objects -> Foldable.elem chosen objects
  Prompt.ChooseBolster _ _ _ objects -> Foldable.elem chosen objects
  Prompt.ChooseAmass _ _ _ objects -> Foldable.elem chosen objects
  Prompt.ChooseBlight _ _ _ objects -> Foldable.elem chosen objects
  Prompt.ChooseBehold _ _ _ objects -> Foldable.elem chosen objects
  Prompt.ChooseVote _ _ _ choices abstain -> maybe abstain (\y -> Foldable.elem y choices) chosen
  Prompt.ChooseCounterKind _ _ for kinds -> case for of
    CounterKindFor.AnotherOnPlayer _ -> Foldable.elem chosen kinds
    CounterKindFor.MovedBetween _ _ -> Foldable.elem chosen kinds
    CounterKindFor.EnteringWith _ -> Foldable.elem chosen kinds
    CounterKindFor.AnotherOn _ -> Foldable.elem chosen kinds
    CounterKindFor.PlacedOn _ -> Foldable.elem chosen kinds
    CounterKindFor.CopiedBy _ -> Foldable.elem chosen kinds
    CounterKindFor.NamedFor _ -> Foldable.elem chosen kinds
  Prompt.ChooseCounterOrNone _ _ _ _ kinds -> Foldable.all (\y -> Foldable.elem y kinds) chosen
  Prompt.ChooseDamageSource _ _ _ objects -> Foldable.elem chosen objects
  Prompt.ChooseCardInHand _ _ _ cards -> Foldable.elem chosen cards
  Prompt.ChooseAnyNumber _ _ _ _ objects _ _ -> Foldable.all (\y -> Foldable.elem y objects) chosen
  Prompt.ChooseDungeon _ _ dungeons -> Foldable.elem chosen dungeons
  Prompt.ChooseSticker _ _ _ offered -> Foldable.elem chosen offered
  Prompt.ChooseStickerOrNone _ _ _ offered -> Foldable.all (\y -> Foldable.elem y offered) chosen
  Prompt.ChooseNamePosition _ _ _ positions -> Foldable.elem chosen positions
  Prompt.ChooseHostAbility _ _ _ places -> Foldable.elem chosen places
  Prompt.ChooseTurnMarker _ _ markers -> Foldable.elem chosen markers
  Prompt.ProposeShortcut _ _ passes -> case chosen of
    Nothing -> True
    Just (ShortcutRepeat.MkShortcutRepeat which times) -> 1 <= times && Foldable.any (\(i, pass) -> i == which && times <= ShortcutPass.most pass) (zip [0 ..] (NonEmpty.toList passes))
  Prompt.ReviewShortcut _ _ _ points -> Foldable.all (\y -> Foldable.elem y points) chosen
  Prompt.ChooseCompanion _ _ companions -> Foldable.all (\y -> Foldable.elem y companions) chosen
  Prompt.ChooseRoom _ _ _ rooms -> Foldable.elem chosen rooms
  Prompt.ChooseHalf _ _ _ names -> Foldable.elem chosen names
  Prompt.ChooseWord _ _ _ offered -> Foldable.elem chosen offered
  Prompt.ChooseLegend _ _ _ objects _ -> Foldable.elem chosen objects
  Prompt.ChooseAttackTarget _ _ _ targets -> Foldable.elem chosen targets
  Prompt.ChooseDredge _ _ offers -> Foldable.all (\y -> Foldable.elem y offers) chosen
  Prompt.ChooseEnlist _ _ _ objects -> Foldable.all (\y -> Foldable.elem y objects) chosen
  Prompt.ChooseEncode _ _ _ objects -> Foldable.all (\y -> Foldable.elem y objects) chosen
  Prompt.ChooseRerolledDie _ _ _ objects -> Foldable.all (\y -> Foldable.elem y objects) chosen
  Prompt.ChooseSearchZones _ _ places -> Foldable.all (\y -> Set.member y places) chosen
  Prompt.ChooseX _ _ _ _ least greatest -> case chosen of
    XDecision.Announces x -> least <= x && Foldable.all (x <=) greatest
    XDecision.Withdraws -> True
  Prompt.ChooseLearn _ _ _ modes -> Foldable.all (\y -> Foldable.elem y modes) chosen
  Prompt.ChooseSplice _ _ _ offers -> Foldable.all (\y -> Foldable.elem y (fmap fst offers)) chosen
  Prompt.ChooseAssistant _ _ _ players -> Foldable.all (\y -> Foldable.elem y players) chosen
  Prompt.ChooseRevealOnEntry _ _ _ cards -> Foldable.all (\y -> Foldable.elem y cards) chosen
  Prompt.ChooseManaType _ _ _ types -> Foldable.elem chosen types
  Prompt.ChooseCardType _ _ _ types -> Foldable.elem chosen types
  Prompt.ChooseKeyword _ _ _ keywords -> Foldable.elem chosen keywords
  Prompt.ChooseCombatDamageMeasure _ _ _ measures -> Foldable.elem chosen (fmap fst measures)
  Prompt.ChooseColor _ _ _ colors -> Foldable.elem chosen colors
  Prompt.ChooseDesignation _ _ _ sectors -> Foldable.elem chosen sectors
  Prompt.ChooseProtector _ _ _ players _ -> Foldable.elem chosen players
  Prompt.ChooseActivePlayer _ _ players -> Foldable.elem chosen players
  Prompt.ChooseExilesFromGraveyard _ _ _ cards _ -> Foldable.all (\y -> Foldable.elem y cards) chosen
  Prompt.ChooseMaterials _ _ _ objects _ _ -> Foldable.all (\y -> Foldable.elem y objects) chosen
  Prompt.ChooseExilesTotalling _ _ _ _ cards _ _ _ -> Foldable.all (\y -> Foldable.elem y (fmap fst cards)) chosen
  Prompt.ChoosePermanent _ _ _ objects _ _ -> Foldable.elem chosen objects
  Prompt.ChooseForTotalPower _ _ _ _ objects _ -> Foldable.all (\y -> Foldable.elem y (fmap fst objects)) chosen
  Prompt.ChooseTaps _ _ _ _ objects _ -> Foldable.all (\y -> Foldable.elem y objects) chosen
  Prompt.ChooseReturns _ _ _ objects _ -> Foldable.all (\y -> Foldable.elem y objects) chosen
  Prompt.ChooseExiles _ _ _ objects _ -> Foldable.all (\y -> Foldable.elem y objects) chosen
  Prompt.ChooseCounterRemoval _ _ _ objects -> Foldable.elem chosen objects
  Prompt.ChooseCounterRemovalAmong _ _ _ _ bearers -> Map.isSubmapOfBy (<=) chosen bearers
  Prompt.ChooseCounterRemovalAtLeast _ _ _ _ bearers -> Map.isSubmapOfBy (<=) chosen bearers
  Prompt.ChooseCounterRemovalUpTo _ _ _ _ bearers -> Map.isSubmapOfBy (<=) chosen bearers
  Prompt.ChooseDistribution _ _ _ fewest total candidates -> Common.distributes fewest total candidates chosen
  Prompt.ChooseDivision _ _ _ dividing targets -> Target.divides dividing targets chosen
  Prompt.ChooseAttachment _ _ _ objects -> Foldable.elem chosen objects
  Prompt.ChoosePlayPermission _ _ _ permissions -> Foldable.elem chosen permissions
  Prompt.ChooseHeldPermission _ _ _ permissions -> Foldable.elem chosen permissions
  Prompt.ChooseClause _ _ _ _ _ clauses neither _ -> maybe neither (\y -> Foldable.elem y clauses) chosen
  Prompt.ChooseModes _ _ _ modes _ -> Foldable.all (\y -> Set.member y modes) chosen
  Prompt.ChooseManaToSpend _ _ units -> Foldable.elem chosen units
  Prompt.ChooseManaSpentOnX _ _ _ shares -> Foldable.elem chosen shares
  Prompt.AnnouncePhyrexianPayment _ _ _ _ payments -> Foldable.elem chosen payments
  Prompt.AnnounceHybridPayment _ _ _ _ payments -> Foldable.elem chosen payments
  Prompt.AnnounceHybridHalf _ _ _ _ types -> Foldable.elem chosen types
  Prompt.ChooseHybridHalf _ _ _ _ symbols -> Foldable.elem chosen symbols
  Prompt.ChooseReducedCost _ _ _ costs -> Foldable.elem chosen costs
  Prompt.Bottom _ _ cards _ -> Foldable.all (\y -> Foldable.elem y cards) chosen
  Prompt.MulliganAction _ _ actions -> Foldable.all (\y -> Foldable.elem y actions) chosen
  Prompt.OpeningHandAction _ _ actions -> Foldable.all (\y -> Foldable.elem y actions) chosen
  Prompt.DeckAction _ _ actions -> Foldable.all (\y -> Foldable.elem y actions) chosen
  Prompt.ChooseCost _ _ _ costs _ _ -> Foldable.elem chosen costs
  Prompt.ChooseManaSource _ _ _ candidates _ -> Foldable.all (\y -> Foldable.elem y candidates) chosen
  Prompt.ChooseExtraManaSource _ _ candidates -> Foldable.all (\y -> Foldable.elem y candidates) chosen
  Prompt.ChooseCopyTarget _ _ _ objects -> Foldable.all (\y -> Foldable.elem y objects) chosen
  Prompt.ChooseManaYield _ _ _ options -> Foldable.elem chosen options
  Prompt.ChooseLoopMembers _ _ _ howMany members -> Foldable.all (\y -> Foldable.elem y members) chosen && (howMany /= LoopMembers.One || Foldable.length chosen == 1)
  Prompt.ChoosePile _ _ _ piles _ -> Foldable.elem chosen piles
  Prompt.ChooseFromOutsideTheGame _ _ cards least most -> Foldable.all (\y -> Foldable.elem y (fmap fst cards)) chosen && least <= List.genericLength chosen && List.genericLength chosen <= most
  Prompt.DeclareAttackers _ _ attackers -> Foldable.all (\y -> Foldable.elem y attackers) chosen
  Prompt.DeclareBands _ _ attackers -> Foldable.all (Foldable.all (\y -> Foldable.elem y (fmap fst attackers))) chosen
  Prompt.DividePiles _ _ creatures _ -> Foldable.all (Foldable.all (\y -> Foldable.elem y creatures)) chosen
  Prompt.DeclareBlockers _ _ blockers attackers -> Foldable.all (\y -> Foldable.elem y (fmap fst blockers)) (Map.keys chosen) && Foldable.all (Foldable.all (\y -> Foldable.elem y attackers)) chosen
  Prompt.ChooseTargets _ _ _ offered -> Map.isSubmapOfBy (\picked (_, legal) -> Set.isSubsetOf picked legal) chosen offered
  Prompt.AnnounceTargets _ _ _ offered -> Foldable.all (\y -> Map.member y offered) (Map.keys chosen)
  Prompt.AssignCombatDamage _ _ _ offered _ _ power -> Damage.wellFormedAssignment offered power chosen
  Prompt.ChooseRedistribution _ _ totals -> Foldable.all (\y -> Foldable.elem y (fmap fst totals)) (Map.keys chosen <> Map.elems chosen)
  Prompt.ChooseDistributedMovedCounters _ _ _ _ _ candidates -> Foldable.all (\y -> Foldable.elem y candidates) (Map.keys chosen)
  Prompt.ChooseMovedCounters _ _ _ _ available -> Map.isSubmapOfBy (<=) chosen available
  Prompt.ChooseMovedCountersAtLeastOne _ _ _ _ available -> Map.isSubmapOfBy (<=) chosen available
  Prompt.ChooseStoredRerolls _ _ _ stored -> Map.isSubmapOfBy (<=) chosen stored
  -- Indices into the results offered.
  Prompt.RerollDice _ _ results _ -> Foldable.all (< List.genericLength (NonEmpty.toList results)) chosen
  -- An index into the list offered.
  Prompt.ChooseReplacement _ _ entries -> indexInto entries chosen
  Prompt.ChooseEntryOption _ _ _ options -> indexInto options chosen
  Prompt.ChooseDelayedTriggerEvent _ _ _ events -> indexInto (NonEmpty.toList events) chosen
  Prompt.ChooseTurnEffect _ _ _ effects -> indexInto (NonEmpty.toList effects) chosen
  Prompt.ChooseTriggeredAbility _ _ _ entries -> indexInto (NonEmpty.toList entries) chosen
  Prompt.ChooseActivatedAbility _ _ _ _ abilities -> indexInto (NonEmpty.toList abilities) chosen
  Prompt.ChooseRollModifier _ _ modifiers -> indexInto (NonEmpty.toList modifiers) chosen
  -- A permutation of the indices of what is ordered (Parun.Engine.Game.permute).
  Prompt.OrderTriggers _ _ entries -> permutationOf entries chosen
  Prompt.OrderTimestamps _ _ objects -> permutationOf objects chosen
  Prompt.OrderActivations _ _ objects -> permutationOf objects chosen
  Prompt.OrderEntries _ _ objects -> permutationOf objects chosen
  Prompt.OrderComponentCards _ _ _ printings -> permutationOf printings chosen
  Prompt.ChooseStickerKeeper _ _ printings -> chosen < Natural.length printings
  Prompt.ChooseTokenKind _ _ _ kinds -> chosen < Natural.length kinds
  Prompt.KeepHand _ _ hands -> chosen < Natural.length hands
  Prompt.OrderCostComponents _ _ components -> permutationOf components chosen
  Prompt.OrderForEach _ _ _ recipients -> permutationOf recipients chosen
  Prompt.ArrangeLibraryCards _ _ objects -> permutationOf objects chosen
  Prompt.ArrangeHandCards _ _ objects -> permutationOf objects chosen
  Prompt.ArrangeLibraryArrivals _ _ _ objects -> permutationOf objects chosen
  Prompt.Shuffle objects -> List.sort chosen == List.sort objects
  -- A number up to a bound.
  Prompt.ChooseAssistAmount _ _ _ most -> chosen <= most
  Prompt.ChoosePaidEnergy _ _ _ most -> chosen <= most
  Prompt.ChooseNumber _ _ _ least _ most except -> least <= chosen && Foldable.all (chosen <=) most && Set.notMember chosen except
  -- Every value of the answer's type is on offer: a yes or no, a coin face, a
  -- side, an end of the library, a decision whose every arm the prompt allows.
  Prompt.CallCoin {} -> True
  Prompt.ChooseGuess {} -> True
  Prompt.FlipCoin -> True
  Prompt.Concede {} -> True
  Prompt.ChooseBuyback {} -> True
  Prompt.ChooseEntwine {} -> True
  Prompt.ChooseKicker {} -> True
  Prompt.ChooseExert {} -> True
  Prompt.ChooseExplore {} -> True
  Prompt.ChooseLandOrNonland {} -> True
  Prompt.ChooseRiot {} -> True
  Prompt.ChooseUnleash {} -> True
  Prompt.ChooseTribute {} -> True
  Prompt.ChooseRepeat {} -> True
  Prompt.ChoosePreventionRider {} -> True
  Prompt.ChoosePrevention {} -> True
  Prompt.ChooseRedirect {} -> True
  Prompt.ChooseCombatDamageOption {} -> True
  Prompt.ChooseSubstitute {} -> True
  Prompt.ChoosePayLifeOnEntry {} -> True
  Prompt.ChoosePutExiledOnEntry {} -> True
  Prompt.ChooseTurnUpAttachment {} -> True
  Prompt.ChooseCommandZoneOfferFirst {} -> True
  Prompt.ChooseOptional {} -> True
  Prompt.ChooseToPay {} -> True
  Prompt.ChooseForage {} -> True
  Prompt.ChooseParity {} -> True
  Prompt.ChooseMutateSide {} -> True
  Prompt.ChooseSide {} -> True
  Prompt.ChooseLibraryEnd {} -> True
  Prompt.OfferedCast {} -> True
  Prompt.OfferedTokenCopy {} -> True
  Prompt.OfferedMiracleReveal {} -> True
  Prompt.OfferedExtra {} -> True
  Prompt.Rethrow {} -> True
  Prompt.ReverseManaAbilities {} -> True
  Prompt.PayLifeForMana {} -> True
  Prompt.ReturnCommander {} -> True
  Prompt.DeclareMulligan {} -> True
  -- A subtype of the prompt's family (CR 205.3), of its list where it has one.
  Prompt.ChooseSubtype _ _ _ family among -> Subtype.offered family among chosen
  -- Any card name, an open class the prompt does not list (its
  -- interpreter's question).
  Prompt.ChooseCardName {} -> True
  Prompt.NameToken _ _ _ letters _ -> Maybe.isJust (MadeUpName.accepted letters chosen)
  -- CR 706.2b: one of the dice shown, moved a way the modifier offers.
  Prompt.AdjustDieRoll _ _ results _ ways _ -> Foldable.all (\(index, way) -> indexInto (Foldable.toList results) index && Foldable.elem way ways) chosen
  -- CR 706.2: one of the dice shown, and one of the numbers.
  Prompt.SwapDieRoll _ _ _ results numbers -> Foldable.all (\(index, which) -> indexInto (Foldable.toList results) index && indexInto (Foldable.toList numbers) which) chosen
  -- A distribution rather than a pick from a list, judged whole by the engine.
  Prompt.AllocateDamage {} -> True
  Prompt.ArrangeGraveyardCards {} -> True
  Prompt.ChooseClash {} -> True
  Prompt.ChooseReadAheadChapter {} -> True
  Prompt.ChooseAction _ _ menu -> Foldable.elem chosen menu
  -- Never answered by an Answer: the engine's own lookups.
  Prompt.LookUpCard {} -> True
  Prompt.ReferenceCards {} -> True
  Prompt.ReferenceNames {} -> True
  Prompt.ReferenceWatermarks -> True

indexInto :: [a] -> Natural.Type.Natural -> Bool
indexInto offered i = toInteger i < toInteger (Foldable.length offered)

permutationOf :: [a] -> [Natural.Type.Natural] -> Bool
permutationOf offered order = List.sort order == zipWith const [0 ..] offered
