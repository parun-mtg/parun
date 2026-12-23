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
    -- | Where the amount is bound for a later effect of the same resolution
    -- to read.
    slot :: SlotName.SlotName,
    -- | CR 607.2d: whether another ability of the source refers to the amount
    -- (Maralen of the Mornsong Avatar's "the amount of life paid with"), which
    -- is then written to ObjectChoices.number for Quantity.ChosenNumber to read.
    linked :: Bool,
    -- | The ONE player who pays and names the amount: CR 109.5's "you" by
    -- default, the member of a CR 608.2f loop over the players for Plague of
    -- Vermin's "each player may pay any amount of life". A reference naming no
    -- one seat pays nothing (CR 101.3).
    payer :: PlayerRef.PlayerRef,
    -- | The most that may be paid, read as the offer is made, beside what the
    -- payer can pay (CR 118.3): Tranquil Frillback's "up to three times".
    upTo :: Maybe Quantity.Quantity
  }
  deriving (Eq, Ord, Show)
