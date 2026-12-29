{-# LANGUAGE Safe #-}

module Parun.Types.Connive where

import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Quantity as Quantity

-- | The payload of Parun.Types.Effect's Connive arm: CR 701.50d's "connive N",
-- plus the reference naming the permanents that connive. CR 701.50a's bare
-- "connive" is N of one. A Quantity because Raffine, Scheming Seer counts
-- attacking creatures.
data Connive = MkConnive
  { quantity :: Quantity.Quantity,
    ref :: ObjectRef.ObjectRef
  }
  deriving (Eq, Ord, Show)
