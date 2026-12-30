{-# LANGUAGE Safe #-}

module Parun.Types.UntilPaid where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 116.2c's offer as a card prints it: who may pay, and what.
data UntilPaid = MkUntilPaid
  { -- | CR 109.5: who may pay, sampled once, as the offer begins (CR 608.2h).
    payer :: PlayerRef.PlayerRef,
    cost :: Cost.Cost Keyword.Keyword
  }
  deriving (Eq, Ord, Show)
