{-# LANGUAGE Safe #-}

module Parun.Types.ExiledToGraveyard where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | CR 406.4: "put [count] [filter] cards from exile into their owners'
-- graveyards" (Ulamog's Despoiler), the payload of
-- Parun.Types.EntryPrice's PutExiledIntoGraveyard arm.
data ExiledToGraveyard = MkExiledToGraveyard
  { count :: Natural.Natural,
    filter :: Filter.Filter Keyword.Keyword
  }
  deriving (Eq, Ord, Show)
