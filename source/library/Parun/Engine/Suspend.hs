{-# LANGUAGE Safe #-}

-- CR 116.2f's special action that pays a card's suspend cost to exile it from a
-- hand with time counters on it, rule 702.62's FIRST ability. The other two are
-- triggered abilities that function in exile (CR 702.62a), minted by
-- Parun.Engine.Keyword.exileTriggeredAbilitiesOf and offered by
-- Parun.Engine.Event.Trigger's exile scan. Parun.Engine.Plot is the same module
-- for rule 702.170.
module Parun.Engine.Suspend where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Cast as Cast
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Types.CounterCause as CounterCause
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.ManaAbilityPerformer as ManaAbilityPerformer
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Suspend as Suspend
import qualified Parun.Types.SuspendCounters as SuspendCounters
import qualified Parun.Types.Zone as Zone

-- CR 702.62a: the suspend ability this object has, or Nothing when it has none,
-- as a hand member with no card behind it does.
--
-- Read through the projection (CR 613.1f), since an effect may take the ability
-- away in the hand (Patriar's Humiliation's perpetual "loses all abilities").
-- data/scenarios/special-action/cr-613-1f-a-durkwood-baloth-*.json proves it.
--
-- `offBoard` is a Projection.projectOffBoard map of `gs`, or empty to project
-- the card afresh (#9709).
suspendOf :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> Maybe (Suspend.Suspend Keyword.Type.Keyword)
suspendOf offBoard oid gs = do
  _ <- Game.cardOfHandMember oid gs
  Keyword.suspend (Map.keysSet (PC.keywords (Projection.projectEachGiven offBoard oid gs)))

-- CR 702.62a / 116.2f: may this player suspend this card right now?
--
-- - the card is in THIS PLAYER'S HAND with a suspend ability on it;
-- - they could BEGIN TO CAST it by putting it onto the stack: rule 116.2f
--   states no phase and no empty stack, so this is deliberately neither
--   Parun.Engine.Turn.sorcerySpeedWindow nor Foretell's own-turn test.
--   Cast.couldBeginToCast is what the cast offer is gated on, CR 702.62c's
--   prohibitions included;
-- - the suspend cost is payable.
--
-- Payability is asked at the FLOOR of CR 107.3d's announcement: 0 for a printed
-- numeral, and the card's own least value for "Suspend X". Sound because the
-- demand an X makes is monotone in it.
--
-- Cost.canPay and NOT Cost.total's CR 601.2f adjustments: a special action is
-- neither a cast nor an activation (#90).
--
-- Priority has no conjunct: legalActions is asked only of the priority holder.
-- One half, the combined card's own name: rule 116.2f's subject is a card, and
-- no printing has suspend on a multi-faced card.
canSuspend :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
canSuspend offBoard pid oid gs = case suspendOf offBoard oid gs of
  Nothing -> False
  Just ability ->
    Foldable.elem oid (Game.zoneMembers Zone.Hand pid gs)
      && maybe False (\card -> Cast.couldBeginToCast pid oid (Face.name (Card.combined card)) gs) (Game.cardOfHandMember oid gs)
      && Cost.actionPayableAt (PaymentSubject.SettingAside oid ManaNarrowing.none) (SuspendCounters.leastX (Suspend.counters ability)) pid oid (Suspend.cost ability) gs

-- Every card this player may suspend right now -- what Action.Suspend is built
-- from, and the shape Plot.plottable and Foretell.foretellable have.
suspendable :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
suspendable offBoard pid gs = filter (\oid -> canSuspend offBoard pid oid gs) (Game.zoneMembers Zone.Hand pid gs)

-- CR 702.62a: pay the suspend cost and exile the card from hand with N time
-- counters on it, leaving it a suspended card (CR 702.62b).
--
-- Reject-not-repair, and the payment first: a payment that fails restores the
-- state from before it was attempted and the card stays in hand.
--
-- The counters go through Event.putCounters after the move, not as CR 614's
-- entry riders, whose `counters` field is CR 122.6's "as it enters THE
-- BATTLEFIELD". The two steps are unobservable: CR 116.3 gives priority only
-- after a special action. CounterCause.ByRule, not ByEffect: no effect is
-- resolving.
--
-- Face up, unlike CR 702.143a's foretell.
--
-- CR 107.3d's X is named in Cost.payAction, and the one value is both the N and
-- the {X} in the cost (CR 107.3i). An X below the card's floor or one the board
-- cannot pay leaves the card in hand with nothing paid.
--
-- No stamp, unlike plot and foretell: CR 702.62b defines "suspended" out of
-- state the game already holds.
suspend :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
suspend perform pid oid = do
  before <- State.get
  Monad.when (canSuspend Map.empty pid oid before) $ do
    let ability = Maybe.fromMaybe (Suspend.MkSuspend (SuspendCounters.Literal 0) Cost.unpayable) (suspendOf Map.empty oid before)
    -- CR 107.3d: the taker of the special action names X, at least the card's
    -- floor. The X prompt TERMINATES because a suspend cost's X is a generic
    -- mana symbol, so its demand grows without bound (Cost.greatestPayableX);
    -- Parun.CardSpec's "CR 107.3d every suspend cost's X is one the board can
    -- refuse" keeps any other out of the pool. No printed suspend line states a
    -- ceiling (Scryfall `keyword:suspend o:"suspend x"`, 2026-09-17).
    paid <- Cost.payAction perform before (PaymentSubject.SettingAside oid ManaNarrowing.none) (SuspendCounters.leastX (Suspend.counters ability)) pid oid (Suspend.cost ability)
    Foldable.for_ paid $ \announcedX -> do
      -- Rule 107.3i: one announcement, both halves of "Suspend X--{X}...".
      let counters = case Suspend.counters ability of
            SuspendCounters.Literal n -> n
            SuspendCounters.Variable _ -> announcedX
      -- The counters go on the id the move RETURNS and never onto `oid`: CR
      -- 400.7 mints a fresh incarnation in exile. Nothing comes back when the
      -- move was cancelled, and then there is no exiled card to suspend. One
      -- arrival: the funnel answers more than one only for a melded permanent
      -- leaving the battlefield (CR 713.8).
      exiled <- Event.changeZoneReturning (ManaAbilityPerformer.settle perform) oid Zone.Exile
      Foldable.for_ exiled (\newId -> Event.putCounters (CounterCause.ByRule pid) newId CounterKind.Time counters)
