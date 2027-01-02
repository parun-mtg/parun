{-# LANGUAGE Safe #-}

module Parun.Types.ProposedEvent where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CounterCause as CounterCause
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Countering as Countering
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DestructionCause as DestructionCause
import qualified Parun.Types.DiscardCause as DiscardCause
import qualified Parun.Types.DrawKind as DrawKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlaneswalkCause as PlaneswalkCause
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerInstruction as PlayerInstruction
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.SkipWindow as SkipWindow
import qualified Parun.Types.Throw as Throw
import qualified Parun.Types.TokenLot as TokenLot
import qualified Parun.Types.TurnUpProcedure as TurnUpProcedure
import qualified Parun.Types.ZoneChange as ZoneChange

-- | CR 614.6: an event as it WOULD happen, which a replacement effect rewrites.
-- Parun.Types.GameEvent is history, existing only after the fact.
--
-- WouldEnter is raised only for battlefield entries (CR 614.1c-d), nested
-- inside whatever caused the entry (CR 616.1g). It carries only an ObjectId,
-- because the entering permanent is materialized before the loop runs
-- (CR 614.12). Every property a replacement can modify lives on the object and
-- each rewrite writes there, so the loop's next iteration re-collects against a
-- board that already shows the change (CR 616.2).
data ProposedEvent
  = -- | CR 400.7: a move. The Bool: a spell's, as its own resolution's last step (CR 608.2n).
    WouldChangeZone ZoneChange.ZoneChange (Maybe DiscardCause.DiscardCause) LibraryPosition.LibraryPosition Bool
  | WouldEnter ObjectId.ObjectId
  | WouldDealDamage DamageEvent.DamageEvent
  | -- | CR 701.8 / 701.19c: a permanent would be destroyed. Regenerability is the destruction's.
    WouldBeDestroyed ObjectId.ObjectId Regenerability.Regenerability DestructionCause.DestructionCause
  | -- | CR 122.6: counters on a permanent, an instruction's every kind in one event (CR 614.5).
    WouldPutCounters ObjectId.ObjectId (Map.Map CounterCause.CounterCause (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural))
  | -- | CR 122.1: counters would be put on a PLAYER, whose kinds no object shares.
    WouldPutPlayerCounters PlayerId.PlayerId (Map.Map CounterCause.CounterCause (Map.Map PlayerCounterKind.PlayerCounterKind Natural.Natural))
  | -- | CR 111.2: the first player would create these lots of tokens under the second's control.
    WouldCreateTokens PlayerId.PlayerId PlayerId.PlayerId (Seq.Seq TokenLot.TokenLot)
  | -- | CR 614.10: this would begin on this player's turn, raised for a phase AND its first step.
    WouldBeginPhase SkipWindow.SkipWindow PlayerId.PlayerId
  | -- | CR 614.1e / 708.11: this is turning face up, already written; Nothing for an effect's turn.
    --
    -- Carries the procedure and cost because CR 702.37b asks which was paid,
    -- and nothing on the object records it.
    WouldTurnFaceUp ObjectId.ObjectId (Maybe (TurnUpProcedure.TurnUpProcedure, Cost.Cost Keyword.Keyword))
  | -- | CR 701.3a: a permanent is becoming attached, the attachment already written.
    WouldBecomeAttached ObjectId.ObjectId
  | -- | CR 701.27i: a permanent is transforming, the face already written.
    WouldTransform ObjectId.ObjectId
  | -- | CR 701.32b: a scheme is being set in motion, already face up.
    WouldSetInMotion ObjectId.ObjectId
  | -- | CR 701.26b / 122.1d: a permanent would become untapped, never one already untapped.
    WouldUntap ObjectId.ObjectId
  | -- | CR 119.3 / 120.4c: a player would lose this much life, never the resulting total.
    WouldLoseLife LifeLossCause.LifeLossCause PlayerId.PlayerId Natural.Natural
  | -- | CR 120.3c / 120.3h / 120.4c: damage would remove this many counters, the batch's summed.
    WouldLoseCountersToDamage ObjectId.ObjectId (CounterKind.CounterKind Keyword.Keyword) Natural.Natural
  | -- | CR 119.3 / 119.10: a player would gain this much life; Nothing where no effect causes it.
    WouldGainLife (Maybe Cause.Cause) PlayerId.PlayerId Natural.Natural
  | -- | CR 121.1 / 614.11: ONE draw (CR 121.2), raised before the library is looked at.
    --
    -- The ObjectId is the card already settled on for it, one a row revealed.
    WouldDraw PlayerId.PlayerId DrawKind.DrawKind (Maybe ObjectId.ObjectId)
  | -- | CR 614.1a: a player would do this the number of times NAMED, through that permanent if any.
    WouldPerform PlayerInstruction.PlayerInstruction (Maybe ObjectId.ObjectId) PlayerId.PlayerId Natural.Natural
  | -- | CR 705.1 / 706.1: a player would flip one coin, or roll all of one instruction's dice.
    WouldThrow Throw.Throw
  | -- | CR 104.3: a player would lose the game, for every reason at once; never by conceding.
    WouldLoseGame PlayerId.PlayerId
  | -- | CR 701.6a: a SPELL would be countered, every can't-be-countered gate having passed.
    WouldCounter Countering.Countering
  | -- | CR 701.31b: this player would planeswalk, for this reason.
    WouldPlaneswalk PlayerId.PlayerId PlaneswalkCause.PlaneswalkCause
  deriving (Eq, Ord, Show)
