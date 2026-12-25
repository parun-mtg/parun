{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}

module Parun.Types.CounterKindFor where

import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerId as PlayerId

-- | What a Parun.Types.Prompt.ChooseCounterKind answer is for, indexed by the
-- kind it answers: an object's or a player's (Parun.Types.PlayerCounterKind).
data CounterKindFor k where
  -- | CR 122.5: the kind a move takes off the first object onto the second,
  -- where the card leaves the kind open.
  MovedBetween :: ObjectId.ObjectId -> ObjectId.ObjectId -> CounterKindFor (CounterKind.CounterKind Keyword.Keyword)
  -- | CR 614.1c: the kind this entering object takes for one card its
  -- as-enters exile took (Frankenstein's Monster's "a +2/+0, +1/+1, or +0/+2
  -- counter"), or one kind of its choice of counters (Boot Nipper).
  EnteringWith :: ObjectId.ObjectId -> CounterKindFor (CounterKind.CounterKind Keyword.Keyword)
  -- | CR 122.1: the kind among this object's counters it gets one more of, or
  -- one more or one fewer (Dathon, His Heart Open's and Clockspinning's
  -- "choose a counter on target ...").
  AnotherOn :: ObjectId.ObjectId -> CounterKindFor (CounterKind.CounterKind Keyword.Keyword)
  -- | CR 122.1: the kind among this player's counters they get one more of
  -- (Animation Module's "choose a counter on target permanent or player").
  AnotherOnPlayer :: PlayerId.PlayerId -> CounterKindFor PlayerCounterKind.PlayerCounterKind
  -- | CR 608.2d: the kind this permanent gets from a placement offering a
  -- choice of kinds (Invoke the Ancients).
  PlacedOn :: ObjectId.ObjectId -> CounterKindFor (CounterKind.CounterKind Keyword.Keyword)
  -- | CR 608.2d: the kind, among those on permanents, this source's
  -- instruction puts elsewhere (Aven Courier's "choose a counter on a permanent
  -- you control").
  CopiedBy :: ObjectId.ObjectId -> CounterKindFor (CounterKind.CounterKind Keyword.Keyword)
