{-# LANGUAGE Safe #-}

-- CR 702.3b / 302.6 / 514.2 / 702.9b / 702.28b / 702.14c / 509.1a / 508.1f / 122.2 / 613.11:
-- the continuous effects that let a creature attack past defender or summoning
-- sickness, block past flying, shadow, landwalk or being tapped, have its {T}
-- and {Q} abilities activated past summoning sickness, keep its damage
-- through cleanup, attack without tapping, or keep its counters as it changes
-- zones. Printed rows and the rows a
-- resolution stored (Parun.Types.ActiveRuleWaiver) alike. One of the modules on the axis CR 613.11 reaches past
-- the layer system, alongside Parun.Engine.BlockPermission and
-- Parun.Engine.CombatRestriction; none is a layer.
--
-- The only reader of Parun.Types.RulePermission. Parun.Engine.Combat,
-- Parun.Engine.Cost, Parun.Engine.Damage and Parun.Engine.Event.Carry ask for a
-- map of waivers, a set of block pairs or a yes, and never learn which card
-- produced one.
module Parun.Engine.RulePermission where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.Rewrite as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.WordSwap as WordSwap
import qualified Parun.Types.ActiveRuleWaiver as ActiveRuleWaiver
import qualified Parun.Types.AimedAt as AimedAt
import qualified Parun.Types.AimedPlayers as AimedPlayers
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.RulePermission as RulePermission
import qualified Parun.Types.RuleWaiver as RuleWaiver
import qualified Parun.Types.StoredEffects as StoredEffects

-- CR 702.3b / 302.6: which of `candidates` an effect in force right now lifts
-- which rule for, and at which CR 508.1b announcements: Nothing is every one,
-- Just the (defending player, kind) pairs a target-bound permission names
-- (Frenzied Saddlebrute). Two permissions lifting one rule reach the union, an
-- unbound one absorbing the rest. Parun.Engine.KeywordCostRestriction.prohibited's body,
-- gate for gate: the same CR 305.7 and CR 613.1f ability losses asked of the
-- source, the same CR 612.1 word swap over its affected set, read against the
-- FULL projection (CR 613.11).
waivers :: [ObjectId.ObjectId] -> GameState.GameState -> Map.Map (ObjectId.ObjectId, RuleWaiver.RuleWaiver) (Maybe (Set.Set (PlayerId.PlayerId, AttackTargetKind.AttackTargetKind)))
waivers candidates gs = Map.fromListWith (liftA2 Set.union) (fmap (\(candidate, waiver, reach, _) -> ((candidate, waiver), reach)) (granted candidates gs))

-- CR 702.9b / 702.17b / 702.28b / 702.14c: which (blocker, attacker) pairs among
-- `blockers` and `attackers` a permission in force lifts `waiver`'s evasion for
-- (Dragon Hunter's flying, Aetherflame Wall's shadow, Street Savvy's landwalk), its attackers filter matched in the blocker's context (CR 509.1a), as
-- Parun.Engine.BlockCost matches its own. CombatRestriction.barredBlocks reads
-- each pair's blocker with reach too (CR 609.4).
--
-- Unprinted: an against on this waiver would need a reach keyed by the
-- attacker's defending player; Parun.FilterPositionLintSpec's "CR 508.1b no
-- card writes an against on a waiver attacking does not ask" keeps it out.
blockWaived :: RuleWaiver.RuleWaiver -> [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> GameState.GameState -> Set.Set (ObjectId.ObjectId, ObjectId.ObjectId)
blockWaived waiver blockers attackers gs = Map.keysSet (blockWaivedBy (\waives -> if waives == waiver then Just () else Nothing) blockers attackers gs)

-- blockWaived over the waivers `select` picks, each pair keyed to what it
-- picked from them: the sides RuleWaiver.ShadowEvasion names, or the landwalk
-- criteria RuleWaiver.LandwalkEvasion names (Gosta Dirk's islandwalk), Nothing
-- for every landwalk (Street Savvy).
blockWaivedBy :: (Ord a) => (RuleWaiver.RuleWaiver -> Maybe a) -> [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> GameState.GameState -> Map.Map (ObjectId.ObjectId, ObjectId.ObjectId) (Set.Set a)
blockWaivedBy select blockers attackers gs = Map.fromListWith Set.union $ do
  (blocker, waives, _, wanted) <- granted blockers gs
  picked <- Maybe.maybeToList (select waives)
  attacker <- attackers
  Monad.guard (Maybe.maybe True (Filter.matches (Projection.pairwiseContext gs blocker) (Projection.viewOfObject attacker gs)) wanted)
  pure ((blocker, attacker), Set.singleton picked)

-- CR 122.2: does an ability of `oid` keep its counters on it as it leaves the
-- zone it is in on `gs`? Asked of the object's OWN rows alone, wherever it is:
-- the ability works "only if it has that ability in the zone it's moving from"
-- (Skullbriar, the Walking Grave's ruling, 2011-09-22). A card exiled face down
-- has no characteristics (CR 406.3a), so no ability to keep them with.
--
-- Unprinted: a permission keeping another object's counters, which
-- Parun.FilterPositionLintSpec's "CR 122.2 no card keeps the counters on
-- another object" keeps out of card data.
keepsCounters :: ObjectId.ObjectId -> GameState.GameState -> Bool
keepsCounters oid gs =
  not (maybe False Object.exiledFaceDown (Game.lookupObject oid gs))
    && Foldable.any (\(_, waiver, _, _) -> waiver == RuleWaiver.CounterLoss) (grantedBy [oid] [oid] gs)

-- Every (candidate, waiver, reach, attackers) row in force: `waivers`' walk,
-- the attackers filter under the source's CR 612.1 word swap. A stored row
-- names neither a reach nor an attackers filter: Parun.Types.WaiveRule carries
-- no field for one.
--
-- Unprinted: a stored row waiving any rule but RuleWaiver.AttackTap,
-- RuleWaiver.Defender and RuleWaiver.BlockLimit, which Parun.EffectLintSpec's
-- "CR 611.2c no card writes a stored waiver of a rule no resolution lifts"
-- keeps out of card data.
granted :: [ObjectId.ObjectId] -> GameState.GameState -> [(ObjectId.ObjectId, RuleWaiver.RuleWaiver, Maybe (Set.Set (PlayerId.PlayerId, AttackTargetKind.AttackTargetKind)), Maybe (Filter.Type.Filter Keyword.Keyword))]
granted candidates gs =
  let -- CR 611.2c: a stored row's class and gate re-read live, CR 109.5's "you"
      -- the STORED controller (Parun.Types.ActiveRuleWaiver). A gate naming a
      -- source that left reads it gone, not its last known information
      -- (docs/decisions/johans-waiver-lapses-once-johan-leaves-the-battlefield.md).
      fromStored row =
        let context = Projection.sourceContext gs (Just (ActiveRuleWaiver.controller row)) (ActiveRuleWaiver.source row)
            holds = Condition.holds (Projection.fullView gs) context gs (ActiveRuleWaiver.source row)
         in if Foldable.all holds (ActiveRuleWaiver.while row)
              then (\candidate -> (candidate, ActiveRuleWaiver.waives row, Nothing, Nothing)) <$> filter (\candidate -> Filter.matches context (Projection.viewOfObject candidate gs) (ActiveRuleWaiver.affected row)) candidates
              else []
   in grantedBy (Set.toList (GameState.battlefield gs)) candidates gs
        <> Foldable.concatMap fromStored (StoredEffects.ruleWaivers (GameState.stored gs))

-- `granted`'s rows from the abilities of `sources` alone.
grantedBy :: [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> GameState.GameState -> [(ObjectId.ObjectId, RuleWaiver.RuleWaiver, Maybe (Set.Set (PlayerId.PlayerId, AttackTargetKind.AttackTargetKind)), Maybe (Filter.Type.Filter Keyword.Keyword))]
grantedBy sources candidates gs =
  let anySetter = Projection.anySetsLandSubtype gs
      removed = Projection.abilityRemoval gs
      -- One whole-board projection and one grant walk for the whole walk, both
      -- unforced until some permanent actually reaches `named`.
      pcs = Projection.projectAll gs
      grants = Projection.controlGrants gs
      named source affected candidate = Projection.affectsOn pcs grants source candidate affected gs
      -- CR 613.1f: what a stored grant gave the permanent (Prison Barricade's
      -- kicked entry), with no CR 612.1 word swap (CR 612.3).
      grantedRules = Projection.grantedRuleAbilities gs
      fromGrant source = Foldable.concatMap (fromPermission source []) (RuleAbilities.rulePermissions (grantedRules source))
      fromPermanent source = case RuleAbilities.rulePermissions (Projection.ruleAbilitiesOf source gs) of
        -- Every source in almost every game.
        [] -> []
        permissions ->
          if Projection.liveAfterLayers anySetter source gs
            && not (removed source)
            then Foldable.concatMap (fromPermission source (Projection.readerTextChanges source gs)) permissions
            else []
      -- The "as long as" (CR 611.3a), BlockPermission's `granted`: asked once
      -- per permission, against the source, since CR 109.5 fixes the "you"
      -- inside it.
      gated source changes permission = case RulePermission.while permission of
        Nothing -> True
        Just condition ->
          Condition.holds
            (Projection.fullView gs)
            (Projection.sourceContext gs (Projection.controllerOf source gs) source)
            gs
            source
            (if Foldable.null changes then condition else Projection.rewriteCondition changes condition)
      -- CR 109.5: the "you" of "your opponents" is the source's controller. A
      -- slot names nobody, a static ability having no resolution to fill one.
      reach source permission = case RulePermission.against permission of
        Nothing -> Nothing
        -- Unprinted: a permanents filter on a waiver would need a reach
        -- keyed by permanent; Parun.FilterPositionLintSpec's "CR 508.1c no
        -- card writes a permanents filter on a rule permission" keeps it out.
        Just (AimedAt.MkAimedAt defenders kinds _) ->
          let players = case (defenders, Projection.controllerOf source gs) of
                (AimedPlayers.Scoped scope, Just you) -> filter (\pid -> PlayerEffect.inScopeWithin (Just source) (Just you) pid you gs scope) (GameState.seating gs)
                (AimedPlayers.BoundPlayer bound, _) -> [bound]
                _ -> []
           in Just (Set.fromList ((,) <$> players <*> Set.toList kinds))
      fromPermission source changes permission =
        let affected = RulePermission.affected permission
            attackers = (if Foldable.null changes then id else WordSwap.rewrite changes) <$> RulePermission.attackers permission
            -- CR 612.2: a land type word in the landwalk named is a word a
            -- text change reaches, as in the attackers filter.
            waives = case RulePermission.waives permission of
              RuleWaiver.LandwalkEvasion criterion | not (Foldable.null changes) -> RuleWaiver.LandwalkEvasion (WordSwap.rewrite changes <$> criterion)
              waiver -> waiver
         in if gated source changes permission
              then (\candidate -> (candidate, waives, reach source permission, attackers)) <$> filter (named source (if Foldable.null changes then affected else Projection.rewriteAffected changes affected)) candidates
              else []
   in Foldable.concatMap (\source -> fromPermanent source <> fromGrant source) sources
