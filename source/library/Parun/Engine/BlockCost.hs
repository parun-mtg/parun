{-# LANGUAGE Safe #-}

-- CR 509.1b / 509.1d / 613.11: the continuous effects that make BLOCKING COST
-- something. One of the modules on the axis CR 613.11 reaches past the layer
-- system (alongside Parun.Engine.PlayerEffect, Parun.Engine.BlockRequirement,
-- Parun.Engine.AttackRequirement, Parun.Engine.CombatRestriction and
-- Parun.Engine.AttackCost). None is a layer, and no layer of
-- Parun.Engine.Projection rewrites them.
--
-- Parun.Engine.AttackCost's twin: an attack is announced against something (CR
-- 508.1b) and a cost to attack may be judged against it, while CR 509.1d totals a
-- cost to block over the chosen CREATURES. What a creature blocks decides only
-- WHETHER a cost with an attacker filter is owed (Hipparion), never how often.
--
-- The only reader of Parun.Types.BlockCost. Parun.Engine.Combat asks for COSTS and
-- never learns which card wrote one -- each cost is tagged with the PERMANENT it
-- is printed on, or the object whose resolution installed it (costsOn below),
-- which is an id and not an identity: Combat pays what the tag names and never
-- reads its text.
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

-- CR 509.1d read for ONE creature chosen to block `blocked`: what must its
-- controller pay for it to block? One entry per printed cost in force, unpooled,
-- because CR 509.1d is what totals them.
--
-- A cost carrying an attacker filter is owed when ANY of `blocked` matches it,
-- read in the blocker's context as CombatRestriction.cantBlockCreatures reads its
-- own pairwise filter (CR 509.1b). A creature blocking two attackers under a
-- Palace Guard still owes each share ONCE, which is CR 509.1d totalling over the
-- chosen creatures.
--
-- Each share is TAGGED with the permanent that printed it, AttackCost.costsOn's
-- pairing and its reason: CR 509.1d adds several printed costs into one total, so
-- the total is on no object, while each PART is on the permanent whose text
-- states it.
--
-- Empty for the board almost every game is played on: the battlefield walk stops
-- at `Face.blockCosts face` for every permanent that prints none, so no projection
-- is forced (#200).
costsOn :: ObjectId.ObjectId -> Set.Set ObjectId.ObjectId -> GameState.GameState -> [(ObjectId.ObjectId, Cost.Cost Keyword.Keyword)]
costsOn blocker blocked gs =
  let -- Hoisted out of the walk as AttackCost.costsOn hoists them, and both
      -- unforced until some permanent actually declares a cost.
      setEffs = Projection.setLandSubtypeEffects gs
      removed = Projection.abilityRemoval gs
      -- CR 613.11 puts these effects after every layer, so the subject set is
      -- read against the FULL projection rather than a partial one.
      view = Projection.project blocker gs
      grants = Projection.controlGrants gs
      -- CR 613.1f: what a stored grant gave the permanent, whose gates
      -- Projection.grantedRuleAbilities has asked already, with no CR 612.1
      -- word swap (CR 612.3) -- CombatRestriction.gathered's reading.
      grantedRules = Projection.grantedRuleAbilities gs
      fromGrant source = Foldable.concatMap (fromCost source) (RuleAbilities.blockCosts (grantedRules source))
      fromPermanent source = case RuleAbilities.blockCosts (Projection.ruleAbilitiesOf source gs) of
        -- Every permanent in almost every game.
        [] -> []
        costs ->
          -- The same two ability losses AttackCost.costsOn asks about: CR
          -- 305.7's basic-land subtype set, and CR 604.2 against a CR 613.1f
          -- layer-6 removal.
          --
          -- Proved by Parun.CombatEffectSpec's LandSubtypeStrip case "an
          -- animated Hollow Warrior set to Mountain costs nothing to block",
          -- which is where the group's per-reader case for this copy of the
          -- guard lives.
          if (Foldable.null setEffs || Projection.liveAfterLayers setEffs source gs)
            && not (removed source)
            then
              -- CR 612.1 over the source's own text, CombatRestriction.gathered's
              -- reading: the swap is the source's, as the cost is printed there.
              let changes = Projection.readerTextChanges source gs
               in Foldable.concatMap (fromCost source) (if Foldable.null changes then costs else fmap (Projection.rewriteBlockCost changes) costs)
            else []
      -- CR 509.1d reads the share LIVE, here, from the board the caller handed
      -- this function; the lock-in belongs to Parun.Engine.Combat.declareBlockers,
      -- which binds totalCost's answer once. CR 109.5's "you" for the count is the
      -- taxing permanent's controller, and the source is the permanent itself so
      -- that a Filter.IsSource written inside the count names it.
      --
      -- An unanswerable count contributes no symbols rather than blocking the
      -- block -- the honest reading, since a Quantity that cannot say how many has
      -- not said "many".
      --
      -- Unprinted: a share counting the blocker's own counters, which would bind
      -- the blocker as AttackCost.costsOn binds the attacker; Parun.EffectLintSpec's
      -- "a combat cost's counted share aims only at the slot its frame binds"
      -- keeps it out of card data.
      shareOf you source bc = case BlockCost.perBlocker bc of
        PerCreature.Fixed cost -> [cost]
        PerCreature.Counted quantity ->
          let context = Projection.sourceContext gs you source
              generic n = Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic (Integer.toNaturalSaturating n)])) []
           in Maybe.maybeToList (fmap generic (Quantity.evaluate (Projection.fullView gs) context gs source quantity))
      -- CR 509.1b: "can't block [these] creatures unless", so the cost is owed
      -- only for a block of an attacker the filter names, read from the blocker
      -- or, CR 109.5, from the cost's own source (Heat Wave's "you control").
      blockerContext = Projection.pairwiseContext gs blocker
      taxes you source bc = case BlockCost.attackers bc of
        Nothing -> True
        Just wanted ->
          let context = case BlockCost.frame bc of
                PairwiseFrame.Counterpart -> blockerContext
                PairwiseFrame.Source -> Projection.sourceContext gs you source
           in Foldable.any (\attacker -> Filter.matches context (Projection.viewOfObject attacker gs) wanted) (Set.toList blocked)
      -- CR 611.3a: an "as long as" is asked live, once per cost, with CR
      -- 109.5's "you" the cost's own.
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
      -- CR 611.2a: a cost a resolution installed (War Cadence's "this
      -- turn"), read over the one player it charges, the blocker's controller
      -- (CR 509.1d). Its "you" is the row's controller and its tag the object
      -- that resolved, AttackCost.costsOn's reading of a stored row.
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

-- CR 509.1d: every printed cost in force on every creature this declaration
-- chooses as a blocker, determined together. Charged once per CREATURE and not
-- once per pair, which is the rule's own unit -- a blocker assigned to two
-- attackers pays its share once.
--
-- A LIST and not one added-up cost, AttackCost.totalCost's shape and its reason:
-- the adding is Parun.Engine.Cost.payToll's, which pools the mana so CR 509.1e
-- opens ONE window and pays each non-mana half against its own tag.
--
-- An entry naming NO attacker is not a chosen creature: CR 509.1a chooses a
-- creature by choosing something for it to block, and Parun.Engine.Combat's
-- declaration map can carry an empty set.
--
-- CR 509.1d then locks the total in, which is the CALLER's to honour and cannot be
-- honoured here: this is a pure function of a game state.
-- Combat.declareBlockers calls it once, binds the result, and pays THAT.
totalCost :: Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId) -> GameState.GameState -> [(ObjectId.ObjectId, Cost.Cost Keyword.Keyword)]
totalCost declaration gs =
  Foldable.concatMap (\(blocker, blocked) -> costsOn blocker blocked gs) (Map.toList (Map.filter (not . Set.null) declaration))

-- CR 509.1c's cost clause: a player is never required to pay a cost to block.
-- True when this creature can be declared blocking this attacker for nothing.
--
-- A PAIR, as the attacking side asks costsOn of each (creature, target)
-- announcement CR 508.1b admits: a Hipparion taxed only against big attackers
-- can still be required to block a small one.
blocksFreely :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Bool
blocksFreely blocker attacker gs = Foldable.null (costsOn blocker (Set.singleton attacker) gs)
