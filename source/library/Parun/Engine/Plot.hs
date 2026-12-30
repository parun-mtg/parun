{-# LANGUAGE Safe #-}

-- CR 702.170 / 116.2k: the special action that pays a card's plot cost to exile
-- it, and the stamp that makes the exiled card a PLOTTED one. CR 702.170c's
-- Effect.MakePlotted (Parun.Engine.Resolve.Arms.Zones) calls becomePlotted here;
-- CR 702.170d's permission is read off the stamp by Parun.Engine.Cast and
-- Parun.Engine.Cost.
--
-- Reading Keyword.Plot here is a closed-half act, CR 702 being rulebook; this
-- module never asks which CARD is being plotted.
module Parun.Engine.Plot where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Cast as Cast
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Snapshot as Snapshot
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostAdjustments as CostAdjustments
import qualified Parun.Types.CostedSpecialAction as CostedSpecialAction
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.ManaAbilityPerformer as ManaAbilityPerformer
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- CR 702.170a / 702.170f: every plot cost `pid` may plot this object for from
-- where it is, or none.
--
-- From `pid`'s HAND, the card's own plot ability. From a pile a PlayerEffect
-- PlotFrom grant opens (Fblthp, Lost on the Range), that ability AND the one
-- the grant gives, whose cost is the card's mana cost, unpayable where it has
-- none (CR 118.6). Two equal costs are one.
--
-- The card's own plot ability is read through the projection (CR 613.1f), since
-- an effect may take it away in a hand or library (Patriar's Humiliation).
-- data/scenarios/special-action/cr-613-1f-a-djinn-of-fool-s-fall-*.json proves
-- it.
--
-- The snapshot's off-battlefield map projects the card (#9709), and its player
-- rows give the PlotFrom piles.
plotCostsOf :: Snapshot.Snapshot -> PlayerId.PlayerId -> ObjectId.ObjectId -> [Cost.Type.Cost Keyword.Type.Keyword]
plotCostsOf snapshot@(Snapshot.MkSnapshot {Snapshot.state = gs}) pid oid = case Game.cardOfHandMember oid gs of
  Nothing -> []
  Just card ->
    let face = Card.combined card
        own = Keyword.plotCosts (Map.keysSet (PC.keywords (Projection.projectEachGiven (Snapshot.offBoard snapshot) oid gs)))
        granted = Cost.Type.MkCost (Face.manaCost face) []
        inHand = Foldable.elem oid (Game.zoneMembers Zone.Hand pid gs)
        fromPile =
          Foldable.any (\(zone, _) -> PlayerEffect.mayPlotFrom pid zone oid gs) (filter (\(zone, owner) -> Foldable.elem oid (Cast.pileCandidates zone owner gs)) (PlayerEffect.plotPiles (Snapshot.playerRowsOf snapshot pid) pid gs))
     in ListUtils.nubOrd ((if inHand then own else []) <> (if fromPile then own <> [granted] else []))

-- CR 702.170a / 116.2k: may this player plot this card for this cost right now?
--
-- The window is CR 307.5's sorcery-speed one. CR 116.2k's wording drops "main
-- phase" and rule 702.170a keeps it; the keyword is what a card grants, so the
-- narrower one governs.
--
-- The cost must be payable at X = 0 (CR 107.3d's X is named later, in `plot`).
-- The check is Cost.canPay and NOT Cost.total's CR 601.2f adjustments, a
-- special action being neither a cast nor an activation (#90). What an effect
-- changes about plotting (CR 118.7) is `plotCost`'s adjustments, any total they
-- reach sufficing.
--
-- The PRIORITY clause has no conjunct: legalActions is asked only of the
-- priority holder.
canPlot :: Snapshot.Snapshot -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Type.Cost Keyword.Type.Keyword -> Bool
canPlot snapshot@(Snapshot.MkSnapshot {Snapshot.state = gs}) pid oid printed =
  Foldable.elem printed (plotCostsOf snapshot pid oid)
    && Turn.sorcerySpeedWindow pid gs
    && let (adjustments, cost) = plotCost pid oid printed gs
           payableWith manaCost = Cost.actionPayableAt (PaymentSubject.SettingAside oid ManaNarrowing.none) 0 pid oid cost {Cost.Type.mana = manaCost} gs
        in case Cost.Type.mana cost of
             Nothing -> payableWith Nothing
             Just manaCost -> Foldable.any (payableWith . Just) (Cost.totalManas adjustments manaCost)

-- CR 118.7 / 702.170e: what an effect changes about plotting this card (Doc
-- Aurlock, Grizzled Genius), and the cost with their added components. Asked of
-- the card where it stands BEFORE the exile, so "from your hand" reads the
-- hand. The mana part is left unadjusted: the reductions hold CR 118.7e's
-- choice, which the payer makes (Cost.announceReductions).
--
-- data/scenarios/doc-aurlock-takes-two-off-plotting-from-hand-and-casting-from-the-graveyard
-- proves it.
plotCost :: PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Type.Cost Keyword.Type.Keyword -> GameState.GameState -> (CostAdjustments.CostAdjustments, Cost.Type.Cost Keyword.Type.Keyword)
plotCost pid oid printed gs =
  let adjustments = PlayerEffect.specialActionCostAdjustments CostedSpecialAction.Plot pid oid gs
   in (adjustments, Cost.plusComponents adjustments printed)

-- Every (card, cost) this player may plot right now -- what Action.Plot is built
-- from, and the shape Room.unlockable and FaceDown.turnableFaceUp have. The
-- candidates are the player's hand and the cards Cast.pileCandidates offers of
-- each pile a PlotFrom grant opens.
plottable :: Snapshot.Snapshot -> PlayerId.PlayerId -> [(ObjectId.ObjectId, Cost.Type.Cost Keyword.Type.Keyword)]
plottable snapshot@(Snapshot.MkSnapshot {Snapshot.state = gs}) pid =
  let candidates =
        ListUtils.nubOrd
          ( Game.zoneMembers Zone.Hand pid gs
              <> Foldable.concatMap (\(zone, owner) -> Cast.pileCandidates zone owner gs) (PlayerEffect.plotPiles (Snapshot.playerRowsOf snapshot pid) pid gs)
          )
   in do
        oid <- candidates
        cost <- plotCostsOf snapshot pid oid
        Monad.guard (canPlot snapshot pid oid cost)
        pure (oid, cost)

-- CR 702.170a, in the rule's own order: exile the card, then pay. That order is
-- observable: a mana ability can shuffle a library mid-payment (CR 605.1a;
-- Ashnod's Altar sacrificing Progenitus), which makes a revealed card in it a new
-- object (CR 701.20d).
-- data/scenarios/special-action/cr-702-170f-a-card-plotted-from-the-top-*.json is
-- the proof.
--
-- REJECT-NOT-REPAIR: inside Cost.payAction a payment that fails puts back the
-- state from before the action, exile included, but for the mana abilities the
-- payer keeps (CR 734.1). CR 107.3d's X is named there too.
--
-- The stamp and the GameEvent.Plotted entry go onto the id the move RETURNS,
-- never `oid` (CR 400.7); a cancelled move plots nothing. FACE UP, unlike CR
-- 702.143a's foretell.
plot :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Type.Cost Keyword.Type.Keyword -> Game.Type.Game ()
plot perform pid oid printed = do
  before <- State.get
  Monad.when (canPlot (Snapshot.each before) pid oid printed) $ do
    let (adjustments, cost) = plotCost pid oid printed before
    exiled <- Event.changeZoneReturning (ManaAbilityPerformer.settle perform) oid Zone.Exile
    -- The payment names the card by `oid`, as `before` -- the board its X and
    -- its gates are read against -- knows it.
    announced <- Cost.announceReductions pid oid before cost adjustments
    paid <- Cost.payAction perform before (PaymentSubject.SettingAside oid ManaNarrowing.none) 0 pid oid (Cost.totalWith announced cost)
    -- One stamp per arrival: the funnel answers with more than one only for a
    -- melded permanent leaving the battlefield (CR 713.8), and this special
    -- action exiles a card from a hand or a library.
    Foldable.for_ paid $ \_ -> Foldable.for_ exiled (State.modify' . becomePlotted)

-- "It becomes a plotted card": the stamp and the event together, for CR
-- 702.170a's special action above and CR 702.170c's Effect.MakePlotted. A route
-- that stamped without recording would leave a "when this card becomes plotted"
-- trigger (Aloe Alchemist) silent.
becomePlotted :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
becomePlotted newId = Event.recordEvent (GameEvent.Plotted newId) . stamp newId

-- CR 702.170a's stamp: the turn the action was taken on, which CR 702.170d
-- compares against.
stamp :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
stamp newId gs =
  gs
    { GameState.objects =
        Map.adjust (\o -> o {Object.plotted = Just (TurnRegisters.turnNumber (GameState.turn gs))}) newId (GameState.objects gs)
    }
