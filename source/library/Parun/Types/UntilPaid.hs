{-# LANGUAGE Safe #-}

module Parun.Types.UntilPaid where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.DurationEvent as DurationEvent
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 116.2c's offer as a card prints it: who may pay, and what.
data UntilPaid = MkUntilPaid
  { -- | CR 109.5: who may pay, sampled once, as the offer begins (CR 608.2h).
    payer :: PlayerRef.PlayerRef,
    -- | Nothing is the ransom the effect's source has as it is paid (Keyword.Ransom).
    cost :: Maybe (Cost.Cost Keyword.Keyword),
    -- | CR 611.2a: the event that ends the effect as well, "until ~ leaves or that player pays".
    orEvent :: Maybe DurationEvent.DurationEvent
  }
  deriving (Eq, Ord, Show)
