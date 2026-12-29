{-# LANGUAGE Safe #-}

-- CR 116.2b's special action that turns a face-down permanent face up.
--
-- FOUR PROCEDURES, because CR 708.7's permission belongs to whatever allowed
-- the permanent to be face down: CR 702.37e's, at the morph cost; CR
-- 702.168d's, at the disguise cost; and CR 701.40b's and CR 701.58b's, at the
-- card's mana cost. Where two are open at once (CR 701.40c-d, CR 701.58c-d)
-- the engine offers both rather than picking.
--
-- An Effect.TurnFaceUp (Showstopping Surprise) is no procedure, paying and
-- showing nothing. It shares Event.performTurnFaceUp with them because CR
-- 701.40g replaces the TURNING OVER whatever proposed it.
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
-- one entry per distinct morph cost (Keyword.morphCosts). Empty when the
-- permanent would have no morph ability face up, which is the rule's own
-- parenthesis -- "if the permanent wouldn't have a morph cost if it were face
-- up, it can't be turned face up this way". Read off `faceUpKeywords` below.
morphCostsOf :: ObjectId.ObjectId -> GameState.GameState -> [Cost.Type.Cost Keyword.Type.Keyword]
morphCostsOf oid gs = Keyword.morphCosts (faceUpKeywords oid gs)

-- CR 702.168d: "show all players what the permanent's disguise cost WOULD BE if
-- it were face up" -- morphCostsOf with rule 702.168d's price list in place of
-- rule 702.37e's, read off the same keywords.
disguiseCostsOf :: ObjectId.ObjectId -> GameState.GameState -> [Cost.Type.Cost Keyword.Type.Keyword]
disguiseCostsOf oid gs = Keyword.disguiseCosts (faceUpKeywords oid gs)

-- The keywords CR 702.37e's and CR 702.168d's counterfactual asks about: the
-- permanent's own projection on a board where it is face up, so a grant counts
-- and a removal counts (CR 708.8).
-- data/scenarios/face-down/cr-702-37e-708-8-a-face-down-permanent-that-lost-its-abilities-can-t-be-turned-up-by-morph.json
-- proves the removal.
--
-- A projected read of the face-down permanent itself would find none of the
-- card's keywords (CR 708.2). A disguise granted at the card's own mana cost
-- (Disguise Agent) is priced at the face-up cost: data/scenarios/commander's
-- Disguise Agent scenario.
faceUpKeywords :: ObjectId.ObjectId -> GameState.GameState -> Set.Set Keyword.Type.Keyword
faceUpKeywords oid gs = Map.keysSet (Projection.keywordsOf oid (asIfFaceUp oid gs))

-- The board with this permanent face up and nothing else changed: CR 702.37e's
-- and CR 702.168d's "what the permanent's ... cost WOULD BE IF IT WERE FACE UP".
asIfFaceUp :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
asIfFaceUp oid gs = gs {GameState.objects = Map.adjust (\o -> o {Object.facing = Facing.FaceUp}) oid (GameState.objects gs)}

-- CR 118.7 / 116.2b: what an effect changes about turning this permanent face
-- up by this procedure, and the cost with their added components. Gathered
-- against asIfFaceUp, which is how a reduction the disguise ability itself
-- prints applies to a permanent CR 708.2 leaves with no abilities. The mana
-- part is left unadjusted: the reductions hold CR 118.7e's choice, which the
-- payer makes (Cost.announceReductions).
-- data/scenarios/fugitive-codebreaker-turned-face-up-for-less-with-instants-and-sorceries-in-your-graveyard
-- proves it.
turnUpCost :: TurnUpProcedure.TurnUpProcedure -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Type.Cost Keyword.Type.Keyword -> GameState.GameState -> (CostAdjustments.CostAdjustments, Cost.Type.Cost Keyword.Type.Keyword)
turnUpCost procedure pid oid printed gs =
  let adjustments = PlayerEffect.specialActionCostAdjustments (CostedSpecialAction.TurnFaceUp procedure) pid oid (asIfFaceUp oid gs)
   in (adjustments, Cost.plusComponents adjustments printed)

-- CR 701.40b and CR 701.58b: the mana cost of the card representing that
-- permanent, or Nothing if it isn't a creature card or has no mana cost. Which
-- permanents each rule is open to is canTurnFaceUp's `eligible` below.
--
-- Both guards read Event.representingCardOf and never the permanent, which CR
-- 708.2a has left a 2/2 creature with no mana cost, whatever the card is.
creatureCardCostOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Cost.Type.Cost Keyword.Type.Keyword)
creatureCardCostOf oid gs = do
  (face, types) <- Event.representingCardOf oid gs
  Monad.guard (Set.member CardType.Creature types)
  manaCost <- Face.manaCost face
  pure (Cost.Type.MkCost (Just manaCost) [])

-- What one of CR 708.7's four procedures may cost on this permanent, empty when
-- that procedure is closed to it. A classification of the four rules, never of
-- a card: which procedure is which is CR 701.40c's own distinction.
costsOf :: TurnUpProcedure.TurnUpProcedure -> ObjectId.ObjectId -> GameState.GameState -> [Cost.Type.Cost Keyword.Type.Keyword]
costsOf procedure oid gs = case procedure of
  TurnUpProcedure.Morph -> morphCostsOf oid gs
  TurnUpProcedure.Disguise -> disguiseCostsOf oid gs
  TurnUpProcedure.Manifest -> Maybe.maybeToList (creatureCardCostOf oid gs)
  -- CR 701.58b's price list is rule 701.40b's, so the same reader answers both.
  TurnUpProcedure.Cloak -> Maybe.maybeToList (creatureCardCostOf oid gs)

-- CR 116.2b: may this player turn this permanent face up right now, by this
-- procedure? CR 101.2: not if an effect says it CAN'T be (Unable to Scream),
-- which beats every procedure alike. An action the player cannot pay for is
-- not offered.
--
-- The payability check is Cost.canPay after CR 118.7's changes (turnUpCost)
-- and NOT Cost.total's CR 601.2f adjustments: a special action is neither a
-- spell nor an ability (see #90).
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
      -- MORPH ABILITY", so that procedure has no reason guard, and a permanent
      -- Backslide turned face down is turnable by it.
      eligible = case procedure of
        TurnUpProcedure.Morph -> True
        -- CR 702.168d's subject is "a face-down permanent you control WITH A
        -- DISGUISE ABILITY", rule 702.37e's shape exactly, so this one asks about
        -- the card and not about the allower either. A permanent cloaked or
        -- manifested off a disguise card is turnable this way, which is CR
        -- 701.40d and CR 701.58d in as many words.
        TurnUpProcedure.Disguise -> True
        TurnUpProcedure.Manifest ->
          fmap (Facing.reasonOf . Object.facing) (Game.lookupObject oid gs)
            == Just (Just FaceDownReason.Manifested)
        -- CR 701.58b's subject is "a CLOAKED permanent you control", the arm
        -- above's shape one rule over: the reason on the status is how that is
        -- known (CR 708.6), and without this guard a manifested permanent would
        -- be turnable by a rule whose subject it is not.
        TurnUpProcedure.Cloak ->
          fmap (Facing.reasonOf . Object.facing) (Game.lookupObject oid gs)
            == Just (Just FaceDownReason.Cloaked)
   in maybe False (Facing.isFaceDown . Object.facing) (Game.lookupObject oid gs)
        && Projection.controllerOf oid gs == Just pid
        && eligible
        && Foldable.any (payable procedure pid oid gs) (costsOf procedure oid gs)
        && not (ObjectRestriction.prohibited RestrictedAction.TurnFaceUp oid gs)

-- Cost.canPay for the special action, canTurnFaceUp's last conjunct and the
-- filter turnFaceUp offers its choice through: payable under some resolution of
-- the printed cost's changes (turnUpCost). A cost with an X in it is payable
-- when it is payable with X chosen as zero (CR 107.3d).
payable :: TurnUpProcedure.TurnUpProcedure -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Type.Cost Keyword.Type.Keyword -> Bool
payable procedure pid oid gs printed =
  let (adjustments, cost) = turnUpCost procedure pid oid printed gs
      payableWith manaCost = Cost.actionPayableAt (PaymentSubject.TurningFaceUp oid procedure ManaNarrowing.none) 0 pid oid cost {Cost.Type.mana = manaCost} gs
   in case Cost.Type.mana cost of
        Nothing -> payableWith Nothing
        Just manaCost -> Foldable.any (payableWith . Just) (Cost.totalManas adjustments manaCost)

-- Every way this player may turn a permanent face up right now, in battlefield
-- order -- what Action.TurnFaceUp is built from. ONE ENTRY PER PROCEDURE, so a
-- manifested morph card appears twice and the player picks (CR 701.40c-d, CR
-- 701.58c-d).
turnableFaceUp :: PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, TurnUpProcedure.TurnUpProcedure)]
turnableFaceUp pid gs =
  do
    oid <- Set.toAscList (GameState.battlefield gs)
    procedure <- [TurnUpProcedure.Morph, TurnUpProcedure.Disguise, TurnUpProcedure.Manifest, TurnUpProcedure.Cloak]
    Monad.guard (canTurnFaceUp pid procedure oid gs)
    pure (oid, procedure)

-- CR 702.37e, CR 702.168d, CR 701.40b and CR 701.58b, in the order all four
-- rules share: show what the procedure's cost is, pay it, then turn the
-- permanent face up. They differ only in `costOf`.
--
-- The SHOWING is not a reveal and logs nothing: CR 701.20a reveals a card, and
-- these rules show a cost or that the card is a creature card.
--
-- A payment that fails restores the state from before it was attempted (CR
-- 734.1), log and all, and the permanent stays face down.
--
-- Everything from the status write on is Event.performTurnFaceUp, which the
-- effect road shares.
turnFaceUp :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> TurnUpProcedure.TurnUpProcedure -> ObjectId.ObjectId -> Game.Type.Game ()
turnFaceUp perform pid procedure oid = do
  before <- State.get
  if not (canTurnFaceUp pid procedure oid before)
    then pure ()
    else do
      -- CR 702.37b's "a megamorph cost is a morph cost": a card printing two
      -- morph abilities has two prices for one procedure, and which is paid is
      -- the player's (Prompt.ChooseCost, Activate's posture), since CR 702.37b's
      -- counter hangs on it. Only the payable ones are offered, and a question
      -- with one answer is not asked.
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
