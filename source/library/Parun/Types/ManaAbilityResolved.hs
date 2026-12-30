{-# LANGUAGE Safe #-}

module Parun.Types.ManaAbilityResolved where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.ObjectId as ObjectId

-- | CR 605.3b / CR 605.4a: a mana ability resolved: the permanent it was of,
-- and the whole amount it produced, however CR 106.4 split it between pools.
data ManaAbilityResolved = MkManaAbilityResolved
  { permanent :: ObjectId.ObjectId,
    amount :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
