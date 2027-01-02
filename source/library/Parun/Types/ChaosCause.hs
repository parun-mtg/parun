{-# LANGUAGE Safe #-}

module Parun.Types.ChaosCause where

import qualified Parun.Types.ObjectId as ObjectId

-- | CR 311.7: what made chaos ensue.
data ChaosCause
  = -- | CR 901.9b: the planar die.
    PlanarDie
  | -- | CR 311.7: a resolving spell or ability, for one particular object or, under Nothing, for none.
    Instruction (Maybe ObjectId.ObjectId)
  deriving (Eq, Ord, Show)
