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
  -- | CR 122.5: the kind a move takes off the first object onto the second.
  MovedBetween :: ObjectId.ObjectId -> ObjectId.ObjectId -> CounterKindFor (CounterKind.CounterKind Keyword.Keyword)
  -- | CR 614.1c: the kind this entering object takes, for one card exiled or of its choice.
  EnteringWith :: ObjectId.ObjectId -> CounterKindFor (CounterKind.CounterKind Keyword.Keyword)
  -- | CR 122.1: the kind among this object's counters it gets one more, or one fewer, of.
  AnotherOn :: ObjectId.ObjectId -> CounterKindFor (CounterKind.CounterKind Keyword.Keyword)
  -- | CR 122.1: the kind among this player's counters they get one more of.
  AnotherOnPlayer :: PlayerId.PlayerId -> CounterKindFor PlayerCounterKind.PlayerCounterKind
  -- | CR 608.2d: the kind this permanent gets from a placement offering a choice of kinds.
  PlacedOn :: ObjectId.ObjectId -> CounterKindFor (CounterKind.CounterKind Keyword.Keyword)
  -- | CR 608.2d: the kind, among those on permanents, this source's instruction puts elsewhere.
  CopiedBy :: ObjectId.ObjectId -> CounterKindFor (CounterKind.CounterKind Keyword.Keyword)
  -- | CR 608.2d: the kind this source has the player name, whatever is done with it later.
  NamedFor :: ObjectId.ObjectId -> CounterKindFor (CounterKind.CounterKind Keyword.Keyword)
