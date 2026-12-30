{-# LANGUAGE Safe #-}

module Parun.Types.ExileFromGraveyard where

import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Quantity as Quantity

-- | CR 614.1c / 614.13's as-enters exile out of a graveyard: what may be
-- exiled, out of whose graveyards, how many, and what each card exiled buys.
data ExileFromGraveyard = MkExileFromGraveyard
  { filter :: Filter.Filter Keyword.Keyword,
    -- | CR 109.5: whose graveyards, against the entering permanent's controller.
    players :: PlayerScope.PlayerScope,
    -- | "Any number" is UpTo with no ceiling.
    count :: HowMany.HowMany,
    -- | CR 614.12: too few candidates for an Exactly count exiles nothing and unmakes the entry.
    orGraveyard :: Bool,
    -- | The counter kinds each card exiled buys one of, picked per card; empty places nothing.
    kinds :: [CounterKind.CounterKind Keyword.Keyword],
    -- | How many counters of the chosen kind each card exiled buys; inert where `kinds` is empty.
    each :: Quantity.Quantity
  }
  deriving (Eq, Ord, Show)
