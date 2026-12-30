{-# LANGUAGE Safe #-}

module Parun.Types.BlockProducer where

import qualified Data.Set as Set
import qualified Parun.Types.ObjectId as ObjectId

-- | Which of CR 509's three roads made a creature a blocking creature.
data BlockProducer
  = -- | CR 509.1a: declared as a blocker.
    Declared
  | -- | CR 509.4: put onto the battlefield blocking.
    PutOntoBattlefield
  | -- | CR 509.3b: an effect made one already there block; the attacker's blockers just after.
    ByEffect (Set.Set ObjectId.ObjectId)
  deriving (Eq, Ord, Show)
