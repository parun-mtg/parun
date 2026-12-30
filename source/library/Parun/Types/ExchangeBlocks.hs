{-# LANGUAGE Safe #-}

module Parun.Types.ExchangeBlocks where

import qualified Parun.Types.SlotName as SlotName

-- | The two blocking creatures Effect.ExchangeBlocks trades blocks between, one target slot each.
data ExchangeBlocks = MkExchangeBlocks
  { first :: SlotName.SlotName,
    second :: SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
