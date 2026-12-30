{-# LANGUAGE Safe #-}

-- CR 509.1b / 509.1d / 613.11: the continuous effects that make blocking cost
-- something, past the layer system.
--
-- Unlike a cost to attack (CR 508.1b), CR 509.1d totals over the chosen
-- creatures: what a creature blocks decides only whether a cost with an
-- attacker filter is owed, never how often.
module Parun.Engine.BlockCost where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.Rewrite as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Types.BlockCost as BlockCost
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PairwiseFrame as PairwiseFrame
import qualified Parun.Types.PerCreature as PerCreature
import qualified Parun.Types.RowSource as RowSource
import qualified Parun.Types.RuleAbilities as RuleAbilities

-- CR 509.1d read for one creature chosen to block `blocked`. One entry per cost
-- in force, unpooled, because CR 509.1d is what totals them.
--
-- Each share is tagged with the permanent that printed it, which its non-mana
-- half is paid against.
costsOn :: ObjectId.ObjectId -> Set.Set ObjectId.ObjectId -> GameState.GameState -> [(ObjectId.ObjectId, Cost.Cost Keyword.Keyword)]
costsOn blocker blocked gs =
  let -- Hoisted out of the walk as AttackCost.costsOn hoists them, and both
      -- unforced until some permanent actually declares a cost.
      anySetter = Projection.anySetsLandSubtype gs
      removed = Projection.abilityRemoval gs
      -- CR 613.11 puts these effects after every layer, so the subject set is
      -- read against the FULL projection rather than a partial one.
      view = Projection.project blocker gs
      grants = Projection.controlGrants gs
      -- CR 613.1f: what a stored grant gave the permanent, whose gates
      -- Projection.grantedRuleAbilities has asked already, with no CR 612.1
      -- word swap (CR 612.3).
      grantedRules = Projection.grantedRuleAbilities gs
      fromGrant source = Foldable.concatMap (fromCost source) (RuleAbilities.blockCosts (grantedRules source))
      fromPermanent source = case RuleAbilities.blockCosts (Projection.ruleAbilitiesOf source gs) of
        [] -> []
        costs ->
          -- CR 305.7's basic-land subtype set, and CR 604.2 against a CR 613.1f
          -- layer-6 removal (data/scenarios/combat-cost's
          -- cr-305-7-an-animated-hollow-warrior-set-to-mountain-costs-nothing-to-block).
          if Projection.liveAfterLayers anySetter source gs
            && not (removed source)
            then
              -- CR 612.1 over the source's own text, where the cost is printed.
              let changes = Projection.readerTextChanges source gs
               in Foldable.concatMap (fromCost source) (if Foldable.null changes then costs else fmap (Projection.rewriteBlockCost changes) costs)
            else []
      -- CR 509.1d reads the share live, here; the lock-in belongs to
      -- Parun.Engine.Combat.declareBlockers. CR 109.5's "you" for the count is
      -- the taxing permanent's controller, and the source is the permanent
      -- itself, so that a Filter.IsSource written inside the count names it.
      --
      -- An unanswerable count contributes no symbols rather than blocking the
      -- block.
      --
      -- Unprinted: a share counting the blocker's own counters, which would
      -- bind the blocker as AttackCost.costsOn binds the attacker;
      -- Parun.EffectLintSpec's "a combat cost's counted share aims only at the
      -- slot its frame binds" keeps it out of card data.
      shareOf you source bc = case BlockCost.perBlocker bc of
        PerCreature.Fixed cost -> [cost]
        PerCreature.Counted quantity ->
          let context = Projection.sourceContext gs you source
              generic n = Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic (Integer.toNaturalSaturating n)])) []
           in Maybe.maybeToList (fmap generic (Quantity.evaluate (Projection.fullView gs) context gs source quantity))
      -- CR 509.1b: "can't block [these] creatures unless", so the cost is owed
      -- only for a block of an attacker the filter names, read from the blocker
      -- or from the cost's own source (CR 109.5).
      blockerContext = Projection.pairwiseContext gs blocker
      taxes you source bc = case BlockCost.attackers bc of
        Nothing -> True
        Just wanted ->
          let context = case BlockCost.frame bc of
                PairwiseFrame.Counterpart -> blockerContext
                PairwiseFrame.Source -> Projection.sourceContext gs you source
           in Foldable.any (\attacker -> Filter.matches context (Projection.viewOfObject attacker gs) wanted) (Set.toList blocked)
      -- CR 611.3a: asked live, once per cost, with CR 109.5's "you" the cost's
      -- own.
      inForce you source bc = case BlockCost.while bc of
        Nothing -> True
        Just condition ->
          Condition.holds
            (Projection.fullView gs)
            (Projection.sourceContext gs you source)
            gs
            source
            condition
      fromCost source = fromCostAs (Projection.controllerOf source gs) source
      -- `you` is CR 109.5's "you" of the cost's own words: a printed cost's is
      -- its permanent's controller.
      fromCostAs you source bc =
        if inForce you source bc
          && taxes you source bc
          && Projection.affectsFramed (\context -> context {Filter.perspective = you}) grants (Projection.fullViewGiven Map.empty grants gs) source blocker (BlockCost.subject bc) view gs
          then fmap ((,) source) (shareOf you source bc)
          else []
      -- CR 611.2a: a cost a resolution installed, read over the one player it
      -- charges, the blocker's controller (CR 509.1d). Its "you" is the row's
      -- controller and its tag the object that resolved.
      fromRows =
        foldMap
          ( \pid ->
              Foldable.concatMap
                (\(row, bc) -> foldMap (\source -> fromCostAs (RowSource.controller row) source bc) (RowSource.object row))
                (Maybe.mapMaybe (traverse (either (const Nothing) Just)) (PlayerEffect.combatCostsOver pid gs))
          )
          (Projection.controllerOf blocker gs)
   in Foldable.concatMap (\source -> fromPermanent source <> fromGrant source) (Set.toList (GameState.battlefield gs))
        <> fromRows

-- CR 509.1d: every cost in force on every creature this declaration chooses as a
-- blocker. Charged once per creature and not once per pair.
--
-- A list and not one added-up cost: Parun.Engine.Cost.payToll pools the mana so
-- CR 509.1e opens one window and pays each non-mana half against its own tag.
--
-- An entry naming no attacker is not a chosen creature (CR 509.1a), and
-- Parun.Engine.Combat's declaration map can carry an empty set.
--
-- CR 509.1d's lock-in is the caller's to honour: Combat.declareBlockers calls
-- this once, binds the result, and pays that.
totalCost :: Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId) -> GameState.GameState -> [(ObjectId.ObjectId, Cost.Cost Keyword.Keyword)]
totalCost declaration gs =
  Foldable.concatMap (\(blocker, blocked) -> costsOn blocker blocked gs) (Map.toList (Map.filter (not . Set.null) declaration))
