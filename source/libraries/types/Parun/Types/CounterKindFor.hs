module Parun.Types.CounterKindFor where

import qualified Parun.Types.ObjectId as ObjectId

-- | What a Parun.Types.Prompt.ChooseCounterKind answer is for.
data CounterKindFor
  = -- | CR 122.5: the kind a move takes off the first object onto the second,
    -- where the card leaves the kind open.
    MovedBetween ObjectId.ObjectId ObjectId.ObjectId
  | -- | CR 614.1c: the kind this entering object takes for one card its
    -- as-enters exile took (Frankenstein's Monster's "a +2/+0, +1/+1, or +0/+2
    -- counter"), or one kind of its choice of counters (Boot Nipper).
    EnteringWith ObjectId.ObjectId
  | -- | CR 122.1: the kind among this object's counters it gets one more of
    -- (Dathon, His Heart Open's "choose a counter on target enchantment").
    AnotherOn ObjectId.ObjectId
  | -- | CR 608.2d: the kind this permanent gets from a placement offering a
    -- choice of kinds (Invoke the Ancients).
    PlacedOn ObjectId.ObjectId
  deriving (Eq, Ord, Show)
