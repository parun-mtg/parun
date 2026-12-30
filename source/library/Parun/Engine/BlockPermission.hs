{-# LANGUAGE Safe #-}

-- CR 509.1a / 613.11: the continuous effects that let a creature block MORE
-- than the one creature CR 509.1a gives it, applied after the layer system.
-- Parun.Engine.Combat asks for a NUMBER per creature, or for no bound at all,
-- and never learns which card produced it.
module Parun.Engine.BlockPermission where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.Rewrite as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.RulePermission as RulePermission
import qualified Parun.Engine.Vanguard as Vanguard
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Types.BlockPermission as BlockPermission
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.RuleWaiver as RuleWaiver

-- CR 509.1a: how many creatures BEYOND the first each of `candidates` may block
-- right now. Absent from the map is the ordinary creature, which blocks one.
--
-- SUMMED and not intersected, unlike Parun.Engine.CombatRestriction.bounded:
-- two permissions are two additional creatures. Nothing is a card's "any number
-- of creatures", and it ABSORBS in the sum, which is what `(+) <$> _ <*> _`
-- does. One map for all of them, so a declaration pass walks the battlefield
-- once rather than per candidate.
additionalBlocks :: [ObjectId.ObjectId] -> GameState.GameState -> Map.Map ObjectId.ObjectId (Maybe Natural.Natural)
additionalBlocks candidates gs =
  let -- Unforced until some permanent actually prints a permission.
      anySetter = Projection.anySetsLandSubtype gs
      removed = Projection.abilityRemoval gs
      -- One whole-board projection and one grant walk for the whole walk, both
      -- unforced until some permanent actually reaches `named`.
      pcs = Projection.projectAll gs
      grants = Projection.controlGrants gs
      -- CR 613.11 puts this effect after every layer, so the affected set is read
      -- against the FULL projection.
      named source affected creature =
        Projection.affectsOn pcs grants source creature affected gs
      contextOf source = Projection.sourceContext gs (Projection.controllerOf source gs) source
      -- The "as long as" (CR 611.3a), with the opposite polarity to
      -- CombatRestriction.inForce's "unless": a permission whose gate does NOT
      -- hold grants nothing.
      granted source changes permission = case BlockPermission.while permission of
        Nothing -> True
        Just condition ->
          Condition.holds
            (Projection.fullView gs)
            (contextOf source)
            gs
            source
            (if Foldable.null changes then condition else Projection.rewriteCondition changes condition)
      -- CR 509.1a's number, which the card may COUNT rather than print.
      --
      -- An UNANSWERABLE quantity grants 0, since Nothing here would read as
      -- "any number"; a negative one is zero too (CR 107.1b). Both clamps are
      -- regression FENCES: the pool's one counted permission counts objects in
      -- a zone.
      amount source changes permission = case BlockPermission.additional permission of
        Nothing -> Nothing
        Just quantity ->
          Just
            . maybe 0 Integer.toNaturalSaturating
            . Quantity.evaluate
              (Projection.fullView gs)
              (contextOf source)
              gs
              source
            $ if Foldable.null changes then quantity else Projection.rewriteQuantity changes quantity
      fromPermanent source = case RuleAbilities.blockPermissions (Projection.ruleAbilitiesOf source gs) of
        -- Every permanent in almost every game.
        [] -> []
        permissions ->
          -- CR 305.7's basic-land subtype set, and CR 604.2 against a CR
          -- 613.1f layer-6 removal.
          if Projection.liveAfterLayers anySetter source gs && not (removed source)
            then
              -- CR 612.1's word swap, computed here rather than hoisted: the
              -- empty case above already turned away every permanent that
              -- prints no permission.
              rowsOf source (Projection.readerTextChanges source gs) permissions
            else []
      rowsOf source changes permissions = do
        permission <- permissions
        Monad.guard (granted source changes permission)
        -- Bound here rather than in the pair, so a counted permission folds
        -- the battlefield once per permission and not once per candidate.
        let extra = amount source changes permission
            affected = BlockPermission.affected permission
        creature <- candidates
        Monad.guard (named source (if Foldable.null changes then affected else Projection.rewriteAffected changes affected) creature)
        pure (creature, extra)
      -- CR 613.1f: what a stored grant gave the permanent, whose gates
      -- Projection.grantedRuleAbilities has asked already, with no CR 612.1
      -- word swap (CR 612.3).
      grantedRules = Projection.grantedRuleAbilities gs
      fromGrant source = rowsOf source [] (RuleAbilities.blockPermissions (grantedRules source))
      -- CR 902.7: a face-up vanguard card's permission functions from the
      -- command zone: CR 113.6p's list rather than the whole zone, no liveness
      -- gate and no CR 612.1 word swap
      -- (data/scenarios/vanguard/two-headed-giant-of-foriys-avatar-lets-its-owner-s-creature-block-two-attackers.json).
      fromCommandZone source
        | Vanguard.functionsFromCommandZone source gs =
            rowsOf source [] (RuleAbilities.blockPermissions (Projection.ruleAbilitiesOf source gs))
        | otherwise = []
      -- CR 611.2a / 113.12: what a resolution said the creature can block, a
      -- stored waiver rather than an ability of it. A row each, so two
      -- activations add twice (data/scenarios/quality-not-ability's
      -- luminous-guardian-activated-twice-blocks-three-attackers-as-a-frog).
      waived = do
        (creature, RuleWaiver.BlockLimit extra, _, _) <- RulePermission.granted candidates gs
        pure (creature, extra)
   in Map.fromListWith
        (\a b -> (+) <$> a <*> b)
        ( Foldable.concatMap (\source -> fromPermanent source <> fromGrant source) (Set.toList (GameState.battlefield gs))
            <> Foldable.concatMap fromCommandZone (Set.toList (GameState.command gs))
            <> waived
        )
