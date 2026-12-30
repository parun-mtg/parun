{-# LANGUAGE Safe #-}

-- CR 116.2d: the special action that lets a player pay to ignore the effect of
-- a permanent's static ability for a duration, aimed at players or at an object.
--
-- The offer side and the payment side. What the ignore then SUPPRESSES is each
-- carrier's own question, asked through Parun.Engine.IgnoredAbility.
module Parun.Engine.Ignore where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.ActivationProhibition as ActivationProhibition
import qualified Parun.Engine.CombatRestriction as CombatRestriction
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Game as Game
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.IgnoredAbility as IgnoredAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaAbilityPerformer as ManaAbilityPerformer
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.SpecialAction as SpecialAction
import qualified Parun.Types.StoredEffects as StoredEffects

-- Every ignore this permanent grants: which ability each names (CR 116.2d) and
-- what it charges.
--
-- Read off Projection.specialActionsOf and never Card.combined: CR 712.6c-e
-- give a double-faced permanent only the characteristics of the face it shows,
-- and a copy derives its abilities from the text it copied (CR 707.2a).
ignoreGrants :: ObjectId.ObjectId -> GameState.GameState -> [(AbilityName.AbilityName, Cost.Type.Cost Keyword.Keyword)]
ignoreGrants oid gs =
  Maybe.mapMaybe
    ( \action -> case action of
        SpecialAction.IgnoreThisUntilEndOfTurn n c -> Just (n, c)
        _ -> Nothing
    )
    (Projection.specialActionsOf oid gs)

-- FIRST grant wins where a face somehow named one ability twice; no printing
-- does.
ignoreCostOf :: ObjectId.ObjectId -> AbilityName.AbilityName -> GameState.GameState -> Maybe (Cost.Type.Cost Keyword.Keyword)
ignoreCostOf oid name gs = case fmap snd (filter (\(n, _) -> n == name) (ignoreGrants oid gs)) of
  [] -> Nothing
  c : _ -> Just c

-- CR 116.2d: may this player ignore this permanent's NAMED ability right now?
--
-- The NAMED ability must actually be affecting this player
-- (Parun.Engine.PlayerEffect.affectedBy). An ability aimed at an OBJECT names no
-- player, so the seat is that object's controller (`affectedThrough`). One
-- ability is on one axis or the other, hence the disjunction.
--
-- Cost.canPay and NOT Cost.total's CR 601.2f adjustments, a special action being
-- neither a cast nor an activation.
--
-- No conjunct for priority: legalActions is asked only of the priority holder.
-- And none for having already ignored it, which CR 116.2d does not forbid,
-- which is why affectedBy is asked over the UNFILTERED gather rather than over
-- Parun.Engine.PlayerEffect.applying.
canIgnore :: PlayerId.PlayerId -> ObjectId.ObjectId -> AbilityName.AbilityName -> GameState.GameState -> Bool
canIgnore pid oid name gs = case ignoreCostOf oid name gs of
  Nothing -> False
  Just cost -> (PlayerEffect.affectedBy pid oid name gs || affectedThrough pid oid name gs) && Cost.canPay (PaymentSubject.ForNeither Nothing ManaNarrowing.none) pid oid cost gs

-- The WHO for an ability aimed at an OBJECT: does this player CONTROL a permanent
-- the named ability restricts, read live?
--
-- Both object-axis carriers, since one card may state combat restrictions and an
-- activation prohibition under one name (Volrath's Curse).
affectedThrough :: PlayerId.PlayerId -> ObjectId.ObjectId -> AbilityName.AbilityName -> GameState.GameState -> Bool
affectedThrough pid oid name gs =
  Foldable.any
    (\subject -> Projection.controllerOf subject gs == Just pid)
    (CombatRestriction.namedSubjects oid name gs <> ActivationProhibition.namedSubjects oid name gs)

ignorable :: PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, AbilityName.AbilityName)]
ignorable pid gs = do
  oid <- Set.toAscList (GameState.battlefield gs)
  (name, _) <- ignoreGrants oid gs
  Monad.guard (canIgnore pid oid name gs)
  pure (oid, name)

-- CR 116.2d. A payment that fails restores the state from before it was
-- attempted.
--
-- Expiry.AtCleanup (CR 514.2) and not Expiry.arm: arming reads a printed
-- Parun.Types.Duration, and CR 116.2d's is not carried as one; see
-- Parun.Types.SpecialAction.
ignore :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> ObjectId.ObjectId -> AbilityName.AbilityName -> Game.Game ()
ignore perform pid oid name = do
  before <- State.get
  case ignoreCostOf oid name before of
    Nothing -> pure ()
    Just cost -> do
      paid <- Cost.payAction perform before (PaymentSubject.ForNeither Nothing ManaNarrowing.none) 0 pid oid cost
      Foldable.for_ paid $ \_ ->
        State.modify'
          ( \gs ->
              gs
                { GameState.stored =
                    (GameState.stored gs)
                      { StoredEffects.ignoredAbilities =
                          IgnoredAbility.MkIgnoredAbility
                            { IgnoredAbility.player = pid,
                              IgnoredAbility.source = oid,
                              IgnoredAbility.ability = name,
                              IgnoredAbility.expiry = Expiry.AtCleanup
                            }
                            : StoredEffects.ignoredAbilities (GameState.stored gs)
                      }
                }
          )
