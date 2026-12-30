{-# LANGUAGE Safe #-}

module Parun.Types.CouldProduce where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaFilter as ManaFilter

-- | CR 106.7: one mana of a type some permanent the filter matches could
-- produce, of the types the mana filter admits (CR 106.1b).
data CouldProduce = MkCouldProduce
  { among :: Filter.Filter Keyword.Keyword,
    types :: ManaFilter.ManaFilter
  }
  deriving (Eq, Ord, Show)
