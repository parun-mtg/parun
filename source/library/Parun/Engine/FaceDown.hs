{-# LANGUAGE Safe #-}

-- CR 116.2b's special action that turns a face-down permanent face up.
--
-- FOUR PROCEDURES, because CR 708.7's permission belongs to whatever allowed
-- the permanent to be face down: CR 702.37e's, at the morph cost; CR
-- 702.168d's, at the disguise cost; and CR 701.40b's and CR 701.58b's, at the
-- card's mana cost. Where two are open at once (CR 701.40c-d, CR 701.58c-d)
-- the engine offers both rather than picking.
--
-- An Effect.TurnFaceUp is no procedure, paying and showing nothing. It shares
-- Event.performTurnFaceUp with them because CR 701.40g replaces the TURNING OVER
-- whatever proposed it.
--
-- THE INVARIANT: this module reads Keyword.Morph's cost or a FaceDownReason,
-- which are rulebook, and never asks which CARD is underneath.
module Parun.Engine.FaceDown where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Status as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.ObjectRestriction as ObjectRestriction
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostAdjustments as CostAdjustments
import qualified Parun.Types.CostStep as CostStep
import qualified Parun.Types.CostedSpecialAction as CostedSpecialAction
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.ManaAbilityPerformer as ManaAbilityPerformer
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.RestrictedAction as RestrictedAction
import qualified Parun.Types.TurnUpProcedure as TurnUpProcedure

-- CR 702.37e: "what the permanent's morph cost WOULD BE if it were face up",
-- one entry per distinct morph cost. Empty when the permanent would have no
-- morph ability face up.
morphCostsOf :: ObjectId.ObjectId -> GameState.GameState -> [Cost.Type.Cost Keyword.Type.Keyword]
morphCostsOf oid gs = Keyword.morphCosts (faceUpKeywords oid gs)

-- CR 702.168d, morphCostsOf's counterpart.
disguiseCostsOf :: ObjectId.ObjectId -> GameState.GameState -> [Cost.Type.Cost Keyword.Type.Keyword]
disguiseCostsOf oid gs = Keyword.disguiseCosts (faceUpKeywords oid gs)

-- The keywords CR 702.37e's and CR 702.168d's counterfactual asks about: the
-- permanent's own projection on a board where it is face up, so a grant counts
-- (data/scenarios/commander/cr-702-168a-disguise-agent-casts-a-commander-face-down-and-turns-it-up-for-its-mana-cost.json)
-- and a removal counts (CR 708.8;
-- data/scenarios/face-down/cr-702-37e-708-8-a-face-down-permanent-that-lost-its-abilities-can-t-be-turned-up-by-morph.json).
-- A projected read of the face-down permanent itself would find none of the
-- card's keywords (CR 708.2).
faceUpKeywords :: ObjectId.ObjectId -> GameState.GameState -> Set.Set Keyword.Type.Keyword
faceUpKeywords oid gs = Map.keysSet (Projection.keywordsOf oid (asIfFaceUp oid gs))

asIfFaceUp :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
asIfFaceUp oid gs = gs {GameState.objects = Map.adjust (\o -> o {Object.facing = Facing.FaceUp}) oid (GameState.objects gs)}

-- CR 118.7 / 116.2b: what an effect changes about turning this permanent face
-- up by this procedure, and the cost with their added components. Gathered
-- against asIfFaceUp, which is how a reduction the disguise ability itself
-- prints applies to a permanent CR 708.2 leaves with no abilities
-- (data/scenarios/fugitive-codebreaker-turned-face-up-for-less-with-instants-and-sorceries-in-your-graveyard.json).
-- The mana part is left unadjusted: the reductions hold CR 118.7e's choice,
-- which the payer makes (Cost.announceReductions).
turnUpCost :: TurnUpProcedure.TurnUpProcedure -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Type.Cost Keyword.Type.Keyword -> GameState.GameState -> (CostAdjustments.CostAdjustments, Cost.Type.Cost Keyword.Type.Keyword)
turnUpCost procedure pid oid printed gs =
  let adjustments = PlayerEffect.specialActionCostAdjustments (CostedSpecialAction.TurnFaceUp (Just procedure)) pid oid (asIfFaceUp oid gs)
   in (adjustments, Cost.plusComponents adjustments printed)

-- CR 701.40b and CR 701.58b: the mana cost of the card representing that
-- permanent, or Nothing if it isn't a creature card or has no mana cost.
--
-- Read off Event.representingCardOf and NEVER the permanent, which CR 708.2a
-- has left a 2/2 creature with no mana cost, whatever the card is.
creatureCardCostOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Cost.Type.Cost Keyword.Type.Keyword)
creatureCardCostOf oid gs = do
  (face, types) <- Event.representingCardOf oid gs
  Monad.guard (Set.member CardType.Creature types)
  manaCost <- Face.manaCost face
  pure (Cost.Type.MkCost (Just manaCost) [])

-- What one of CR 708.7's four procedures may cost on this permanent, empty when
-- that procedure is closed to it.
costsOf :: TurnUpProcedure.TurnUpProcedure -> ObjectId.ObjectId -> GameState.GameState -> [Cost.Type.Cost Keyword.Type.Keyword]
costsOf procedure oid gs = case procedure of
  TurnUpProcedure.Morph -> morphCostsOf oid gs
  TurnUpProcedure.Disguise -> disguiseCostsOf oid gs
  TurnUpProcedure.Manifest -> Maybe.maybeToList (creatureCardCostOf oid gs)
  TurnUpProcedure.Cloak -> Maybe.maybeToList (creatureCardCostOf oid gs)

-- CR 116.2b, with CR 101.2: not if an effect says it CAN'T be, which beats every
-- procedure alike. An action the player cannot pay for is not offered.
--
-- The payability check is Cost.canPay after CR 118.7's changes (turnUpCost)
-- and NOT Cost.total's CR 601.2f adjustments: a special action is neither a
-- spell nor an ability.
--
-- The TIMING clause has no conjunct: "any time you have priority" (CR 702.37e,
-- CR 701.40b) is satisfied by legalActions being asked only of the priority
-- holder.
canTurnFaceUp :: PlayerId.PlayerId -> TurnUpProcedure.TurnUpProcedure -> ObjectId.ObjectId -> GameState.GameState -> Bool
canTurnFaceUp pid procedure oid gs =
  let -- CR 701.40b's subject is "a MANIFESTED permanent", so this procedure is
      -- open only to a permanent CR 701.40a turned over, known by the reason
      -- on the status (CR 708.6). Without this guard a morph-CAST creature
      -- could be turned face up for its mana cost.
      --
      -- CR 702.37e's subject is only "a face-down permanent you control WITH A
      -- MORPH ABILITY", so that procedure has no reason guard, however the
      -- permanent was turned face down.
      eligible = case procedure of
        TurnUpProcedure.Morph -> True
        -- CR 702.168d, likewise: a permanent cloaked or manifested off a
        -- disguise card is turnable this way (CR 701.40d, 701.58d).
        TurnUpProcedure.Disguise -> True
        TurnUpProcedure.Manifest ->
          fmap (Facing.reasonOf . Object.facing) (Game.lookupObject oid gs)
            == Just (Just FaceDownReason.Manifested)
        -- CR 701.58b's subject is "a CLOAKED permanent you control", so the
        -- reason guard again.
        TurnUpProcedure.Cloak ->
          fmap (Facing.reasonOf . Object.facing) (Game.lookupObject oid gs)
            == Just (Just FaceDownReason.Cloaked)
   in maybe False (Facing.isFaceDown . Object.facing) (Game.lookupObject oid gs)
        && Projection.controllerOf oid gs == Just pid
        && eligible
        && Foldable.any (payable procedure pid oid gs) (costsOf procedure oid gs)
        && not (ObjectRestriction.prohibited RestrictedAction.TurnFaceUp oid gs)

-- Payable under some resolution of the printed cost's changes (turnUpCost). A
-- cost with an X in it is payable when it is payable with X chosen as zero (CR
-- 107.3d).
payable :: TurnUpProcedure.TurnUpProcedure -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Type.Cost Keyword.Type.Keyword -> Bool
payable procedure pid oid gs printed =
  let (adjustments, cost) = turnUpCost procedure pid oid printed gs
      payableWith manaCost = Cost.actionPayableAt (PaymentSubject.TurningFaceUp oid procedure ManaNarrowing.none) 0 pid oid cost {Cost.Type.mana = manaCost} gs
   in case Cost.Type.mana cost of
        Nothing -> payableWith Nothing
        Just manaCost -> Foldable.any (payableWith . Just) (Cost.totalManas adjustments manaCost)

-- In battlefield order, ONE ENTRY PER PROCEDURE, so a manifested morph card
-- appears twice and the player picks (CR 701.40c-d, CR 701.58c-d).
turnableFaceUp :: PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, TurnUpProcedure.TurnUpProcedure)]
turnableFaceUp pid gs =
  do
    oid <- Set.toAscList (GameState.battlefield gs)
    procedure <- [TurnUpProcedure.Morph, TurnUpProcedure.Disguise, TurnUpProcedure.Manifest, TurnUpProcedure.Cloak]
    Monad.guard (canTurnFaceUp pid procedure oid gs)
    pure (oid, procedure)

-- CR 702.37e, CR 702.168d, CR 701.40b and CR 701.58b.
--
-- The SHOWING is not a reveal and logs nothing: CR 701.20a reveals a card, and
-- these rules show a cost or that the card is a creature card.
--
-- A payment that fails restores the state from before it was attempted (CR
-- 734.1), log and all, and the permanent stays face down.
turnFaceUp :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> TurnUpProcedure.TurnUpProcedure -> ObjectId.ObjectId -> Game.Type.Game ()
turnFaceUp perform pid procedure oid = do
  before <- State.get
  if not (canTurnFaceUp pid procedure oid before)
    then pure ()
    else do
      -- CR 702.37b's "a megamorph cost is a morph cost": a card printing two
      -- morph abilities has two prices for one procedure, and which is paid is
      -- the player's, since CR 702.37b's counter hangs on it. Only the payable
      -- ones are offered, and a question with one answer is not asked.
      chosen <- case filter (payable procedure pid oid before) (costsOf procedure oid before) of
        [] -> pure Nothing
        [only] -> pure (Just only)
        offered -> do
          answer <- Game.choose (Prompt.ChooseCost (Decide.deciderFor pid before) pid oid (fmap Cost.untagged offered) Seq.empty CostStep.Elsewhere)
          pure (Foldable.find ((== answer) . Cost.untagged) offered)
      Foldable.for_ chosen $ \cost -> do
        let (adjustments, adjusted) = turnUpCost procedure pid oid cost before
        announced <- Cost.announceReductions pid oid before adjusted adjustments
        paid <- Cost.payAction perform before (PaymentSubject.TurningFaceUp oid procedure ManaNarrowing.none) 0 pid oid (Cost.totalWith announced adjusted)
        -- The PRINTED cost rides the proposed event, since CR 702.37b's
        -- megamorph row compares it against the card's; the X rides beside it,
        -- and nothing where the cost has no X.
        Foldable.for_ paid $ \announcedX ->
          Event.performTurnFaceUp pid (Just (procedure, cost)) (if Cost.hasVariable cost then Just announcedX else Nothing) oid
