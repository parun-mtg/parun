{-# LANGUAGE Safe #-}

module Parun.Types.Earthbend where

import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Quantity as Quantity

-- | The payload of Parun.Types.Effect's Earthbend arm: CR 701.66a's "earthbend
-- N", plus the reference naming its "target land you control", whose slot and
-- CR 115.1 pool the card declares.
data Earthbend = MkEarthbend
  { quantity :: Quantity.Quantity,
    ref :: ObjectRef.ObjectRef
  }
  deriving (Eq, Ord, Show)
