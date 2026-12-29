{-# LANGUAGE Safe #-}

-- | CR 701.68, "blight N": putting N -1\/-1 counters on a creature the
-- blighting player controls. A keyword action, so its procedure lives in the
-- engine; no caller says which effect or cost it is.
--
-- ONE module, since a cost (CR 601.2f\/602.1a), a cost paid on resolution (CR
-- 118.12) and an effect all put the same counters on a creature chosen the same
-- way (CR 701.68a).
module Parun.Engine.Blight where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Maybe as Maybe
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.CounterRestriction as CounterRestriction
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Types.CounterAct as CounterAct
import qualified Parun.Types.CounterCause as CounterCause
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt

-- | CR 701.68a's candidate set: every creature this player controls. Read off
-- the PROJECTION, so a permanent that is a creature only by a continuous effect
-- is a candidate. ASCENDING, so `blight`'s single-candidate shortcut and a
-- transcript are deterministic.
candidates :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
candidates pid gs = List.sort (filter (\oid -> Projection.isCreatureOf oid gs) (Projection.controls pid gs))

-- | CR 701.68b's pool for a blight the player CHOOSES -- a cost, CR 601.2h's or
-- CR 118.12's -- narrowed to the creatures that can take -1\/-1 counters: CR
-- 614.17b and Suncleanser's ruling make putting them on any other unpayable.
-- Proved by data/scenarios/suncleanser/'s
-- a-blight-cost-goes-on-the-creature-suncleanser-did-not-name.json and its
-- twins.
payable :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
payable pid gs = filter (\oid -> not (CounterRestriction.prohibited CounterAct.Put oid CounterKind.MinusOneMinusOne gs)) (candidates pid gs)

-- | CR 701.68a's pool for a blight an effect INSTRUCTS: `payable` where it
-- holds a creature, since CR 608.2d forbids choosing an impossible option, and
-- `candidates` where it holds none, so the blight still happens (CR 701.68c and
-- 701.68d); see
-- docs/decisions/what-a-mandatory-blight-puts-its-counters-on-when-no-creature-can-take-them.md.
-- Proved by
-- data/scenarios/event-trigger/cr-608-2d-a-mandatory-blight-refuses-the-creature-that-can-t-take-the-counter.json.
instructed :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
instructed pid gs = case payable pid gs of
  [] -> candidates pid gs
  able -> able

-- | CR 701.68b: can this player blight at all? Read by
-- Parun.Engine.Cost.canPayComponent, so a blight COST is unpayable rather than
-- a no-op: neither an activation (CR 601.2h, 602.2b) nor CR 118.12's resolution
-- offer is raised.
--
-- Nothing here reads N: no rule caps the counters a creature can bear, so rule
-- 701.68b's "unable" has two causes, no creature and an effect saying -1\/-1
-- counters can't be put on it (`payable`).
canBlight :: PlayerId.PlayerId -> GameState.GameState -> Bool
canBlight pid gs = not (Foldable.null (payable pid gs))

-- | CR 701.68a: put N -1\/-1 counters on a creature this player controls.
-- Answers the creature chosen, CR 701.68c's "blighted creature", for the caller
-- to bind; Nothing is a board with none, which CR 101.3 makes a no-op for a
-- mandatory effect and Parun.Engine.Cost turns into an unpaid cost.
--
-- The pool is `instructed` for a mandatory blight and `payable` for a cost. The
-- ObjectId is the object the prompt names. The blighting player is read off the
-- CounterCause (CounterCause.putter): ByPayment for a cost and ByEffect for an
-- effect; see docs/decisions/whether-a-cost-paid-on-resolution-is-an-effect.md.
--
-- CHOOSE, not target, so there is no CR 608.2b legality to re-check.
--
-- Asked through Game.chooseAmong, whose repair of a bad answer holds for the
-- cost callers too: rule 701.68a states no way to fail once a creature exists,
-- so Parun.Engine.Cost's reject-not-repair would lose a payment the rules do
-- not let fail. N of zero still chooses.
--
-- The kind is Parun.Types.BlightCost.plain's: Just is a plain counter cost (CR
-- 118.1), the same process without the keyword action, so no CR 701.68d blight
-- is recorded. Proved by the scenario
-- data/scenarios/hatchet-bully/the-counter-cost-is-not-a-blight.json.
blight :: Maybe (CounterKind.CounterKind Keyword.Keyword) -> (PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]) -> CounterCause.CounterCause -> ObjectId.ObjectId -> Natural.Natural -> Game.Type.Game (Maybe ObjectId.ObjectId)
blight plainKind pool cause resolving n = do
  let pid = CounterCause.putter cause
  gs <- State.get
  picked <- Game.chooseAmong (\decider asked -> Prompt.ChooseBlight decider asked resolving) pid (pool pid gs)
  case picked of
    -- CR 701.68b for a cost, CR 101.3 for an effect: a player controlling no
    -- creature blights nothing.
    Nothing -> pure Nothing
    Just blighted -> do
      -- CR 122.6: through the single funnel, so CR 614.1's counter replacements
      -- (Vorinclex, Monstrous Raider) get their opportunity -- and, where the
      -- cause is an effect, CR 614.16's (Doubling Season).
      Monad.when (n > 0) . Monad.void $
        Event.putCounters cause blighted (Maybe.fromMaybe CounterKind.MinusOneMinusOne plainKind) n
      -- CR 701.68d: the blight itself, "regardless of what events actually
      -- occurred" -- outside the `when` above, so an N of zero and a blight
      -- whose counters a replacement kept off write it just the same.
      -- Parun.EventTriggerSpec's "CR 701.68d Solemnity keeps every counter off
      -- and the Chronicler still triggers" proves that.
      Monad.when (Maybe.isNothing plainKind) $
        State.modify' (Event.recordAct PlayerAction.Blight pid)
      pure (Just blighted)
