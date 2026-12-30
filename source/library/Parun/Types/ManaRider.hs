{-# LANGUAGE Safe #-}

module Parun.Types.ManaRider where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaRiderEffect as ManaRiderEffect

-- | CR 106.6: an additional effect on the spell or ability this mana is spent
-- on. Unlike a Parun.Types.ManaRestriction, it refuses no payment.
data ManaRider = MkManaRider
  { -- | CR 106.6: which objects it affects, asked of the object being paid for.
    condition :: Filter.Filter Keyword.Keyword,
    -- | What it does to one.
    effect :: ManaRiderEffect.ManaRiderEffect
  }
  deriving (Eq, Ord, Show)
