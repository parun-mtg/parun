{-# LANGUAGE Safe #-}

module Parun.Types.HandSight where

import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics

-- | CR 400.2: a player's latest sight of a card in another player's hand while
-- something that logs no event showed it to them (Snapshots.handSights).
data HandSight = MkHandSight
  { -- | Bookkeeping.nextEventGroup as the card was seen: an event of an earlier
    -- group came before the sight. Strict, so no sight keeps the game it was
    -- taken from through this.
    before :: !EventGroup.EventGroup,
    -- | CR 109.3: the card as it was seen.
    characteristics :: ProjectedCharacteristics.ProjectedCharacteristics
  }
  deriving (Eq, Ord, Show)
