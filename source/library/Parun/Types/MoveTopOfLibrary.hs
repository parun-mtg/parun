{-# LANGUAGE Safe #-}

module Parun.Types.MoveTopOfLibrary where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Zone as Zone

-- | How many cards come off the top of the paying player's library, and where they go.
data MoveTopOfLibrary = MkMoveTopOfLibrary
  { -- | CR 118.3 / 701.17b: unpayable from a library holding fewer.
    count :: Natural.Natural,
    -- | CR 701.17a: the graveyard, which makes the move a mill; CR 406.2: exile.
    destination :: Zone.Zone
  }
  deriving (Eq, Ord, Show)
