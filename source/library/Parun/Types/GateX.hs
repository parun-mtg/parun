{-# LANGUAGE Safe #-}

module Parun.Types.GateX where

import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The value of an {X} in a CR 118.12 cost that CR 107.3a's announcement does
-- not supply (Parun.Types.PayGate.x).
data GateX
  = -- | CR 107.3c: the value the text defines.
    Defined Quantity.Quantity
  | -- | CR 107.3f: the value the payer names, bound under the slot, capped by
    -- the quantity and by what they can pay (CR 118.3).
    Chosen SlotName.SlotName (Maybe Quantity.Quantity)
  deriving (Eq, Ord, Show)
