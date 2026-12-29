{-# LANGUAGE Safe #-}

module Parun.Types.CommandZoneDecision where

-- | CR 903.9a: a commander's owner's answer to "this commander is in a
-- graveyard or in exile; put it into the command zone?", asked during a
-- state-based action check (CR 704).
data CommandZoneDecision
  = Leaves
  | Returns
  deriving (Eq, Ord, Show)
