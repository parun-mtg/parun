{-# LANGUAGE Safe #-}

module Parun.Types.VotePlayers where

import qualified Parun.Types.SlotName as SlotName

-- | CR 701.38b: the players still in the game, as the listed choices.
data VotePlayers = MkVotePlayers
  { -- | "Another player": a voter is not offered themself.
    another :: Bool,
    -- | Where the per-player tally is bound.
    slot :: SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
