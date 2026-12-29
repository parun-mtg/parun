{-# LANGUAGE Safe #-}

module Parun.Types.TriggerSource where

import qualified Parun.Types.ObjectId as ObjectId

-- | What an ability that has TRIGGERED but is not yet on the stack hangs on (CR
-- 113.7). `Sourceless` is for the INHERENT abilities the rulebook states
-- without a card: CR 726.2's monarch pair and CR 702.179d's speed increase.
--
-- ONE type for both, so that CR 603.3b's ordering can interleave them.
-- Parun.Types.TriggerEntry pairs it with the ability, because one source can
-- have two distinct abilities in one batch and every inherent ability shares
-- Sourceless (#61).
data TriggerSource
  = OfObject ObjectId.ObjectId
  | Sourceless
  deriving (Eq, Ord, Show)
