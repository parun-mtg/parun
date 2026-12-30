{-# LANGUAGE Safe #-}

module Parun.Types.Connive where

import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Quantity as Quantity

-- | CR 701.50d's "connive N", and which permanents connive; CR 701.50a's bare
-- "connive" is N of one.
data Connive = MkConnive
  { quantity :: Quantity.Quantity,
    ref :: ObjectRef.ObjectRef
  }
  deriving (Eq, Ord, Show)
