{-# LANGUAGE Safe #-}

module Parun.Types.OrTapped where

import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.EntryPrice as EntryPrice
import qualified Parun.Types.WithCounters as WithCounters

-- | CR 614.1c: "as this enters, you may [price]. If you don't, it enters tapped".
data OrTapped = MkOrTapped
  { price :: EntryPrice.EntryPrice,
    -- | A second way to avoid the tap, asked only once the price is declined.
    unless :: Maybe Condition.Condition,
    -- | Counters the price or the waiver buys; Nothing where it buys an untapped entry instead.
    counters :: Maybe WithCounters.WithCounters
  }
  deriving (Eq, Ord, Show)
