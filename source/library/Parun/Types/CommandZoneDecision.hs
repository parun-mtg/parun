{-# LANGUAGE Safe #-}

module Parun.Types.CommandZoneDecision where

-- | CR 903.9a: a commander's owner's answer to whether it goes from a graveyard
-- or exile to the command zone.
data CommandZoneDecision
  = Leaves
  | Returns
  deriving (Eq, Ord, Show)
