{-# LANGUAGE Safe #-}

-- Keyword.Motivate's special action, which no CR rule states: Lazier Goblin's
-- 2019-11-12 rulings do. What it lifts is the restriction
-- Parun.Engine.Keyword.expansionOf mints, which reads Object.motivatedBy.
module Parun.Engine.Motivate where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as View
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.Game as Game
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.ManaAbilityPerformer as ManaAbilityPerformer
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.PlayerId as PlayerId

-- What this player would pay to motivate this creature now: they control it,
-- have not motivated it ("once") and could cast a sorcery.
--
-- Unprinted: a creature with two motivate costs charges the first. Choosing
-- between them would need the action to carry the cost, as Action.Plot does.
-- Parun.EffectLintSpec's "no card has two motivate or two ransom costs" keeps it
-- out of card data.
motivateCost :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Maybe (Cost.Type.Cost Keyword.Type.Keyword)
motivateCost pid oid gs = do
  Monad.guard (Turn.sorcerySpeedWindow pid gs)
  Monad.guard (View.controllerOf oid gs == Just pid)
  object <- Map.lookup oid (GameState.objects gs)
  Monad.guard (Set.notMember pid (Object.motivatedBy object))
  Maybe.listToMaybe (Keyword.motivateCosts (Map.keysSet (Projection.keywordsOf oid gs)))

-- Cost.canPay and not Cost.total's CR 601.2f adjustments, a special action being
-- neither a cast nor an activation.
canMotivate :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
canMotivate pid oid gs = Foldable.any (\cost -> Cost.canPay (PaymentSubject.ForNeither Nothing ManaNarrowing.none) pid oid cost gs) (motivateCost pid oid gs)

motivatable :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
motivatable pid gs = filter (\oid -> canMotivate pid oid gs) (Set.toAscList (GameState.battlefield gs))

-- A payment that fails restores the state from before it was attempted.
motivate :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Game ()
motivate perform pid oid = do
  before <- State.get
  Foldable.for_ (motivateCost pid oid before) $ \cost -> do
    paid <- Cost.payAction perform before (PaymentSubject.ForNeither Nothing ManaNarrowing.none) 0 pid oid cost
    Foldable.for_ paid $ \_ ->
      State.modify' (\gs -> gs {GameState.objects = Map.adjust (\o -> o {Object.motivatedBy = Set.insert pid (Object.motivatedBy o)}) oid (GameState.objects gs)})
