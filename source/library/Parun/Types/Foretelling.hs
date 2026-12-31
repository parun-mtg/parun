{-# LANGUAGE Safe #-}

module Parun.Types.Foretelling where

import qualified Data.Map.Strict as Map
import qualified Numeric.Natural as Natural
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.TurnKind as TurnKind

-- | CR 702.143a: when a card became foretold.
data Foretelling = MkForetelling
  { -- | The number of the turn it did in.
    turn :: Natural.Natural,
    -- | CR 500.7: GameState.turnsBegun as it was then.
    begun :: Map.Map TurnKind.TurnKind (Map.Map PlayerId.PlayerId Natural.Natural)
  }
  deriving (Eq, Ord, Show)
