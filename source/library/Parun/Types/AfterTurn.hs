{-# LANGUAGE Safe #-}

module Parun.Types.AfterTurn where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 611.2a's "until the end of your next turn" expiry: the player whose turn
-- it names, or Nothing for the next turn whoever takes it, and the turn the
-- duration began on.

-- Both are SAMPLED as the effect is stored. It ends at the end of the first
-- such turn numbered ABOVE `turn`: without the number, an effect stored during
-- that player's OWN turn would end a whole turn early.
data AfterTurn = MkAfterTurn
  { player :: Maybe PlayerId.PlayerId,
    turn :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
