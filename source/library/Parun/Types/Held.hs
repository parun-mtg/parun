{-# LANGUAGE Safe #-}

module Parun.Types.Held where

import qualified Data.Set as Set
import qualified Parun.Types.ObjectId as ObjectId

-- | CR 611.2b: an "until end of turn" or "this turn" duration kept from ending
-- while a permanent remains tapped (Grand Marshal Macie).
data Held expiry = MkHeld
  { -- | The permanents keeping it, each until it is no longer tapped on the battlefield.
    by :: Set.Set ObjectId.ObjectId,
    -- | CR 514.2: whether a cleanup step has passed that would have ended it.
    due :: Bool,
    -- | The duration kept.
    expiry :: expiry
  }
  deriving (Eq, Ord, Show)
