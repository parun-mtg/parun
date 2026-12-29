{-# LANGUAGE Safe #-}

module Parun.Types.HandActionIndex where

import qualified Numeric.Natural as Natural

-- | CR 103.5b / CR 103.6: WHICH of a hand card's actions is meant, as an ordinal
-- into the actions that face prints (Parun.Types.Face's mulliganActions and
-- openingHandActions); a card may print more than one.
newtype HandActionIndex = MkHandActionIndex
  { unwrap :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
