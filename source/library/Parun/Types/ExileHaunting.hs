{-# LANGUAGE Safe #-}

module Parun.Types.ExileHaunting where

import qualified Parun.Types.MoveDuration as MoveDuration
import qualified Parun.Types.SlotName as SlotName

-- | CR 702.55's haunt: exile each card in one slot, haunting the object in the other.

-- `card` and `host` are each a SlotName: a swap would compile, exile the wrong object and
-- haunt the wrong one.
data ExileHaunting = MkExileHaunting
  { card :: SlotName.SlotName,
    host :: SlotName.SlotName,
    -- | CR 610.3: what returns the card, as Parun.Types.MoveToZone.duration; Nothing for haunt's own.
    duration :: Maybe MoveDuration.MoveDuration
  }
  deriving (Eq, Ord, Show)
