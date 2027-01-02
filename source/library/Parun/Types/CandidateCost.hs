{-# LANGUAGE Safe #-}

module Parun.Types.CandidateCost where

import qualified Data.Maybe as Maybe
import qualified Numeric.Natural as Natural
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AppliedReduction as AppliedReduction
import qualified Parun.Types.CastAs as CastAs
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.FreeCast as FreeCast
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prototype as Prototype
import qualified Parun.Types.WithCounters as WithCounters

-- | CR 601.2b: one of the costs a spell may be cast for, together with WHAT
-- OFFERED IT, since several rule 702 abilities condition something after the
-- cast on which candidate was chosen (CR 702.34a, 702.133a, 702.103b).
--
-- Nothing means no keyword ability offered it: the printed cost, a printed
-- alternative, or a cost an effect applied (CR 118.9).
--
-- Also what Prompt.ChooseCost is answered with, so equal costs stay distinct
-- announcements.
--
-- The keyword is the one READ IN THE ZONE the cast was proposed from (CR
-- 613.1), so a granted flashback tags its candidate as a printed one does.
data CandidateCost = MkCandidateCost
  { keyword :: Maybe Keyword.Keyword,
    cost :: Cost.Cost Keyword.Keyword,
    -- | CR 601.2f: the reductions this candidate BRINGS WITH IT, beside the ones the board states.
    --
    -- Not folded into `cost`, because CR 601.2f applies every increase BEFORE
    -- any reduction: a cost already reduced would floor at {0} before a tax was
    -- added, and pay the tax in full.
    reductions :: [AppliedReduction.AppliedReduction],
    -- | CR 702.48a / 601.3c / 601.3d: announceable whenever its caster could cast an instant.
    instantSpeed :: Bool,
    -- | CR 603.7g / 307.5a: the delayed ability the card's own permission creates, if any.
    arms :: Maybe AbilityName.AbilityName,
    -- | CR 118.9 / 601.2b: the PRINTED alternative cost it is, by index into the face's, if any.
    printedAlternative :: Maybe Natural.Natural,
    -- | CR 118.9: the alternative cost an effect applies, if any, re-asked at the X (CR 601.2e).
    --
    -- Then its budget's key under the granting object, Nothing for an unlimited
    -- grant, and whether the grant opens `instantSpeed`'s window.
    granted :: Maybe (PermissionCost.PermissionCost, [CostComponent.CostComponent Keyword.Keyword], Maybe (ObjectId.ObjectId, FreeCast.FreeCast), Bool),
    -- | CR 601.3d / 601.2e: the condition `instantSpeed` holds under, re-asked once announced.
    windowIf :: Maybe Condition.Condition,
    -- | CR 601.2h: the spend rules every mana paying this candidate obeys; empty for any mana.
    spendOnly :: [ManaSpecification.ManaSpecification],
    -- | CR 614.1d: the counters the permanent enters with, one entry per optional addition paid.
    entersWith :: [WithCounters.WithCounters],
    -- | CR 702.152b: which of the spell's instances of `keyword` offers a castPerInstance one.
    instanced :: Maybe KeywordInstance.KeywordInstance,
    -- | CR 118.8 / 601.2b: the option paid of each of additionalCostChoices, in order, by index.
    printedChoices :: [Natural.Natural],
    -- | CR 719.3: the inset frame this casts the card as a prototyped spell with, if any.
    --
    -- Apart from `keyword`, since a prototyped cast is no alternative cost and
    -- may take one (Blitz Automaton's ruling of 2022-10-14).
    prototyped :: Maybe Prototype.Prototype,
    -- | CR 702.81a / 702.127a / 702.133a: the retrace, aftermath or jump-start permitting it.
    --
    -- Apart from `keyword`, which names it only where nothing else offered the
    -- cost, since each permits the cast at any cost the spell could be cast
    -- for.
    permittedBy :: Maybe Keyword.Keyword,
    -- | CR 118.9 / 607.2i: the alternative cost's components, where the offering effect states it.
    stated :: [CostComponent.CostComponent Keyword.Keyword],
    -- | CR 603.7g: per optional addition paid, the source, its controller and the delayed ability.
    --
    -- Apart from `arms`, which offers the candidate only outside sorcery timing.
    additionArms :: [(ObjectId.ObjectId, PlayerId.PlayerId, AbilityName.AbilityName)],
    -- | CR 118.9: is it an alternative cost no other field here says, one a permission states?
    --
    -- Such a cost can equal the mana cost, so `cost` alone doesn't tell.
    alternative :: Bool,
    -- | CR 118.8: does `cost` hold an additional cost the candidate's own route brought?
    --
    -- Not one the face prints, nor one announced after it (Parun.Engine.Cast).
    additional :: Bool
  }
  deriving (Eq, Ord, Show)

-- | A candidate bringing nothing but its keyword and its cost.
plain :: Maybe Keyword.Keyword -> Cost.Cost Keyword.Keyword -> CandidateCost
plain k c = MkCandidateCost k c [] False Nothing Nothing Nothing Nothing [] [] Nothing [] Nothing Nothing [] [] False False

-- | CR 601.2b: what announcing this candidate makes of the spell.
castAs :: CandidateCost -> CastAs.CastAs
castAs candidate = CastAs.MkCastAs {CastAs.keyword = keyword candidate, CastAs.prototyped = Maybe.isJust (prototyped candidate), CastAs.permittedBy = permittedBy candidate}

-- | CR 118.6: the unpayable cost, untagged. No gate offers it, so it is also
-- the answer that withdraws a cast or activation at Prompt.ChooseCost
-- (CR 734.1).
unpayable :: CandidateCost
unpayable = plain Nothing (Cost.MkCost Nothing [])

-- | CR 702.48a / 601.3c / 601.3d: the candidate with a window opened under the
-- condition (Nothing: unconditionally) beside any it had.
widened :: Maybe Condition.Condition -> CandidateCost -> CandidateCost
widened condition candidate
  | instantSpeed candidate = candidate {windowIf = (\a b -> Condition.Any [a, b]) <$> windowIf candidate <*> condition}
  | otherwise = candidate {instantSpeed = True, windowIf = condition}

-- | CR 118.9: the budgeted grant this candidate spends, recorded in
-- Parun.Types.TurnRegisters.freeCastsUsedThisTurn once the spell becomes cast.
spends :: CandidateCost -> Maybe (ObjectId.ObjectId, FreeCast.FreeCast)
spends candidate = do
  (_, _, budget, _) <- granted candidate
  budget
