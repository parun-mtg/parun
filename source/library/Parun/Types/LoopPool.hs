{-# LANGUAGE Safe #-}

module Parun.Types.LoopPool where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CounterCause as CounterCause
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient

-- | CR 608.2f: what a loop's members have so far put toward its one action,
-- which happens for all of them together as the pass ends
-- (Parun.Engine.Resolve.Common.poolFor).
data LoopPool
  = -- | Each player's losses of life (CR 119.3).
    Losses LifeLossCause.LifeLossCause (Map.Map PlayerId.PlayerId (Seq.Seq Natural.Natural))
  | -- | Each player's gains of life (CR 119.3).
    Gains (Map.Map PlayerId.PlayerId (Seq.Seq Natural.Natural))
  | -- | The damage to be dealt (CR 120.4).
    Damage (Seq.Seq DamageEvent.DamageEvent)
  | -- | The counters to be put on each permanent, and how (CR 122.6).
    Counters (Seq.Seq (ObjectId.ObjectId, Map.Map CounterCause.CounterCause (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural)))
  | -- | The players who are to lose the game (CR 104.3e).
    Losers (Set.Set PlayerId.PlayerId)
  | -- | The attachments to be moved, and where to (CR 701.3a).
    Attachments (Seq.Seq (ObjectId.ObjectId, Recipient.Recipient))
  deriving (Eq, Ord, Show)
