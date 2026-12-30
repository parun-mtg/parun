{-# LANGUAGE Safe #-}

module Parun.Types.ExchangeSides where

import qualified Parun.Types.SlotName as SlotName

-- | Which two players an exchange runs between (CR 701.12a, CR 701.12c).
--
-- The shape is data, never inferred from how many recipients the slot holds: a
-- WithController whose target has gone illegal is CR 701.12a's incomplete
-- exchange.
data ExchangeSides
  = -- | The controller (CR 109.5) and the one player the slot names.
    WithController SlotName.SlotName
  | -- | The slot's two distinct targets (CR 601.2c); the controller is a side only as one of them.
    BetweenTargets SlotName.SlotName
  deriving (Eq, Ord, Show)
