{-# LANGUAGE Safe #-}

module Parun.Types.Together where

import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.SubtypeFamily as SubtypeFamily

-- | CR 601.2c: a restriction a slot's text places on its targets TOGETHER
-- rather than on each one.
data Together
  = -- | CR 400.1: every target in one zone, "from a single graveyard".
    InOneZone
  | -- | CR 201.2b: no two targets share a value on the axis, "with different names".
    Differing DifferentIn.DifferentIn
  | -- | CR 601.2c: every target holds one value on the axis in common, "with equal toughness".
    Sharing DifferentIn.DifferentIn
  | -- | CR 601.2c, 205.3m: every target of one subtype of the family, which the caster chooses.
    OfChosenSubtype SubtypeFamily.SubtypeFamily
  deriving (Eq, Ord, Show)
