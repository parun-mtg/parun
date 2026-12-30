{-# LANGUAGE Safe #-}

module Parun.Types.Divide where

import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Divide arm: CR 608.2d's division of an
-- amount among some of the untargeted objects a ref names, each chosen one
-- getting at least one, read back as Quantity.Share. `chooser` names one seat;
-- a ref naming none divides nothing (CR 101.3).
data Divide = MkDivide
  { quantity :: Quantity.Quantity,
    among :: ObjectRef.ObjectRef,
    chooser :: PlayerRef.PlayerRef,
    -- | The fewest objects that may be chosen: 0 for "any number" (CR 107.1c).
    fewest :: Quantity.Quantity,
    -- | Where the chosen objects are bound, as a group, each with its part (Binding.division).
    slot :: SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
