{-# LANGUAGE Safe #-}

module Parun.Types.TriggerSource where

import qualified Parun.Types.ObjectId as ObjectId

-- | CR 113.7: what an ability that has triggered but is not yet on the stack
-- hangs on. `Sourceless` is for the inherent abilities the rulebook states
-- without a card (CR 726.2, CR 702.179d), which CR 603.3b's ordering
-- interleaves with the rest.
data TriggerSource
  = OfObject ObjectId.ObjectId
  | Sourceless
  deriving (Eq, Ord, Show)
