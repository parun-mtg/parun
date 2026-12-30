{-# LANGUAGE Safe #-}

module Parun.Types.PayAny where

import qualified Parun.Types.PaidResource as PaidResource
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's PayAny arm: who pays what, and where
-- the amount goes.
data PayAny = MkPayAny
  { resource :: PaidResource.PaidResource,
    -- | Where the amount is bound for a later effect of the same resolution to read.
    slot :: SlotName.SlotName,
    -- | CR 607.2d: whether the amount is written to ObjectChoices.number for a linked ability.
    linked :: Bool,
    -- | The ONE player who pays and names the amount; naming no one seat pays nothing (CR 101.3).
    payer :: PlayerRef.PlayerRef,
    -- | The most that may be paid, read as the offer is made, beside CR 118.3's limit.
    upTo :: Maybe Quantity.Quantity
  }
  deriving (Eq, Ord, Show)
