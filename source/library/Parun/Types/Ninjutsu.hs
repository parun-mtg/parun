{-# LANGUAGE Safe #-}

module Parun.Types.Ninjutsu where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.NinjutsuVariant as NinjutsuVariant

-- | CR 702.49a's ninjutsu cost, and whether it is CR 702.49d's commander ninjutsu.
data Ninjutsu keyword = MkNinjutsu
  { cost :: Cost.Cost keyword,
    variant :: NinjutsuVariant.NinjutsuVariant
  }
  deriving (Eq, Ord, Show)
