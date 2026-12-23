{-# LANGUAGE Safe #-}

module Parun.Types.ActedOn where

import qualified Parun.Types.Actor as Actor
import qualified Parun.Types.PairedAction as PairedAction

-- | The payload of Parun.Types.Filter's ActedOnThisTurn arm: what was done, and
-- which end of the relation did it.
data ActedOn = MkActedOn
  { action :: PairedAction.PairedAction,
    actor :: Actor.Actor
  }
  deriving (Eq, Ord, Show)
