{-# LANGUAGE Safe #-}

module Parun.Types.Crown where

-- | A designation one player at a time holds, with CR 726.2's two inherent
-- triggers: the monarch, and the head chef that is "like the monarch" but for
-- its end-step reward (Ms. Bumbleflower, No Longer Kind's reminder text). The
-- rest of CR 726 reads the Monarch crown alone.
data Crown
  = -- | CR 726.1: the monarch, who draws a card at their end step.
    Monarch
  | -- | The head chef, who creates a Food token at their end step.
    HeadChef
  deriving (Bounded, Enum, Eq, Ord, Show)
