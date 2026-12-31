{-# LANGUAGE Safe #-}

-- CR 702.143: CR 116.2h's special action that pays {2} to exile a card with
-- foretell from a hand FACE DOWN, and the stamp that makes the exiled card a
-- FORETOLD one, which CR 702.143d's Effect opcode also writes. The later cast
-- is permitted by Parun.Engine.Cast.permitsCastFromExile and priced by
-- Parun.Engine.Cost.costsFor, off that stamp.
module Parun.Engine.Foretell where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Event.Move as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostAdjustments as CostAdjustments
import qualified Parun.Types.CostedSpecialAction as CostedSpecialAction
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Foretelling as Foretelling
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordCost as KeywordCost
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ManaAbilityPerformer as ManaAbilityPerformer
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- CR 116.2h, a fixed amount; the keyword's own payload is the later CAST's cost
-- (Parun.Engine.Keyword.foretellCosts).
actionCost :: Cost.Type.Cost Keyword.Type.Keyword
actionCost =
  Cost.Type.MkCost
    { Cost.Type.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 2]),
      Cost.Type.components = []
    }

-- The CAST costs of this object's foretell, empty where it has none.
--
-- Read through the projection (CR 613.1f), since an effect may grant the
-- ability in the hand
-- (data/scenarios/special-action/cr-613-1f-a-card-in-its-controller-s-hand-may-be-foretold-and-one-in-an-opponent-s-may-not.json).
--
-- `offBoard` is a Projection.projectOffBoard map of `gs`, or empty to project
-- the card afresh.
foretellCostsOf :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> [KeywordCost.KeywordCost Keyword.Type.Keyword]
foretellCostsOf offBoard oid gs = case Game.cardOfHandMember oid gs of
  Nothing -> []
  Just _ -> Keyword.foretellCosts (Map.keysSet (PC.keywords (Projection.projectEachGiven offBoard oid gs)))

-- CR 702.143a / 116.2h: may this player foretell this card right now?
--
-- On THIS PLAYER'S OWN TURN, or any player's under a grant. Deliberately NOT
-- Parun.Engine.Turn.sorcerySpeedWindow: the rule asks for neither a main phase
-- nor an empty stack
-- (data/scenarios/special-action/cr-116-2h-foretell-is-offered-only-for-a-card-with-foretell-on-its-owner-s-turn.json).
--
-- The {2} is paid FOR the card (PaymentSubject.Foretelling), which a mana
-- restriction can ask about. The payability check is Cost.canPay and NOT
-- Cost.total's CR 601.2f adjustments, a special action being neither a cast nor
-- an activation. What an effect changes about foretelling (CR 118.7) is
-- asked instead, `foretellCost`'s adjustments, any total they reach sufficing
-- (data/scenarios/cosmos-charger-foretells-on-an-opponents-turn-for-one-less.json).
--
-- The PRIORITY clause has no conjunct: legalActions is asked only of the
-- priority holder.
canForetell :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
canForetell offBoard pid oid gs =
  not (Foldable.null (foretellCostsOf offBoard oid gs))
    && Foldable.elem oid (Game.zoneMembers Zone.Hand pid gs)
    && (Turn.hasTurnRunning gs pid || PlayerEffect.mayForetellDuringAnyTurn pid gs)
    && let (adjustments, cost) = foretellCost pid oid gs
           payableWith manaCost = Cost.canPay (PaymentSubject.Foretelling oid) pid oid cost {Cost.Type.mana = manaCost} gs
        in case Cost.Type.mana cost of
             Nothing -> payableWith Nothing
             Just manaCost -> Foldable.any (payableWith . Just) (Cost.totalManas adjustments manaCost)

-- CR 118.7 / 116.2h: what an effect changes about foretelling this card, and the
-- cost with the adjustments' added components.
foretellCost :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> (CostAdjustments.CostAdjustments, Cost.Type.Cost Keyword.Type.Keyword)
foretellCost pid oid gs =
  let adjustments = PlayerEffect.specialActionCostAdjustments CostedSpecialAction.Foretell pid oid gs
   in (adjustments, Cost.plusComponents adjustments actionCost)

foretellable :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
foretellable offBoard pid gs = filter (\oid -> canForetell offBoard pid oid gs) (Game.zoneMembers Zone.Hand pid gs)

-- CR 702.143a. REJECT-NOT-REPAIR, and the payment first: a payment that fails
-- restores the state from before it was attempted.
--
-- FACE DOWN through Event.changeZoneEntering's rider (CR 406.3), so the card is
-- never face up in exile for an instant. The stamp is written onto the id the
-- move RETURNS and never onto `oid`: CR 400.7 mints a fresh incarnation in
-- exile.
--
-- Its owner's right to look at it is read off this stamp by
-- Parun.Engine.Exile.mayLookAt (data/scenarios/exile's "CR 406.4 the owner of a
-- foretold card shuffles it out of exile and an opponent aiming at it by name
-- gets the face-up one").
foretell :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
foretell perform pid oid = do
  before <- State.get
  Monad.when (canForetell Map.empty pid oid before) $ do
    let (adjustments, cost) = foretellCost pid oid before
    announced <- Cost.announceReductions pid oid before cost adjustments
    paid <- Cost.payAction perform before (PaymentSubject.Foretelling oid) 0 pid oid (Cost.totalWith announced cost)
    Foldable.for_ paid $ \_ -> do
      -- One stamp per arrival: the funnel answers with more than one only for a
      -- melded permanent leaving the battlefield (CR 713.8).
      exiled <- Event.changeZoneEntering (ManaAbilityPerformer.settle perform) oid Zone.Exile LibraryPosition.defaultValue riders Nothing
      Foldable.for_ exiled (State.modify' . becomeForetold (Maybe.listToMaybe (Maybe.mapMaybe reductionOf (foretellCostsOf Map.empty oid before))))
      -- CR 702.143c: "foretelling a card" is this special action.
      Monad.unless (Foldable.null exiled) (State.modify' (Event.recordAct PlayerAction.Foretell pid))

-- A granted foretell stops applying once the card leaves the hand, yet the card
-- keeps the cost it was given (Dream Devourer's ruling): so a reduction off the
-- card's own mana cost is stamped onto the exiled card, where
-- Parun.Engine.Cost.grantedForetellCost settles it per face (CR 712.8b).
--
-- A STATED cost is not stamped: the exiled card's own face still prints it. An
-- effect granting a stated foretell cost in a hand would refute that, and none
-- is printed. Every granter's reduction is {2}, so the first is the only one.
reductionOf :: KeywordCost.KeywordCost Keyword.Type.Keyword -> Maybe ManaCost.ManaCost
reductionOf payload = case payload of
  KeywordCost.Stated _ -> Nothing
  KeywordCost.ManaCostReducedBy amount -> Just amount

-- CR 406.3's rider and nothing else: every other rider is battlefield-only. A
-- settled count rather than a Quantity: nothing here is resolving, so there is
-- no CR 608.2h moment to evaluate one at.
riders :: EntryRiders.EntryRiders Natural.Natural ability
riders =
  EntryRiders.defaultValue {EntryRiders.exiledFaceDown = True}

-- "It becomes a foretold card": the stamp and CR 702.143d's granted cost
-- together.
--
-- The stamp is the TURN it became one, which CR 702.143a's "after the current
-- turn has ended" is compared against. What is written is the REDUCTION the
-- effect stated and never a cost: the cost is per FACE (CR 712.8b), and the
-- face is not known until the cast is proposed.
--
-- No GameEvent rides along: CR 702.143c's "foretelling a card" is the special
-- action alone, which `foretell` above records.
becomeForetold :: Maybe ManaCost.ManaCost -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
becomeForetold reduction newId gs =
  gs
    { GameState.objects =
        Map.adjust
          (\o -> o {Object.foretold = Just (Foretelling.MkForetelling (TurnRegisters.turnNumber (GameState.turn gs)) (GameState.turnsBegun gs)), Object.foretellCostReduction = reduction})
          newId
          (GameState.objects gs)
    }
