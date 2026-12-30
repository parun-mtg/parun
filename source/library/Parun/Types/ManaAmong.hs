{-# LANGUAGE Safe #-}

module Parun.Types.ManaAmong where

import qualified Data.Set as Set
import qualified Parun.Types.ColorSpread as ColorSpread
import qualified Parun.Types.ManaType as ManaType

-- | CR 105.4 / 106.1a: mana of types among those printed, one choice for all of
-- it or one per unit, as `spread` says.
data ManaAmong = MkManaAmong
  { types :: Set.Set ManaType.ManaType,
    spread :: ColorSpread.ColorSpread
  }
  deriving (Eq, Ord, Show)
