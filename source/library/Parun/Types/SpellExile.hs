{-# LANGUAGE Safe #-}

module Parun.Types.SpellExile where

-- | CR 702.88a / 716.3d and bank: the rule by which a floating row exiles a resolving
-- spell, and so what follows that exile, which the row's effect cannot say.
data SpellExile
  = Rebound -- CR 702.88a: a free cast at the next upkeep.
  | Adventure -- CR 716.3d: permission to play the card.
  | Bank -- Playtest (Memory Bank): permission to cast the card in the match's later games.
  deriving (Bounded, Enum, Eq, Ord, Show)
