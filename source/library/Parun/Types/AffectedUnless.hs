{-# LANGUAGE Safe #-}

module Parun.Types.AffectedUnless where

import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Quantity as Quantity

-- | Which creatures a combat restriction names, and CR 508.1c's "unless" gate.
data AffectedUnless = MkAffectedUnless
  { affected :: Affected.Affected,
    -- | Nothing is the unconditional restriction.
    unless :: Maybe Condition.Condition,
    -- | CR 116.2d: the stating ability's name, by which it is ignored or removed (CR 613.1f).
    --
    -- Both halves of "can't attack or block" go under one name, so that one
    -- payment covers both.
    name :: Maybe AbilityName.AbilityName,
    -- | CR 508.1c: what the set's EnclosingAmount compares to, read for the SOURCE (CR 109.5).
    amount :: Maybe Quantity.Quantity
  }
  deriving (Eq, Ord, Show)
