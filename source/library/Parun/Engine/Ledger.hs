{-# LANGUAGE Safe #-}

-- | The tie between the event log and the writes it reports: the log's new
-- entries, replayed over an earlier state, must give the later state for the
-- fields audited here, and each entry must be a real transition (CR 603.2e,
-- 603.2g). So a write that skips its record, or a record of a change that did
-- not happen, shows by name.
--
-- Run between priority prompts (Parun.Scenario), never inside a funnel, which
-- may hold a write ahead of its record while a replacement prompt is open
-- (Parun.Engine.Damage's life pass, CR 120.4c).
module Parun.Engine.Ledger where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Types.BecameAttached as BecameAttached
import qualified Parun.Types.BecameTapped as BecameTapped
import qualified Parun.Types.BecameUnattached as BecameUnattached
import qualified Parun.Types.BecameUntapped as BecameUntapped
import qualified Parun.Types.CounterChange as CounterChange
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CountersPlaced as CountersPlaced
import qualified Parun.Types.Discrepancy as Discrepancy
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LifeChange as LifeChange
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.Player as Player
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TurnRegisters as TurnRegisters

-- | Where the log between two states fails to account for the later one. Empty
-- when the two are not one game carried forward (`logBetween`).
discrepancies :: GameState.GameState -> GameState.GameState -> [Discrepancy.Discrepancy]
discrepancies before after = case logBetween before after of
  Nothing -> []
  Just (continues, logged) ->
    -- `continues` last, as it compares a turn's whole log and almost no two
    -- states differ unaccounted.
    case tapping before after logged <> life before after logged <> counting before after logged <> attaching before after logged of
      found@(_ : _) | continues -> found
      _ -> []

-- | The entries logged between two states: the later log past the earlier one's
-- length, across at most one turn handoff (Parun.Engine.Engine.handoffTurn
-- moves the log to History.pastTurns), beside whether the earlier log is its
-- prefix -- not where a reversal cut it (CR 734.1), or Parun.Engine.Cost
-- rewrote it. Nothing where the two are different games (CR 728.1, 730.1a).
logBetween :: GameState.GameState -> GameState.GameState -> Maybe (Bool, Seq.Seq LoggedEvent.LoggedEvent)
logBetween before after =
  let earlier = TurnRegisters.events (GameState.turn before)
      past whole =
        let (start, logged) = Seq.splitAt (Seq.length earlier) whole
         in (start == earlier, logged)
   in if MatchScope.gameNumber (GameState.match before) /= MatchScope.gameNumber (GameState.match after)
        then Nothing
        else
          if TurnRegisters.turnNumber (GameState.turn after) == TurnRegisters.turnNumber (GameState.turn before)
            then Just (past (TurnRegisters.events (GameState.turn after)))
            else
              if TurnRegisters.turnNumber (GameState.turn after) == TurnRegisters.turnNumber (GameState.turn before) + 1
                then Just (fmap (<> TurnRegisters.events (GameState.turn after)) (past (Game.newestFinishedLog after)))
                else Nothing

-- | CR 701.26a, 701.26b: tapped status, over the objects in both states. An
-- object in only one is a new object (CR 400.7), which may enter in either
-- status unlogged (CR 603.2e). A permanent that phases in may likewise take a
-- status as it does, unlogged (Oubliette's "tap that creature as it phases in
-- this way", no tap by its 2020-08-07 ruling), so its replay stops there.
tapping :: GameState.GameState -> GameState.GameState -> Seq.Seq LoggedEvent.LoggedEvent -> [Discrepancy.Discrepancy]
tapping before after logged =
  let turn (held, idle) entry =
        let event = LoggedEvent.event entry
            (next, idling) = tapStep held event
         in (next, if idling then idle |> Discrepancy.MkIdleEvent event else idle)
      (replayed, idles) = Foldable.foldl' turn (statuses before, Seq.empty) logged
      differing = Map.intersectionWith (,) replayed (statuses after)
   in Foldable.toList idles <> do
        (oid, (expected, actual)) <- Map.toList differing
        Monad.guard (expected /= actual)
        pure (Discrepancy.MkTapState oid expected actual)

-- | Beside the statuses, whether the entry reported a change that did not happen
-- (CR 603.2e).
tapStep :: Map.Map ObjectId.ObjectId TapState.TapState -> GameEvent.GameEvent -> (Map.Map ObjectId.ObjectId TapState.TapState, Bool)
tapStep held event =
  let to status oid = case Map.lookup oid held of
        Just from
          | from == status -> (held, True)
          | otherwise -> (Map.insert oid status held, False)
        Nothing -> (held, False)
   in case event of
        GameEvent.BecameTapped t -> to TapState.Tapped (BecameTapped.permanent t)
        GameEvent.BecameUntapped t -> to TapState.Untapped (BecameUntapped.permanent t)
        GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.PhaseIn oid _ _ _ _) -> (Map.delete oid held, False)
        _ -> (held, False)

statuses :: GameState.GameState -> Map.Map ObjectId.ObjectId TapState.TapState
statuses = fmap Object.tapped . GameState.objects

-- | CR 119.3: life totals. A change happens to one player and its result to
-- every player sharing that total (CR 810.9, Game.lifeSharers).
life :: GameState.GameState -> GameState.GameState -> Seq.Seq LoggedEvent.LoggedEvent -> [Discrepancy.Discrepancy]
life before after logged =
  let change (totals, idle) entry =
        let event = LoggedEvent.event entry
            by sign moved
              | LifeChange.amount moved == 0 = (totals, idle |> Discrepancy.MkIdleEvent event)
              | otherwise =
                  let delta = sign (toInteger (LifeChange.amount moved))
                   in (Foldable.foldl' (flip (Map.adjust (+ delta))) totals (Game.lifeSharers (LifeChange.player moved) after), idle)
         in case event of
              GameEvent.LifeGained moved -> by id moved
              GameEvent.LifeLost moved -> by negate moved
              _ -> (totals, idle)
      totalsOf = fmap Player.life . GameState.players
      (replayed, idles) = Foldable.foldl' change (totalsOf before, Seq.empty) logged
      differing = Map.intersectionWith (,) replayed (totalsOf after)
   in Foldable.toList idles <> do
        (pid, (expected, actual)) <- Map.toList differing
        Monad.guard (expected /= actual)
        pure (Discrepancy.MkLife pid expected actual)

-- | CR 122.1, 122.6: each object's count of each counter kind, over the objects
-- in both states, an absent kind reading as 0 (Parun.Engine.Damage stores the 0
-- a planeswalker's last loyalty leaves). Each event's count before must be the
-- count the log has reached, so a write between two events shows at the next,
-- and its count after must differ in the event's direction. An object in only
-- one state is a new object (CR 400.7), whose counters ceased to exist or
-- arrived with it (CR 122.2).
counting :: GameState.GameState -> GameState.GameState -> Seq.Seq LoggedEvent.LoggedEvent -> [Discrepancy.Discrepancy]
counting before after logged =
  let step (held, found) entry =
        let event = LoggedEvent.event entry
            moved oid kind from to rising
              | not (Map.member oid (GameState.objects before)) || countsPermanents oid kind = (held, found)
              | otherwise =
                  let reached = Map.findWithDefault 0 (oid, kind) held
                      broken = Monad.guard (reached /= from) *> [Discrepancy.MkCounters oid kind reached from]
                      idle = Monad.guard (if rising then to <= from else to >= from) *> [Discrepancy.MkIdleEvent event]
                   in (Map.insert (oid, kind) to held, found <> Seq.fromList (broken <> idle))
         in case event of
              GameEvent.CountersPut placed -> moved (CountersPlaced.object placed) (CountersPlaced.kind placed) (CountersPlaced.before placed) (CountersPlaced.after placed) True
              GameEvent.CountersRemoved change -> moved (CounterChange.object change) (CounterChange.kind change) (CounterChange.before change) (CounterChange.after change) False
              _ -> (held, found)
      -- A loyalty that counts permanents moves with them, and no event is its
      -- own (docs/decisions/what-a-loyalty-that-counts-permanents-does.md).
      countsPermanents oid kind = kind == CounterKind.Loyalty && Foldable.any (Maybe.isJust . PC.loyaltyCount . Projection.project oid) [before, after]
      (replayed, breaks) = Foldable.foldl' step (countsOf before, Seq.empty) logged
      actual = countsOf after
      shared = Map.keysSet (Map.intersection (GameState.objects before) (GameState.objects after))
      keys = Set.filter ((\x -> Set.member x shared) . fst) (Map.keysSet replayed <> Map.keysSet actual)
      pairs = fmap (\key -> (key, Map.findWithDefault 0 key replayed, Map.findWithDefault 0 key actual)) (Set.toList keys)
   in Foldable.toList breaks
        <> do
          ((oid, kind), expected, found) <- pairs
          Monad.guard (expected /= found)
          pure (Discrepancy.MkCounters oid kind expected found)

countsOf :: GameState.GameState -> Map.Map (ObjectId.ObjectId, CounterKind.CounterKind Keyword.Keyword) Natural.Natural
countsOf gs =
  Map.fromList
    ( do
        (oid, obj) <- Map.toList (GameState.objects gs)
        (kind, n) <- Map.toList (Object.counters obj)
        pure ((oid, kind), n)
    )

-- | CR 701.3a, 701.3d: what each permanent is attached to, over the objects in
-- both states. An attachment to the host it already has is no event (CR 701.3b),
-- nor is an unattachment from a host it does not have. An object phased out in
-- either state is skipped: phasing in unattached (CR 702.26i) is no event (CR
-- 702.26j). An object in only one state is a new object (CR 400.7), which may
-- arrive attached; its record is Parun.Engine.Event's `arrivedAttached`.
--
-- Commander enchantment stays on a commander that became a new object, which is
-- no event (Parun.Engine.Event.Carry.keepEnchanted), so once the host the log
-- names is gone, such an Aura's host is not audited.
attaching :: GameState.GameState -> GameState.GameState -> Seq.Seq LoggedEvent.LoggedEvent -> [Discrepancy.Discrepancy]
attaching before after logged =
  let move (held, idle) entry =
        let event = LoggedEvent.event entry
            to oid onto idling = case Map.lookup oid held of
              Just from -> (Map.insert oid onto held, if idling from && not (silent oid from) then idle |> Discrepancy.MkIdleEvent event else idle)
              Nothing -> (held, idle)
         in case event of
              GameEvent.BecameAttached a -> to (BecameAttached.attachment a) (Just (BecameAttached.host a)) (== Just (BecameAttached.host a))
              GameEvent.BecameUnattached a -> to (BecameUnattached.attachment a) Nothing (/= Just (BecameUnattached.host a))
              _ -> (held, idle)
      silent oid host =
        Foldable.any (\h -> Map.notMember h (GameState.objects after)) (Recipient.objectOf =<< host)
          && Projection.hasKeyword Keyword.CommanderEnchantment oid before
      (replayed, idles) = Foldable.foldl' move (hostsOf before, Seq.empty) logged
      differing = Map.intersectionWith (,) replayed (hostsOf after)
   in Foldable.toList idles <> do
        (oid, (expected, actual)) <- Map.toList differing
        Monad.guard (expected /= actual && not (silent oid expected))
        pure (Discrepancy.MkAttachment oid expected actual)

-- Phased-out objects left out, for `attaching`'s CR 702.26j reason.
hostsOf :: GameState.GameState -> Map.Map ObjectId.ObjectId (Maybe Recipient.Recipient)
hostsOf gs = fmap Object.attachedTo (Map.withoutKeys (GameState.objects gs) (Map.keysSet (GameState.phasedOut gs)))
