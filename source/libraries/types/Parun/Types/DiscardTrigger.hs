{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.DiscardTrigger where

import qualified Data.Data as Data
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.DiscardSubject as DiscardSubject
import qualified Parun.Types.DiscardWay as DiscardWay
import qualified Parun.Types.TriggerFrequency as TriggerFrequency

-- | CR 603.2 over CR 701.9a's discard: whose, which way, per card or per
-- discard event (CR 603.2c), and how often it fires.
data DiscardTrigger = MkDiscardTrigger
  { subject :: DiscardSubject.DiscardSubject,
    way :: DiscardWay.DiscardWay,
    batching :: Batching.Batching,
    frequency :: TriggerFrequency.TriggerFrequency
  }
  deriving (Data.Data, Eq, Ord, Show)
