{-# LANGUAGE Safe #-}

-- CR 115 / 101.2 / 613.11: the continuous effects that FORBID targeting an
-- object with one kind of spell or ability, other than shroud, hexproof and
-- protection, which are keywords the object has (CR 702.18a, 702.11b, 702.16b)
-- and are read off its projection by Parun.Engine.Target.targetable; and CR
-- 601.2c's converse, the effects that REQUIRE one such object be chosen. One
-- of the modules on the axis CR 613.11 reaches past the layer system,
-- alongside Parun.Engine.KeywordCostRestriction and its siblings.
--
-- The reader of a PRINTED Parun.Types.TargetRestriction; a resolved one riding a
-- player effect (Autumn's Veil) is Parun.Engine.PlayerEffect.forbidsTargeting's.
-- Its caller asks whether one object is stopped for one kind of spell or
-- ability, or which requirements bind one, and never learns which card states
-- either.
module Parun.Engine.TargetRestriction where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Strict
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.Rewrite as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.WordSwap as WordSwap
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.TargetRestriction as TargetRestriction
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TargetStance as TargetStance

-- One prohibition or requirement in force: the permanent whose ability states
-- it, the kind of spell or ability it binds, its affected set and aimers after
-- CR 612.1's word swap, and which of the two it is.
data Row = MkRow
  { source :: ObjectId.ObjectId,
    kind :: StackObjectKind.StackObjectKind,
    affected :: Affected.Affected,
    aimers :: Filter.Type.Filter Keyword.Keyword,
    canTargetOnly :: Maybe (Filter.Type.Filter Keyword.Keyword),
    stance :: TargetStance.TargetStance
  }

-- Every prohibition and requirement in force right now, gathered off the
-- battlefield with Parun.Engine.KeywordCostRestriction.prohibited's gates: CR
-- 613.1f's ability loss and the CR 305.7 land-type rewrite asked of the
-- SOURCE, CR 612.1's word swap applied to its affected set, and a stored
-- grant's rows (CR 613.1f) taken as given. Empty on almost every board, which is what makes it cheap to ask per
-- candidate: Parun.Engine.Target.Pools holds it as a thunk.
rows :: GameState.GameState -> [Row]
rows gs =
  let setEffs = Projection.setLandSubtypeEffects gs
      removed = Projection.abilityRemoval gs
      grantedRules = Projection.grantedRuleAbilities gs
      row src changes restriction =
        let printed = TargetRestriction.affected restriction
            printedAimers = TargetRestriction.aimers restriction
            rewritten = if Foldable.null changes then id else WordSwap.rewrite changes
         in MkRow
              { source = src,
                kind = TargetRestriction.kind restriction,
                affected = if Foldable.null changes then printed else Projection.rewriteAffected changes printed,
                aimers = rewritten printedAimers,
                canTargetOnly = fmap rewritten (TargetRestriction.canTargetOnly restriction),
                stance = TargetRestriction.stance restriction
              }
      fromGrant src = fmap (row src []) (RuleAbilities.targetRestrictions (grantedRules src))
      fromPermanent src = case RuleAbilities.targetRestrictions (Projection.ruleAbilitiesOf src gs) of
        -- Every permanent in almost every game.
        [] -> []
        restrictions ->
          if (Foldable.null setEffs || Projection.liveAfterLayers setEffs src gs)
            && not (removed src)
            then fmap (row src (Projection.readerTextChanges src gs)) restrictions
            else []
   in Foldable.concatMap (\src -> fromPermanent src <> fromGrant src) (GameState.battlefield gs)

-- CR 115 with CR 101.2: may a spell or ability of this kind, whose projection
-- is `aimerView` and whose every target requirement is `requirements`, NOT
-- target the candidate? Asked against the caller's
-- whole-board projection and control grants, for CR 613.11's reason: the
-- affected set is read after every layer.
stops :: Strict.Map ObjectId.ObjectId ProjectedCharacteristics.ProjectedCharacteristics -> [Projection.ControlGrant] -> [Row] -> StackObjectKind.StackObjectKind -> [TargetSlot.TargetSlot] -> Filter.View -> ObjectId.ObjectId -> GameState.GameState -> Bool
stops pcs grants rowsInForce aimer requirements aimerView candidate gs =
  Foldable.any
    (\r -> Projection.affectsOn pcs grants (source r) candidate (affected r) gs)
    (binding TargetStance.CantBeChosen rowsInForce aimer requirements aimerView gs)

-- CR 601.2c: the requirements a spell or ability of this kind, whose
-- projection is `aimerView`, must obey, each as the test of whether a chosen
-- object meets it. Matched as `stops` matches, so its aimers are the
-- requiring permanent's to read (Standard Bearer's "an opponent").
--
-- CR 801.10: a requirement binds the choosing player, so only where that player
-- is within the range of influence of the requiring permanent's controller.
-- data/scenarios/target's
-- standard-bearer-does-not-bind-a-player-outside-its-controller-s-range proves it.
demands :: Strict.Map ObjectId.ObjectId ProjectedCharacteristics.ProjectedCharacteristics -> [Projection.ControlGrant] -> [Row] -> StackObjectKind.StackObjectKind -> [TargetSlot.TargetSlot] -> Filter.View -> GameState.GameState -> [ObjectId.ObjectId -> Bool]
demands pcs grants rowsInForce aimer requirements aimerView gs =
  let reaches r = Foldable.and ((\you chooser -> Game.inRangeOf you chooser gs) <$> Projection.controllerOf (source r) gs <*> Filter.controller aimerView)
   in fmap
        (\r candidate -> Projection.affectsOn pcs grants (source r) candidate (affected r) gs)
        (filter reaches (binding TargetStance.OneMustBeChosen rowsInForce aimer requirements aimerView gs))

-- The rows of one stance that bind a spell or ability of this kind, whose
-- projection is `aimerView` and whose target requirements are `requirements`.
binding :: TargetStance.TargetStance -> [Row] -> StackObjectKind.StackObjectKind -> [TargetSlot.TargetSlot] -> Filter.View -> GameState.GameState -> [Row]
binding wanted rowsInForce aimer requirements aimerView gs =
  filter
    ( \r ->
        stance r == wanted
          && kind r == aimer
          && Filter.matches (Projection.sourceContext gs (Projection.controllerOf (source r) gs) (source r)) aimerView (aimers r)
          && Foldable.all (\only -> canTargetOnlyMatching only requirements) (canTargetOnly r)
    )
    rowsInForce

-- CR 115.1: can a spell or ability whose every target requirement, in every
-- mode, is `requirements` target only objects this Filter matches? Each
-- requirement must name it outright or among its conjuncts (Glyph of
-- Destruction's "blocking Wall you control"), so a modal spell with one mode
-- that can target something else is not one (Wall of Shadows' ruling, Chaos
-- Charm), nor is a spell with no target at all.
canTargetOnlyMatching :: Filter.Type.Filter Keyword.Keyword -> [TargetSlot.TargetSlot] -> Bool
canTargetOnlyMatching only requirements =
  let names f =
        f == only || case f of
          Filter.Type.And fs -> Foldable.any names fs
          _ -> False
   in not (Foldable.null requirements) && Foldable.all (maybe False names . TargetSlot.filter) requirements
