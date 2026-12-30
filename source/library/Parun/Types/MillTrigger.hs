{-# LANGUAGE Safe #-}

module Parun.Types.MillTrigger where

import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | CR 603.2 over CR 701.17a's mill: whose, which cards, and per card or per
-- mill (CR 603.2c).
data MillTrigger = MkMillTrigger
  { -- | The miller, read against CR 109.5's "you"; Nothing batches every player milling at once.
    player :: Maybe PlayerRelation.PlayerRelation,
    -- | Read off each card where it landed (CR 701.17c).
    filter :: Filter.Filter Keyword.Keyword,
    batching :: Batching.Batching
  }
  deriving (Eq, Ord, Show)
