{-# LANGUAGE Safe #-}

module Parun.Types.DamagePart where

import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Quantity as Quantity

-- | One clause of a damage instruction (Parun.Types.DealDamage): a recipient
-- description and the amount each of its recipients gets. Every clause of one
-- instruction is a single action (CR 608.2f), differing amounts included
-- (data/scenarios/damage-replacement/cr-608-2f-one-sentence-s-differing-amounts-are-one-batch.json).
data DamagePart = MkDamagePart
  { -- | WHICH RECIPIENTS this clause names, objects or players (CR 120.3a).
    ref :: ObjectRef.ObjectRef,
    -- | HOW MUCH, read once per recipient off the same pre-effect state (CR 608.2f).
    quantity :: Quantity.Quantity
  }
  deriving (Eq, Ord, Show)
