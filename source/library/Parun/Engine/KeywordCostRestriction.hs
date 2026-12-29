{-# LANGUAGE Safe #-}

-- CR 702.122d / 702.196b / 101.2 / 613.11: the continuous effects that FORBID a
-- creature to pay part of a keyword's cost -- tapping it to crew, returning it
-- to beam a spell up. Outside the layer system, so no layer of
-- Parun.Engine.Projection rewrites them.
--
-- ONE place asks, since both rules name a COST rather than a game action:
-- Parun.Engine.Cost.criterionPool is the single pool that both CR 118.3's
-- payability gate and the payment prompt read.
module Parun.Engine.KeywordCostRestriction where

import qualified Data.Foldable as Foldable
import qualified Data.Set as Set
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.Rewrite as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.KeywordCostPart as KeywordCostPart
import qualified Parun.Types.KeywordCostRestriction as KeywordCostRestriction
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.RuleAbilities as RuleAbilities

-- CR 702.122d / 702.196b with CR 101.2: which of `candidates` an effect in
-- force right now says can't pay `part` of its keyword's cost.
--
-- Parun.Engine.ObjectRestriction.restricted's body, gate for gate: CR 305.7 and
-- CR 613.1f ability losses are asked of the SOURCE, CR 612.1's word swap is
-- applied to its affected set, and by CR 613.11 the set is read against the
-- FULL projection.
prohibited :: KeywordCostPart.KeywordCostPart -> [ObjectId.ObjectId] -> GameState.GameState -> Set.Set ObjectId.ObjectId
prohibited part candidates gs =
  let anySetter = Projection.anySetsLandSubtype gs
      removed = Projection.abilityRemoval gs
      -- One whole-board projection and one grant walk for the whole walk, both
      -- unforced until some permanent actually reaches `named`.
      pcs = Projection.projectAll gs
      grants = Projection.controlGrants gs
      named source affected candidate =
        Projection.affectsOn
          pcs
          grants
          source
          candidate
          affected
          gs
      -- CR 613.1f: what a stored grant gave the permanent, whose gates
      -- Projection.grantedRuleAbilities has asked already, with no CR 612.1
      -- word swap (CR 612.3) -- CombatRestriction.gathered's reading.
      grantedRules = Projection.grantedRuleAbilities gs
      ofPart = filter ((== part) . KeywordCostRestriction.part) . RuleAbilities.keywordCostRestrictions
      fromGrant source = Foldable.concatMap (fromRestriction source []) (ofPart (grantedRules source))
      fromPermanent source = case ofPart (Projection.ruleAbilitiesOf source gs) of
        -- Every permanent in almost every game.
        [] -> []
        restrictions ->
          if Projection.liveAfterLayers anySetter source gs
            && not (removed source)
            then Foldable.concatMap (fromRestriction source (Projection.readerTextChanges source gs)) restrictions
            else []
      fromRestriction source changes restriction =
        let affected = KeywordCostRestriction.affected restriction
         in filter (named source (if Foldable.null changes then affected else Projection.rewriteAffected changes affected)) candidates
   in Set.fromList (Foldable.concatMap (\source -> fromPermanent source <> fromGrant source) (Set.toList (GameState.battlefield gs)))
