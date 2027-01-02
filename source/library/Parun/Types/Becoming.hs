{-# LANGUAGE Safe #-}

module Parun.Types.Becoming where

import qualified Data.Set as Set
import qualified Parun.Types.Color as Color
import qualified Parun.Types.SetPowerToughness as SetPowerToughness
import qualified Parun.Types.Subtype as Subtype

-- | What an object becomes for the rest of the game, its copiable values kept
-- (CR 611.2, 707.2): The Good Time Sleuth's "a 5/5 black Demon".
data Becoming = MkBecoming
  { -- | CR 613.4b: its base power and toughness.
    size :: SetPowerToughness.SetPowerToughness Integer,
    -- | CR 105.3: the colours replacing its own.
    colors :: Set.Set Color.Color,
    -- | CR 205.1a: the creature type replacing its own, where it is a creature (CR 205.3d).
    creatureType :: Subtype.Subtype
  }
  deriving (Eq, Ord, Show)
