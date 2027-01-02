{-# LANGUAGE Safe #-}

-- CR 116.2c: the special actions printed as instructions
-- (SpecialAction.Perform). Running one is
-- Parun.Engine.Resolve.Effect.runPerformance's, this module being below it. Why a
-- secret mission is one:
-- docs/decisions/whether-revealing-a-secret-mission-uses-the-stack.md.
module Parun.Engine.Performance where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.ActivationRestriction as ActivationRestriction
import qualified Parun.Engine.Conspiracy as Conspiracy
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.Planechase as Planechase
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.ManaAbilityPerformer as ManaAbilityPerformer
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.Performance as Performance
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.SpecialAction as SpecialAction
import qualified Parun.Types.Zone as Zone

-- The objects granting this player such an action they may take now: a face-up
-- plane whose "you" they are (CR 311.4, 901.6; either member of the planar team,
-- CR 901.12c), their conspiracy, a face-down one having none (CR 315.5b, 315.6),
-- or a permanent they control with a plane's abilities
-- (polis-the-planeshifter-suspends-a-card-with-talon-gates). data/scenarios/planechase's "CR 901.12c Talon Gates lets the planar
-- controller's teammate suspend a card" proves the teammate's.
--
-- Unprinted: such an action printed on anything else, which this does not read;
-- Parun.EffectLintSpec's "only a plane or a conspiracy grants a special action
-- of instructions" keeps it out of card data.
--
-- Implementation-defined: offered whether or not its effects would change
-- anything (Talon Gates with no nonland card in hand); the CR is silent.
performable :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
performable pid gs =
  let isYours oid = Foldable.any (\controller -> Foldable.elem pid (Plane.planarYous oid controller gs)) (Planechase.controllerOfFaceUp oid gs)
      conspiracies = filter (\oid -> Conspiracy.isConspiracy oid gs) (Game.zoneMembers Zone.Command pid gs)
      performs action = case action of
        SpecialAction.Perform _ -> True
        _ -> False
      lentTo oid = Foldable.any performs (Projection.chosenCardActions oid gs) && Projection.controllerOf oid gs == Just pid
   in filter (\oid -> Maybe.isJust (available pid oid gs)) (filter isYours (Planechase.faceUp gs) <> conspiracies <> filter lentTo (Set.toAscList (GameState.battlefield gs)))

-- The first such action of this object the player may take and pay for now: no
-- printing prints two. Cost.canPay and not CR 601.2f's adjustments, a special
-- action being neither a cast nor an activation.
available :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Maybe (Performance.Performance (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)))
available pid oid gs = Maybe.listToMaybe $ do
  SpecialAction.Perform performance <- Projection.specialActionsOf oid gs
  Monad.guard (ActivationRestriction.restrictionsOk pid oid Nothing (Performance.restrictions performance) gs)
  Monad.guard (Cost.canPay (PaymentSubject.ForNeither Nothing ManaNarrowing.none) pid oid (Performance.cost performance) gs)
  pure performance

-- Answers what to run if the action's cost was paid. A payment that fails
-- restores the state from before it.
pay :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game (Maybe (Seq.Seq (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card))))
pay perform pid oid = do
  before <- State.get
  case available pid oid before of
    Nothing -> pure Nothing
    Just performance -> do
      paid <- Cost.payAction perform before (PaymentSubject.ForNeither Nothing ManaNarrowing.none) 0 pid oid (Performance.cost performance)
      pure (Performance.effects performance <$ paid)
