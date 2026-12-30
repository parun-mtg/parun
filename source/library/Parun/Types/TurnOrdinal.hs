{-# LANGUAGE Safe #-}

module Parun.Types.TurnOrdinal where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.TurnScope as TurnScope

-- | "The first [spell] you cast each turn": in a turn the scope admits, the nth
-- matching cast or activation the player begins that turn (Uthros Psionicist).
data TurnOrdinal = MkTurnOrdinal
  { -- | Whose turns count.
    scope :: TurnScope.TurnScope,
    -- | One for "first"; counts the matching ones begun this turn, this one included.
    ordinal :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
