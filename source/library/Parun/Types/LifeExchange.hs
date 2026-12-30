{-# LANGUAGE Safe #-}

module Parun.Types.LifeExchange where

import qualified Parun.Types.ExchangeSides as ExchangeSides
import qualified Parun.Types.SlotName as SlotName

-- | The two sides of an exchange of life totals, plus a tally.
data LifeExchange = MkLifeExchange
  { sides :: ExchangeSides.ExchangeSides,
    -- | The slot for how much life the controller lost (CR 701.12c), 0 if none; Nothing if unread.
    tally :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
