{-# LANGUAGE Safe #-}

module Parun.Types.MoveSpread where

import qualified Numeric.Natural as Natural

-- | CR 122.5: the total that Parun.Types.Prompt's
-- ChooseDistributedMovedCounters must reach over a group.
data MoveSpread
  = -- | Up to the offered tallies, none included (CR 122.5).
    AnyNumber
  | -- | Up to the offered tallies, at least one counter in all (CR 122.5).
    AtLeastOne
  | -- | Every counter of the offered tallies (CR 122.5).
    Exactly
  | -- | One kind the answer picks, this many of it or its whole tally if fewer (CR 122.5, 609.3).
    OneKind Natural.Natural
  | -- | At most one counter in all (CR 122.5).
    UpToOne
  deriving (Eq, Ord, Show)
