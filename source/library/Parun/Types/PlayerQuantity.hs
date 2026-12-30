{-# LANGUAGE Safe #-}

module Parun.Types.PlayerQuantity where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity

-- | "These players, this many" -- the payload of every Parun.Types.Effect arm
-- whose whole instruction is a PlayerRef and a Quantity.
--
-- When one sharer needs a field the others do not, spin out a separate type for
-- it, as Parun.Types.Mill is. Never bolt an optional field onto this record:
-- its absence would be how a reader tells which arm it is looking at.
data PlayerQuantity = MkPlayerQuantity
  { player :: PlayerRef.PlayerRef,
    quantity :: Quantity.Quantity
  }
  deriving (Eq, Ord, Show)
