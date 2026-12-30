{-# LANGUAGE Safe #-}

-- CR 116.2m's special action that pays a locked door's mana cost to open it,
-- plus CR 709.5c's locked/unlocked derivation, which that action and the CR
-- 709.5f/g opcode (Parun.Engine.Resolve.Arms.Objects.setHalfLocked) both filter
-- their offers through.
--
-- The rest of rule 709.5 lives elsewhere: its subtraction at
-- Parun.Engine.Game.resolveFaceFor, CR 709.5d's entering designation at
-- Parun.Engine.Event.Core.changeZoneAttaching, and CR 709.5h's trigger as an
-- ordinary Parun.Types.TriggerCondition.
--
-- THE INVARIANT: rule 709 is part of the rulebook, so reading
-- Parun.Types.Layout's Room here is like reading a Phase. This module never
-- asks which CARD a door belongs to, only for a half's name and mana cost.
module Parun.Engine.Room where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Event.Status as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostAdjustments as CostAdjustments
import qualified Parun.Types.CostedSpecialAction as CostedSpecialAction
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaAbilityPerformer as ManaAbilityPerformer
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Zone as Zone

-- CR 709.5c: the halves of this permanent that are LOCKED. Empty for everything
-- but a permanent on the battlefield with a shared type line among its copiable
-- values.
--
-- Answers the FACES, because unlockCostOf needs the mana cost off each (CR
-- 709.5e).
--
-- Read off the object's COPIABLE halves (Game.halvesOf) rather than the card
-- printed underneath it (CR 709.5b), so a permanent that copied a Room is
-- offered the COPIED Room's doors. data/scenarios/room's "CR 709.5b a permanent
-- that copied a Room is offered the copied Room's doors" is what proves it.
lockedHalves :: ObjectId.ObjectId -> GameState.GameState -> [Face.Face Card.Type.Card]
lockedHalves = halvesWhere not

-- CR 709.5c's other side, the halves that ARE unlocked -- the set CR 709.5g's
-- lock chooses from.
--
-- The COMPLEMENT of lockedHalves under the same gate rather than
-- Object.unlockedHalves read directly, so the two cannot disagree about what a
-- half is: a position in that set past the object's copiable halves is no half
-- at all.
unlockedHalves :: ObjectId.ObjectId -> GameState.GameState -> [Face.Face Card.Type.Card]
unlockedHalves = halvesWhere id

-- The two above, sharing rule 709.5c's gate and its printed order. The predicate
-- reads whether the half has its unlocked designation.
halvesWhere :: (Bool -> Bool) -> ObjectId.ObjectId -> GameState.GameState -> [Face.Face Card.Type.Card]
halvesWhere keep oid gs = Maybe.fromMaybe [] $ do
  obj <- Game.lookupObject oid gs
  card <- Game.halvesOf oid gs
  if Object.zone obj /= Zone.Battlefield
    then Nothing
    else
      Just
        ( fmap
            snd
            (filter (keep . fst) (NonEmpty.toList (Card.withOpenness (Object.unlockedHalves obj) card)))
        )

-- CR 709.5e: the unlock cost of one half, its PRINTED mana cost: CR 709.5's
-- subtraction has taken that cost away from the permanent, so a projected read
-- would find the wrong one. A face with no mana cost yields an unpayable one
-- (CR 118.6); no printed Room half is such a face.
unlockCostOf :: Face.Face Card.Type.Card -> Cost.Type.Cost Keyword.Keyword
unlockCostOf face = Cost.Type.MkCost (Face.manaCost face) []

-- CR 709.5e / 116.2m: may this player unlock this half of this permanent right
-- now? The window is CR 307.5's sorcery-speed one, asked through
-- Turn.sorcerySpeedWindow so the two cannot drift.
--
-- The cost is measured after CR 118.7's changes to it (unlockCost below), and
-- payable when SOME order and hybrid half of its reductions pays: nobody has
-- been asked yet.
--
-- The PRIORITY clause has no conjunct: legalActions is asked only of the
-- priority holder.
canUnlock :: PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> Bool
canUnlock pid oid half gs =
  case filter ((== half) . Face.name) (lockedHalves oid gs) of
    [] -> False
    face : _ ->
      Projection.controllerOf oid gs == Just pid
        && Turn.sorcerySpeedWindow pid gs
        && let (adjustments, cost) = unlockCost pid oid face gs
            in Foldable.any (\manaCost -> Cost.canPay (PaymentSubject.Unlocking oid) pid oid cost {Cost.Type.mana = Just manaCost} gs) (foldMap (Cost.totalManas adjustments) (Cost.Type.mana cost))

-- CR 118.7: what an effect changes about one half's unlock cost (Inquisitive
-- Glimmer), and the cost with their added components. The mana part is left
-- unadjusted: the reductions hold CR 118.7e's choice, which the payer makes
-- (Cost.announceReductions).
-- data/scenarios/inquisitive-glimmer-takes-one-off-the-unlock-costs-its-controller-pays
-- proves it.
unlockCost :: PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> (CostAdjustments.CostAdjustments, Cost.Type.Cost Keyword.Keyword)
unlockCost pid oid face gs =
  let adjustments = PlayerEffect.specialActionCostAdjustments CostedSpecialAction.Unlock pid oid gs
   in (adjustments, Cost.plusComponents adjustments (unlockCostOf face))

-- Every door this player may unlock right now, in battlefield order and then
-- printed order. ONE ENTRY PER DOOR, never one per permanent: which half to
-- unlock is the player's choice (CR 709.5e), and offering each as its own legal
-- action is how the engine avoids making it.
unlockable :: PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, CardName.CardName)]
unlockable pid gs =
  let forOne oid = fmap ((,) oid . Face.name) (filter (\face -> canUnlock pid oid (Face.name face) gs) (lockedHalves oid gs))
   in Foldable.concatMap forOne (Set.toAscList (GameState.battlefield gs))

-- CR 709.5e, in the rule's own order: pay the unlock cost, then give the
-- permanent the unlocked designation.
--
-- REJECT-NOT-REPAIR: a payment that fails restores the state from before it was
-- attempted and the door stays shut.
--
-- Unlocking is not a zone change, so no CR 400.7 incarnation is minted and
-- nothing enters.
unlock :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> Game.Type.Game ()
unlock perform pid oid half = do
  before <- State.get
  if not (canUnlock pid oid half before)
    then pure ()
    else case filter ((== half) . Face.name) (lockedHalves oid before) of
      [] -> pure ()
      face : _ -> do
        let (adjustments, cost) = unlockCost pid oid face before
        announced <- Cost.announceReductions pid oid before cost adjustments
        paid <- Cost.payAction perform before (PaymentSubject.Unlocking oid) 0 pid oid (Cost.totalWith announced cost)
        -- CR 709.5e names the actor itself: the player who paid the unlock cost
        -- is the one who unlocked the door.
        Foldable.for_ paid $ \_ -> Event.unlockHalves pid oid (Set.singleton half)
