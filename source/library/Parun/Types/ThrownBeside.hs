{-# LANGUAGE Safe #-}

module Parun.Types.ThrownBeside where

import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ThrowResult as ThrowResult

-- | CR 608.2f: one throw of coins or dice made at the same time as the one
-- being settled, as it stands, for Parun.Types.Scratch's thrownBeside, each
-- result beside the object or player it was thrown for, where it was for one.
data ThrownBeside = MkThrownBeside
  { thrower :: PlayerId.PlayerId,
    results :: [(Maybe Recipient.Recipient, ThrowResult.ThrowResult)]
  }
  deriving (Eq, Ord, Show)
