{-# LANGUAGE Safe #-}

module Parun.Types.AfterTurn where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 611.2a's "until the end of your next turn" expiry: the player whose turn
-- it names, and the turn the duration began on. No player names the next turn
-- whoever takes it: Peace Talks' "this turn and next turn".

-- Both are SAMPLED at arming time (Parun.Engine.Expiry.arm) and never
-- rewritten. `turn` is TurnRegisters.turnNumber as the effect was stored, and
-- the effect ends at the end of the first turn of `player` (of anyone, given
-- none) numbered ABOVE it. Without the number, an effect stored during that
-- player's OWN turn would end a whole turn early.
data AfterTurn = MkAfterTurn
  { player :: Maybe PlayerId.PlayerId,
    turn :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
