{-# LANGUAGE Safe #-}

-- CR 116.2c: the special action a Parun.Types.LaterPayment leaves its payer.
-- Running what was paid for is Parun.Engine.Resolve.Effect.runLaterPayment's,
-- this module being below it.
module Parun.Engine.LaterPayment where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Types.ActiveLaterPayment as ActiveLaterPayment
import qualified Parun.Types.Game as Game
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ManaAbilityPerformer as ManaAbilityPerformer
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PreventionRider as PreventionRider
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.Uses as Uses

-- In store order, each inside its window (CR 611.2a). No conjunct for priority,
-- legalActions being asked only of its holder (CR 116.2c), and none for the
-- cost's CR 601.2f adjustments, a special action being neither a cast nor an
-- activation.
payable :: PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, Timestamp.Timestamp)]
payable pid gs =
  fmap (\row -> (sourceOf row, ActiveLaterPayment.createdAt row)) (filter (\row -> Expiry.begun gs (ActiveLaterPayment.expiry row) && (PreventionRider.controller (ActiveLaterPayment.payoff row) == pid) && Cost.canPay (PaymentSubject.ForNeither Nothing ManaNarrowing.none) pid (sourceOf row) (ActiveLaterPayment.cost row) gs) (StoredEffects.laterPayments (GameState.stored gs)))

sourceOf :: ActiveLaterPayment.ActiveLaterPayment -> ObjectId.ObjectId
sourceOf = PreventionRider.source . ActiveLaterPayment.payoff

-- CR 116.2c: answers what to run if the row's cost was paid. A payment that fails
-- restores the state from before it, and one made spends a Uses.Once row.
pay :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> Timestamp.Timestamp -> Game.Game (Maybe PreventionRider.PreventionRider)
pay perform pid createdAt = do
  before <- State.get
  case Foldable.find ((== createdAt) . ActiveLaterPayment.createdAt) (StoredEffects.laterPayments (GameState.stored before)) of
    Nothing -> pure Nothing
    Just row -> do
      paid <- Cost.payAction perform before (PaymentSubject.ForNeither Nothing ManaNarrowing.none) 0 pid (sourceOf row) (ActiveLaterPayment.cost row)
      Monad.when (Maybe.isJust paid && ActiveLaterPayment.uses row == Uses.Once)
        . State.modify'
        $ \gs -> gs {GameState.stored = (GameState.stored gs) {StoredEffects.laterPayments = filter ((/= createdAt) . ActiveLaterPayment.createdAt) (StoredEffects.laterPayments (GameState.stored gs))}}
      pure (ActiveLaterPayment.payoff row <$ paid)
