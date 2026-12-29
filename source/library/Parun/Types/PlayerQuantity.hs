{-# LANGUAGE Safe #-}

module Parun.Types.PlayerQuantity where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity

-- | "These players, this many" -- the payload of every Parun.Types.Effect arm
-- whose whole instruction is a PlayerRef and a Quantity. Shared for its SHAPE
-- alone; the arms mean different things.
--
-- WHEN ONE SHARER NEEDS A FIELD THE OTHERS DO NOT, SPIN OUT A SEPARATE TYPE FOR
-- IT, as Parun.Types.Mill and Parun.Types.Draw are. Never bolt an optional
-- field onto this record: its absence would be how a reader tells which arm it
-- is looking at (#1304).
data PlayerQuantity = MkPlayerQuantity
  { player :: PlayerRef.PlayerRef,
    quantity :: Quantity.Quantity
  }
  deriving (Eq, Ord, Show)
