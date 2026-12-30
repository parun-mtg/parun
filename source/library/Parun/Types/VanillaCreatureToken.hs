{-# LANGUAGE Safe #-}

module Parun.Types.VanillaCreatureToken where

import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Subtype as Subtype

-- | CR 111.3 / 111.4: a creature token with no ability, named for its subtypes,
-- for a cost inside a keyword, where card data cannot nest a Card.
data VanillaCreatureToken = MkVanillaCreatureToken
  { colors :: Set.Set Color.Color,
    subtypes :: [Subtype.Subtype],
    power :: Natural.Natural,
    toughness :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
