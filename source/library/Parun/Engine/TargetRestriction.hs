{-# LANGUAGE Safe #-}

-- CR 115 / 101.2 / 613.11: the continuous effects that FORBID targeting an
-- object with one kind of spell or ability, other than shroud, hexproof and
-- protection, which Parun.Engine.Target.targetable reads off the projection; and
-- CR 601.2c's converse, the effects that REQUIRE one such object or player be
-- chosen.
--
-- The reader of a PRINTED Parun.Types.TargetRestriction; a resolved one riding
-- a player effect is Parun.Engine.PlayerEffect.forbidsTargeting's.
module Parun.Engine.TargetRestriction where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Strict
import qualified Data.Set as Set
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.Rewrite as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.WordSwap as WordSwap
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerEffect as PlayerEffect.Type
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RowSource as RowSource
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.TargetRestriction as TargetRestriction
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TargetStance as TargetStance
import qualified Parun.Types.Zone as Zone

-- One prohibition or requirement in force, its affected set and aimers after CR
-- 612.1's word swap.
data Row = MkRow
  { source :: ObjectId.ObjectId,
    kind :: StackObjectKind.StackObjectKind,
    affected :: Affected.Affected,
    aimers :: Filter.Type.Filter Keyword.Keyword,
    canTargetOnly :: Maybe (Filter.Type.Filter Keyword.Keyword),
    stance :: TargetStance.TargetStance
  }

-- Every prohibition and requirement in force right now: CR 613.1f's ability loss
-- and the CR 305.7 land-type rewrite asked of the SOURCE, CR 612.1's word swap
-- applied to its affected set, and a stored grant's rows (CR 613.1f) taken as
-- given. Parun.Engine.Target.Pools holds it as a thunk, asked per candidate.
rows :: GameState.GameState -> [Row]
rows gs =
  let anySetter = Projection.anySetsLandSubtype gs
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
        [] -> []
        restrictions ->
          if Projection.liveAfterLayers anySetter src gs
            && not (removed src)
            then fmap (row src (Projection.readerTextChanges src gs)) restrictions
            else []
   in Foldable.concatMap (\src -> fromPermanent src <> fromGrant src) (GameState.battlefield gs)

-- CR 115 with CR 101.2, for a spell or ability whose projection is `aimerView`
-- and whose every target requirement is `requirements`. `pcs` and `grants` are
-- whole-board: CR 613.11 reads the affected set after every layer.
stops :: Strict.Map ObjectId.ObjectId ProjectedCharacteristics.ProjectedCharacteristics -> [Projection.ControlGrant] -> [Row] -> StackObjectKind.StackObjectKind -> [TargetSlot.TargetSlot] -> Filter.View -> ObjectId.ObjectId -> GameState.GameState -> Bool
stops pcs grants rowsInForce aimer requirements aimerView candidate gs =
  Foldable.any
    (\r -> Projection.affectsOn pcs grants (source r) candidate (affected r) gs)
    (binding TargetStance.CantBeChosen rowsInForce aimer requirements aimerView gs)

-- CR 601.2c: the requirements such a spell or ability must obey, each as the test
-- of whether a chosen recipient meets it. A player meets one by the subtypes
-- `rowsOf` gives them, and as though on the battlefield, which a requirement's
-- own words may ask: any player's Flagbearer does, whichever effect requires one
-- (Enroll in the Coalition's ruling of 2019-11-12).
--
-- CR 801.10: a requirement binds the choosing player only where that player is
-- within the range of influence of the requiring permanent's controller
-- (data/scenarios/target's
-- standard-bearer-does-not-bind-a-player-outside-its-controller-s-range).
demands :: Strict.Map ObjectId.ObjectId ProjectedCharacteristics.ProjectedCharacteristics -> [Projection.ControlGrant] -> (PlayerId.PlayerId -> [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)]) -> [Row] -> StackObjectKind.StackObjectKind -> [TargetSlot.TargetSlot] -> Filter.View -> GameState.GameState -> [Recipient.Recipient -> Bool]
demands pcs grants rowsOf rowsInForce aimer requirements aimerView gs =
  let inReach r pid = Foldable.all (\you -> Game.inRangeOf you pid gs) (Projection.controllerOf (source r) gs)
      reaches r = Foldable.all (inReach r) (Filter.controller aimerView)
      met r recipient = case (Recipient.playerOf recipient, Recipient.objectOf recipient) of
        (Just pid, _) -> inReach r pid && namesPlayer r pid
        (Nothing, Just oid) -> Projection.affectsOn pcs grants (source r) oid (affected r) gs
        (Nothing, Nothing) -> False
      namesPlayer r pid = case (Set.null (subtypesOf pid), affected r) of
        (False, Affected.Matching f) ->
          Filter.matches
            (Projection.sourceContext gs (Projection.controllerOf (source r) gs) (source r))
            (Count.playerView gs pid) {Filter.subtypes = subtypesOf pid, Filter.zone = Just Zone.Battlefield}
            f
        _ -> False
      subtypesOf = PlayerEffect.subtypesGiven . rowsOf
   in fmap met (filter reaches (binding TargetStance.OneMustBeChosen rowsInForce aimer requirements aimerView gs))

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
-- requirement must name it outright or among its conjuncts, so a modal spell with
-- one mode that can target something else is not one (Wall of Shadows' ruling,
-- Chaos Charm), nor is a spell with no target at all.
canTargetOnlyMatching :: Filter.Type.Filter Keyword.Keyword -> [TargetSlot.TargetSlot] -> Bool
canTargetOnlyMatching only requirements =
  let names f =
        f == only || case f of
          Filter.Type.And fs -> Foldable.any names fs
          _ -> False
   in not (Foldable.null requirements) && Foldable.all (maybe False names . TargetSlot.filter) requirements
