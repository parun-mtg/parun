{-# LANGUAGE Safe #-}

module Parun.Types.AgainstLastCardExiledWith where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | The payload of Parun.Types.Quantity's AgainstLastCardExiledWith arm: which
-- of the source's CR 607.2a linked cards to aim at -- the one matching `filter`
-- with the latest timestamp (CR 613.7d) -- then what to read off it.
--
-- Parametric in the quantity because Quantity names this record.
data AgainstLastCardExiledWith quantity = MkAgainstLastCardExiledWith
  { filter :: Filter.Filter Keyword.Keyword,
    quantity :: quantity
  }
  deriving (Eq, Ord, Show)
